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

export Point, Stroke, TraceChannel, Annotation, TraceGroup, Ink
export strokes, channels, annotation
export BoundingBox, boundingbox, translate, scale, resample, normalize_xheight
export InkMLError
export pathlength, duration, speed, samplingrate, pressurerange

include("types.jl")
include("profile.jl")
include("geometry.jl")
include("inkml/read.jl")
include("inkml/write.jl")
include("metrics/statistics.jl")

end # module InkCommons
