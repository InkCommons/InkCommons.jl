<!--
SPDX-FileCopyrightText: 2026 InkCommons contributors
SPDX-License-Identifier: MIT
-->

# Gesture comparison

[`compare`](@ref) compares one line of a writer's ink with a hand of the
cursive engine, letter by letter. A reader can agree on the text while the
gestures differ: a t bar drawn the other way, a dot written before the
letter's body, a lift in the middle of a letter. The comparison reports
these differences with a severity, and withholds a letter when the
evidence is not good enough. It runs locally in the native engine library
(`crates/gesture` through `crates/capi` of the recognition repository).

```julia
using InkCommons

ink = read("line.inkml", Ink)
report = compare(ink, Ecole(); text = "bonjour")

for (i, f) in findings(report)
    println(letters(report)[i].character, ": ", f.kind, " (", f.severity, ")")
end
abstentions(report)       # letters withheld, with their status
```

## The model

The model is the line the cursive engine writes with the same text, hand
and seed: the reference stroke order, directions and pen lifts of that
hand. `seed` defaults to the `seed` annotation of the ink, or 7. The
[`GestureSettings`](@ref) choose the writer and mark settings of the model:
when it writes accents, dots and t bars (`:letter`, `:lift` or `:word`),
handedness, hand position and the t bar direction. With
`crossbar = :auto` (the default), either direction of the t bar is
accepted. The report holds the settings resolved for the hand.

## Two ways to link the text to the ink

- **Text alignment**, `compare(ink, hand; text)`: the text is aligned to
  the ink with the published text model (the shared line alignment of the
  recognition engine). The alignment of the whole line is tested first,
  and each letter is then checked for weak evidence, unconfirmed marks and
  unstable boundaries. The default engine downloads the text model on
  first use (see [Recognition](recognition.md)).
- **Truth alignment**, `compare(ink, hand)`: the ink's own `truth`
  annotation and [`truthspans`](@ref) are trusted after structural checks,
  as for the ink of [`synthesize`](@ref) or of an editor with truth spans.
  No model is needed.

Pass one line, in capture order.

## The report

A [`GestureReport`](@ref) has the text, hand, seed and resolved settings of
the model, the line `scale` (ink units per model unit) and `slantdelta`
(extra slant of the line), and one [`LetterReport`](@ref) per character,
spaces included. Every letter has a `status`:

| Status | Meaning |
| --- | --- |
| `:compared` | compared; only these letters can have findings |
| `:no_model_ink` | a space, or a combining mark drawn under its base letter |
| `:unaligned` | no ink linked to the letter |
| `:fragmented` | disjoint parts of one stroke linked to the letter |
| `:insufficient_ink` | no moving stroke, or no usable line scale |
| `:partial_trace` | the links leave gaps in a stroke |
| `:weak_emission` | the text model gives the letter too little evidence |
| `:unconfirmed_mark` | stroke ownership or mark count lacks support from page analysis |
| `:uncertain_boundary` | the join with a neighbour disagrees with the model |
| `:boundary_sensitive` | the findings change under a plausible other split |
| `:rejected_alignment` | the alignment of the whole line failed its confidence test |

The last five statuses happen only with text alignment.
[`abstentions`](@ref) returns the withheld letters. A withheld letter has
no measurement and no finding. That is missing evidence, not a sign of
good handwriting.

A compared letter has its `source` and `model` stroke ranges (their
lengths are the written and expected stroke counts), its `heightratio`,
`slantdelta` and `shapedistance`, one [`StrokeMatch`](@ref) per written
stroke, and its [`GestureFinding`](@ref)s:

| Kind | Found when | Major when |
| --- | --- | --- |
| `:stroke_count` | another number of strokes than the model | always |
| `:extra_lift` | two written strokes match one continuous model stroke | always |
| `:missing_lift` | one written stroke matches two model strokes | always |
| `:stroke_order` | the strokes come in another order | always |
| `:stroke_direction` | a stroke goes the other way | always |
| `:proportions` | the height differs by more than 20 % | above 40 % |
| `:slant` | the local slant differs by more than 0.2 | above 0.4 |
| `:shape` | the mean shape distance is above 0.18 x-height | above 0.35 |

Indices are 1-based: letters count characters of the text, and `source`
strokes and finding strokes refer to the strokes of the ink; `model`
strokes refer to the strokes of the model.

The findings are review cues for a person who knows the writer, not a
grade. Different school forms, a tilted baseline and an imperfect
alignment can all produce them. The report contains the text and links to
the ink, so treat it like the ink: keep it local, and recompute it after
any change.

## Engine library

Gesture comparison uses the engine library (see
[Recognition](recognition.md)), through
`InkCommons.request(engine, :gesture, request)`. It needs a build of
`inkcommons-capi` that has `inkcommons_compare_gesture`, added to C ABI
version 1 by recognition PR #362 (its ADR 0047). An older library still
loads for recognition and synthesis, and `compare` reports that the
library predates gesture comparison. Truth alignment uses
[`NativeLibrary`](@ref), without any model; text alignment uses
[`default_engine`](@ref) unless `engine` is given.

## Parity with the native engine

The engine tests compare `compare` with the `gesture` example of
`crates/gesture`, built from the same recognition commit, in its `truth`
and `align` modes. The fixtures in `test/fixtures/gesture` are the
controlled perturbations of the gesture tests of the recognition
repository, written by its `perturbations` example: a reversed t bar, a
dot before the body, a split stroke, a missing dot, a continuous bar, a
distant bar, a short ascender, a sheared line and a distorted path, plus
unchanged scaled lines and the synthetic samples of the recognition tests.
The expected reports come from

```sh
cargo build --release -p inkcommons-gesture --features serde --example gesture --example perturbations
just parity-gesture path/to/examples/perturbations path/to/examples/gesture path/to/libinkcommons.so
```

The continuous integration regenerates them with the pinned commit, then
runs the engine tests against them. The perturbed documents must not
change at all. The reports must keep every status, link, match and
finding, and their measurements may differ only in the last bits (to 1e-9
relative): floating-point results vary between platforms, and the engine
tests use the same tolerance.
