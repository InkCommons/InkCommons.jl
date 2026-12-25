<!--
SPDX-FileCopyrightText: 2026 InkCommons contributors
SPDX-License-Identifier: MIT
-->

# Recognition

[`recognize`](@ref) reads ink locally with the InkCommons engine: the same
Rust code that runs in the browser, called through its C interface
(`crates/capi` in the recognition repository). The ink never leaves the
machine.

```julia
using InkCommons

ink = read("word.inkml", Ink)

r = recognize(ink, TextContent(); language = "fr")
best(r).text                       # "été"
[(c.text, c.score) for c in candidates(r)]

m = recognize(read("formula.inkml", Ink), MathContent())
best(m).latex                      # "x ^ { 2 } + 1"

page = recognize(read("page.inkml", Ink))   # same as recognize(ink, Auto())
for region in regions(page)
    println(region)                # Recognition{TextContent}(...) or Recognition{MathContent}(...)
end
unresolved(page), drawings(page)   # strokes left unread
```

## Content kinds

| Call | Reads | Result |
| --- | --- | --- |
| `recognize(ink, TextContent())` | every stroke as one line or word | `Recognition{TextContent}` with [`TextCandidate`](@ref)s |
| `recognize(ink, MathContent())` | every stroke as one formula | `Recognition{MathContent}` with [`MathCandidate`](@ref)s |
| `recognize(ink, Auto())`, `recognize(ink)` | a page: analysis, then each region | `Recognition{Auto}` with `regions`, `drawings` and `unresolved` |

`Auto` analyses the page without a model (text lines, words, formulas,
drawings), reads each text line as `TextContent` and each formula as
`MathContent`, and keeps drawings and the strokes it cannot place marked,
unread. Text lines come first, top to bottom, then formulas.

## Results and stroke links

A [`Recognition{K}`](@ref Recognition) holds N-best candidates, best first,
each with a score in `[0, 1]` that is comparable within one result only.
Stroke links are [`StrokeRange`](@ref)s: a 1-based stroke index into
`strokes(ink)` of the ink passed to `recognize` and a range of 1-based
sample indices, also for the regions of a page.

- Text candidates carry [`TextSpan`](@ref)s for words and characters.
- Formula candidates carry canonical LaTeX, Presentation MathML, their
  [`MathSymbol`](@ref)s with alternatives and stroke links, and the layout
  [`MathRelation`](@ref)s between symbols.

The engine follows the recognition result v1 and maths result v1 contracts
of the recognition repository; this package only converts indices to
1-based ranges.

## Settings

Text keywords: `language` (selects the French or English LM), `candidates`,
`markorder` (`:off`, `:strokes`, `:split`), `output` (`:auto`, `:text`,
`:number`, `:alphanumeric`, `:inline_math`), `greedy`, `beamwidth`,
`lmorder`, `lmweight`, `wordbonus` and `charbonus`. Maths keywords:
`candidates` (1 to 16) and `prior` (`false` reads without the LaTeX prior).
Unset keywords take the defaults of the model cards: beam 4, LM order 4,
weight 0.35, word bonus 1.5 and character bonus 1.0 for text, the LaTeX
prior at weight 0.25 for formulas.

## Engine library

The engine is a native library, `crates/capi` of the recognition
repository. Its releases (tags `capi-v*`) are delivered as a lazy artifact
([ADR 0001](generated/adr/0001-native-engine-delivery.md)): the first call
of an engine function downloads the library for the platform from the
release (about 1.3 MB), checks its SHA-256 and tree hash, and keeps it in
the Julia artifact store. Prebuilt platforms: Linux x86_64 and aarch64
(glibc), macOS x86_64 and aarch64, Windows x86_64. The current release is
`capi-v0.1.0`.

To use a local build instead (engine development, another platform), set
the `INKCOMMONS_LIB` environment variable; the artifact is then never
downloaded:

```sh
git clone https://github.com/InkCommons/inkcommons-recognition
cd inkcommons-recognition
cargo build --locked --release -p inkcommons-capi
export INKCOMMONS_LIB=$PWD/target/release/libinkcommons.so   # .dylib on macOS, inkcommons.dll on Windows
```

The package checks the C ABI version of the library when it loads it. On
a platform without a prebuilt library and without `INKCOMMONS_LIB`, engine
functions throw an error that names `INKCOMMONS_LIB`;
[`engine_available`](@ref) tells whether a library can be loaded (it
downloads the artifact if needed). The rest of the package never loads
it.

## Models

The first call of [`default_engine`](@ref), and so of `recognize` without
an `engine` keyword, downloads the published public models from the
Hugging Face Hub (`InkCommons/inkcommons-recognition-preview`) into a
scratch space of the package, then checks the SHA-256 of every file:

| Bundle | Hub tag | Commit | Files |
| --- | --- | --- | --- |
| [`TEXT_MODEL`](@ref) | `m2.9-preview` | `de5948a` | line model, alphabet, French, English and maths LMs |
| [`MATH_MODEL`](@ref) | `m8.16-math-preview` | `ca8fee6` | pair and context models, alphabets, LaTeX prior |

Both models are MIT research previews trained on synthetic ink (and, for
the maths model, the ink of one consenting writer); see their model cards in
the recognition repository. Review every reading against the ink.
[`download_models`](@ref) fetches a bundle explicitly, for example to
prepare an offline machine, and [`Engine`](@ref) loads other model files.

## Parity with the Rust command line

The integration tests read synthetic ink with `recognize` and with the Rust
command line built from the same commit (`inkrec recognize` for text,
`inkrec math-read` for formulas) and require the same candidates, scores
and, for formulas, the same symbols, relations and stroke links. CI builds
the library and `inkrec` from a pinned commit of the recognition
repository; locally:

```sh
just parity-recognition path/to/inkrec path/to/libinkcommons.so
```
