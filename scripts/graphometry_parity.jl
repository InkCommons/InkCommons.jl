# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# Write the expected results of the style profile parity tests with the
# `style` example of crates/capi, built at the commit of the C interface
# library under test, from the lines of the synthetic writers of
# test/graphometry_cases.jl (written by that library):
#
#     cargo build --release -p inkcommons-capi --example style
#     INKCOMMONS_LIB=path/to/libinkcommons.so \
#         julia --project=. scripts/graphometry_parity.jl path/to/style
#
# The published text model is downloaded to the package scratch space first.

using InkCommons
const JSON = InkCommons.JSON

include(joinpath(dirname(@__DIR__), "test", "graphometry_cases.jl"))

const EXPECTED = joinpath(dirname(@__DIR__), "test", "fixtures", "graphometry")

function main(style)
    model_dir = download_models(TEXT_MODEL)
    mkpath(EXPECTED)
    mktempdir() do dir
        bare = Dict{String,String}()
        for w in GRAPHOMETRY_WRITERS
            files = map(enumerate(graphometry_lines(w))) do (i, inkml)
                path = joinpath(dir, "$(w.name)-$i.inkml")
                write(path, inkml)
                return path
            end
            reply = read(`$style profile $model_dir $GRAPHOMETRY_CREATED $files`, String)
            path = joinpath(EXPECTED, w.name * ".json")
            write(path, reply)
            println(path)
            bare[w.name] = joinpath(dir, w.name * ".profile.json")
            write(bare[w.name], JSON.json(JSON.parse(reply)["profile"]))
        end
        members = [bare[w.name] for w in GRAPHOMETRY_MEMBERS]
        others = [bare[name] for name in GRAPHOMETRY_COMPARED]
        cmd = `$style population $GRAPHOMETRY_CREATED $members --compare $others`
        reply = read(cmd, String)
        path = joinpath(EXPECTED, "population.json")
        write(path, reply)
        println(path)
        pooled = joinpath(dir, "population.profile.json")
        write(pooled, JSON.json(JSON.parse(reply)["population"]))
        (; text, seed) = GRAPHOMETRY_SYNTHESIS
        for (name, profile) in (("w1", bare["w1"]), ("population", pooled))
            path = joinpath(EXPECTED, "synthesis-$name.inkml")
            write(path, read(`$style synthesize $profile $seed $text`, String))
            println(path)
        end
    end
end

length(ARGS) == 1 ||
    error("usage: julia --project=. scripts/graphometry_parity.jl STYLE_EXAMPLE")
main(ARGS...)
