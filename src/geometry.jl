# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

"""
    BoundingBox(xmin, ymin, xmax, ymax)

Axis-aligned bounding box, in the units of the ink.
"""
struct BoundingBox
    xmin::Float64
    ymin::Float64
    xmax::Float64
    ymax::Float64
end

"""
    boundingbox(stroke) -> BoundingBox
    boundingbox(ink) -> BoundingBox

Smallest axis-aligned box containing every point. Empty strokes are ignored
in an ink. Throws an `ArgumentError` when there is no point at all.
"""
boundingbox(s::Stroke) = _boundingbox(s.points)
boundingbox(ink::Ink) = _boundingbox(Iterators.flatten(s.points for s in ink.strokes))

function _boundingbox(points)
    xmin = ymin = Inf
    xmax = ymax = -Inf
    n = 0
    for p in points
        n += 1
        xmin, xmax = min(xmin, p.x), max(xmax, p.x)
        ymin, ymax = min(ymin, p.y), max(ymax, p.y)
    end
    n == 0 && throw(ArgumentError("the bounding box of no point is undefined"))
    return BoundingBox(xmin, ymin, xmax, ymax)
end

"""
    translate(x, dx, dy)

Move a [`Point`](@ref), [`Stroke`](@ref) or [`Ink`](@ref) by `(dx, dy)`.
Time, pressure and tilt are unchanged. On an `Ink`, the alignment and result
of the InkCommons profile are cleared, since the points change.
"""
translate(p::Point, dx::Real, dy::Real) = Point(p.x + dx, p.y + dy, p.t, p.pressure, p.tilt)

"""
    scale(x, s)
    scale(x, sx, sy)

Scale a [`Point`](@ref), [`Stroke`](@ref) or [`Ink`](@ref) about the origin,
by `s` on both axes or by `sx` and `sy`. Time, pressure and tilt are
unchanged. On an `Ink`, the alignment and result of the InkCommons profile
are cleared, since the points change.
"""
scale(p::Point, sx::Real, sy::Real) = Point(p.x * sx, p.y * sy, p.t, p.pressure, p.tilt)
scale(x::Union{Point,Stroke,Ink}, s::Real) = scale(x, s, s)

# Strokes and inks map the point operations over their points (open to new
# point operations without changes here).
_map_points(f, s::Stroke) = Stroke(map(f, s.points), s.id, s.attributes)
function _map_strokes(f, ink::Ink)
    return _with(
        ink; strokes=map(f, ink.strokes), annotations=_invalidate_alignment(ink.annotations)
    )
end

translate(s::Stroke, dx::Real, dy::Real) = _map_points(p -> translate(p, dx, dy), s)
translate(ink::Ink, dx::Real, dy::Real) = _map_strokes(s -> translate(s, dx, dy), ink)
scale(s::Stroke, sx::Real, sy::Real) = _map_points(p -> scale(p, sx, sy), s)
scale(ink::Ink, sx::Real, sy::Real) = _map_strokes(s -> scale(s, sx, sy), ink)

"""
    normalize_xheight(ink, xheight; origin = (xmin, ymin))

Express `ink` in x-height units: translate `origin` (by default the lower
corner of the bounding box) to `(0, 0)`, then divide the coordinates by
`xheight`, given in the units of the ink. Throws an `ArgumentError` unless
`xheight` is positive and finite.
"""
function normalize_xheight(ink::Ink, xheight::Real; origin=nothing)
    (isfinite(xheight) && xheight > 0) ||
        throw(ArgumentError("the x-height must be positive and finite, got $xheight"))
    ox, oy = origin === nothing ? _lower_corner(boundingbox(ink)) : origin
    return scale(translate(ink, -ox, -oy), inv(xheight))
end

_lower_corner(b::BoundingBox) = (b.xmin, b.ymin)

"""
    resample(stroke, spacing) -> Stroke
    resample(ink, spacing) -> Ink

Resample along the arc length: points at distances `0, spacing, 2spacing, …`
from the start of the stroke, plus its last point. Time, pressure and tilt
are interpolated linearly. Strokes with fewer than two points or with no
length are returned unchanged. On an `Ink`, the alignment and result of the
InkCommons profile are cleared, since sample indices change.

Throws an `ArgumentError` unless `spacing` is positive and finite.
"""
function resample(s::Stroke, spacing::Real)
    _check_spacing(spacing)
    pts = s.points
    length(pts) < 2 && return s
    cumulative = _arc_lengths(pts)
    total = last(cumulative)
    total > 0 || return s
    out = Point[first(pts)]
    segment = 1
    k = 1
    while (d = k * spacing) < total
        while cumulative[segment + 1] < d
            segment += 1
        end
        a, b = pts[segment], pts[segment + 1]
        u = (d - cumulative[segment]) / (cumulative[segment + 1] - cumulative[segment])
        push!(out, _lerp(a, b, u))
        k += 1
    end
    push!(out, last(pts))
    return Stroke(out, s.id, s.attributes)
end

function resample(ink::Ink, spacing::Real)
    _check_spacing(spacing)
    return _map_strokes(s -> resample(s, spacing), ink)
end

function _check_spacing(spacing::Real)
    (isfinite(spacing) && spacing > 0) ||
        throw(ArgumentError("the spacing must be positive and finite, got $spacing"))
    return nothing
end

function _arc_lengths(pts::Vector{Point})
    c = Vector{Float64}(undef, length(pts))
    c[1] = 0.0
    for i in 2:length(pts)
        c[i] = c[i - 1] + hypot(pts[i].x - pts[i - 1].x, pts[i].y - pts[i - 1].y)
    end
    return c
end

_lerp(a::Float64, b::Float64, u::Float64) = a + (b - a) * u
_lerp(::Nothing, ::Nothing, ::Float64) = nothing
# A stroke built outside an `Ink` may mix present and missing channels.
function _lerp(a, b, ::Float64)
    return throw(ArgumentError("cannot interpolate between $(repr(a)) and $(repr(b))"))
end
function _lerp(a::NTuple{2,Float64}, b::NTuple{2,Float64}, u::Float64)
    return (_lerp(a[1], b[1], u), _lerp(a[2], b[2], u))
end
function _lerp(a::Point, b::Point, u::Float64)
    return Point(
        _lerp(a.x, b.x, u),
        _lerp(a.y, b.y, u),
        _lerp(a.t, b.t, u),
        _lerp(a.pressure, b.pressure, u),
        _lerp(a.tilt, b.tilt, u),
    )
end
