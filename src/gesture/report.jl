# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# The gesture report v4 of crates/gesture (ADR 0014 and
# docs/spec/gesture-report.md of the recognition repository), with 1-based
# indices and symbols in snake case.

"""The version of the gesture report this package reads."""
const GESTURE_REPORT_VERSION = 4

"""
The statuses of a letter in a [`GestureReport`](@ref), in the order the
report tests them. Only `:compared` letters can have findings; every other
status except `:no_model_ink` is an abstention.
"""
const GESTURE_STATUSES = (
    :no_model_ink,
    :unaligned,
    :fragmented,
    :insufficient_ink,
    :partial_trace,
    :weak_emission,
    :unconfirmed_mark,
    :uncertain_boundary,
    :boundary_sensitive,
    :rejected_alignment,
    :compared,
)

"""The kinds of a [`GestureFinding`](@ref)."""
const FINDING_KINDS = (
    :stroke_count,
    :stroke_order,
    :stroke_direction,
    :extra_lift,
    :missing_lift,
    :proportions,
    :slant,
    :shape,
)

const SEVERITIES = (:minor, :major)

function _camel_to_snake(s::AbstractString)
    return Symbol(lowercase(replace(s, r"(?<=[a-z])([A-Z])" => s"_\1")))
end

function _member(value::AbstractString, allowed, what)
    s = _camel_to_snake(value)
    s in allowed ||
        throw(EngineError(4, "unknown $what $(repr(value)) in a gesture report"))
    return s
end

"""
    GestureFinding(kind, severity, stroke)

One finding on a letter: its `kind` (one of [`FINDING_KINDS`](@ref)), its
`severity` (`:minor` or `:major`) and, for a reversed stroke, a restart or
an unexpected connection, the `stroke` of the ink concerned (from 1),
`nothing` otherwise.

| Kind | Found when | Major when |
| --- | --- | --- |
| `:stroke_count` | the letter has another number of strokes than the model | always |
| `:extra_lift` | two written strokes match one continuous model stroke | always |
| `:missing_lift` | one written stroke matches two model strokes | always |
| `:stroke_order` | the strokes come in another order | always |
| `:stroke_direction` | a stroke goes the other way | always |
| `:proportions` | the height differs by more than 20 % | above 40 % |
| `:slant` | the local slant differs by more than 0.2 | above 0.4 |
| `:shape` | the mean shape distance is above 0.18 x-height | above 0.35 |
"""
struct GestureFinding
    kind::Symbol
    severity::Symbol
    stroke::Union{Nothing,Int}
end

"""
    StrokeMatch(source, model, reversed, distance)

A written stroke (`source`, from 1) matched with a stroke of the model
(`model`, from 1); `reversed` when it goes the other way, and the
resampled trajectory `distance` in x-heights.
"""
struct StrokeMatch
    source::Int
    model::Int
    reversed::Bool
    distance::Float64
end

"""
    LetterReport

The comparison of one character of the text (spaces included):

- `index` (from 1) and `character`;
- `status`: one of [`GESTURE_STATUSES`](@ref);
- `source` and `model`: the [`StrokeRange`](@ref)s of the letter in the ink
  and in the model, in capture order. Their lengths are the written and
  expected stroke counts;
- `heightratio`, `slantdelta`, `shapedistance`: the measurements, or
  `nothing` when unavailable;
- `matches`: one [`StrokeMatch`](@ref) per written stroke, in capture order;
- `findings`: the [`GestureFinding`](@ref)s. An empty list says nothing
  when the letter was not compared.
"""
struct LetterReport
    index::Int
    character::Char
    status::Symbol
    source::Vector{StrokeRange}
    model::Vector{StrokeRange}
    heightratio::Union{Nothing,Float64}
    slantdelta::Union{Nothing,Float64}
    shapedistance::Union{Nothing,Float64}
    matches::Vector{StrokeMatch}
    findings::Vector{GestureFinding}
end

"""
    GestureReport

The per-letter comparison of a line of ink with a hand, from
[`compare`](@ref):

- `version`: the report version of the engine (4);
- `text`, `hand` (a [`SchoolHand`](@ref)) and `seed` of the model;
- `settings`: the resolved [`GestureSettings`](@ref) of the model;
- `scale`: ink units per model unit, and `slantdelta`: the extra slant of
  the line, both line medians or `nothing`;
- `letters`: one [`LetterReport`](@ref) per character of `text`.

See also [`letters`](@ref), [`findings`](@ref), [`abstentions`](@ref).
"""
struct GestureReport
    version::Int
    text::String
    hand::SchoolHand
    seed::UInt64
    settings::GestureSettings
    scale::Union{Nothing,Float64}
    slantdelta::Union{Nothing,Float64}
    letters::Vector{LetterReport}
end

for T in (GestureFinding, StrokeMatch, LetterReport, GestureReport)
    fields = fieldnames(T)
    @eval function Base.:(==)(a::$T, b::$T)
        return all(f -> getfield(a, f) == getfield(b, f), $fields)
    end
    @eval function Base.hash(x::$T, h::UInt)
        return hash(map(f -> getfield(x, f), $fields), hash($(QuoteNode(nameof(T))), h))
    end
end

"""
    letters(report::GestureReport) -> Vector{LetterReport}

The letters of the report, one per character of its text.
"""
letters(r::GestureReport) = r.letters

"""
    findings(report::GestureReport) -> Vector{Pair{Int,GestureFinding}}
    findings(letter::LetterReport) -> Vector{GestureFinding}

The findings of the report, as pairs of the letter index (from 1) and the
finding, in text order; or the findings of one letter.
"""
findings(r::GestureReport) = [l.index => f for l in r.letters for f in l.findings]
findings(l::LetterReport) = l.findings

"""
    abstentions(report::GestureReport) -> Vector{LetterReport}

The letters the comparison withheld: every status other than `:compared`
and `:no_model_ink` (spaces and marks drawn under their base letter). For
these letters the report has no measurement and no finding, which is
unavailable evidence, not a sign of good handwriting.
"""
function abstentions(r::GestureReport)
    return filter(l -> l.status !== :compared && l.status !== :no_model_ink, r.letters)
end

function Base.show(io::IO, f::GestureFinding)
    print(io, "GestureFinding(", repr(f.kind), ", ", repr(f.severity))
    f.stroke === nothing || print(io, ", stroke ", f.stroke)
    return print(io, ")")
end

function Base.show(io::IO, l::LetterReport)
    print(io, "LetterReport(", l.index, ", ", repr(l.character), ", ", repr(l.status))
    isempty(l.findings) || print(io, ", ", length(l.findings), " findings")
    return print(io, ")")
end

function Base.show(io::IO, r::GestureReport)
    n = length(findings(r))
    return print(
        io,
        "GestureReport(",
        repr(r.text),
        ", ",
        r.hand,
        ", seed ",
        Int(r.seed),
        ": ",
        count(l -> l.status === :compared, r.letters),
        " compared, ",
        length(abstentions(r)),
        " withheld, ",
        n,
        n == 1 ? " finding)" : " findings)",
    )
end

_optional(x) = x === nothing ? nothing : Float64(x)

# A report of the C interface. `map` turns the zero-based strokes of the
# request into strokes of the caller's ink.
function _gesture_report(d::AbstractDict, map::Vector{Int})
    version = Int(d["version"])
    version == GESTURE_REPORT_VERSION || throw(
        EngineError(
            4,
            "unsupported gesture report version $version, expected $GESTURE_REPORT_VERSION",
        ),
    )
    source(r) = StrokeRange(map[Int(r["stroke"]) + 1], (Int(r["start"]) + 1):Int(r["end"]))
    model(r) = StrokeRange(Int(r["stroke"]) + 1, (Int(r["start"]) + 1):Int(r["end"]))
    letter(c) = LetterReport(
        Int(c["index"]) + 1,
        only(String(c["character"])),
        _member(c["status"], GESTURE_STATUSES, "status"),
        StrokeRange[source(r) for r in c["source"]],
        StrokeRange[model(r) for r in c["model"]],
        _optional(c["heightRatio"]),
        _optional(c["slantDelta"]),
        _optional(c["shapeDistance"]),
        StrokeMatch[
            StrokeMatch(
                map[Int(m["sourceStroke"]) + 1],
                Int(m["modelStroke"]) + 1,
                Bool(m["reversed"]),
                Float64(m["distance"]),
            ) for m in c["matches"]
        ],
        GestureFinding[
            GestureFinding(
                _member(f["kind"], FINDING_KINDS, "finding"),
                _member(f["severity"], SEVERITIES, "severity"),
                f["stroke"] === nothing ? nothing : map[Int(f["stroke"]) + 1],
            ) for f in c["findings"]
        ],
    )
    return GestureReport(
        version,
        String(d["text"]),
        schoolhand(String(d["hand"])),
        parse(UInt64, String(d["seed"])),
        _settings(d["settings"]),
        _optional(d["scale"]),
        _optional(d["slantDelta"]),
        LetterReport[letter(c) for c in d["characters"]],
    )
end
