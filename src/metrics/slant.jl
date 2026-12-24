# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

"""
    slant(stroke) -> Union{Float64,Nothing}
    slant(ink) -> Union{Float64,Nothing}

Estimated slant, in radians from the vertical, positive when the writing
leans right (tops to the right; `y` points down, as in InkML). It is the
mean angle of the near-vertical segments between consecutive points
(within 45° of the vertical, whatever the direction of writing), weighted
by their length. `nothing` without such a segment.

See [`deslant`](@ref).
"""
slant(s::Stroke) = _slant(_slant_sums(s)...)

function slant(ink::Ink)
    weighted, total = 0.0, 0.0
    for s in ink.strokes
        w, t = _slant_sums(s)
        weighted += w
        total += t
    end
    return _slant(weighted, total)
end

_slant(weighted::Float64, total::Float64) = total > 0 ? weighted / total : nothing

function _slant_sums(s::Stroke)
    weighted, total = 0.0, 0.0
    for i in 2:length(s.points)
        dx = s.points[i].x - s.points[i - 1].x
        dy = s.points[i].y - s.points[i - 1].y
        abs(dy) > abs(dx) || continue
        dy < 0 && ((dx, dy) = (-dx, -dy))  # orient downwards
        len = hypot(dx, dy)
        weighted += len * atan(-dx, dy)
        total += len
    end
    return weighted, total
end

"""
    deslant(stroke, angle; y0 = 0)
    deslant(ink, angle = slant(ink); y0 = 0)

Remove a slant of `angle` radians (see [`slant`](@ref)) with a horizontal
shear `x' = x + (y - y0) tan(angle)`: points on the line `y = y0` do not
move. Time, pressure and tilt are unchanged. On an `Ink`, the alignment and
result of the InkCommons profile are cleared, since the points change.
Throws an `ArgumentError` when the slant of an ink is unavailable.
"""
function deslant(s::Stroke, angle::Real; y0::Real=0)
    k = tan(angle)
    return _map_points(p -> Point(p.x + (p.y - y0) * k, p.y, p.t, p.pressure, p.tilt), s)
end

function deslant(ink::Ink, angle::Real; y0::Real=0)
    return _map_strokes(s -> deslant(s, angle; y0), ink)
end

function deslant(ink::Ink; y0::Real=0)
    angle = slant(ink)
    angle === nothing &&
        throw(ArgumentError("no slant estimate: the ink has no near-vertical segment"))
    return deslant(ink, angle; y0)
end
