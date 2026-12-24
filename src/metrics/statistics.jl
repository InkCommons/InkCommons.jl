# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# Stroke statistics. Each function has a method for a Stroke and one for an
# Ink; measures that need a channel the ink does not have return `nothing`
# ("unavailable") rather than a made-up value.

"""
    pathlength(stroke) -> Float64
    pathlength(ink) -> Float64

Length of the pen-down path: the sum of the distances between consecutive
points of each stroke, in the units of the ink. Pen-up moves between
strokes are not counted.
"""
function pathlength(s::Stroke)
    total = 0.0
    for i in 2:length(s.points)
        a, b = s.points[i - 1], s.points[i]
        total += hypot(b.x - a.x, b.y - a.y)
    end
    return total
end
pathlength(ink::Ink) = sum(pathlength, ink.strokes; init=0.0)

"""
    duration(stroke) -> Union{Float64,Nothing}
    duration(ink) -> Union{Float64,Nothing}

Pen-down time: last time minus first time of a stroke, summed over the
strokes of an ink, in the units of the `T` channel (usually milliseconds).
Pen-up time between strokes is not counted, so the result does not depend
on how strokes share a clock. `nothing` without a `T` channel or points.
"""
function duration(s::Stroke)
    (isempty(s.points) || first(s.points).t === nothing) && return nothing
    return something(last(s.points).t) - something(first(s.points).t)
end
duration(ink::Ink) = _sum_available(duration, ink)

"""
    speed(stroke) -> Union{Float64,Nothing}
    speed(ink) -> Union{Float64,Nothing}

Mean pen-down speed: [`pathlength`](@ref) over [`duration`](@ref), in ink
units per time unit. `nothing` when the duration is unavailable or zero.
"""
speed(x::Union{Stroke,Ink}) = _ratio(pathlength(x), duration(x))

"""
    samplingrate(stroke) -> Union{Float64,Nothing}
    samplingrate(ink) -> Union{Float64,Nothing}

Mean number of sampling intervals per time unit of the `T` channel (per
millisecond for times in milliseconds; multiply by 1000 for hertz), over
the pen-down time. `nothing` when the duration is unavailable or zero.
"""
samplingrate(s::Stroke) = _ratio(_intervals(s), duration(s))
function samplingrate(ink::Ink)
    return _ratio(sum(_intervals, ink.strokes; init=0), duration(ink))
end

_intervals(s::Stroke) = max(length(s.points) - 1, 0)

"""
    pressurerange(stroke) -> Union{Tuple{Float64,Float64},Nothing}
    pressurerange(ink) -> Union{Tuple{Float64,Float64},Nothing}

Smallest and largest pressure (`F` channel). `nothing` without pressure.
"""
function pressurerange(s::Stroke)
    (isempty(s.points) || first(s.points).pressure === nothing) && return nothing
    lo, hi = Inf, -Inf
    for p in s.points
        v = something(p.pressure)
        lo, hi = min(lo, v), max(hi, v)
    end
    return (lo, hi)
end
function pressurerange(ink::Ink)
    lo, hi = Inf, -Inf
    found = false
    for s in ink.strokes
        r = pressurerange(s)
        r === nothing && continue
        found = true
        lo, hi = min(lo, r[1]), max(hi, r[2])
    end
    return found ? (lo, hi) : nothing
end

function _sum_available(f, ink::Ink)
    total = 0.0
    found = false
    for s in ink.strokes
        v = f(s)
        v === nothing && continue
        found = true
        total += v
    end
    return found ? total : nothing
end

_ratio(::Real, ::Nothing) = nothing
_ratio(a::Real, b::Real) = b > 0 ? Float64(a / b) : nothing
