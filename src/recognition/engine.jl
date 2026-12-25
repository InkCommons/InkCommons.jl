# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# The native engine: the C interface of crates/capi in the recognition
# repository (ADR 0045 there, ADR 0001 here). Only recognition loads it.

"""
    EngineError(status, message)

A request the native engine refused or could not complete. `status` is the
status code of the C interface.
"""
struct EngineError <: Exception
    status::Int32
    message::String
end

function Base.showerror(io::IO, e::EngineError)
    return print(io, "EngineError (status ", e.status, "): ", e.message)
end

"""
    AbstractEngine

A reader of recognition requests. [`Engine`](@ref) runs the native library;
other subtypes can stand in for it, for example in tests. A subtype
implements `InkCommons.request(engine, call::Symbol, request) -> reply` for
the calls `:text`, `:math` and `:page` (recognition), `:synthesize`
(synthesis), `:gesture` (gesture comparison), `:profile` or
`:population` (style profiles), with requests and replies as dictionaries
of the JSON of the C interface.
"""
abstract type AbstractEngine end

"""
The C ABI version this package speaks.
"""
const ABI_VERSION = 1

const LIBRARY_VARIABLE = "INKCOMMONS_LIB"

struct Library
    handle::Ptr{Cvoid}
    path::String
    load::Ptr{Cvoid}
    text::Ptr{Cvoid}
    math::Ptr{Cvoid}
    page::Ptr{Cvoid}
    engine_free::Ptr{Cvoid}
    reply_free::Ptr{Cvoid}
    # Added to ABI version 1 later (ADR 0046, 0047 and 0048 of the
    # recognition repository): C_NULL in an older library.
    synthesize::Ptr{Cvoid}
    gesture::Ptr{Cvoid}
    profile::Ptr{Cvoid}
    population::Ptr{Cvoid}
end

const LIBRARY = Ref{Union{Nothing,Library}}(nothing)
const LIBRARY_LOCK = ReentrantLock()

"""The name of the engine library artifact in `Artifacts.toml`."""
const LIBRARY_ARTIFACT = "inkcommons_capi"

const ARTIFACTS_TOML = joinpath(dirname(dirname(@__DIR__)), "Artifacts.toml")

"""The file name of the engine library on the host platform."""
function _library_file()
    Sys.iswindows() && return "inkcommons.dll"
    Sys.isapple() && return "libinkcommons.dylib"
    return "libinkcommons.so"
end

# The artifact entry of the engine library for `platform`, or `nothing`
# when the release has no build for it.
function _artifact_meta(platform=Base.BinaryPlatforms.HostPlatform())
    return Artifacts.artifact_meta(LIBRARY_ARTIFACT, ARTIFACTS_TOML; platform)
end

# The engine library of the artifact, downloaded on first use; `nothing`
# on a platform without a build.
function _artifact_library()
    _artifact_meta() === nothing && return nothing
    dir = try
        artifact"inkcommons_capi"
    catch e
        error(
            "cannot install the engine library artifact (",
            sprint(showerror, e),
            "); set ",
            LIBRARY_VARIABLE,
            " to a local build of inkcommons-capi instead",
        )
    end
    # The archive holds one directory, inkcommons-capi-<target>.
    for sub in readdir(dir; join=true)
        file = joinpath(sub, _library_file())
        isfile(file) && return file
    end
    return error("the engine library artifact in ", dir, " has no ", _library_file())
end

"""
    library_path() -> Union{Nothing,String}

The path of the native engine library:

- the `INKCOMMONS_LIB` environment variable, if it is set and not empty
  (a local build; no download happens);
- otherwise the library of the `inkcommons_capi` artifact for this
  platform, downloaded from the release of the recognition repository on
  first use and checked against its SHA-256 and tree hash;
- `nothing` on a platform without a prebuilt library.

The prebuilt platforms are Linux x86_64 and aarch64 (glibc), macOS x86_64
and aarch64, and Windows x86_64.
"""
function library_path()
    path = get(ENV, LIBRARY_VARIABLE, "")
    isempty(path) || return path
    return _artifact_library()
end

"""
    engine_available() -> Bool

Whether a native engine library can be loaded, without loading any model.
"""
function engine_available()
    try
        library()
        return true
    catch e
        e isa ErrorException || rethrow()
        return false
    end
end

function _no_library()
    return error(
        "no prebuilt InkCommons engine library exists for this platform: set ",
        "the ",
        LIBRARY_VARIABLE,
        " environment variable to the path of a build of inkcommons-capi ",
        "(crates/capi in the inkcommons-recognition repository)",
    )
end

function _symbol(handle, name)
    p = Libdl.dlsym(handle, name; throw_error=false)
    return p === nothing ? C_NULL : p
end

function _open_library(path::String)
    isfile(path) || error(LIBRARY_VARIABLE, " names a missing file: ", path)
    handle = Libdl.dlopen(path; throw_error=false)
    handle === nothing && error("cannot load the engine library ", path)
    version = _symbol(handle, :inkcommons_abi_version)
    version == C_NULL && error(path, " is not an InkCommons engine library")
    abi = ccall(version, UInt32, ())
    abi == ABI_VERSION || error(
        "the engine library ",
        path,
        " has C ABI version ",
        Int(abi),
        ", expected ",
        ABI_VERSION,
    )
    names = (
        :inkcommons_engine_load,
        :inkcommons_recognize_text,
        :inkcommons_recognize_math,
        :inkcommons_analyze_page,
        :inkcommons_engine_free,
        :inkcommons_reply_free,
    )
    pointers = map(n -> _symbol(handle, n), names)
    any(==(C_NULL), pointers) && error(path, " lacks a function of the C ABI version 1")
    return Library(
        handle,
        path,
        pointers...,
        _symbol(handle, :inkcommons_synthesize),
        _symbol(handle, :inkcommons_compare_gesture),
        _symbol(handle, :inkcommons_style_profile),
        _symbol(handle, :inkcommons_style_population),
    )
end

"""
    library() -> Library

Load the native library named by `INKCOMMONS_LIB` once and check its C ABI
version. Throws an error naming `INKCOMMONS_LIB` when no library is
available.
"""
function library()
    return lock(LIBRARY_LOCK) do
        path = library_path()
        path === nothing && _no_library()
        lib = LIBRARY[]
        if lib === nothing || lib.path != path
            lib = _open_library(path)
            LIBRARY[] = lib
        end
        return lib
    end
end

# Read and release a reply of the library.
function _take_reply(lib::Library, ptr::Ptr{UInt8}, len::Csize_t)
    ptr == C_NULL && return ""
    text = unsafe_string(ptr, len)
    ccall(lib.reply_free, Cvoid, (Ptr{UInt8}, Csize_t), ptr, len)
    return text
end

function _reply(lib::Library, status::Int32, text::String)
    status == 0 && return JSON.parse(text)
    message = try
        string(JSON.parse(text)["error"])
    catch
        text
    end
    return throw(EngineError(status, message))
end

"""
    Engine(; text=nothing, math=nothing)

A native engine with the model files named by `text` and `math`, two
dictionaries in the format of the C interface (see the recognition page of
the documentation). [`default_engine`](@ref) loads the published models.
Engines are immutable and can be shared across tasks and threads.
"""
mutable struct Engine <: AbstractEngine
    lib::Library
    ptr::Ptr{Cvoid}
    summary::Dict{String,Any}

    function Engine(; text=nothing, math=nothing)
        lib = library()
        request = Dict{String,Any}("version" => 1)
        text === nothing || (request["text"] = text)
        math === nothing || (request["math"] = math)
        bytes = JSON.json(request)
        handle = Ref{Ptr{Cvoid}}(C_NULL)
        reply = Ref{Ptr{UInt8}}(C_NULL)
        len = Ref{Csize_t}(0)
        status = ccall(
            lib.load,
            Int32,
            (Ptr{UInt8}, Csize_t, Ref{Ptr{Cvoid}}, Ref{Ptr{UInt8}}, Ref{Csize_t}),
            bytes,
            sizeof(bytes),
            handle,
            reply,
            len,
        )
        summary = _reply(lib, status, _take_reply(lib, reply[], len[]))
        engine = new(lib, handle[], Dict{String,Any}(summary))
        finalizer(engine) do e
            e.ptr == C_NULL || ccall(e.lib.engine_free, Cvoid, (Ptr{Cvoid},), e.ptr)
            return e.ptr = C_NULL
        end
        return engine
    end
end

function Base.show(io::IO, e::Engine)
    loaded = filter(k -> get(e.summary, k, nothing) !== nothing, ["text", "math"])
    return print(io, "Engine(", join(loaded, ", "), ")")
end

# A function added to ABI version 1 after the first ones.
function _added(lib::Library, f::Ptr{Cvoid}, what)
    f == C_NULL && error(
        "the engine library ",
        lib.path,
        " predates ",
        what,
        ": build inkcommons-capi from a newer commit",
    )
    return f
end

function _function(lib::Library, call::Symbol)
    call === :text && return lib.text
    call === :math && return lib.math
    call === :page && return lib.page
    call === :synthesize && return _added(lib, lib.synthesize, "synthesis")
    call === :gesture && return _added(lib, lib.gesture, "gesture comparison")
    call === :profile && return _added(lib, lib.profile, "style profiles")
    call === :population && return _added(lib, lib.population, "style profiles")
    return throw(ArgumentError("unknown engine call $(repr(call))"))
end

"""
    request(engine::AbstractEngine, call::Symbol, request::AbstractDict) -> reply

Send one request of the C interface (`call` is `:text`, `:math`, `:page`,
`:synthesize`, `:gesture`, `:profile` or `:population`) and return the parsed JSON reply. Throws an [`EngineError`](@ref) when the
engine refuses the request.
"""
function request(engine::Engine, call::Symbol, req::AbstractDict)
    return _call(engine.lib, engine, engine.ptr, call, req)
end

"""
    NativeLibrary()

The native library without any model: enough for page analysis, for
[`synthesize`](@ref), for [`compare`](@ref) with given truth spans and
for [`population`](@ref), none of which needs a model file. It answers
`:page`, `:synthesize`, `:gesture` and `:population`.
"""
struct NativeLibrary <: AbstractEngine end

function request(::NativeLibrary, call::Symbol, req::AbstractDict)
    call in (:page, :synthesize, :gesture, :population) || throw(
        ArgumentError(
            "NativeLibrary answers only :page, :synthesize, :gesture and " *
            ":population, not $(repr(call))",
        ),
    )
    return _call(library(), nothing, C_NULL, call, req)
end

function _call(lib::Library, owner, ptr::Ptr{Cvoid}, call::Symbol, req::AbstractDict)
    f = _function(lib, call)
    bytes = JSON.json(req)
    reply = Ref{Ptr{UInt8}}(C_NULL)
    len = Ref{Csize_t}(0)
    status = GC.@preserve owner ccall(
        f,
        Int32,
        (Ptr{Cvoid}, Ptr{UInt8}, Csize_t, Ref{Ptr{UInt8}}, Ref{Csize_t}),
        ptr,
        bytes,
        sizeof(bytes),
        reply,
        len,
    )
    return _reply(lib, status, _take_reply(lib, reply[], len[]))
end
