<!--
SPDX-FileCopyrightText: 2026 InkCommons contributors
SPDX-License-Identifier: MIT
-->

# 0001 · Deliver the native engine as lazy artifacts from GitHub releases

- Status: accepted (maintainer decision)
- Date: 2026-12-24
- Milestone: designed in 0.0.1, implemented from 0.0.3

## Context

Recognition, synthesis and gesture comparison (milestones 0.0.3 to 0.0.5)
run in the InkCommons engine, written in Rust in the recognition
repository. Julia needs a native library with a C ABI to call it.

The usual Julia route is a binary builder recipe in Yggdrasil, producing a
JLL package in the General registry. Each recipe and each update needs a
review in Yggdrasil, which takes days. The engine changes often during the
0.0.x milestones, so this delay would block every engine update.

The core of the package (types, InkML, metrics) must stay usable without any
native code, for instance on platforms without a prebuilt library.

## Decision

1. Do not plan a Yggdrasil recipe or a JLL package for now.
2. Build the Rust C-ABI library (`cdylib`) in GitHub Actions, in this
   repository or in the recognition repository, for:
   - Linux x86_64 and aarch64 (glibc);
   - macOS x86_64 and aarch64;
   - Windows x86_64.
3. Publish one archive per platform as GitHub release assets, with a
   SHA-256 checksum for each.
4. Consume them through `Artifacts.toml` with `lazy = true`, one entry per
   platform with its `sha256` and `git-tree-sha1`, so that only users of
   the engine download it, on first use.
5. Let the `INKCOMMONS_LIB` environment variable point to a local build of
   the library. When it is set, the package loads that file and never
   downloads the artifact. This serves engine development and unsupported
   platforms.
6. Keep a pure-Julia core: `Point`, `Stroke`, `Ink`, InkML and metrics never
   load the native library. Only engine-backed functions do, at their first
   call.
7. Check the C ABI version exported by the library at load time and refuse
   an incompatible library with a clear error.

## Consequences

- Engine updates need a release in the producing repository and an update
  of `Artifacts.toml` here, without an external review queue.
- The package is installable everywhere; engine functions raise an error
  that names `INKCOMMONS_LIB` on platforms without an artifact.
- The release workflow must produce reproducible archives and checksums.
  Its CI must test loading each artifact on its platform.
- Lazy artifacts need `LazyArtifacts` as a dependency once the engine
  arrives (0.0.3).
- A Yggdrasil recipe stays possible later, once the C ABI is stable; this
  ADR would then be superseded.

## Status in 0.0.3

- The library is `crates/capi` of the recognition repository (its ADR
  0045): C ABI version 1, JSON requests and replies. Its workflow builds the
  five targets and uploads them as workflow artifacts; its release job is
  not enabled yet, so no release exists.
- Until then, points 3 and 4 wait: `INKCOMMONS_LIB` (point 5) is the only
  way to load the library, and the engine CI job of this repository builds
  it from a pinned recognition commit. The lazy artifact entries are added
  once a release exists.
- Point 7 is implemented: an incompatible library is refused at load time.

## Status in 0.0.4

- Synthesis uses the same library: `inkcommons_synthesize` was added to C
  ABI version 1 (recognition ADR 0046). The package looks the symbol up
  separately. An older library still loads for recognition, and only
  `synthesize` reports that it is missing.
- The release decision is unchanged: there is still no release, and the
  engine CI job builds the library from a pinned recognition commit.

## Status in 0.0.5

- Gesture comparison uses the same library: `inkcommons_compare_gesture`
  was added to C ABI version 1 (recognition ADR 0047) and is looked up
  separately, like synthesis.
- Still no release: the engine CI job builds the library and the reference
  examples from a pinned recognition commit.

## Status in 0.0.6

- Style profiles use the same library: `inkcommons_style_profile` and
  `inkcommons_style_population` were added to C ABI version 1 (recognition
  ADR 0048) and are looked up separately; `inkcommons_synthesize` also
  takes a profile. Profiles cross the interface as JSON, so fixes to the
  graphometry crate need a new pinned commit, not a new interface.
- Still no release: the engine CI job builds the library and the `style`
  example from a pinned recognition commit, and checks that the vendored
  schema equals the one of that commit.

## Status after 0.0.6: first release

- The maintainer approved publishing the binaries on 2026-12-25. The
  recognition repository released `capi-v0.1.0` (commit 558fb58): five
  archives, one per platform, and `SHA256SUMS` (points 2 and 3).
- `Artifacts.toml` has one lazy `inkcommons_capi` entry per platform with
  its `sha256` and `git-tree-sha1`, written by
  `scripts/capi_artifacts.jl` from the release, and the package depends on
  `LazyArtifacts` (point 4). `INKCOMMONS_LIB` still takes precedence and
  then nothing is downloaded (point 5).
- CI loads the artifact on the five platforms: the test job on Linux
  x86_64 and Windows x86_64, the artifact job on Linux aarch64 and macOS
  arm64 and x86_64. The engine job builds the library at the release
  commit, so parity runs the released code.
- The style profile schema is not part of the library. The release
  emitted `n_of` units the schema lacked (recognition #382, fixed by #383
  without a new build); the vendored schema follows the fixed commit.
