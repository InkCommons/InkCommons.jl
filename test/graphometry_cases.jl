# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# Parity cases of the style profile tests. Every writer is synthetic: the
# lines of a writer are written by the cursive engine with one school hand
# and one seed per line, so no real handwriting is involved. The expected
# results in test/fixtures/graphometry come from the `style` example of
# crates/capi, the native reference, through `just parity-graphometry`.

"""The month of every profile and population of the parity cases."""
const GRAPHOMETRY_CREATED = "2026-12"

"""The text of each line of a synthetic writer (at least 5 lines, so that
every per-line measure has enough samples)."""
const GRAPHOMETRY_TEXTS = [
    "le chat boit du lait",
    "une maison bleue",
    "il fait beau ce matin",
    "la plume et le cahier",
    "bonjour mon ami",
    "elle lit un livre",
]

"""
The synthetic writers: a name, the engine name of a school hand and the
seed of the first line (line `i` uses `seed + i - 1`). The first five make
the population; the sixth is compared with it from outside.
"""
const GRAPHOMETRY_WRITERS = [
    (name="w1", hand="ecole", seed=100),
    (name="w2", hand="traditionnelle", seed=200),
    (name="w3", hand="anglaise-1900", seed=300),
    (name="w4", hand="eduscol-2013-a", seed=400),
    (name="w5", hand="connected", seed=500),
    (name="w6", hand="everyday", seed=600),
]

"""The writers pooled into the population of the parity cases."""
const GRAPHOMETRY_MEMBERS = GRAPHOMETRY_WRITERS[1:5]

"""The writers compared with the population, in order."""
const GRAPHOMETRY_COMPARED = ["w6", "w1"]

"""Text and seed of the lines written in a profile's style."""
const GRAPHOMETRY_SYNTHESIS = (text="bonjour", seed=3)

"""The InkML documents of a synthetic writer's lines, from the engine."""
function graphometry_lines(writer)
    return map(enumerate(GRAPHOMETRY_TEXTS)) do (i, text)
        req = InkCommons._synthesis_request(
            text, "hand" => writer.hand, writer.seed + i - 1, "fr", nothing, nothing
        )
        return String(InkCommons.request(NativeLibrary(), :synthesize, req)["inkml"])
    end
end

# Profile values are rounded to 4 decimals by the engine: another platform
# can move the last bits of a measurement, and so a rounded value by one
# unit of the fourth decimal, nothing else.
function profile_approx(a::Real, b::Real)
    return (a isa Bool || b isa Bool) ? a === b : isapprox(a, b; rtol=1e-9, atol=1.0001e-4)
end
function profile_approx(a::AbstractVector, b::AbstractVector)
    return length(a) == length(b) && all(map(profile_approx, a, b))
end
function profile_approx(a::AbstractDict, b::AbstractDict)
    return Set(keys(a)) == Set(keys(b)) && all(k -> profile_approx(a[k], b[k]), keys(a))
end
profile_approx(a, b) = a == b
