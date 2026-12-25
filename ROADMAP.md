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
| 0.0.3 | 2 | Recognition through the native engine library | Done |
| 0.0.4 | 3 | Synthesis from school hands; style profile type designed | Done |
| 0.0.5 | 4 | Gesture comparison against school hands | Done |
| 0.0.6 | 5 | Graphometry: style and population profiles | Done |
| 0.0.7 | 6 | Rich display of ink and results in notebooks | Done |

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

## 0.0.3: recognition (phase 2, done)

- `abstract type ContentKind end` with `Auto`, `TextContent` and
  `MathContent` (REC-001 to REC-003).
- `recognize(ink) = recognize(ink, Auto())`; `recognize(ink, TextContent())`
  reads a line or word, `recognize(ink, MathContent())` a formula, and
  `recognize(ink, Auto())` runs page analysis, then reads each text line and
  formula and keeps drawings and unresolved strokes marked.
- Results are `Recognition{K}` values with N-best candidates, scores and
  1-based stroke links.
- The engine is the C interface `crates/capi` of the recognition
  repository (its ADR 0045), loaded from `INKCOMMONS_LIB` with a C ABI
  version check (REC-004 to REC-006). Lazy artifacts follow once the
  library has a release (ENG-001,
  [ADR 0001](https://github.com/InkCommons/InkCommons.jl/blob/main/docs/adr/0001-native-engine-delivery.md));
  until then CI builds it from a pinned recognition commit (ENG-003).
- The published M2.9 (text) and M8.16 (maths) models are downloaded from
  the Hub at pinned revisions, with SHA-256 checks, to a scratch space
  (REC-007).
- Parity with `inkrec recognize` and `inkrec math-read` on synthetic
  fixtures (REC-008); engine tests skip without a library (REC-009).

## 0.0.4: synthesis (phase 3, done)

- `synthesize(text, hand::SchoolHand; seed)`, with one `SchoolHand` type
  per hand of the cursive engine, named after its engine name (`Ecole()`,
  `Traditionnelle()`, `Ecriture2013A()`, …) (SYN-001, SYN-003).
- Text of any length, wrapped into lines of at most 128 characters as the
  style preview of the recognition repository does; line `i` uses the seed
  `seed + i` (SYN-004).
- The result is an `Ink` of the InkML profile v1 with per-letter truth
  spans in the hand's stroke order (`truthspans`), saved with
  `write(path, ink)` (SYN-005).
- Through `inkcommons_synthesize` of the same C interface (recognition PR
  #360, ADR 0046), with parity against its `synthesize` example and
  determinism per seed (SYN-006, SYN-007).
- `synthesize(text, p::StyleProfile; seed)` is designed (see the API design
  page) and implemented in 0.0.6 (SYN-002).

## 0.0.5: gesture comparison (phase 4, done)

- `compare(ink, hand::SchoolHand; text)` returns the per-letter gesture
  report of the engine (report version 4, recognition ADR 0014) as a typed
  `GestureReport`: stroke count, order and direction, pen lifts,
  proportions, slant and shape distance, with findings and severities
  (GES-001).
- With `text`, the line goes through the shared text alignment of the
  engine (recognition #314) and its text model; without it, the ink's
  truth spans are used (GES-002, GES-003).
- Abstentions are letter statuses, with no measurement and no finding
  (GES-004).
- Through `inkcommons_compare_gesture` of the same C interface
  (recognition PR #362, ADR 0047), with parity against the `gesture`
  example on the controlled perturbations of its tests (GES-005, GES-006).

## 0.0.6: graphometry (phase 5, done)

- `profile(samples; texts) -> StyleProfile` in the
  `inkcommons-style-profile` version 1 format, built by the graphometry
  crate after the text-to-ink alignment of each line (GRA-001).
- `population(profiles) -> PopulationProfile`, publishable and exported
  only from five writers (GRA-005, GRA-008, GRA-012).
- `measures(p)`, `letters(p)` and `joins(p)`.
- `compare(p::StyleProfile, pop::PopulationProfile)`: a z-score and a
  percentile per measure (GRA-009).
- `read(path, StyleProfile)`, `read(path, PopulationProfile)` and
  `write(path, p)`, validated against the schema (GRA-002).
- `synthesize(text, p::StyleProfile; seed)`, through the C interface with
  the graphometry fit of the profile (SYN-002).
- Safeguards: local processing only, no network access but the pinned
  model download; files written with mode `600`; writing inside a git work
  tree refused unless `force = true`; a privacy page; examples and tests
  with synthetic writers only (GRA-003, GRA-004, GRA-006, GRA-007).
- Through `inkcommons_style_profile` and `inkcommons_style_population` of
  the C interface (recognition PR #364, ADR 0048), which passes profiles
  through as JSON, with parity against its `style` example (GRA-010,
  GRA-011).

## 0.0.7: rich display (phase 6, done)

- An `Ink` shows itself as SVG and inline HTML through Julia's MIME
  display system, written with no added dependency, so it draws in Pluto,
  IJulia and Jupyter, the VS Code plot pane, Documenter and KaimonSlate;
  empty ink is not `showable`, and the text form is one line (DIS-001 to
  DIS-003).
- `render(ink; width, height, ruling, spacing, pressure, background,
  color, animate, speed, maxpause)` returns a `Rendering`: fitted to a
  view box, `y` down, in `currentColor`, with a pressure-dependent width
  and the rulings `:baseline`, `:lines`, `:grid` and `:seyes` of the
  capture protocol; `write` saves it as `.svg` or `.html` (DIS-004 to
  DIS-007).
- Replay from the T channel as self-contained HTML with CSS animations, a
  replay control, a speed factor and capped pauses (DIS-008).
- `render(ink, ::Recognition)`, `render(ink, ::GestureReport)`,
  `sidebyside(inks...)` and `render(::StyleProfile)` (DIS-009 to DIS-012).
- A Notebooks page with real output from synthetic ink and a KaimonSlate
  example notebook (DIS-013).
- Also in this milestone: the engine library as a lazy artifact of the
  `capi-v0.1.0` release on five platforms (ENG-001, ENG-004), and the
  documentation on GitHub Pages.
