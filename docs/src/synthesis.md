<!--
SPDX-FileCopyrightText: 2026 InkCommons contributors
SPDX-License-Identifier: MIT
-->

# Synthesis

[`synthesize`](@ref) writes a text in a handwriting model of the InkCommons
cursive engine and returns the ink, with the truth of every letter. It runs
locally in the native engine library (`crates/capi` of the recognition
repository) and needs no model file and no network access.

```julia
using InkCommons

ink = synthesize("bonjour", Ecole(); seed = 7)
annotation(ink, "truth")           # "bonjour"
truthspans(ink)                    # the ink of every letter
write("bonjour.inkml", ink)        # InkCommons InkML profile v1

# Any length: the text is wrapped into lines.
page = synthesize(read("dictation.txt", String), Traditionnelle(); seed = 1)
```

The same text, hand, seed and settings always give the same ink, on every
platform the engine runs on.

## Hands

Each hand of the engine is a type. [`enginename`](@ref) gives the name the
engine uses, which is also written in the `hand` annotation;
[`schoolhand`](@ref) finds a hand by that name and [`SCHOOL_HANDS`](@ref)
lists them all.

| Type | Engine name | Model |
| --- | --- | --- |
| [`Connected`](@ref) | `connected` | The default joined hand of the engine. |
| [`Everyday`](@ref) | `everyday` | Contemporary writing. |
| [`Anglaise`](@ref) | `anglaise` | Slanted pointed-pen hand after 19th-century plates. |
| [`Ronde`](@ref) | `ronde` | Upright broad-nib round hand after 18th-century plates. |
| [`Manuscript`](@ref) | `manuscript` | Compact calligraphic hand. |
| [`Ecole`](@ref) | `ecole` | Current French school cursive. |
| [`Anglaise1900`](@ref) | `anglaise-1900` | Slanted school cursive, about 1880 to 1950. |
| [`Traditionnelle`](@ref) | `traditionnelle` | Upright school models, 1965 to 1990. |
| [`Ecriture2013A`](@ref) | `eduscol-2013-a` | Approximation of model A of the 2013 national guide. |
| [`Ecriture2013B`](@ref) | `eduscol-2013-b` | Approximation of model B of the 2013 national guide. |

The last five are the school models of the engine: they follow a school
stroke order, with pen lifts and the marks (dots, accents, crossings)
written where that model writes them. All the hands are synthetic
interpretations of the engine, not official models.

## Text of any length

The engine writes at most 128 characters in one call. `synthesize` accepts
any text and wraps it into lines first, as the style preview of the
recognition repository does:

- newlines are kept, blank lines included, and trailing blank lines are
  dropped;
- words are wrapped at `linewidth` characters (60 by default, at most 128);
- a word longer than a line gets a line of its own and is cut every 128
  characters.

Line `i` (from 0) is written with the seed `seed + i`. Lines are stacked
`linespacing` x-heights apart (4 by default, from 1.5 to 12; the x-height is
measured on the first line), and each line starts 600 ms after the previous
one ends.

## The result

The result is an [`Ink`](@ref) of the InkCommons InkML profile v1, read from
the document the engine exports:

- the `truth` annotation holds the lines joined by `"\n"`; the `hand`,
  `seed`, `language` (`"fr"` by default) and `source` annotations describe
  the synthesis;
- the strokes follow the hand's stroke order; a stroke ends at every pen
  lift, and each line starts a new stroke;
- the `inkcommons-profile` annotation aligns every letter with its ink.
  [`truthspans`](@ref) returns it as [`TextSpan`](@ref)s with 1-based
  characters and [`StrokeRange`](@ref)s. Spaces and line ends have no ink.

`write(path, ink)` saves the document; `read(path, Ink)` gives back the same
ink. A geometric change (see [InkML](inkml.md)) clears the alignment, as the
profile requires.

The engine refuses a character it cannot write, and a text with nothing to
write, with an [`EngineError`](@ref) naming the line.

## Engine library

Synthesis uses the same library as [Recognition](recognition.md), the
release artifact or a build named by `INKCOMMONS_LIB`, without loading any
model. It needs a build of
`inkcommons-capi` that has `inkcommons_synthesize`, added to C ABI version 1
by recognition PR #360 (its ADR 0046). An older library is still loaded for
recognition, and `synthesize` reports that it predates synthesis.

`synthesize` talks to the library through
`InkCommons.request(engine, :synthesize, request)`, like recognition; the
`engine` keyword (by default [`NativeLibrary`](@ref)) lets tests stand
in for it.

## Parity with the native engine

The engine tests compare `synthesize` with the `synthesize` example of
`crates/capi`, built from the same recognition commit, on synthetic texts:
each hand, two-paragraph text longer than 128 characters, narrow line widths
and an English text. The expected documents in `test/fixtures/synthesis`
come from

```sh
cargo build --release -p inkcommons-capi --example synthesize   # in the recognition repository
just parity-synthesis path/to/target/release/examples/synthesize path/to/libinkcommons.so
```

The continuous integration regenerates them with the pinned commit and
fails on any difference. The engine export of one line also equals the
synthetic samples of the recognition tests.
