# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

"""
    InkCommons

Julia entry point to the InkCommons ink and gesture tools.

The pure-Julia core holds the ink types, the InkML reader and writer for the
InkCommons profile v1, and geometric operations. It has no binary
dependency. See the documentation for the roadmap of later phases
(metrics, recognition, synthesis, gesture comparison and graphometry).
"""
module InkCommons

using JSON: JSON
using XML: XML
using Printf: Printf

export Point, Stroke, TraceChannel, Annotation, TraceGroup, Ink
export strokes, channels, annotation
export BoundingBox, boundingbox, translate, scale, resample, normalize_xheight
export InkMLError
export pathlength, duration, speed, samplingrate, pressurerange, xheight, baseline
export slant, deslant
export TextVariant, Strict, Lenient, Separator, normalize_text
export ErrorRates, errorrates, cer, wer, Transcripts, ScoreReport

include("types.jl")
include("profile.jl")
include("geometry.jl")
include("inkml/read.jl")
include("inkml/write.jl")
include("metrics/statistics.jl")
include("metrics/errorrates.jl")
include("metrics/xheight.jl")
include("metrics/slant.jl")

end # module InkCommons
