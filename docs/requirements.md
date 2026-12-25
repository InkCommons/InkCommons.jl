<!--
SPDX-FileCopyrightText: 2026 InkCommons contributors
SPDX-License-Identifier: MIT
-->

# Requirements

Requirements use the EARS syntax (Easy Approach to Requirements Syntax) and
the MoSCoW priorities:

- **Must**: required for the milestone;
- **Should**: important, planned for the milestone when possible;
- **Could**: desirable if time allows;
- **Won't**: explicitly out of scope for now.

EARS patterns: *ubiquitous* ("The package shall …"), *event-driven*
("When …, the package shall …"), *state-driven* ("While …"), *optional
feature* ("Where …") and *unwanted behaviour* ("If …, then the package
shall …").

The *milestone* column refers to the [roadmap](https://github.com/InkCommons/InkCommons.jl/blob/main/ROADMAP.md).

## Package and quality (GEN)

| ID | Priority | Milestone | Requirement |
| --- | --- | --- | --- |
| GEN-001 | Must | 0.0.1 | The package shall support Julia 1.10 (LTS) and the current Julia release (1.13). |
| GEN-002 | Must | 0.0.1 | The package shall provide its core (types, InkML, geometry, metrics) in pure Julia without a binary dependency. |
| GEN-003 | Must | 0.0.1 | The package shall not access the network. |
| GEN-004 | Must | 0.0.1 | The package shall be licensed under MIT and shall not depend on packages with non-commercial licence terms. |
| GEN-005 | Must | 0.0.1 | The repository shall pass `reuse lint`. |
| GEN-006 | Must | 0.0.1 | The package shall pass the Aqua.jl checks. |
| GEN-007 | Should | 0.0.1 | The package shall pass JET.jl analysis on the current Julia release. |
| GEN-008 | Must | 0.0.1 | When the documentation is built, the build shall produce `llms.txt` and `llms-full.txt` and shall emit no warning. |
| GEN-009 | Must | 0.0.1 | The public API shall use multiple dispatch on types (for example `read(io, Ink)`) rather than names that encode a type. |

## Ink model (INK)

| ID | Priority | Milestone | Requirement |
| --- | --- | --- | --- |
| INK-001 | Must | 0.0.1 | The package shall represent a sample point with `x` and `y` coordinates and optional time `t`, `pressure` and `tilt`. |
| INK-002 | Must | 0.0.1 | The package shall represent a stroke as an ordered sequence of points with an optional XML identifier. |
| INK-003 | Must | 0.0.1 | The package shall represent an ink sample as strokes in document order, with their channels, groups and annotations. |
| INK-004 | Must | 0.0.1 | If the points of a stroke do not carry exactly the channels declared by the ink, then the package shall throw an `ArgumentError`. |
| INK-005 | Must | 0.0.1 | The package shall compute the bounding box of a stroke and of an ink sample. |
| INK-006 | Must | 0.0.1 | The package shall translate and scale ink without changing the number of points or their order. |
| INK-007 | Must | 0.0.1 | When asked to resample a stroke with a spacing, the package shall return points evenly spaced along its arc length, keeping both end points, and interpolating the optional channels linearly. |
| INK-008 | Must | 0.0.1 | When given an x-height, the package shall express the ink in x-height units. |
| INK-009 | Must | 0.0.1 | If a geometric operation changes the points of an ink, then the package shall clear the recognition result and the truth alignment of the InkCommons profile and keep its trace identifier table. |
| INK-010 | Must | 0.0.1 | If an empty bounding box is requested, then the package shall throw an `ArgumentError`. |

## InkML (XML)

| ID | Priority | Milestone | Requirement |
| --- | --- | --- | --- |
| XML-001 | Must | 0.0.1 | When reading an InkML document of the InkCommons profile v1 with `read(path_or_io, Ink)`, the package shall return every physical trace as one stroke, in document order, through nested trace groups. |
| XML-002 | Must | 0.0.1 | When writing an ink with `write(path_or_io, ink)`, the package shall write every stroke, point value, channel, trace identifier, trace group and annotation, so that reading the result gives an equal ink. |
| XML-003 | Must | 0.0.1 | The package shall keep the text of every top-level annotation, including unknown types and the `inkcommons-profile` JSON, unchanged. |
| XML-004 | Must | 0.0.1 | If the profile `traceIds` table is not empty and does not match the trace identifiers, then the package shall throw an `InkMLError`. |
| XML-005 | Must | 0.0.1 | If a document uses a construct the package cannot preserve (difference encodings, unknown channels, unresolved context references), then the package shall throw an `InkMLError` instead of dropping data. |
| XML-006 | Must | 0.0.1 | If two traces share an `xml:id`, then the package shall throw an `InkMLError`. |
| XML-007 | Should | 0.0.1 | The package shall keep the optional capture `timestamp` of the context. |
| XML-008 | Should | 0.0.1 | The package shall write numbers in plain decimal notation that reads back as the same `Float64`. |
| XML-009 | Won't | 0.0.1 | The package will not validate full W3C InkML. |
| XML-010 | Must | 0.0.1 | The package shall never fetch external data referenced by a document. |
| XML-011 | Must | 0.0.2 | When reading a document written by the InkCommons editor, the package shall read every trace, including traces with `contextRef`, `brushRef` and `timeOffset`. |
| XML-012 | Must | 0.0.2 | The package shall keep unmodelled top-level elements (such as `definitions`) as their exact XML source and unmodelled trace attributes verbatim, and shall write them back. |
| XML-013 | Must | 0.0.2 | When a trace has a `contextRef`, the package shall read it with the channels of that context, resolved through `traceFormatRef`, an inline `traceFormat` or a parent `contextRef`. |
| XML-014 | Should | 0.0.2 | When writing a value of a `type="integer"` channel, the package shall round it to the nearest integer. |

## Metrics (MET)

| ID | Priority | Milestone | Requirement |
| --- | --- | --- | --- |
| MET-001 | Must | 0.0.2 | The package shall compute stroke statistics: path length, duration, pen-down speed, sampling rate and pressure range. |
| MET-002 | Should | 0.0.2 | When the truth alignment is present, the package shall estimate the x-height and the baseline. |
| MET-003 | Should | 0.0.2 | The package shall estimate the slant of an ink sample. |
| MET-004 | Must | 0.0.2 | The package shall compute strict and lenient character and word error rates with their edit counts and reference lengths. |

## Recognition (REC)

| ID | Priority | Milestone | Requirement |
| --- | --- | --- | --- |
| REC-001 | Must | 0.0.3 | When `recognize(ink)` is called, the package shall behave as `recognize(ink, Auto())`. |
| REC-002 | Must | 0.0.3 | When `recognize(ink, Auto())` is called, the package shall analyse the page, recognise each region with its content kind and keep unresolved regions marked. |
| REC-003 | Must | 0.0.3 | The package shall return a `Recognition{K}` with N-best candidates, scores and stroke links. |
| REC-004 | Must | 0.0.3 | Where the `INKCOMMONS_LIB` environment variable is set, the package shall load the engine library from that path instead of the artifact. |
| REC-005 | Must | 0.0.3 | If no engine library is available for the platform, then the package shall throw an error naming `INKCOMMONS_LIB`. |
| REC-006 | Must | 0.0.3 | When the engine library is loaded, the package shall check its C ABI version and refuse an incompatible library. |
| REC-007 | Must | 0.0.3 | When the default engine is first used, the package shall download only the published public models, at pinned Hub revisions, to a scratch space, and refuse any file whose SHA-256 differs. |
| REC-008 | Must | 0.0.3 | The package shall give the same candidates, scores and stroke links as the Rust command line built from the same commit, on the synthetic parity fixtures. |
| REC-009 | Must | 0.0.3 | While no engine library is available, the engine tests shall be skipped and the other tests shall pass. |
| REC-010 | Won't | 0.0.3 | The package will not send ink, texts or results over the network. |

## Synthesis and gesture comparison (SYN, GES)

| ID | Priority | Milestone | Requirement |
| --- | --- | --- | --- |
| SYN-001 | Must | 0.0.4 | When given a text, a school hand and a seed, the package shall synthesise the same ink for the same inputs. |
| SYN-002 | Should | 0.0.6 | When given a text, a style profile and a seed, the package shall synthesise ink in that style through the graphometry fit of the engine. |
| SYN-003 | Must | 0.0.4 | The package shall provide one `SchoolHand` type per hand of the cursive engine, mapped to the engine name of that hand. |
| SYN-004 | Must | 0.0.4 | When the text is longer than one line, the package shall wrap it into lines of at most `linewidth` characters, keeping newlines, and write line `i` with the seed `seed + i`. |
| SYN-005 | Must | 0.0.4 | The package shall return an `Ink` of the InkML profile v1 with the text as truth, a truth span for every letter and the strokes in the hand's stroke order. |
| SYN-006 | Must | 0.0.4 | The package shall give the same ink as the `synthesize` example of the C interface built from the same commit, on the synthetic parity texts. |
| SYN-007 | Must | 0.0.4 | If the engine library predates synthesis, then `synthesize` shall throw an error saying so, and recognition shall keep working. |
| SYN-008 | Won't | 0.0.4 | Synthesis will not need a model file or network access. |
| GES-001 | Must | 0.0.5 | When `compare(ink, hand; text)` is called with a school hand, the package shall return a per-letter report of stroke count, order and direction, pen lifts, proportions, slant and shape, with findings and severities. |
| GES-002 | Must | 0.0.5 | When `compare` is given a text, the package shall align it to the ink with the shared text alignment of the engine and its text model. |
| GES-003 | Must | 0.0.5 | When `compare` is given no text, the package shall use the truth annotation and truth spans of the ink, without a model. |
| GES-004 | Must | 0.0.5 | If the evidence for a letter is insufficient, then the package shall report it withheld with its status, without measurements or findings. |
| GES-005 | Must | 0.0.5 | The package shall give the same report as the `gesture` example of the recognition repository built from the same commit, on its controlled perturbations and the synthetic parity fixtures. |
| GES-006 | Must | 0.0.5 | If the engine library predates gesture comparison, then `compare` shall throw an error saying so, and recognition and synthesis shall keep working. |

## Graphometry (GRA)

| ID | Priority | Milestone | Requirement |
| --- | --- | --- | --- |
| GRA-001 | Must | 0.0.6 | When `profile(samples; texts)` is called, the package shall align each line to its text with the engine's text model and return a `StyleProfile` in the `inkcommons-style-profile` version 1 format, built by the graphometry crate of the engine. |
| GRA-002 | Must | 0.0.6 | The package shall read and write style profiles and validate them against the schema `style-profile.v1.json`. |
| GRA-003 | Must | 0.0.6 | When writing a style profile, the package shall create the file with mode `600`. |
| GRA-004 | Must | 0.0.6 | If the target path of a style profile is inside a git work tree and `force` is not `true`, then the package shall refuse to write it. |
| GRA-005 | Must | 0.0.6 | If a population profile pools fewer than five writers, then the package shall mark it as not publishable and refuse to write it. |
| GRA-006 | Must | 0.0.6 | The documentation, examples and tests shall use synthetic writers only, and the documentation shall include a privacy page. |
| GRA-007 | Won't | 0.0.6 | The package will not upload profiles or samples anywhere. |
| GRA-008 | Must | 0.0.6 | When `population(profiles)` is called with individual profiles, the package shall return a `PopulationProfile` pooled by the engine, with its exported form only from five writers. |
| GRA-009 | Must | 0.0.6 | When `compare(p, pop)` is called, the package shall return a z-score per measure and, for a population built in the session, a percentile. |
| GRA-010 | Must | 0.0.6 | The package shall give the same profiles, populations, comparisons and profile synthesis as the `style` example of the engine on synthetic writers. |
| GRA-011 | Must | 0.0.6 | If the engine library predates style profiles, then `profile` and `population` shall throw an error saying so. |
| GRA-012 | Must | 0.0.6 | When writing a population, the package shall write only its exported form, never the pooled profile or the member profiles. |

## Engine delivery (ENG)

| ID | Priority | Milestone | Requirement |
| --- | --- | --- | --- |
| ENG-001 | Must | 0.0.7 | When the engine library has a release, the package shall consume it as lazy artifacts with SHA-256 checksums for Linux x86_64 and aarch64, macOS x86_64 and aarch64 and Windows x86_64 ([ADR 0001](adr/0001-native-engine-delivery.md)). |
| ENG-002 | Won't | 0.0.3 | The package will not depend on a JLL package for the engine. |
| ENG-003 | Must | 0.0.3 | CI shall build the engine library and its reference examples from a pinned commit of the recognition repository (the commit of the released artifacts once there is a release) and run the parity and engine tests with it. |
| ENG-004 | Must | 0.0.7 | CI shall download and load the engine library artifact on each of its five platforms. |

## Rich display (DIS)

| ID | Priority | Milestone | Requirement |
| --- | --- | --- | --- |
| DIS-001 | Must | 0.0.7 | Where an ink has at least one point, the package shall show it through Julia's MIME display system as `image/svg+xml` and `text/html`, written without any added dependency. |
| DIS-002 | Must | 0.0.7 | If an ink has no point, then the package shall report it as not `showable` as `image/svg+xml` or `text/html`. |
| DIS-003 | Must | 0.0.7 | The package shall show an ink as `text/plain` on one short line: its stroke count, point count and truth. |
| DIS-004 | Must | 0.0.7 | When `render(ink)` is called, the package shall fit the ink to a view box with a margin, with `y` pointing down, and draw it in `currentColor` unless a background or a colour is given. |
| DIS-005 | Must | 0.0.7 | Where the strokes carry pressure and `pressure` is `true`, the package shall draw each stroke with a width that grows with the pressure. |
| DIS-006 | Must | 0.0.7 | When `render` is given a `ruling`, the package shall draw the paper of that name of the capture protocol (`:none`, `:baseline`, `:lines`, `:grid` or `:seyes`) behind the ink, on its estimated baseline. |
| DIS-007 | Must | 0.0.7 | When a rendering is written to a `.svg` or `.html` path, the package shall write a standalone SVG document or a complete HTML page. |
| DIS-008 | Should | 0.0.7 | When `render` is called with `animate = true`, the package shall return self-contained HTML that replays the strokes with the timing of the T channel, with a replay control, a speed factor and pauses capped at `maxpause`, without script or network resource. |
| DIS-009 | Should | 0.0.7 | When `render(ink, r::Recognition)` is called, the package shall draw the ink with a box and the recognised text over each linked word, or over the whole reading. |
| DIS-010 | Should | 0.0.7 | When `render(ink, report::GestureReport)` is called, the package shall highlight the letters with findings by severity and add a legend of their finding kinds. |
| DIS-011 | Could | 0.0.7 | When `sidebyside(inks...)` is called, the package shall draw the inks in a row at the same scale, aligned on their baselines. |
| DIS-012 | Could | 0.0.7 | When `render(p::StyleProfile)` is called, the package shall draw the mean shape of each letter as small multiples. |
| DIS-013 | Must | 0.0.7 | The documentation and tests of the display shall use synthetic ink only. |
| DIS-014 | Won't | 0.0.7 | The display will not load scripts, styles or fonts from the network. |
| DIS-015 | Should | Unreleased | Where ColorTypes.jl is loaded, `render` shall accept any `Colorant` as `color` or `background`, with no dependency of the package on it. |
| DIS-016 | Could | Unreleased | When `render(ink, result)` is given `boxcolor`, `minorcolor` or `majorcolor`, the package shall draw the boxes, labels and finding highlights of the result in those colours instead of the Okabe-Ito defaults. |
