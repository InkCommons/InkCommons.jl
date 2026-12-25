<!--
SPDX-FileCopyrightText: 2026 InkCommons contributors
SPDX-License-Identifier: MIT
-->

# Changelog

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).
Milestones `0.0.x` are roadmap phases, not releases: they are neither
registered nor tagged.

## [Unreleased]

### Added

- Colours the Julia way: `render(ink; color, background)` accepts any
  `Colorant` (`colorant"navy"`, `RGB(0.1, 0.2, 0.6)`, `RGBA` with
  transparency, and with Colors.jl any colour space such as `HSL` or
  `Lab`), through the package extension `InkCommonsColorTypesExt`, loaded
  with ColorTypes.jl only: no new dependency. Symbols such as `:ivory`
  name CSS colours.
- The colours of results are keywords: `render(ink, r::Recognition;
  boxcolor)` and `render(ink, report::GestureReport; minorcolor,
  majorcolor)`, with the Okabe-Ito blue, orange and vermilion as defaults.

### Fixed

- On a `background`, the ruling and the labels of a rendering take the ink
  colour instead of the text colour of the page, which could be light on a
  dark theme.

## [0.0.7] - 2026-12-25

Milestone of phase 6 (not registered, not tagged).

### Added

- Rich display. An `Ink` shows itself as SVG (`image/svg+xml`) and inline
  HTML (`text/html`) through Julia's MIME display system, written by the
  package with no added dependency, in Pluto, IJulia and Jupyter, the
  VS Code plot pane, Documenter and KaimonSlate. Empty ink is not
  `showable`; the text form of an ink is one line.
- `render(ink; width, height, ruling, spacing, pressure, background,
  color, linewidth, margin, animate, speed, maxpause)` returns a
  `Rendering`: the ink fitted to a view box with a margin, `y` down, drawn
  in `currentColor`, with a stroke width that follows pressure, on the
  paper rulings `:baseline`, `:lines`, `:grid` (`:squares`) or `:seyes`.
  `write("ink.svg", r)` and `write("ink.html", r)` save it.
- `render(ink; animate = true)` replays the strokes with the timing of the
  T channel: self-contained HTML with CSS animations and a replay control,
  no script and no network access, pauses capped at `maxpause` seconds, a
  `speed` factor, and the finished ink for readers who ask for reduced
  motion.
- `render(ink, r::Recognition)` boxes and labels each recognised word,
  `render(ink, report::GestureReport)` highlights the letters with
  findings with a legend, `sidebyside(inks...; labels)` draws inks at the
  same scale, and `render(p::StyleProfile)` draws the mean shape of each
  letter.
- A Notebooks page in the documentation, with drawings of synthetic ink,
  and a KaimonSlate example notebook, `examples/kaimonslate/ink-display.jl`.
- The engine library is delivered as a lazy artifact: `Artifacts.toml`
  has one `inkcommons_capi` entry per platform (Linux x86_64 and aarch64
  with glibc, macOS x86_64 and aarch64, Windows x86_64) from the
  `capi-v0.1.0` release of the recognition repository, with its SHA-256
  and tree hash. The first engine call downloads it; `INKCOMMONS_LIB`
  still names a local build and then nothing is downloaded.
  `scripts/capi_artifacts.jl` writes `Artifacts.toml` for a release.
- CI loads the artifact on its five platforms (artifact job on Linux
  aarch64 and macOS, test job on Linux x86_64 and Windows).
- `.gitattributes`: LF line endings for every text file, so the parity
  fixtures are identical on every platform, and the fixtures and the
  vendored schema marked as generated and vendored.

### Changed

- The engine CI job builds the library at the commit of `capi-v0.1.0`
  (558fb58), and the parity fixtures of style profiles follow its
  graphometry changes. The vendored style profile schema follows the fix
  of recognition #383, which lists the `line_pairs` and `pages` units of
  the layout measures.
- The documentation is published to GitHub Pages from the gh-pages
  branch by the documentation workflow.

### Fixed

- Documentation pages no longer show their licence header as text: the
  Julia Markdown parser renders an HTML comment, with its `--` turned into
  a dash. The pages of `docs/src` are covered by `REUSE.toml` instead, the
  copies of root files leave the header out, and the documentation build
  fails if a page shows a licence tag or an HTML comment.

## [0.0.6] - 2026-12-25

Milestone of phase 5 (not registered, not tagged).

### Added

- Style profiles with the native engine through `inkcommons_style_profile`
  and `inkcommons_style_population` of the C interface (recognition
  ADR 0048): `profile(samples; texts, language, created, seed, bootstrap)`
  aligns each line of ink to its text with the published text model and
  returns a `StyleProfile` in the `inkcommons-style-profile` version 1
  format, built by the graphometry crate.
- `population(profiles; created)` returns a `PopulationProfile`: the pooled
  profile, its exported form (only from 5 writers), the writer count per
  element and the member profiles, kept in memory only. `nwriters(pop)`.
- `measures(p)`, `letters(p)` and `joins(p)` for style and population
  profiles.
- `compare(p::StyleProfile, pop::PopulationProfile)` returns a
  `MeasureComparison` (value, z-score, percentile) per measure path; for a
  population read from a file, z-scores from its between-writer summaries
  and no percentiles.
- `read(path, StyleProfile)`, `read(path, PopulationProfile)` and
  `write(path, p; force)`, validated against the vendored schema
  `style-profile.v1.json` by a dependency-free validator of the JSON
  Schema keywords it uses. Files are written with mode 600 and sorted
  keys; a path inside a git work tree is refused unless `force = true`; a
  population is written in its exported form only, from 5 writers.
- `synthesize(text, p::StyleProfile; seed)` writes in a profile's style
  through the graphometry fit of the engine, with the `style-profile` hand
  annotation.
- Parity tests against the `style` example of `crates/capi` on six
  synthetic writers (`just parity-graphometry`, and a step of the engine CI
  job), and the Style profiles documentation page.

### Changed

- The engine CI job builds the library at the recognition commit of PR
  #364 and checks the vendored schema against it.
- The Privacy page describes the implemented safeguards.

## [0.0.5] - 2026-12-25

Milestone of phase 4 (not registered, not tagged).

### Added

- Gesture comparison with the native engine through
  `inkcommons_compare_gesture` of the C interface: `compare(ink,
  hand::SchoolHand; text, seed, settings)` returns the per-letter gesture
  report (version 4 of the engine) as a typed `GestureReport` of
  `LetterReport`s, with stroke count, order and direction, pen lifts,
  proportions, slant and shape distance, `StrokeMatch`es, and
  `GestureFinding`s with severities. With `text`, the text is aligned to
  the ink with the shared text alignment and the published text model;
  without it, the ink's truth spans are used and no model is needed.
- Abstentions as letter statuses (`GESTURE_STATUSES`), with `letters`,
  `findings` and `abstentions`; `FINDING_KINDS`.
- Gesture parity tests against the `gesture` example of the recognition
  repository, in truth and text alignment modes, on the controlled
  perturbations of its gesture tests (its `perturbations` example),
  regenerated by the engine CI job at a pinned recognition commit, and
  `just parity-gesture`. Measurements agree to 1e-9 relative across
  platforms; everything else is exact.
- `GestureSettings`: the writer and mark settings of the model, such as
  the timing of marks and the direction of the t bar.

### Changed

- `NativeSynthesizer` is now `NativeLibrary`, the engine library without
  models, which also answers `:page` and `:gesture`.

## [0.0.4] - 2026-12-25

Milestone of phase 3 (not registered, not tagged).

### Added

- Synthesis with the cursive engine through `inkcommons_synthesize` of the
  native C interface: `synthesize(text, hand::SchoolHand; seed, language,
  linewidth, linespacing)` returns an `Ink` of the InkML profile v1 with
  the text as truth, per-letter truth spans and the hand's stroke order.
  Text of any length is wrapped into lines of at most 128 characters, with
  the seed `seed + i` for line `i`.
- One `SchoolHand` type per hand of the engine: `Connected`, `Everyday`,
  `Anglaise`, `Ronde`, `Manuscript`, `Ecole`, `Anglaise1900`,
  `Traditionnelle`, `Ecriture2013A` and `Ecriture2013B`, with
  `enginename`, `schoolhand` and `SCHOOL_HANDS`.
- `truthspans(ink)`: the truth alignment of the profile as `TextSpan`s.
- `NativeSynthesizer`, the engine library without models, and the
  `:synthesize` call of `InkCommons.request`. A library that predates
  synthesis still loads for recognition.
- Synthesis parity tests against the `synthesize` example of the C
  interface on synthetic texts (every hand, multi-line and long texts),
  regenerated by the engine CI job at a pinned recognition commit, and
  `just parity-synthesis`.
- The design of `StyleProfile` and of `synthesize(text, p::StyleProfile;
  seed)` for milestone 0.0.6.

## [0.0.3] - 2026-12-25

Milestone of phase 2 (not registered, not tagged).

### Added

- Recognition with the native engine (the C interface `crates/capi` of the
  recognition repository, loaded from `INKCOMMONS_LIB` with a C ABI version
  check): `recognize(ink, TextContent())` for lines and words,
  `recognize(ink, MathContent())` for formulas and `recognize(ink)` /
  `recognize(ink, Auto())`, which analyses the page, reads each text line
  and formula and keeps drawings and unresolved strokes marked.
- `Recognition{K}` results with N-best candidates, scores and 1-based
  stroke links (`StrokeRange`): `TextCandidate` with word and character
  spans, `MathCandidate` with LaTeX, MathML, symbols, alternatives and
  layout relations; `candidates`, `best`, `regions`, `drawings` and
  `unresolved`.
- `Engine`, `AbstractEngine`, `EngineError`, `default_engine` and
  `engine_available`. The default engine downloads the published models
  M2.9 (text) and M8.16 (maths) from the Hub at pinned revisions, with
  SHA-256 checks, to a scratch space (`download_models`, `TEXT_MODEL`,
  `MATH_MODEL`). No ink leaves the machine.
- Parity tests against the Rust command line (`inkrec recognize`,
  `inkrec math-read`) on synthetic fixtures, and a CI job that builds the
  engine library from a pinned recognition commit. Without a library the
  engine tests are skipped.

### Changed

- The privacy page now describes the model download, the only network
  access of the package.

## [0.0.2] - 2026-12-24

Milestone of phase 1 (not registered, not tagged).

### Added

- Lossless reading and writing of the InkML files of the InkCommons editor:
  unmodelled top-level elements such as `definitions` are kept verbatim in
  `ink.preserved`, unmodelled trace attributes (`contextRef`, `brushRef`,
  `timeOffset`) in `stroke.attributes`, and traces with a `contextRef` are
  read with the channels of their context (`channels(ink, i)`).
- Stroke statistics for strokes and inks: `pathlength`, pen-down
  `duration`, `speed`, `samplingrate` and `pressurerange`; unavailable
  measures are `nothing`.
- Strict, lenient and separator character and word error rates of the
  evaluation protocol: `normalize_text`, `errorrates`, `cer`, `wer`,
  `Transcripts` tables and `ScoreReport`, which writes the same TSV as the
  Rust `inkrec score`, with parity tests on shared synthetic tables.
- `just parity INKREC` and tag filtering in `Pkg.test(; test_args)`.
- `xheight` and `baseline` estimated from the body letters of the truth
  alignment, and `normalize_xheight(ink)` with these estimates.
- `slant`, estimated from near-vertical segments, and `deslant`, a
  horizontal shear.

### Changed

- `Ink` has the new fields `contexts` and `preserved`, and `Stroke` the new
  field `attributes`.
- Values of `type="integer"` channels are written rounded to integers.
- `definitions`, `brush`, `annotationXML` and trace references are no
  longer refused.

## [0.0.1] - 2026-12-24

Milestone of phase 0 (not registered, not tagged).

### Added

- `read(path_or_io, Ink)` and `write(path_or_io, ink)` for InkML documents of
  the InkCommons profile v1, with a lossless round trip of traces, point
  values, channels, trace groups, annotations and the capture timestamp,
  profile checks, and `InkMLError` for constructs that cannot be kept.
- `Point`, `Stroke`, `TraceChannel`, `Annotation`, `TraceGroup` and `Ink`
  types, with channel and layout checks.
- Geometry: `boundingbox`, `translate`, `scale`, arc-length `resample` and
  `normalize_xheight`; operations that change points clear the alignment
  and result of the InkCommons profile annotation.
- Package scaffold for Julia 1.10 and later: tests with TestItemRunner.jl,
  Aqua.jl and JET.jl checks, Documenter.jl documentation with a landing page,
  `llms.txt` and `llms-full.txt`.
- Continuous integration on Julia 1.10, 1.13 and nightly; documentation,
  lint, TagBot, CompatHelper and Dependabot workflows; pre-commit
  configuration and a `justfile`.
- Governance: licence (MIT), REUSE compliance, code of conduct (Contributor
  Covenant 3.0), security policy, contributing guide, roadmap, EARS
  requirements and ADR 0001 on the delivery of the native engine.
- API design of the later milestones and a privacy page.
