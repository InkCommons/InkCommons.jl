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
    Stroke(points; id = nothing)

An ordered sequence of [`Point`](@ref)s drawn without lifting the pen: one
InkML `trace`. `id` is the trace's `xml:id`, if any. A stroke is indexable
and iterable over its points.
"""
struct Stroke <: AbstractVector{Point}
    points::Vector{Point}
    id::Union{Nothing,String}
end

Stroke(points::AbstractVector{Point}; id=nothing) = Stroke(collect(Point, points), id)

Base.size(s::Stroke) = size(s.points)
Base.getindex(s::Stroke, i::Int) = s.points[i]
Base.IndexStyle(::Type{Stroke}) = IndexLinear()
Base.:(==)(a::Stroke, b::Stroke) = a.id == b.id && a.points == b.points
Base.hash(s::Stroke, h::UInt) = hash(s.points, hash(s.id, hash(:Stroke, h)))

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
    TraceGroup(id, children; annotations = Annotation[])

An InkML `traceGroup`. `children` lists, in document order, stroke indices
(`Int`, into the strokes of the [`Ink`](@ref)) and nested trace groups.
`id` is the group's `xml:id`, or `nothing`.
"""
struct TraceGroup
    id::Union{Nothing,String}
    children::Vector{Union{Int,TraceGroup}}
    annotations::Vector{Annotation}
end

function TraceGroup(id, children::AbstractVector; annotations=Annotation[])
    kids = Union{Int,TraceGroup}[c for c in children]
    return TraceGroup(
        id === nothing ? nothing : String(id), kids, collect(Annotation, annotations)
    )
end

function Base.:(==)(a::TraceGroup, b::TraceGroup)
    return a.id == b.id && a.children == b.children && a.annotations == b.annotations
end
function Base.hash(g::TraceGroup, h::UInt)
    return hash((g.id, g.children, g.annotations), hash(:TraceGroup, h))
end

const LayoutItem = Union{Int,TraceGroup}

"""
    Ink(strokes; channels, annotations = Annotation[], layout, timestamp = nothing)

An ink sample: [`Stroke`](@ref)s in document order, the trace
[`TraceChannel`](@ref)s they share, the top-level [`Annotation`](@ref)s, and the
`layout` of strokes and [`TraceGroup`](@ref)s. `timestamp` is the
`timeString` of the capture start, if any.

`channels` defaults to `X` and `Y` plus the optional channels present in
the first point. `layout` defaults to the stroke indices `1:n` without
groups. An `Ink` is indexable and iterable over its strokes.

Throws an `ArgumentError` if a point does not carry exactly the channels of
the ink, or if `layout` does not list every stroke once, in order.
"""
struct Ink
    strokes::Vector{Stroke}
    channels::Vector{TraceChannel}
    annotations::Vector{Annotation}
    layout::Vector{LayoutItem}
    timestamp::Union{Nothing,String}

    function Ink(strokes, channels, annotations, layout, timestamp)
        _check_channels(channels)
        _check_points(strokes, channels)
        _check_layout(layout, length(strokes))
        return new(strokes, channels, annotations, layout, timestamp)
    end
end

function Ink(
    strokes::AbstractVector{Stroke};
    channels=default_channels(strokes),
    annotations=Annotation[],
    layout=collect(LayoutItem, eachindex(strokes)),
    timestamp=nothing,
)
    return Ink(
        collect(Stroke, strokes),
        collect(TraceChannel, channels),
        collect(Annotation, annotations),
        collect(LayoutItem, layout),
        timestamp === nothing ? nothing : String(timestamp),
    )
end

function Base.:(==)(a::Ink, b::Ink)
    return a.strokes == b.strokes &&
           a.channels == b.channels &&
           a.annotations == b.annotations &&
           a.layout == b.layout &&
           a.timestamp == b.timestamp
end
function Base.hash(i::Ink, h::UInt)
    return hash(
        (i.strokes, i.channels, i.annotations, i.layout, i.timestamp), hash(:Ink, h)
    )
end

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

The trace channels of `ink`, in the order of its trace format.
"""
channels(ink::Ink) = ink.channels

"""
    annotation(ink, type) -> Union{String,Nothing}

The text of the first top-level annotation of `ink` with this `type`, or
`nothing`.
"""
function annotation(ink::Ink, type::AbstractString)
    i = findfirst(a -> a.type == type, ink.annotations)
    return i === nothing ? nothing : ink.annotations[i].text
end

"""Same `Ink` with other strokes and annotations; channels, layout and timestamp kept."""
function _with(ink::Ink; strokes=ink.strokes, annotations=ink.annotations)
    return Ink(strokes, ink.channels, annotations, ink.layout, ink.timestamp)
end

# ---------------------------------------------------------------- validation

const _OPTIONAL_CHANNELS = ("T", "F", "OTx", "OTy")

"""Default channels: X and Y, then those present in the first point."""
function default_channels(strokes::AbstractVector{Stroke})
    i = findfirst(!isempty, strokes)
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

function _check_points(strokes::Vector{Stroke}, channels::Vector{TraceChannel})
    names = Set(c.name for c in channels)
    has_t, has_f, has_tilt = "T" in names, "F" in names, "OTx" in names
    for (i, s) in pairs(strokes), (j, p) in pairs(s.points)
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
    return nothing
end

function _collect_indices!(acc::Vector{Int}, items)
    for item in items
        item isa Int ? push!(acc, item) : _collect_indices!(acc, item.children)
    end
    return acc
end

function _check_layout(layout::Vector{LayoutItem}, n::Int)
    _collect_indices!(Int[], layout) == 1:n ||
        throw(ArgumentError("the layout must list the $n strokes once each, in order"))
    return nothing
end
