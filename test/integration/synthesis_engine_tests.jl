# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# These tests need the native engine library (INKCOMMONS_LIB), without any
# model. Without the library they are skipped.

@testmodule SynthesisCases begin
    using InkCommons

    include(joinpath(pkgdir(InkCommons), "test", "synthesis_cases.jl"))

    const FIXTURES = joinpath(pkgdir(InkCommons), "test", "fixtures")

    available() = engine_available()

    function skipped(what)
        @info "No engine library (INKCOMMONS_LIB): skipping $what"
        return nothing
    end

    expected(case) = read(joinpath(FIXTURES, "synthesis", case.name * ".inkml"), Ink)

    function synthesized(case)
        return synthesize(
            case.text,
            schoolhand(case.hand);
            seed=case.seed,
            language=case.language,
            linewidth=case.linewidth,
        )
    end
end

@testitem "Synthesis equals the native reference" tags = [
    :integration, :engine, :parity, :synthesis
] setup = [SynthesisCases] begin
    if !SynthesisCases.available()
        SynthesisCases.skipped("synthesis parity")
        @test_skip false
    else
        for case in SynthesisCases.SYNTHESIS_CASES
            d = SynthesisCases.ink_difference(
                SynthesisCases.synthesized(case), SynthesisCases.expected(case)
            )
            d === nothing || @error "Synthesis case $(case.name): $d"
            @test d === nothing
        end
        # The samples of the recognition tests are engine exports too.
        fixtures = SynthesisCases.FIXTURES
        for (text, hand, language, file) in (
            ("été", Connected(), "fr", "connected-ete.inkml"),
            ("bonjour", Ecole(), "fr", "recognition/ecole-bonjour.inkml"),
            ("Hello world", Everyday(), "en", "recognition/everyday-hello-world.inkml"),
        )
            @test synthesize(text, hand; seed=7, language) ==
                read(joinpath(fixtures, file), Ink)
        end
    end
end

@testitem "Synthesis is deterministic per seed" tags = [:integration, :engine, :synthesis] setup = [
    SynthesisCases
] begin
    if !SynthesisCases.available()
        SynthesisCases.skipped("synthesis determinism")
        @test_skip false
    else
        for hand in SCHOOL_HANDS
            a = synthesize("Les lettres", hand; seed=5)
            @test a == synthesize("Les lettres", hand; seed=5)
            @test a != synthesize("Les lettres", hand; seed=6)
            @test annotation(a, "hand") == enginename(hand)
            @test annotation(a, "seed") == "5"
        end
    end
end

@testitem "Long texts are wrapped into lines" tags = [:integration, :engine, :synthesis] setup = [
    SynthesisCases
] begin
    if !SynthesisCases.available()
        SynthesisCases.skipped("synthesis of long texts")
        @test_skip false
    else
        text = repeat("Le vent se lève, il faut tenter de vivre. ", 12)
        @test length(text) > InkCommons.ENGINE_LINE_LIMIT
        ink = synthesize(text, Traditionnelle(); seed=3)
        lines = split(annotation(ink, "truth"), '\n')
        @test length(lines) > 1 && all(l -> length(l) <= 60, lines)
        @test join(lines, ' ') == rstrip(text)
        # Every letter has its ink; spaces and line ends have none.
        truth = collect(annotation(ink, "truth"))
        spans = truthspans(ink)
        @test sort!(reduce(vcat, [collect(s.chars) for s in spans])) == findall(!isspace, truth)
        for s in spans, r in s.ink
            @test r.points ⊆ eachindex(strokes(ink)[r.stroke])
        end
        # Later lines are written lower and later.
        tops = [minimum(p.y for p in strokes(ink)[first(s.ink).stroke]) for s in spans]
        @test last(tops) > first(tops)
        @test first(last(strokes(ink))).t > last(first(strokes(ink))).t
        # A word longer than a line stays whole up to the engine limit,
        # where it is cut.
        word = synthesize("le " * repeat("a", 150), Ecole(); seed=1, linewidth=50)
        @test split(annotation(word, "truth"), '\n') ==
            ["le", repeat("a", 128), repeat("a", 22)]
    end
end

@testitem "Synthesized ink is written as profile v1" tags = [
    :integration, :engine, :synthesis
] setup = [SynthesisCases] begin
    if !SynthesisCases.available()
        SynthesisCases.skipped("synthesis output")
        @test_skip false
    else
        ink = synthesize("Le cahier\nde Paul", Ecole(); seed=9)
        path = joinpath(mktempdir(), "cahier.inkml")
        write(path, ink)
        back = read(path, Ink)
        @test back == ink
        @test truthspans(back) == truthspans(ink) && !isempty(truthspans(ink))
        @test annotation(back, "truth") == "Le cahier\nde Paul"
        @test annotation(back, "language") == "fr"
        @test occursin("\"version\":1", annotation(back, "inkcommons-profile"))
        # The engine refuses what it cannot write.
        @test_throws EngineError synthesize("☃", Ecole(); seed=1)
        @test_throws EngineError synthesize("a", Ecole(); seed=1, linespacing=0.5)
    end
end
