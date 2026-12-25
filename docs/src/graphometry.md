<!--
SPDX-FileCopyrightText: 2026 InkCommons contributors
SPDX-License-Identifier: MIT
-->

# Style profiles

A style profile measures how someone writes: slant, proportions, spacing,
baseline, letter forms, joins and marks, and timing and pressure when the
ink has them. [`profile`](@ref) builds one writer's profile from lines of
their ink, [`population`](@ref) pools several writers, [`compare`](@ref)
places one writer in a population, and [`synthesize`](@ref) writes new text
in a profile's style. Everything runs locally in the native engine library
(`crates/graphometry` through `crates/capi` of the recognition repository,
ADR 0043 and ADR 0048). Read [Privacy](privacy.md) first: an individual
profile is personal data.

The examples on this page use synthetic writers only: the lines of each
writer are written by the cursive engine with one school hand.

```julia
using InkCommons

texts = ["le chat boit du lait", "une maison bleue", "il fait beau ce matin",
         "la plume et le cahier", "bonjour mon ami", "elle lit un livre"]
writer(hand, seed) = [synthesize(t, hand; seed = seed + i) for (i, t) in enumerate(texts)]

p = profile(writer(Ecole(), 100))        # a synthetic writer
measures(p)["word.slant"]["within"]      # mean and spread over the lines

hands = (Ecole(), Traditionnelle(), Anglaise1900(), Ecriture2013A(), Connected())
pop = population([profile(writer(h, 100k)) for (k, h) in enumerate(hands)])
c = compare(profile(writer(Everyday(), 600)), pop)
c["measures/word.slant"]                 # value, z-score and percentile

ink = synthesize("bonjour", p; seed = 3) # new ink in the profile's style
```

## Building a profile

`profile(samples; texts)` takes one [`Ink`](@ref) per line and the text of
each line (by default the `truth` annotation of each ink). Each line is
aligned to its text with the published text model, which finds the ink of
every letter; the default engine downloads the model on first use (see
[Recognition](recognition.md)). The lines are then measured together. A
line that cannot be aligned still gives its line and word measures, and
`p.document["input"]["alignment"]` is `"forced"` when at least one line was
aligned, `"none"` otherwise.

Measures need enough ink: a summary has the status `"ok"` only from 5
samples (5 lines for a per-line measure, 5 instances of a letter or a
join). Otherwise its status is `"low_n"` or `"unavailable"`, with the
reason, and never a guessed value.

`created` is the month (`"YYYY-MM"`) and no day is ever stored. `seed` and
`bootstrap` set the confidence intervals. The same lines and settings
always give the same profile.

## What a profile holds

A [`StyleProfile`](@ref) is one document of the `inkcommons-style-profile`
format, version 1, kept losslessly in `p.document`, with the fields the
package acts on: `scope` (`:individual` or `:population`), `catalogue`,
`created`, `classification` and `publishable`. It holds summaries only: no
ink, no text and no per-line values.

- [`measures`](@ref): scalar measures by name, such as `"word.slant"`,
  `"letter.ascender_ratio"` or `"line.baseline_sd"`, each with `status`,
  `kind`, `unit`, `n` and, when measured, `within` (mean and spread over
  the samples) and a bootstrap `estimate`.
- [`letters`](@ref): letter forms by letter, with allographs, their
  frequency, geometry (height, width and baseline offset in x-heights),
  stroke count and stroke shapes.
- [`joins`](@ref): joins by letter pair or letter class pair, with the
  connection rate and the entry and exit heights.

All three return copies. Lengths are in x-height units.

## Populations

`population(profiles)` pools the individual profiles of distinct writers.
Every summary gets its spread `between` writers, next to the mean
`within` them, and `pop.writers` counts the writers behind each element.
A population is publishable only from 5 writers: `pop.exported` is then
the form that may leave the machine, with every element measured by fewer
than 5 writers reduced to its status, and `nothing` otherwise. The pooled
`pop.profile` keeps those elements, so it stays in memory; `write` only
ever writes `pop.exported`.

## Comparing a writer with a population

`compare(p, pop)` returns, for every measure the population summarises
between writers and the writer has measured, a [`MeasureComparison`](@ref)
by path (`"measures/word.slant"`, `"joins/an/p_connect"`, ...):

- `value`: the writer's mean;
- `z`: the z-score against the between-writer distribution, or `nothing`
  when the writers do not vary;
- `percentile`: the share of the population's writers below the value, in
  percent, ties counted half.

With a population built in the session, the engine computes both from the
writers' profiles, which [`population`](@ref) keeps in memory
(`pop.members`). A population read from a file keeps no writer's values:
`compare` then computes the z-scores from its between-writer summaries
and leaves the percentiles at `nothing`. The writer may or may not be one
of the population's writers.

A z-score describes a difference, not a quality: a writer far from a
population writes differently from it, not worse.

## Files

```julia
write(path, p)                         # mode 600; refused inside a git work tree
p = read(path, StyleProfile)
write(path, pop)                       # the exported form, publishable populations only
pop = read(path, PopulationProfile)
```

Files are checked against the schema `style-profile.v1.json` of the
recognition repository, vendored in the package. `read` throws an
`ArgumentError` for a document that is not a valid profile. `write` writes
sorted keys, so a profile always gives the same bytes, and refuses a path
inside a git work tree unless `force = true`.

## Synthesis in a profile's style

`synthesize(text, p::StyleProfile; seed)` fits the cursive engine to the
profile and writes the text with the line wrapping, seeds and InkML output
of the school hands (see [Synthesis](synthesis.md)). The `hand` annotation
is `style-profile`: it never names a writer. Ink written from an
individual profile imitates that writer, so it is personal data like the
profile. Only a publishable population may be used for ink that leaves
the machine.

## Parity

The tests compare every result with the `style` example of
`crates/capi`, the native reference, on six synthetic writers: their
profiles, the population of the first five, the comparison of two writers
with it, and synthesis from a profile and from the population (`just
parity-graphometry`).
