# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# Synthesis through `inkcommons_synthesize` of the C interface (ADR 0046 of
# the recognition repository): the native engine wraps the text into lines,
# writes each line with the cursive engine and exports the page as an
# InkCommons InkML profile v1 document, which is read back here.

"""Longest line the cursive engine writes in one call, in characters."""
const ENGINE_LINE_LIMIT = 128

# `writer` is `"hand" => engine name` or `"profile" => style profile JSON`.
function _synthesis_request(text, writer::Pair, seed, language, linewidth, linespacing)
    0 <= seed <= typemax(UInt64) ||
        throw(ArgumentError("the seed must be in 0:typemax(UInt64), got $seed"))
    linewidth === nothing ||
        1 <= linewidth <= ENGINE_LINE_LIMIT ||
        throw(ArgumentError("linewidth must be in 1:$ENGINE_LINE_LIMIT, got $linewidth"))
    req = Dict{String,Any}(
        "version" => 1,
        "text" => String(text),
        writer,
        "seed" => UInt64(seed),
        "language" => String(language),
    )
    linewidth === nothing || (req["lineWidth"] = Int(linewidth))
    linespacing === nothing || (req["lineSpacing"] = Float64(linespacing))
    return req
end

"""
    synthesize(text, hand::SchoolHand; seed, language="fr", linewidth=nothing,
               linespacing=nothing, engine=NativeLibrary()) -> Ink

Write `text` in `hand` with the cursive engine. The same text, hand, seed
and settings always give the same ink.

Text of any length is accepted. The engine wraps it into lines first:
newlines are kept and words are wrapped at `linewidth` characters (60 by
default, at most 128, the longest line the engine writes in one call). A
longer word gets a line of its own, cut every 128 characters. Line `i` (from 0) is written with the seed `seed + i`,
`linespacing` x-heights (4 by default, from 1.5 to 12) below the previous
one, 600 ms after it.

The result is an [`Ink`](@ref) of the InkCommons InkML profile v1. The
`truth` annotation holds the lines joined by `"\\n"`; the `hand`, `seed`,
`language` and `source` annotations describe the synthesis; the strokes
follow the hand's stroke order, and [`truthspans`](@ref) gives the ink of
every letter. `write(path, ink)` saves the document.

`engine` defaults to the native library named by `INKCOMMONS_LIB`, without
any model. Throws an [`EngineError`](@ref) when the engine refuses the text,
for example a character it cannot write.

# Examples

```julia
ink = synthesize("bonjour", Ecole(); seed=7)
annotation(ink, "truth")  # "bonjour"
write("bonjour.inkml", ink)
```

See also [`SchoolHand`](@ref), [`SCHOOL_HANDS`](@ref).
"""
function synthesize(
    text::AbstractString,
    hand::SchoolHand;
    seed::Integer,
    language::AbstractString="fr",
    linewidth::Union{Nothing,Integer}=nothing,
    linespacing::Union{Nothing,Real}=nothing,
    engine::AbstractEngine=NativeLibrary(),
)
    req = _synthesis_request(
        text, "hand" => enginename(hand), seed, language, linewidth, linespacing
    )
    reply = request(engine, :synthesize, req)
    return read(IOBuffer(String(reply["inkml"])), Ink)
end

"""
    truthspans(ink::Ink) -> Vector{TextSpan}

The truth alignment of the InkCommons profile: for every span of the
`truth` annotation (characters, from 1), the parts of the strokes (from 1)
that write it. Empty when the ink has no profile annotation or no
alignment, for example after a geometric change.
"""
function truthspans(ink::Ink)
    text = annotation(ink, PROFILE_TYPE)
    text === nothing && return TextSpan[]
    spans = _parse_profile(text)["truthSpans"]
    identity_map = collect(1:length(strokes(ink)))
    return TextSpan[
        TextSpan(
            Symbol(s["kind"]),
            (Int(s["chars"]["start"]) + 1):Int(s["chars"]["end"]),
            _stroke_ranges(s["ink"], identity_map),
        ) for s in spans
    ]
end
