<!--
SPDX-FileCopyrightText: 2026 InkCommons contributors
SPDX-License-Identifier: MIT
-->

# Getting started

## Ink types

An ink sample is made of strokes, and a stroke of points. A [`Point`](@ref)
has `x` and `y` coordinates and optional time `t`, `pressure` and `tilt`.
Every point of an [`Ink`](@ref) carries the same channels.

```@example start
using InkCommons

zigzag = Stroke([Point(10i, isodd(i) ? 140 : 100; t = 8i, pressure = 0.5) for i in 0:4]; id = "t0")
dot = Stroke([Point(20, 80; t = 60, pressure = 0.4)])
ink = Ink([zigzag, dot]; annotations = [Annotation("truth", "i")])
```

```@example start
[c.name for c in channels(ink)], length(ink), annotation(ink, "truth")
```

Strokes are vectors of points, and an ink iterates over its strokes:

```@example start
ink[1][2], sum(length, ink)
```

## Geometry

```@example start
boundingbox(ink)
```

[`translate`](@ref) and [`scale`](@ref) move and scale points, strokes and
inks. [`normalize_xheight`](@ref) expresses an ink in x-height units: here
the body of the letters is 40 units high, and the origin is moved to the
left end of the baseline (`y = 140`, with `y` growing downwards).

```@example start
unit = normalize_xheight(ink, 40; origin = (0, 140))
boundingbox(unit)
```

[`resample`](@ref) places points evenly along the arc length of each
stroke, keeping both ends and interpolating time, pressure and tilt:

```@example start
even = resample(unit, 0.25)
length(even[1]), first(even[1]), last(even[1])
```

## Ink changes and the InkCommons profile

When an ink carries the `inkcommons-profile` annotation of the InkCommons
InkML profile v1, any operation that changes points (translation, scaling,
normalisation, resampling) clears its truth alignment and its recognition
result, and keeps its trace identifier table, as the profile requires.
Other annotations are kept unchanged.
