# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# x-height and baseline from the truth alignment of the InkCommons profile
# (recognition repository, ADR 0043: "median vertical extent of body
# letters a c e i m n o r s u v w x z").

const _PointView = typeof(view(Point[], 1:0))

const _BODY_LETTERS = Set("aceimnorsuvwxz")

"""Body letter of a character: its first scalar after NFD, when it is one."""
function _body_letter(c::Char)
    base = first(Base.Unicode.normalize(string(c), :NFD))
    return base in _BODY_LETTERS
end

"""
Main ink range (the one with the most samples) of every body letter of the
truth alignment, as views of stroke points. Empty without an alignment.
"""
function _body_ranges(ink::Ink)
    truth = annotation(ink, "truth")
    text = annotation(ink, PROFILE_TYPE)
    (truth === nothing || text === nothing) && return _PointView[]
    chars = collect(truth)
    ranges = _PointView[]
    for span in _parse_profile(text)["truthSpans"]
        get(span, "kind", nothing) == "character" || continue
        start = span["chars"]["start"]
        span["chars"]["end"] == start + 1 && 0 <= start < length(chars) || continue
        _body_letter(chars[start + 1]) || continue
        main = argmax(r -> r["end"] - r["start"], span["ink"])
        push!(ranges, _sample_view(ink, main))
    end
    return ranges
end

function _sample_view(ink::Ink, r)
    s, a, b = r["stroke"], r["start"], r["end"]
    0 <= s < length(ink) ||
        throw(ArgumentError("the truth alignment names stroke $s of $(length(ink))"))
    points = ink.strokes[s + 1].points
    0 <= a < b <= length(points) ||
        throw(ArgumentError("the truth alignment range $a:$b is outside stroke $s"))
    return view(points, (a + 1):b)
end

function _median(v::Vector{Float64})
    isempty(v) && return nothing
    s = sort(v)
    n = length(s)
    return isodd(n) ? s[(n + 1) ÷ 2] : (s[n ÷ 2] + s[n ÷ 2 + 1]) / 2
end

"""
    xheight(ink) -> Union{Float64,Nothing}

Estimated x-height: the median vertical extent of the body letters
`a c e i m n o r s u v w x z` (accented forms included) of the `truth`
annotation, measured on their ink in the truth alignment of the
`inkcommons-profile` annotation. Only the main ink range of each letter
(the one with the most samples) counts, which leaves out the dot of the i
and accents. `nothing` without truth, alignment or body letter; an
alignment is cleared by operations that change points, so measure first.

Throws an `ArgumentError` when the alignment points outside the ink.
"""
function xheight(ink::Ink)
    return _median(
        Float64[maximum(p -> p.y, r) - minimum(p -> p.y, r) for r in _body_ranges(ink)]
    )
end

"""
    baseline(ink) -> Union{Float64,Nothing}

Estimated baseline: the median bottom of the body letters (see
[`xheight`](@ref)), as a `y` coordinate. `y` points down, as in InkML, so
the bottom of a letter is its largest `y`. `nothing` when unavailable.
"""
baseline(ink::Ink) = _median(Float64[maximum(p -> p.y, r) for r in _body_ranges(ink)])

"""
    normalize_xheight(ink)

Express `ink` in x-height units with the estimated [`xheight`](@ref), with
the origin at the left of the bounding box on the estimated
[`baseline`](@ref). Throws an `ArgumentError` when they are unavailable.
"""
function normalize_xheight(ink::Ink)
    h = xheight(ink)
    b = baseline(ink)
    (h === nothing || b === nothing) && throw(
        ArgumentError(
            "no x-height estimate: the ink needs a truth alignment with body letters"
        ),
    )
    return normalize_xheight(ink, h; origin=(boundingbox(ink).xmin, b))
end
