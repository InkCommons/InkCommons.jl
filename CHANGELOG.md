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
