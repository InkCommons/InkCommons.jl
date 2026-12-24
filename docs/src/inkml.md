<!--
SPDX-FileCopyrightText: 2026 InkCommons contributors
SPDX-License-Identifier: MIT
-->

# InkML

InkCommons.jl reads and writes [W3C InkML](https://www.w3.org/TR/InkML/)
documents of the InkCommons InkML profile v1 through `Base.read` and
`Base.write`:

```julia
ink = read("sample.inkml", Ink)   # or read(io, Ink)
write("copy.inkml", ink)          # or write(io, ink)
```

## What is kept

Reading then writing an ink keeps, so that reading the result gives an
equal `Ink`:

- every physical `trace` as one [`Stroke`](@ref), in document order through
  nested `traceGroup`s, with its `xml:id`;
- every sample value of every channel, as the same `Float64`;
- the channels of the trace format, with all their attributes (`type`,
  `units`, `min`, `max`, …);
- the trace groups, with their `xml:id` and their own annotations;
- every top-level annotation, in order, with its attributes and its text
  unchanged, including unknown types and the `inkcommons-profile` JSON;
- the capture start `timestamp` of the context;
- unmodelled top-level elements, such as the `definitions` of the
  InkCommons editor (brushes, trace formats, contexts and time sessions),
  as their exact XML source in `ink.preserved`;
- unmodelled trace attributes, such as `contextRef`, `brushRef` and
  `timeOffset`, in `stroke.attributes`.

The writer produces a normalised layout (the context with the default trace
format first, then annotations, preserved elements and traces) and plain
decimal numbers, so the bytes can differ from the source while the content
is the same. Preserved elements are written back byte for byte. Values of
`type="integer"` channels are rounded to integers, which only matters after
resampling. XML comments are not kept.

## Files of the InkCommons editor

The editor writes one trace per freehand stroke, with a brush in
`definitions` and a `brushRef` on each trace. When strokes have different
channels (for instance one with time and tilt, one without) or time
sessions, it writes the trace formats and contexts in `definitions` and a
`contextRef` (and a `timeOffset`) on each trace. Each trace is read with the
channels of its context, resolved through `traceFormatRef`, an inline
`traceFormat` or a parent `contextRef`; [`channels`](@ref) gives the
channels of one stroke:

```@example inkml
using InkCommons

editor = """
<ink xmlns="http://www.w3.org/2003/InkML"><definitions><brush xml:id="pwo-brush-1"><brushProperty name="color" value="#000000"/><brushProperty name="width" value="2.5"/></brush><traceFormat xml:id="pwo-XYFT"><channel name="X" type="decimal"/><channel name="Y" type="decimal"/><channel name="F" type="decimal" min="0" max="1"/><channel name="T" type="integer" units="ms"/></traceFormat><traceFormat xml:id="pwo-XY"><channel name="X" type="decimal"/><channel name="Y" type="decimal"/></traceFormat><context xml:id="pwo-XYFT-context" traceFormatRef="#pwo-XYFT"/><context xml:id="pwo-XY-context" traceFormatRef="#pwo-XY"/></definitions><trace contextRef="#pwo-XYFT-context" brushRef="#pwo-brush-1">10 20 0.5 0, 12 22 0.6 16</trace><trace contextRef="#pwo-XY-context" brushRef="#pwo-brush-1">50 60, 55 65</trace></ink>
"""
ink = read(IOBuffer(editor), Ink)
[c.name for c in channels(ink, 1)], [c.name for c in channels(ink, 2)]
```

```@example inkml
ink[1].attributes
```

Geometric operations change the points only: preserved elements (such as
brush widths) and trace attributes are kept unchanged.

```@example inkml
using InkCommons

text = """
<ink xmlns="http://www.w3.org/2003/InkML">
  <annotation type="truth">i</annotation>
  <annotation type="inkcommons-profile" encoding="application/json">{"version":1,"traceIds":[null,"dot"],"truthSpans":[],"recognition":null}</annotation>
  <traceGroup xml:id="letter">
    <trace>1 2, 1 4</trace>
    <trace xml:id="dot">1 0</trace>
  </traceGroup>
</ink>
"""
ink = read(IOBuffer(text), Ink)
[s.id for s in ink], annotation(ink, "truth")
```

```@example inkml
io = IOBuffer()
write(io, ink)
written = String(take!(io))
print(written)
```

```@example inkml
read(IOBuffer(written), Ink) == ink
```

## What is refused

The reader never drops data silently. It throws an [`InkMLError`](@ref)
when a document is malformed or inconsistent with the profile:

- a `traceIds` table that is not empty and does not match the trace
  identifiers, or a duplicate `xml:id`;
- a profile annotation with another version, extra or missing keys, or
  without `encoding="application/json"`;
- more than one `truth`, `source`, `hand`, `seed`, `language` or
  `inkcommons-profile` annotation;

and when it uses a construct that this version cannot keep:

- difference, second-difference and wildcard encodings, `NaN` or other
  non-numeric values;
- channels other than `X`, `Y`, `T` (time), `F` (pressure), `OTx` and `OTy`
  (tilt), or more than one trace format;
- a context reference that cannot be resolved to a trace format within the
  document, or a format taken from an ink source;
- a top-level `context` with attributes (a change of the current context);
- document type declarations.

The reader never fetches data referenced by a document.

## Ink changes

Operations that change points, such as [`resample`](@ref) or
[`normalize_xheight`](@ref), clear the truth alignment and the recognition
result of the `inkcommons-profile` annotation, as the profile requires (see
[Getting started](getting-started.md)). The trace identifier table and
the other annotations are kept.
