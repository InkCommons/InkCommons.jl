# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# These tests need the native engine library (INKCOMMONS_LIB) and download
# the published models on first use. Without the library they are skipped.

@testmodule EngineCases begin
    using InkCommons
    const JSON = InkCommons.JSON
    using InkCommons.Printf: @sprintf

    include(joinpath(pkgdir(InkCommons), "test", "recognition_cases.jl"))

    const FIXTURES = joinpath(pkgdir(InkCommons), "test", "fixtures")
    const EXPECTED = joinpath(FIXTURES, "recognition", "expected")

    available() = engine_available()

    function skipped(what)
        @info "No engine library (INKCOMMONS_LIB): skipping $what"
        return nothing
    end

    fixture(case) = read(joinpath(FIXTURES, case.fixture), Ink)
    expected(case, ext) =
        replace(read(joinpath(EXPECTED, case.name * ext), String), "\r\n" => "\n")

    # The candidate lines of `inkrec recognize`: score with four decimals, text.
    cli_lines(r) = [@sprintf("%.4f\t%s", c.score, c.text) for c in candidates(r)]
end

@testitem "Text readings equal the Rust command line" tags = [
    :integration, :engine, :parity
] setup = [EngineCases] begin
    if !EngineCases.available()
        EngineCases.skipped("text parity")
        @test_skip false
    else
        for case in filter(c -> c.kind === :text, EngineCases.RECOGNITION_CASES)
            ink = EngineCases.fixture(case)
            r = recognize(
                ink, TextContent(); language=case.language, candidates=4, case.keywords...
            )
            lines = split(chomp(EngineCases.expected(case, ".tsv")), '\n')
            @test startswith(first(lines), "order\t")
            @test EngineCases.cli_lines(r) == lines[2:end]
            @test r.language == case.language
            # Every stroke link stays inside the ink.
            for c in candidates(r), s in c.spans, l in s.ink
                @test l.points ⊆ eachindex(strokes(ink)[l.stroke])
            end
        end
    end
end

@testitem "Maths readings equal the Rust command line" tags = [
    :integration, :engine, :parity
] setup = [EngineCases] begin
    if !EngineCases.available()
        EngineCases.skipped("maths parity")
        @test_skip false
    else
        for case in filter(c -> c.kind === :math, EngineCases.RECOGNITION_CASES)
            ink = EngineCases.fixture(case)
            r = recognize(ink, MathContent(); case.keywords...)
            reply = EngineCases.JSON.parse(EngineCases.expected(case, ".json"))
            cli = InkCommons._math_result(reply, collect(1:length(strokes(ink))))
            @test r == cli
            @test !isempty(candidates(r))
            @test r.model == ModelId("inkcommons-math-stroke-model", "m8.16-2026-12-24")
        end
    end
end

@testitem "Auto reads a page region by region" tags = [:integration, :engine] setup = [
    EngineCases
] begin
    if !EngineCases.available()
        EngineCases.skipped("page reading")
        @test_skip false
    else
        path = joinpath(EngineCases.FIXTURES, "recognition", "page-text-math.inkml")
        ink = read(path, Ink)
        r = recognize(ink; language="en")
        @test r == recognize(ink, Auto(); language="en")
        @test length(regions(r)) == 2
        text, math = regions(r)
        @test text isa Recognition{TextContent} && math isa Recognition{MathContent}
        @test best(text).text == "Hello world"
        # Each region reads like its own strokes read alone, with stroke
        # links mapped back to the page.
        alone = recognize(Ink(strokes(ink)[math.strokes]), MathContent())
        @test [c.latex for c in candidates(alone)] == [c.latex for c in candidates(math)]
        @test [c.score for c in candidates(alone)] == [c.score for c in candidates(math)]
        local_links = [l.stroke for s in best(alone).symbols for l in s.ink]
        page_links = [l.stroke for s in best(math).symbols for l in s.ink]
        @test math.strokes[local_links] == page_links
        covered = sort(
            [
                text.strokes;
                math.strokes;
                reduce(vcat, drawings(r); init=Int[]);
                unresolved(r)
            ],
        )
        @test covered == 1:length(strokes(ink))
    end
end

@testitem "The engine refuses invalid requests" tags = [:integration, :engine] setup = [
    EngineCases
] begin
    if !EngineCases.available()
        EngineCases.skipped("engine errors")
        @test_skip false
    else
        ink = read(
            joinpath(EngineCases.FIXTURES, "recognition", "formula-power.inkml"), Ink
        )
        @test_throws EngineError recognize(ink, MathContent(); candidates=17)
        @test_throws EngineError recognize(ink, TextContent(); beamwidth=1)
        e = default_engine()
        @test e === default_engine()
        @test occursin("text, math", sprint(show, e))
        # An engine with the maths model only refuses text.
        math_only = Engine(; math=InkCommons.math_files(download_models(MATH_MODEL)))
        @test_throws EngineError recognize(ink, TextContent(); engine=math_only)
        @test best(recognize(ink, MathContent(); engine=math_only)) ==
            best(recognize(ink, MathContent()))
    end
end
