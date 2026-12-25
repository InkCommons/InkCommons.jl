# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

@testmodule StubSynthesis begin
    using InkCommons

    const FIXTURES = joinpath(pkgdir(InkCommons), "test", "fixtures")

    """Answers `:synthesize` with a fixture document and records the requests."""
    struct StubSynthesizer <: AbstractEngine
        inkml::String
        requests::Vector{Any}
    end
    StubSynthesizer(fixture) =
        StubSynthesizer(read(joinpath(FIXTURES, fixture), String), Any[])

    function InkCommons.request(e::StubSynthesizer, call::Symbol, req::AbstractDict)
        push!(e.requests, call => req)
        return Dict{String,Any}("version" => 1, "inkml" => e.inkml, "lines" => Any[])
    end
end

@testitem "School hands carry the engine names" tags = [:unit, :synthesis] begin
    names = collect(map(enginename, SCHOOL_HANDS))
    @test length(SCHOOL_HANDS) == 10 && allunique(names)
    @test names == [
        "connected",
        "everyday",
        "anglaise",
        "ronde",
        "manuscript",
        "ecole",
        "anglaise-1900",
        "traditionnelle",
        "eduscol-2013-a",
        "eduscol-2013-b",
    ]
    @test all(h -> h isa SchoolHand && schoolhand(enginename(h)) === h, SCHOOL_HANDS)
    @test schoolhand("ecole") === Ecole()
    @test enginename(Ecriture2013A()) == "eduscol-2013-a"
    @test sprint(show, Anglaise1900()) == "Anglaise1900()"
    @test_throws ArgumentError schoolhand("Ecole")
end

@testitem "Synthesis requests follow the C interface" tags = [:unit, :synthesis] setup = [
    StubSynthesis
] begin
    e = StubSynthesis.StubSynthesizer("connected-ete.inkml")
    ink = synthesize("été", Connected(); seed=7, engine=e)
    @test ink == read(joinpath(StubSynthesis.FIXTURES, "connected-ete.inkml"), Ink)
    call, req = only(e.requests)
    @test call === :synthesize
    @test req == Dict{String,Any}(
        "version" => 1,
        "text" => "été",
        "hand" => "connected",
        "seed" => 7,
        "language" => "fr",
    )
    synthesize(
        SubString("abc", 1),
        Ecriture2013B();
        seed=1,
        language="en",
        linewidth=30,
        linespacing=5,
        engine=e,
    )
    req = last(e.requests).second
    @test req["hand"] == "eduscol-2013-b" && req["text"] == "abc"
    @test req["language"] == "en"
    @test req["lineWidth"] === 30 && req["lineSpacing"] === 5.0
    @test req["seed"] isa UInt64
    @test synthesize("x", Ecole(); seed=typemax(UInt64), engine=e) isa Ink
end

@testitem "Synthesis settings are checked before the engine" tags = [:unit, :synthesis] setup = [
    StubSynthesis
] begin
    e = StubSynthesis.StubSynthesizer("connected-ete.inkml")
    @test_throws ArgumentError synthesize("a", Ecole(); seed=-1, engine=e)
    @test_throws ArgumentError synthesize("a", Ecole(); seed=1, linewidth=0, engine=e)
    @test_throws ArgumentError synthesize("a", Ecole(); seed=1, linewidth=129, engine=e)
    @test_throws UndefKeywordError synthesize("a", Ecole(); engine=e)
    @test isempty(e.requests)
    # The model-free library refuses calls that need a model.
    @test_throws ArgumentError InkCommons.request(
        NativeLibrary(), :text, Dict{String,Any}()
    )
end

@testitem "An older library reports that it predates synthesis" tags = [:unit, :synthesis] begin
    old = InkCommons.Library(ntuple(i -> i == 2 ? "old.so" : C_NULL, 12)...)
    err = try
        InkCommons._function(old, :synthesize)
    catch e
        e
    end
    @test err isa ErrorException && occursin("predates synthesis", err.msg)
end

@testitem "Truth spans of the profile" tags = [:unit, :synthesis] begin
    fixtures = joinpath(pkgdir(InkCommons), "test", "fixtures")
    ink = read(joinpath(fixtures, "connected-ete.inkml"), Ink)
    spans = truthspans(ink)
    @test [s.chars for s in spans] == [1:1, 2:2, 3:3]
    @test all(s -> s.kind === :character, spans)
    @test first(spans).ink == [StrokeRange(1, 1:84), StrokeRange(2, 1:32)]
    @test spans[2].ink == [StrokeRange(1, 85:231), StrokeRange(3, 1:45)]
    # A geometric change clears the alignment.
    @test isempty(truthspans(translate(ink, 1, 0)))
    @test isempty(truthspans(Ink([Stroke([Point(0, 0)])])))
end
