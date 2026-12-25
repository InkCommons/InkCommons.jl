# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# Write the expected documents of the synthesis parity tests with the
# native reference of the C interface, the `synthesize` example of
# crates/capi built at the commit of the library under test:
#
#     cargo build --release -p inkcommons-capi --example synthesize
#     julia --project=. scripts/synthesis_parity.jl path/to/synthesize

include(joinpath(dirname(@__DIR__), "test", "synthesis_cases.jl"))

const EXPECTED = joinpath(dirname(@__DIR__), "test", "fixtures", "synthesis")

function command(example, case)
    args = [case.text, case.hand, string(case.seed), case.language]
    case.linewidth === nothing || push!(args, string(case.linewidth))
    return `$example $args`
end

function main(example)
    mkpath(EXPECTED)
    for case in SYNTHESIS_CASES
        path = joinpath(EXPECTED, case.name * ".inkml")
        write(path, read(command(example, case), String))
        println(path)
    end
end

length(ARGS) == 1 ||
    error("usage: julia --project=. scripts/synthesis_parity.jl SYNTHESIZE_EXAMPLE")
main(only(ARGS))
