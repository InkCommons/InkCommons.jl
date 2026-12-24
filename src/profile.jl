# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# The `inkcommons-profile` annotation of the InkCommons InkML profile v1:
# a JSON object with `version`, `traceIds`, `truthSpans` and `recognition`.

"""Annotation type of the InkCommons InkML profile v1."""
const PROFILE_TYPE = "inkcommons-profile"

const _PROFILE_KEYS = ("version", "traceIds", "truthSpans", "recognition")

"""
    InkMLError(message)

Raised when an InkML document is malformed, inconsistent with the InkCommons
profile v1, or uses a construct that cannot be kept without loss.
"""
struct InkMLError <: Exception
    message::String
end

Base.showerror(io::IO, e::InkMLError) = print(io, "InkMLError: ", e.message)

"""Parse and check the JSON object of a profile annotation."""
function _parse_profile(text::AbstractString)
    obj = try
        JSON.parse(text)
    catch err
        err isa InterruptException && rethrow()
        throw(InkMLError("the $PROFILE_TYPE annotation is not valid JSON"))
    end
    obj isa AbstractDict ||
        throw(InkMLError("the $PROFILE_TYPE annotation is not a JSON object"))
    sort!(collect(String, keys(obj))) == sort!(collect(_PROFILE_KEYS)) || throw(
        InkMLError("the $PROFILE_TYPE object must have exactly the keys $(_PROFILE_KEYS)"),
    )
    obj["version"] == 1 ||
        throw(InkMLError("unsupported $PROFILE_TYPE version $(obj["version"])"))
    ids = obj["traceIds"]
    (
        ids isa AbstractVector &&
        all(x -> x === nothing || (x isa AbstractString && !isempty(x)), ids)
    ) || throw(InkMLError("traceIds must be an array of non-empty strings or null"))
    obj["truthSpans"] isa AbstractVector || throw(InkMLError("truthSpans must be an array"))
    return obj
end

"""Trace identifiers table of a profile annotation text."""
function _profile_trace_ids(text::AbstractString)
    return Union{Nothing,String}[
        x === nothing ? nothing : String(x) for x in _parse_profile(text)["traceIds"]
    ]
end

"""
Profile text with the truth alignment and the recognition result cleared and
the trace identifier table kept, as required after a change to the points.
An alignment that is already empty keeps its original text.
"""
function _invalidated_profile(text::AbstractString)
    obj = _parse_profile(text)
    isempty(obj["truthSpans"]) && obj["recognition"] === nothing && return String(text)
    return string(
        "{\"version\":1,\"traceIds\":",
        JSON.json(obj["traceIds"]),
        ",\"truthSpans\":[],\"recognition\":null}",
    )
end

"""Annotations with the profile alignment invalidated (see `_invalidated_profile`)."""
function _invalidate_alignment(annotations::Vector{Annotation})
    return Annotation[
        if a.type == PROFILE_TYPE
            Annotation(a.type, _invalidated_profile(a.text), a.attributes)
        else
            a
        end for a in annotations
    ]
end
