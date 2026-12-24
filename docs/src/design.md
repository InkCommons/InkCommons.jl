<!--
SPDX-FileCopyrightText: 2026 InkCommons contributors
SPDX-License-Identifier: MIT
-->

# API design

This page records the planned public API of the later milestones. Nothing
on this page is implemented yet unless the [Reference](api.md) lists it.
The API relies on multiple dispatch: a function name says *what* to do, and
the types of the arguments say *on what*. There are no names such as
`recognize_math` or `read_profile`.

## Core (0.0.1)

`Point`, `Stroke` and `Ink` are plain Julia types. InkML goes through
`Base.read` and `Base.write`:

```julia
ink = read("sample.inkml", Ink)
write("copy.inkml", ink)
```

## Recognition (0.0.3, implemented)

```julia
abstract type ContentKind end
struct Auto <: ContentKind end
struct TextContent <: ContentKind end
struct MathContent <: ContentKind end

recognize(ink) = recognize(ink, Auto())
recognize(ink, ::TextContent)  # -> Recognition{TextContent}
recognize(ink, ::MathContent)  # -> Recognition{MathContent}
recognize(ink, ::Auto)         # page analysis, then per-region dispatch
```

A `Recognition{K}` holds N-best candidates, each with its text (or LaTeX for
mathematics), a score in `[0, 1]` and stroke links: ranges of original
sample indices in the strokes, as in the InkML profile. `Auto` first
analyses the page into regions, then recognises each region with the kind
found for it. Regions whose kind cannot be resolved stay in the result,
marked as unresolved, with their strokes.

The engine is a native library ([ADR 0001](generated/adr/0001-native-engine-delivery.md)).
Recognition code talks to it only through `InkCommons.request(engine,
call, request)` on an `AbstractEngine`, so tests and other back ends can
stand in for the native `Engine`. See [Recognition](recognition.md) for the
implemented API.

## Synthesis (0.0.4)

```julia
abstract type SchoolHand end
struct Ecole <: SchoolHand end

synthesize(text, hand::SchoolHand; seed)    # -> Ink
synthesize(text, p::StyleProfile; seed)     # -> Ink
```

The same text, hand and seed always give the same ink.

## Gesture comparison (0.0.5)

```julia
compare(ink, hand::SchoolHand)  # -> per-letter report
```

## Graphometry (0.0.6)

```julia
p = profile(samples; texts)          # -> StyleProfile (inkcommons-style-profile v1)
pop = population(profiles)           # -> PopulationProfile
measures(p); letters(p); joins(p)
compare(p, pop)                      # how a writer differs from a population
p = read("writer.json", StyleProfile)
write("writer.json", p)              # mode 600, refused inside a git work tree
```

`compare` is one generic function: its methods for `(Ink, SchoolHand)` and
`(StyleProfile, PopulationProfile)` answer the same question, "how does this
writing differ from that reference", for different inputs. See
[Privacy](privacy.md) for the safeguards.
