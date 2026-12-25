# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# Gesture comparison through `inkcommons_compare_gesture` of the C
# interface (ADR 0047 of the recognition repository).

"""Seed of the model when neither the call nor the ink gives one."""
const DEFAULT_GESTURE_SEED = 7

function _ink_seed(ink::Ink)
    s = annotation(ink, "seed")
    v = s === nothing ? nothing : tryparse(UInt64, s)
    return v === nothing ? UInt64(DEFAULT_GESTURE_SEED) : v
end

# v1 spans of the C interface, zero-based, from 1-based text spans.
function _spans_json(spans::AbstractVector{TextSpan})
    return Any[
        Dict{String,Any}(
            "kind" => String(s.kind),
            "chars" =>
                Dict{String,Any}("start" => first(s.chars) - 1, "end" => last(s.chars)),
            "ink" => Any[
                Dict{String,Any}(
                    "stroke" => r.stroke - 1,
                    "start" => first(r.points) - 1,
                    "end" => last(r.points),
                ) for r in s.ink
            ],
        ) for s in spans
    ]
end

"""
    compare(ink::Ink, hand::SchoolHand; text=nothing, seed=nothing,
            settings=GestureSettings(), engine) -> GestureReport

Compare one line of a writer's ink with the model of `hand`, letter by
letter, and return the [`GestureReport`](@ref) of the gesture comparison
of the engine (report version 4).

The model is the line written by the cursive engine with the same text,
hand and `seed`. For every letter the report compares the stroke count, the
stroke order and direction, the pen lifts, the proportions, the slant and
the shape, after fitting the size and slant of the whole line. It reports
[`GestureFinding`](@ref)s with a severity, or withholds the letter (an
abstention, see [`abstentions`](@ref)) when the evidence is not good
enough.

The ink is linked to the text in one of two ways:

- With `text`, the text is aligned to the ink with the text model of the
  engine (by default [`default_engine`](@ref), which downloads the
  published model on first use). The alignment of the whole line is tested
  first; letters whose links are uncertain are withheld.
- Without `text`, the ink's own truth is used: the `truth` annotation and
  the [`truthspans`](@ref) of its profile, as written by
  [`synthesize`](@ref) or an editor. No model is needed (the default
  engine is then [`NativeLibrary`](@ref)).

`seed` defaults to the `seed` annotation of the ink, or $DEFAULT_GESTURE_SEED. `settings`
chooses the model's writer and mark settings, such as the t bar direction;
the report holds them resolved for the hand.

Pass one line, in capture order. Stroke indices in the report refer to the
strokes of `ink`; model indices refer to the strokes of the model.

The report is for review, not a grade. It is a disposable local result:
recompute it after any change to the ink.

# Examples

```julia
ink = read("line.inkml", Ink)
report = compare(ink, Ecole(); text = "bonjour")
findings(report)       # letter index => GestureFinding
abstentions(report)    # letters the comparison withheld
```
"""
function compare(
    ink::Ink,
    hand::SchoolHand;
    text::Union{Nothing,AbstractString}=nothing,
    seed::Union{Nothing,Integer}=nothing,
    settings::GestureSettings=GestureSettings(),
    engine::Union{Nothing,AbstractEngine}=nothing,
)
    isempty(strokes(ink)) && throw(ArgumentError("the ink has no stroke"))
    seed === nothing ||
        0 <= seed <= typemax(UInt64) ||
        throw(ArgumentError("the seed must be in 0:typemax(UInt64), got $seed"))
    n = length(strokes(ink))
    req = Dict{String,Any}(
        "version" => 1,
        "ink" => _flat(ink, collect(1:n)),
        "hand" => enginename(hand),
        "seed" => seed === nothing ? _ink_seed(ink) : UInt64(seed),
        "settings" => _settings_json(settings),
    )
    if text === nothing
        truth = annotation(ink, "truth")
        spans = truthspans(ink)
        (truth === nothing || isempty(spans)) && throw(
            ArgumentError(
                "the ink has no truth alignment: pass the text of the line as `text`"
            ),
        )
        req["text"] = truth
        req["spans"] = _spans_json(spans)
        engine === nothing && (engine = NativeLibrary())
    else
        req["text"] = String(text)
        engine === nothing && (engine = default_engine())
    end
    return _gesture_report(request(engine, :gesture, req), collect(1:n))
end
