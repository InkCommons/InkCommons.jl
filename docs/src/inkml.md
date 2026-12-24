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
- the capture start `timestamp` of the context.

The writer produces a normalised layout (context first, then annotations,
then traces) and plain decimal numbers, so the bytes can differ from the
source while the content is the same. XML comments are not kept.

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
- `definitions`, `brush`, context and brush references, `annotationXML`
  and document type declarations.

The reader never fetches data referenced by a document.

## Ink changes

Operations that change points, such as [`resample`](@ref) or
[`normalize_xheight`](@ref), clear the truth alignment and the recognition
result of the `inkcommons-profile` annotation, as the profile requires (see
[Getting started](getting-started.md)). The trace identifier table and
the other annotations are kept.
