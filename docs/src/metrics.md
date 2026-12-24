<!--
SPDX-FileCopyrightText: 2026 InkCommons contributors
SPDX-License-Identifier: MIT
-->

# Metrics

Metrics are pure Julia. Each one has a method for a [`Stroke`](@ref) and one
for an [`Ink`](@ref). A measure that needs a channel the ink does not have
returns `nothing` (unavailable) rather than a made-up value.

## Stroke statistics

[`pathlength`](@ref) is the pen-down path length. [`duration`](@ref) is
the pen-down time: pen-up time between strokes is not counted, so the
result does not depend on how strokes share a clock (capture files count
time from the first point of the sample, editor files from the start of
each stroke). [`speed`](@ref) is their ratio, [`samplingrate`](@ref) the
number of sampling intervals per time unit, and [`pressurerange`](@ref)
the smallest and largest pressure.

```@example metrics
using InkCommons

ink = Ink([
    Stroke([Point(0, 0; t = 0, pressure = 0.3), Point(3, 4; t = 10, pressure = 0.6)]),
    Stroke([Point(10, 0; t = 400, pressure = 0.5), Point(10, 6; t = 420, pressure = 0.4)]),
])
pathlength(ink), duration(ink), speed(ink), samplingrate(ink), pressurerange(ink)
```

```@example metrics
untimed = Ink([Stroke([Point(0, 0), Point(1, 1)])])
duration(untimed), speed(untimed), pressurerange(untimed)
```
