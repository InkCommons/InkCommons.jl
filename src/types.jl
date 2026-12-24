# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

const OptionalFloat = Union{Nothing,Float64}
const OptionalTilt = Union{Nothing,NTuple{2,Float64}}

_optional(::Nothing) = nothing
_optional(v::Real) = Float64(v)
_tilt(::Nothing) = nothing
_tilt((a, b)) = (Float64(a), Float64(b))

"""
    Point(x, y; t = nothing, pressure = nothing, tilt = nothing)

One ink sample: coordinates `x` and `y`, and the optional time `t`,
`pressure` and `tilt` (a pair of angles, InkML channels `OTx` and `OTy`).
Values are stored as `Float64`; a missing channel is `nothing`.

# Examples

```jldoctest
julia> Point(1, 2; t = 10, pressure = 0.5)
Point(1.0, 2.0, 10.0, 0.5, nothing)
```
"""
struct Point
    x::Float64
    y::Float64
    t::OptionalFloat
    pressure::OptionalFloat
    tilt::OptionalTilt
end

function Point(x::Real, y::Real; t=nothing, pressure=nothing, tilt=nothing)
    return Point(Float64(x), Float64(y), _optional(t), _optional(pressure), _tilt(tilt))
end

"""
    Stroke(points; id = nothing, attributes = Pair{String,String}[])

An ordered sequence of [`Point`](@ref)s drawn without lifting the pen: one
InkML `trace`. `id` is the trace's `xml:id`, if any. `attributes` keeps the
other attributes of the `trace` element verbatim and in order, such as
`contextRef`, `brushRef` or `timeOffset`. A stroke is indexable and
iterable over its points.
"""
struct Stroke <: AbstractVector{Point}
    points::Vector{Point}
    id::Union{Nothing,String}
    attributes::Vector{Pair{String,String}}
end

function Stroke(points::AbstractVector{Point}; id=nothing, attributes=Pair{String,String}[])
    attrs = Pair{String,String}[String(k) => String(v) for (k, v) in attributes]
    return Stroke(collect(Point, points), id === nothing ? nothing : String(id), attrs)
end

"""The `contextRef` attribute of a stroke, or `nothing`."""
function _context_ref(s::Stroke)
    i = findfirst(p -> p.first == "contextRef", s.attributes)
    return i === nothing ? nothing : s.attributes[i].second
end

Base.size(s::Stroke) = size(s.points)
Base.getindex(s::Stroke, i::Int) = s.points[i]
Base.IndexStyle(::Type{Stroke}) = IndexLinear()
function Base.:(==)(a::Stroke, b::Stroke)
    return a.id == b.id && a.attributes == b.attributes && a.points == b.points
end
Base.hash(s::Stroke, h::UInt) = hash((s.points, s.id, s.attributes), hash(:Stroke, h))

"""
    TraceChannel(name, attributes::Pair...)

An InkML trace channel, such as `TraceChannel("T", "type" => "decimal", "units" => "ms")`.
`attributes` holds the other XML attributes of the `channel` element, in order.

Supported names are `X`, `Y`, `T` (time), `F` (pressure), `OTx` and `OTy`
(tilt, always together).
"""
struct TraceChannel
    name::String
    attributes::Vector{Pair{String,String}}
end

function TraceChannel(name::AbstractString, attributes::Pair...)
    return TraceChannel(
        String(name), Pair{String,String}[String(k) => String(v) for (k, v) in attributes]
    )
end

function Base.:(==)(a::TraceChannel, b::TraceChannel)
    return a.name == b.name && a.attributes == b.attributes
end
function Base.hash(c::TraceChannel, h::UInt)
    return hash(c.attributes, hash(c.name, hash(:TraceChannel, h)))
end

"""
    Annotation(type, text, attributes::Pair...)

An InkML `annotation` element: its `type` attribute, its text, and its other
attributes in order (for instance `"encoding" => "application/json"`).
The text is kept exactly as read.
"""
struct Annotation
    type::String
    text::String
    attributes::Vector{Pair{String,String}}
end

function Annotation(type::AbstractString, text::AbstractString, attributes::Pair...)
    attrs = Pair{String,String}[String(k) => String(v) for (k, v) in attributes]
    return Annotation(String(type), String(text), attrs)
end

function Base.:(==)(a::Annotation, b::Annotation)
    return a.type == b.type && a.text == b.text && a.attributes == b.attributes
end
function Base.hash(a::Annotation, h::UInt)
    return hash((a.type, a.text, a.attributes), hash(:Annotation, h))
end

"""
    TraceGroup(id, members; annotations = Annotation[])

An InkML `traceGroup`. `members` lists, in document order, stroke indices
(`Int`, into the strokes of the [`Ink`](@ref)) and nested trace groups.
`id` is the group's `xml:id`, or `nothing`.
"""
struct TraceGroup
    id::Union{Nothing,String}
    members::Vector{Union{Int,TraceGroup}}
    annotations::Vector{Annotation}
end

function TraceGroup(id, members::AbstractVector; annotations=Annotation[])
    items = Union{Int,TraceGroup}[c for c in members]
    return TraceGroup(
        id === nothing ? nothing : String(id), items, collect(Annotation, annotations)
    )
end

function Base.:(==)(a::TraceGroup, b::TraceGroup)
    return a.id == b.id && a.members == b.members && a.annotations == b.annotations
end
function Base.hash(g::TraceGroup, h::UInt)
    return hash((g.id, g.members, g.annotations), hash(:TraceGroup, h))
end

const LayoutItem = Union{Int,TraceGroup}

"""
    Ink(strokes; channels, annotations = Annotation[], layout, timestamp = nothing,
        contexts = Dict{String,Vector{TraceChannel}}(), preserved = String[])

An ink sample: [`Stroke`](@ref)s in document order, the default trace
[`TraceChannel`](@ref)s, the top-level [`Annotation`](@ref)s, and the
`layout` of strokes and [`TraceGroup`](@ref)s. `timestamp` is the
`timeString` of the capture start, if any.

A stroke with a `contextRef` attribute uses the channels that `contexts`
gives for that reference (as written, for instance `"#ctx"`); other strokes
use `channels`. `preserved` holds the exact XML source of top-level
elements that are not modelled, such as `definitions`, written back
verbatim. See [`channels`](@ref) for the channels of one stroke.

`channels` defaults to `X` and `Y` plus the optional channels present in
the first point of a stroke without context. `layout` defaults to the
stroke indices `1:n` without groups. An `Ink` is indexable and iterable
over its strokes.

Throws an `ArgumentError` if a point does not carry exactly the channels of
its stroke, if a context reference has no channels in `contexts`, or if
`layout` does not list every stroke once, in order.
"""
struct Ink
    strokes::Vector{Stroke}
    channels::Vector{TraceChannel}
    annotations::Vector{Annotation}
    layout::Vector{LayoutItem}
    timestamp::Union{Nothing,String}
    contexts::Dict{String,Vector{TraceChannel}}
    preserved::Vector{String}

    function Ink(strokes, channels, annotations, layout, timestamp, contexts, preserved)
        _check_channels(channels)
        foreach(_check_channels, values(contexts))
        _check_points(strokes, channels, contexts)
        _check_layout(layout, length(strokes))
        return new(strokes, channels, annotations, layout, timestamp, contexts, preserved)
    end
end

function Ink(
    strokes::AbstractVector{Stroke};
    channels=default_channels(strokes),
    annotations=Annotation[],
    layout=collect(LayoutItem, eachindex(strokes)),
    timestamp=nothing,
    contexts=Dict{String,Vector{TraceChannel}}(),
    preserved=String[],
)
    return Ink(
        collect(Stroke, strokes),
        collect(TraceChannel, channels),
        collect(Annotation, annotations),
        collect(LayoutItem, layout),
        timestamp === nothing ? nothing : String(timestamp),
        Dict{String,Vector{TraceChannel}}(
            String(k) => collect(TraceChannel, v) for (k, v) in contexts
        ),
        collect(String, preserved),
    )
end

const _INK_FIELDS = (
    :strokes, :channels, :annotations, :layout, :timestamp, :contexts, :preserved
)

Base.:(==)(a::Ink, b::Ink) = all(f -> getfield(a, f) == getfield(b, f), _INK_FIELDS)
Base.hash(i::Ink, h::UInt) = hash(map(f -> getfield(i, f), _INK_FIELDS), hash(:Ink, h))

Base.length(ink::Ink) = length(ink.strokes)
Base.getindex(ink::Ink, i) = ink.strokes[i]
Base.firstindex(ink::Ink) = 1
Base.lastindex(ink::Ink) = length(ink.strokes)
Base.iterate(ink::Ink, state...) = iterate(ink.strokes, state...)
Base.eltype(::Type{Ink}) = Stroke

"""
    strokes(ink) -> Vector{Stroke}

The strokes of `ink`, in document order.
"""
strokes(ink::Ink) = ink.strokes

"""
    channels(ink) -> Vector{TraceChannel}
    channels(ink, i) -> Vector{TraceChannel}

The default trace channels of `ink`, in the order of its trace format, or
the channels of its `i`-th stroke, which depend on the stroke's context.
"""
channels(ink::Ink) = ink.channels
function channels(ink::Ink, i::Integer)
    return _stroke_channels(ink.strokes[i], ink.channels, ink.contexts)
end

function _stroke_channels(s::Stroke, default, contexts)
    ref = _context_ref(s)
    ref === nothing && return default
    haskey(contexts, ref) ||
        throw(ArgumentError("no channels for the context $(repr(ref))"))
    return contexts[ref]
end

"""
    annotation(ink, type) -> Union{String,Nothing}

The text of the first top-level annotation of `ink` with this `type`, or
`nothing`.
"""
function annotation(ink::Ink, type::AbstractString)
    i = findfirst(a -> a.type == type, ink.annotations)
    return i === nothing ? nothing : ink.annotations[i].text
end

"""Same `Ink` with other strokes and annotations; everything else kept."""
function _with(ink::Ink; strokes=ink.strokes, annotations=ink.annotations)
    return Ink(
        strokes,
        ink.channels,
        annotations,
        ink.layout,
        ink.timestamp,
        ink.contexts,
        ink.preserved,
    )
end

# ---------------------------------------------------------------- validation

const _OPTIONAL_CHANNELS = ("T", "F", "OTx", "OTy")

"""Default channels: X and Y, then those present in the first point."""
function default_channels(strokes::AbstractVector{Stroke})
    i = findfirst(s -> !isempty(s) && _context_ref(s) === nothing, strokes)
    p = i === nothing ? Point(0, 0) : first(strokes[i])
    names = ["X", "Y"]
    p.t === nothing || push!(names, "T")
    p.pressure === nothing || push!(names, "F")
    p.tilt === nothing || append!(names, ("OTx", "OTy"))
    return [TraceChannel(n) for n in names]
end

function _check_channels(channels::Vector{TraceChannel})
    names = [c.name for c in channels]
    allunique(names) || throw(ArgumentError("duplicate channel names: $(names)"))
    for n in names
        n in ("X", "Y") ||
            n in _OPTIONAL_CHANNELS ||
            throw(ArgumentError("unsupported channel $(repr(n))"))
    end
    ("X" in names && "Y" in names) || throw(ArgumentError("channels X and Y are required"))
    ("OTx" in names) == ("OTy" in names) ||
        throw(ArgumentError("tilt channels OTx and OTy go together"))
    return nothing
end

function _check_points(strokes::Vector{Stroke}, channels, contexts)
    for (i, s) in pairs(strokes)
        names = Set(c.name for c in _stroke_channels(s, channels, contexts))
        has_t, has_f, has_tilt = "T" in names, "F" in names, "OTx" in names
        for (j, p) in pairs(s.points)
            if (p.t !== nothing) != has_t ||
                (p.pressure !== nothing) != has_f ||
                (p.tilt !== nothing) != has_tilt
                throw(
                    ArgumentError(
                        "point $j of stroke $i does not match the channels $(sort!(collect(names)))",
                    ),
                )
            end
        end
    end
    return nothing
end

function _collect_indices!(acc::Vector{Int}, items)
    for item in items
        item isa Int ? push!(acc, item) : _collect_indices!(acc, item.members)
    end
    return acc
end

function _check_layout(layout::Vector{LayoutItem}, n::Int)
    _collect_indices!(Int[], layout) == 1:n ||
        throw(ArgumentError("the layout must list the $n strokes once each, in order"))
    return nothing
end
