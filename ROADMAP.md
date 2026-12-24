<!--
SPDX-FileCopyrightText: 2026 InkCommons contributors
SPDX-License-Identifier: MIT
-->

# Roadmap

InkCommons.jl follows [Semantic Versioning](https://semver.org/). Each phase
of this roadmap is a **milestone** numbered `0.0.x` (`0.0.1` is phase 0).
Milestones are not releases: they are neither registered in the General
registry nor tagged. The requirement identifiers refer to
[docs/requirements.md](https://github.com/InkCommons/InkCommons.jl/blob/main/docs/requirements.md).

| Milestone | Phase | Scope | Status |
| --- | --- | --- | --- |
| 0.0.1 | 0 | Scaffold, ink types, geometry, InkML profile v1 read and write | Done |
| 0.0.2 | 1 | Editor InkML files, ink metrics in pure Julia | Done |
| 0.0.3 | 2 | Recognition through the native engine library | Next (design) |
| 0.0.4 | 3 | Synthesis from school hands and style profiles | Design only |
| 0.0.5 | 4 | Gesture comparison against school hands | Design only |
| 0.0.6 | 5 | Graphometry: style and population profiles | Design only |

## 0.0.1: foundations (phase 0)

- Package scaffold: tests with TestItemRunner.jl, documentation with
  Documenter.jl and DocumenterLandingPage.jl, `llms.txt` and `llms-full.txt`,
  continuous integration on Julia 1.10 (LTS), 1.13 (current) and nightly,
  REUSE compliance, governance files and a `justfile`.
- `Point`, `Stroke` and `Ink` types.
- Geometry: bounding box, translation, scaling, arc-length resampling and
  normalisation to x-height units.
- `read(path_or_io, Ink)` and `write(path_or_io, ink)` for InkML documents of
  the InkCommons profile v1, with a lossless round trip of every trace and
  point channel.

## 0.0.2: editor files and metrics (phase 1)

- Lossless reading and writing of the InkML files of the InkCommons editor
  (`definitions`, brushes, contexts, `contextRef`, `brushRef`,
  `timeOffset`): unmodelled elements and attributes are kept verbatim.
- Pure-Julia measurements on `Ink`, with no binary dependency:
  - stroke statistics: `pathlength`, pen-down `duration`, `speed`,
    `samplingrate` and `pressurerange`;
  - `xheight` and `baseline` estimated from the truth alignment of the
    profile, so that `normalize_xheight(ink)` runs without a given x-height;
  - `slant` estimation and `deslant`;
  - the strict, lenient and separator character and word error rates of
    the evaluation protocol (recognition ADR 0004 and
    `docs/evaluation.md`), with parity tests against the Rust
    `inkrec score`.

## 0.0.3: recognition (phase 2, design only)

- `abstract type ContentKind end` with `Auto`, `TextContent` and
  `MathContent`.
- `recognize(ink) = recognize(ink, Auto())`; `recognize(ink, TextContent())`,
  `recognize(ink, MathContent())` and `recognize(ink, Auto())`, where `Auto`
  runs page analysis, then dispatches each region and keeps unresolved
  regions marked.
- Results are `Recognition{K}` values with N-best candidates, scores and
  stroke links.
- The engine is the Rust C-ABI library, delivered as lazy artifacts
  ([ADR 0001](https://github.com/InkCommons/InkCommons.jl/blob/main/docs/adr/0001-native-engine-delivery.md)).

## 0.0.4: synthesis (phase 3, design only)

- `synthesize(text, hand::SchoolHand; seed)`, for instance with `Ecole()`.
- `synthesize(text, p::StyleProfile; seed)`.

## 0.0.5: gesture comparison (phase 4, design only)

- `compare(ink, hand::SchoolHand)` returns a per-letter report.

## 0.0.6: graphometry (phase 5, design only)

- `profile(samples; texts) -> StyleProfile` in the
  `inkcommons-style-profile` version 1 format.
- `population(profiles) -> PopulationProfile`.
- `measures(p)`, `letters(p)` and `joins(p)`.
- `compare(p::StyleProfile, pop::PopulationProfile)`.
- `read(path, StyleProfile)` and `write(path, p::StyleProfile)`, validated
  against the schema.
- Safeguards: local processing only, no network access; files written with
  mode `600`; writing inside a git work tree refused unless `force = true`; a
  population is publishable only with at least five writers; a privacy page;
  examples with synthetic writers only.
