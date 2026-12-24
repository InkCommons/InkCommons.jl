# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# Write the expected outputs of the recognition parity tests with the Rust
# command line of inkcommons-recognition, built at the commit of the C
# interface library under test:
#
#     julia --project=. scripts/recognition_parity.jl path/to/inkrec
#
# The published models are downloaded to the package scratch space first.

using InkCommons

include(joinpath(dirname(@__DIR__), "test", "recognition_cases.jl"))

const FIXTURES = joinpath(dirname(@__DIR__), "test", "fixtures")
const EXPECTED = joinpath(FIXTURES, "recognition", "expected")

function command(inkrec, case, text_dir, math_dir)
    fixture = joinpath(FIXTURES, case.fixture)
    if case.kind === :text
        lm = joinpath(text_dir, "lm", "$(case.language)-4.lm")
        return `$inkrec recognize $(joinpath(text_dir, "model.safetensors")) $fixture $(case.language) --lm $lm 0.35 1.5 1.0 $(case.flags)`
    end
    math = joinpath(math_dir, "math")
    id = InkCommons.MATH_MODEL_ID
    prior = joinpath(math, "latex-prior.tsv")
    flags = filter(!=("--no-prior"), case.flags)
    with_prior = "--no-prior" in case.flags ? String[] : ["--prior", prior, "0.25"]
    return `$inkrec math-read $math $math $fixture --candidates 5 $with_prior --model $(id.id) $(id.version) $flags`
end

function main(inkrec)
    text_dir = download_models(TEXT_MODEL)
    math_dir = download_models(MATH_MODEL)
    mkpath(EXPECTED)
    for case in RECOGNITION_CASES
        out = read(command(inkrec, case, text_dir, math_dir), String)
        path = joinpath(EXPECTED, case.name * (case.kind === :text ? ".tsv" : ".json"))
        write(path, out)
        println(path)
    end
end

length(ARGS) == 1 || error("usage: julia --project=. scripts/recognition_parity.jl INKREC")
main(only(ARGS))
