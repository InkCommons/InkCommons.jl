# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

"""
    InkCommons

Julia entry point to the InkCommons ink and gesture tools.

The pure-Julia core holds the ink types, the InkML reader and writer for the
InkCommons profile v1, geometric operations and metrics. It has no binary
dependency. Recognition, synthesis, gesture comparison and style profiles
(graphometry) run in the native engine library, downloaded on first use
as a lazy artifact, or loaded from `INKCOMMONS_LIB` when it is set.
"""
module InkCommons

using JSON: JSON
using XML: XML
using Printf: Printf
using Downloads: Downloads
using Libdl: Libdl
using SHA: SHA
using Scratch: Scratch
using Artifacts: Artifacts, @artifact_str
# Loaded so that the lazy artifact of the engine library can be downloaded.
using LazyArtifacts: LazyArtifacts

export Point, Stroke, TraceChannel, Annotation, TraceGroup, Ink
export strokes, channels, annotation
export BoundingBox, boundingbox, translate, scale, resample, normalize_xheight
export InkMLError
export pathlength, duration, speed, samplingrate, pressurerange, xheight, baseline
export slant, deslant
export TextVariant, Strict, Lenient, Separator, normalize_text
export ErrorRates, errorrates, cer, wer, Transcripts, ScoreReport
export ContentKind, Auto, TextContent, MathContent, recognize
export Recognition, StrokeRange, TextSpan, TextCandidate, MathSymbol, MathRelation
export MathCandidate, ModelId, candidates, best, regions, drawings, unresolved
export AbstractEngine, Engine, EngineError, default_engine, engine_available
export ModelBundle, TEXT_MODEL, MATH_MODEL, download_models
export SchoolHand, SCHOOL_HANDS, schoolhand, enginename
export Connected, Everyday, Anglaise, Ronde, Manuscript
export Ecole, Anglaise1900, Traditionnelle, Ecriture2013A, Ecriture2013B
export synthesize, truthspans, NativeLibrary
export compare, GestureReport, LetterReport, StrokeMatch, GestureFinding, GestureSettings
export letters, findings, abstentions
export GESTURE_STATUSES, FINDING_KINDS
export StyleProfile, PopulationProfile, MeasureComparison, profile, population
export measures, joins, nwriters
export Rendering, render, sidebyside

include("types.jl")
include("profile.jl")
include("geometry.jl")
include("inkml/read.jl")
include("inkml/write.jl")
include("metrics/statistics.jl")
include("metrics/errorrates.jl")
include("metrics/xheight.jl")
include("metrics/slant.jl")
include("recognition/types.jl")
include("recognition/engine.jl")
include("recognition/models.jl")
include("recognition/recognize.jl")
include("synthesis/hands.jl")
include("synthesis/synthesize.jl")
include("gesture/settings.jl")
include("gesture/report.jl")
include("gesture/compare.jl")
include("graphometry/schema.jl")
include("graphometry/profiles.jl")
include("display/render.jl")
include("display/results.jl")

end # module InkCommons
