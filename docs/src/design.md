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

## Synthesis (0.0.4 and 0.0.6, implemented)

```julia
abstract type SchoolHand end
struct Ecole <: SchoolHand end              # one type per hand of the engine

synthesize(text, hand::SchoolHand; seed)    # -> Ink, 0.0.4
synthesize(text, p::StyleProfile; seed)     # -> Ink, 0.0.6
```

The same text, hand and seed always give the same ink. Both methods share
the line wrapping, the stacking of lines and the result: an `Ink` of the
InkML profile v1 with per-letter truth spans. See
[Synthesis](synthesis.md) for the implemented API.

### Style profiles (designed in 0.0.4, implemented in 0.0.6)

A `StyleProfile` is one document of the `inkcommons-style-profile` format,
version 1 (`schema/style-profile.v1.json` of the recognition repository),
written by the graphometry crate: style measures in x-height units, with
letter shapes and joins when enough ink was aligned.

```julia
struct StyleProfile
    scope::Symbol                # :individual (one writer) or :population
    catalogue::String            # measure catalogue, "inkcommons-graphometry-measures/1"
    created::String              # month only, "2026-12"
    classification::Symbol       # privacy.classification: :personal or :aggregate
    publishable::Bool            # privacy.publishable
    document::Dict{String,Any}   # the whole validated object, kept losslessly
end

read(path, StyleProfile)         # validated against the schema
write(path, p::StyleProfile)     # the same object back, with the safeguards of Privacy
measures(p); letters(p); joins(p)
synthesize(text, p::StyleProfile; seed)
```

- The type keeps the whole JSON object, so reading and writing a profile
  loses nothing, and the fields above are the ones the package itself acts
  on. Accessors read the rest (`measures`, `letters`, `joins`).
- `synthesize(text, p)` sends the profile to `inkcommons_synthesize` in
  place of `hand` (`{"profile": {...}}`). The C interface fits the cursive
  settings with `inkcommons_graphometry::engine::fit` and writes each line
  with the fitted settings and `seed + i`. Wrapping, stacking, export and
  determinism are those of the school hands, and the `hand` annotation
  names the profile instead of a hand.
- A profile of `:individual` scope describes one writer, so the ink made
  from it is personal data. It stays in memory unless the caller writes
  it. Ink to publish or share comes only from a population profile marked
  `publishable`, as the graphometry crate requires.

## Gesture comparison (0.0.5, implemented)

```julia
compare(ink, hand::SchoolHand; text)   # -> GestureReport, text aligned with the text model
compare(ink, hand::SchoolHand)         # -> GestureReport, with the ink's truth spans
```

The report is the per-letter gesture report version 4 of the engine, typed:
a `LetterReport` per character with its status, stroke ranges,
measurements, stroke matches and `GestureFinding`s. Abstentions are
statuses, never empty findings presented as good handwriting. See
[Gesture comparison](gesture.md) for the implemented API.

## Graphometry (0.0.6, implemented)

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
[Style profiles](graphometry.md) for the implemented API and
[Privacy](privacy.md) for the safeguards.

- The C interface stays thin (recognition ADR 0048): profiles cross it as
  JSON, unchanged, and the measures, the alignment, the pooling rules and
  the fit stay in `crates/graphometry`. Their fixes reach the package with
  a new engine build, without API changes.
- A `PopulationProfile` holds the pooled `StyleProfile`, its exported form
  (or `nothing` below five writers), the writer count per element and the
  member profiles, kept in memory only so that `compare` gives
  percentiles. A population read from a file has only its exported form:
  `compare` gives z-scores from its between-writer summaries, without
  percentiles.
- Files are validated against the schema with a small validator of the
  JSON Schema 2020-12 keywords the schema uses; an unknown keyword is an
  error, so a schema update cannot be half-checked.

## Rich display (0.0.7, implemented)

```julia
ink                                  # draws itself in a notebook
render(ink; ruling = :seyes)         # -> Rendering (SVG and HTML)
render(ink; animate = true)          # replay from the T channel
render(ink, recognition); render(ink, report)
sidebyside(ink, synthesize("lune", Ecole(); seed = 1))
write("ink.svg", render(ink))
```

- Display goes through Julia's standard MIME system only: `show` methods
  for `image/svg+xml` and `text/html`, and `showable` for empty ink. Each
  frontend picks the form it prefers, so no frontend package is a
  dependency, and KaimonSlate needs no specific method.
- The SVG is written as text by the package. Coordinates are rounded to a
  quantum of the drawing size (a thousandth to a ten-thousandth of it)
  and strokes are simplified within two quanta, so the output stays small
  and is the same on every platform; the golden SVG snapshots of the tests
  rely on that.
- Results such as `Recognition` and `GestureReport` keep stroke links,
  not the ink, so they are drawn with `render(ink, result)` rather than
  displayed alone.
- The replay uses CSS animations of `stroke-dashoffset`, one per stroke or
  run of equal pressure width, delayed by the time of its first point.
  Replay restarts by switching the animation name from a checkbox, so the
  output has no script and works where scripts are removed.
