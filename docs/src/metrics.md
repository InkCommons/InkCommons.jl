<!--
SPDX-FileCopyrightText: 2026 InkCommons contributors
SPDX-License-Identifier: MIT
-->

# Metrics

Metrics are pure Julia. Each one has a method for a [`Stroke`](@ref) and one
for an [`Ink`](@ref). A measure that needs a channel the ink does not have
returns `nothing` (unavailable) rather than a made-up value.

## Stroke statistics

[`pathlength`](@ref) is the pen-down path length. [`duration`](@ref) is
the pen-down time: pen-up time between strokes is not counted, so the
result does not depend on how strokes share a clock (capture files count
time from the first point of the sample, editor files from the start of
each stroke). [`speed`](@ref) is their ratio, [`samplingrate`](@ref) the
number of sampling intervals per time unit, and [`pressurerange`](@ref)
the smallest and largest pressure.

```@example metrics
using InkCommons

ink = Ink([
    Stroke([Point(0, 0; t = 0, pressure = 0.3), Point(3, 4; t = 10, pressure = 0.6)]),
    Stroke([Point(10, 0; t = 400, pressure = 0.5), Point(10, 6; t = 420, pressure = 0.4)]),
])
pathlength(ink), duration(ink), speed(ink), samplingrate(ink), pressurerange(ink)
```

```@example metrics
untimed = Ink([Stroke([Point(0, 0), Point(1, 1)])])
duration(untimed), speed(untimed), pressurerange(untimed)
```

## x-height and baseline

When an ink carries a `truth` annotation and the truth alignment of the
InkCommons profile, [`xheight`](@ref) and [`baseline`](@ref) estimate its
x-height and baseline from the body letters `a c e i m n o r s u v w x z`
(accented forms included), as the graphometry decision of the recognition
repository (ADR 0043) defines them. Each letter counts once, with its main
ink range, so the dot of the i and the accents are left out. `y` points
down, as in InkML. [`normalize_xheight`](@ref) without an x-height uses
both estimates.

```@example metrics
path = joinpath(pkgdir(InkCommons), "test", "fixtures", "connected-ete.inkml")
ete = read(path, Ink)
annotation(ete, "truth"), xheight(ete), baseline(ete)
```

```@example metrics
boundingbox(normalize_xheight(ete))
```

Operations that change points clear the truth alignment, as the profile
requires, so estimate the x-height before transforming the ink.

## Slant

[`slant`](@ref) estimates the slant of the writing, in radians from the
vertical, positive when it leans right. It averages the angle of the
near-vertical segments (within 45° of the vertical), weighted by their
length. [`deslant`](@ref) removes a slant with a horizontal shear.

```@example metrics
θ = slant(ete)
straight = deslant(ete; y0 = baseline(ete))
θ, slant(straight)
```

## Error rates

[`errorrates`](@ref) computes the character and word error rates (CER and
WER) of the InkCommons evaluation protocol (recognition repository, ADR 0004
and `docs/evaluation.md`). Strict rates are the primary measure; lenient
rates are reported with them, since lenient scoring can hide a change in
meaning such as French `ou` and `où`. The separator variant only folds
decimal separators between digits. See [`normalize_text`](@ref) and the
variants [`Strict`](@ref), [`Lenient`](@ref) and [`Separator`](@ref).

```@example metrics
r = errorrates("L’été, mon cœur chante !", "l'ete mon coeur change")
cer(r.strict), cer(r.lenient), wer(r.strict), wer(r.lenient)
```

```@example metrics
normalize_text("« Mon cœur ! »", Strict()), normalize_text("« Mon cœur ! »", Lenient())
```

For a test set, give dictionaries from sample IDs to texts, or read the
headerless `id<TAB>text` tables of the recognition tools as
[`Transcripts`](@ref). Counts are summed before dividing (micro-average);
a reference without a hypothesis counts as an empty text and in `missing`.
A [`ScoreReport`](@ref) writes the same TSV as `inkrec score`:

```@example metrics
refs = Dict("fr-1" => "L’été, mon cœur chante !", "en-1" => "Don’t forget the encyclopædia.")
hyps = Dict("en-1" => "don't forget the encyclopaedia", "fr-1" => "l'ete mon coeur change")
write(stdout, ScoreReport(refs, hyps));
nothing # hide
```

The test suite checks this output against the Rust scorer on shared
synthetic tables (`test/fixtures/scoring`), byte for byte; `just parity
INKREC` regenerates them with a built `inkrec`.
