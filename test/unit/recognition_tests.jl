# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

@testmodule StubEngines begin
    using InkCommons
    const JSON = InkCommons.JSON

    const FIXTURES = joinpath(pkgdir(InkCommons), "test", "fixtures", "recognition")

    # Replies of the C interface: the result examples of the recognition
    # repository (schema/examples), with zero-based stroke indices.
    text_reply() =
        JSON.parse(read(joinpath(FIXTURES, "recognition-result.fr.json"), String))
    function no_candidates()
        reply = text_reply()
        reply["candidates"] = Any[]
        return reply
    end
    math_reply() = JSON.parse(read(joinpath(FIXTURES, "math-result.v1.json"), String))

    """Answers every call with a canned reply and records the requests."""
    struct StubEngine <: AbstractEngine
        replies::Dict{Symbol,Any}
        requests::Vector{Pair{Symbol,Any}}
    end
    StubEngine(replies...) = StubEngine(Dict{Symbol,Any}(replies...), Pair{Symbol,Any}[])

    function InkCommons.request(e::StubEngine, call::Symbol, req::AbstractDict)
        push!(e.requests, call => req)
        return e.replies[call]
    end

    line(n, x0) = Stroke([Point(x0 + i, 0.0) for i in 0:(n - 1)])

    # Strokes with enough samples for the stroke links of the examples.
    function page_ink(n=6)
        return Ink([
            line(12, 0.0),
            line(14, 20.0),
            line(9, 40.0),
            (line(4, 20.0i) for i in 3:(n - 1))...,
        ])
    end
end

@testitem "Content kinds dispatch" tags = [:unit, :recognition] setup = [StubEngines] begin
    @test Auto() isa ContentKind
    @test TextContent() isa ContentKind && MathContent() isa ContentKind
    e = StubEngines.StubEngine(:text => StubEngines.text_reply())
    ink = StubEngines.page_ink()
    r = recognize(ink, TextContent(); engine=e)
    @test r isa Recognition{TextContent}
    @test only(e.requests).first === :text
    page = Dict{String,Any}(
        "lines" => Any[], "drawings" => Any[], "math" => Any[], "unresolved" => Any[0, 1]
    )
    e = StubEngines.StubEngine(:page => page)
    @test recognize(ink; engine=e) isa Recognition{Auto}
    @test only(e.requests).first === :page
end

@testitem "Text results use one-based stroke links" tags = [:unit, :recognition] setup = [
    StubEngines
] begin
    e = StubEngines.StubEngine(:text => StubEngines.text_reply())
    r = recognize(
        StubEngines.page_ink(), TextContent(); engine=e, language="fr", candidates=2
    )
    @test r.strokes == 1:6
    @test r.model == ModelId("example/cursive", "1.2.0")
    @test r.language == "fr-FR"
    c = best(r)
    @test c.text == "été" && c.score == 0.91
    word = first(c.spans)
    @test word.kind === :word && word.chars == 1:3
    @test first(word.ink) == StrokeRange(1, 1:12)
    @test c.spans[2] ==
        TextSpan(:character, 1:1, [StrokeRange(1, 1:4), StrokeRange(2, 1:2)])
    @test candidates(r) == r.candidates
    req = only(e.requests).second
    @test req["version"] == 1 && req["language"] == "fr" && req["maxCandidates"] == 2
    @test req["ink"]["flat"]["offsets"] == [0, 12, 26, 35, 39, 43, 47]
    @test !haskey(req["ink"]["flat"], "t")
    @test occursin("été", sprint(show, r))
end

@testitem "Text keywords map to the request" tags = [:unit, :recognition] setup = [
    StubEngines
] begin
    e = StubEngines.StubEngine(:text => StubEngines.text_reply())
    ink = StubEngines.page_ink()
    recognize(
        ink,
        TextContent();
        engine=e,
        markorder=:split,
        output=:inline_math,
        beamwidth=8,
        lmorder=3,
        lmweight=0.5,
        wordbonus=1.0,
        charbonus=0.5,
    )
    req = only(e.requests).second
    @test req["markOrder"] == "split" && req["outputType"] == "inline-math"
    @test (req["beamWidth"], req["lmOrder"], req["lmWeight"]) == (8, 3, 0.5)
    @test (req["wordBonus"], req["charBonus"]) == (1.0, 0.5)
    @test !haskey(req, "greedy") && !haskey(req, "language")
    @test_throws ArgumentError recognize(ink, TextContent(); engine=e, markorder=:late)
    @test_throws ArgumentError recognize(ink, TextContent(); engine=e, output=:prose)
    @test_throws ArgumentError recognize(ink, TextContent(); engine=e, prior=false)
    @test_throws ArgumentError recognize(ink, MathContent(); engine=e, language="fr")
end

@testitem "Time and pressure reach the engine" tags = [:unit, :recognition] setup = [
    StubEngines
] begin
    e = StubEngines.StubEngine(:text => StubEngines.no_candidates())
    ink = Ink([
        Stroke([
            Point(0.0, 0.0; t=0.0, pressure=0.5), Point(1.0, 0.0; t=10.0, pressure=0.7)
        ]),
    ])
    recognize(ink, TextContent(); engine=e)
    flat = only(e.requests).second["ink"]["flat"]
    @test flat["t"] == [0.0, 10.0] && flat["pressure"] == [0.5, 0.7]
end

@testitem "Maths results" tags = [:unit, :recognition] setup = [StubEngines] begin
    e = StubEngines.StubEngine(:math => StubEngines.math_reply())
    r = recognize(
        StubEngines.page_ink(), MathContent(); engine=e, candidates=3, prior=false
    )
    @test r isa Recognition{MathContent}
    @test r.vocabulary == "inkcommons-math/1"
    @test r.model == ModelId("inkcommons/math-structural", "0.1.0")
    c = best(r)
    @test c.latex == "x ^ { 2 } + 1"
    @test c.symbols[1].label == "x" && c.symbols[1].ink == [StrokeRange(1, 1:14)]
    @test c.symbols[1].alternatives == ["\\times" => 0.03]
    @test c.relations[1] == MathRelation(1, 2, :superscript)
    @test c.relations[2].relation === :right
    @test startswith(c.mathml, "<math")
    req = only(e.requests).second
    @test req["maxCandidates"] == 3 && req["prior"] === false
end

@testitem "Auto reads each region and keeps the rest marked" tags = [:unit, :recognition] setup = [
    StubEngines
] begin
    page = Dict{String,Any}(
        "lines" => Any[Dict{String,Any}("strokes" => Any[0, 1, 2, 3], "words" => Any[])],
        "drawings" => Any[Any[10]],
        "math" => Any[Any[5, 7, 6, 4, 8, 9]],
        "unresolved" => Any[11],
        "overflow" => false,
    )
    e = StubEngines.StubEngine(
        :page => page, :text => StubEngines.text_reply(), :math => StubEngines.math_reply()
    )
    ink = StubEngines.page_ink(12)
    r = recognize(ink; engine=e, language="fr", prior=false, candidates=2)
    @test [c for (c, _) in e.requests] == [:page, :text, :math]
    text, math = regions(r)
    @test text isa Recognition{TextContent} && math isa Recognition{MathContent}
    @test text.strokes == [1, 2, 3, 4] && math.strokes == [6, 8, 7, 5, 9, 10]
    # Region-local stroke 1 of the formula is stroke 8 of the page.
    @test best(math).symbols[2].ink[1].stroke == 8
    @test drawings(r) == [[11]] && unresolved(r) == [12]
    @test r.candidates == Nothing[] && best(r) === nothing
    # Each region gets its own subset of the ink and its own keywords.
    @test e.requests[2].second["ink"]["flat"]["offsets"] == [0, 12, 26, 35, 39]
    @test e.requests[2].second["language"] == "fr"
    @test e.requests[3].second["prior"] === false &&
        !haskey(e.requests[3].second, "language")
    @test occursin("2 regions", sprint(show, r))
end

@testitem "No engine library" tags = [:unit, :recognition] begin
    # Without INKCOMMONS_LIB, a platform without a prebuilt library has no
    # engine; the error names the variable.
    err = try
        InkCommons._no_library()
    catch e
        e
    end
    @test err isa ErrorException && occursin("INKCOMMONS_LIB", err.msg)
    if InkCommons._artifact_meta() === nothing
        withenv("INKCOMMONS_LIB" => nothing) do
            @test !engine_available()
            @test_throws ErrorException Engine(;
                text=Dict("weights" => "model.safetensors")
            )
            @test_throws ErrorException InkCommons.library()
        end
    end
    missing_file = joinpath(mktempdir(), "libinkcommons.so")
    withenv("INKCOMMONS_LIB" => missing_file) do
        @test !engine_available()
        @test_throws ErrorException InkCommons.library()
    end
    @test sprint(showerror, EngineError(2, "bad")) == "EngineError (status 2): bad"
end

@testitem "Model downloads check every checksum" tags = [:unit, :recognition] begin
    sha256 = InkCommons.SHA.sha256
    hub = mktempdir()
    files = ["a.txt" => "first", "lm/b.txt" => "second"]
    for (name, text) in files
        path = joinpath(hub, "owner", "repo", "resolve", "abc", name)
        mkpath(dirname(path))
        write(path, text)
    end
    sums = [name => bytes2hex(sha256(text)) for (name, text) in files]
    bundle = ModelBundle("test", "owner/repo", "abc", sums)
    url = "file://" * replace(hub, '\\' => '/')
    target = mktempdir()
    @test download_models(bundle; directory=target, hub=url) == target
    @test read(joinpath(target, "lm", "b.txt"), String) == "second"
    # Files already there with the right checksum are not fetched again.
    @test download_models(bundle; directory=target, hub="file:///nowhere") == target
    # A wrong checksum is refused and not kept.
    bad = ModelBundle("test", "owner/repo", "abc", ["a.txt" => "0"^64])
    other = mktempdir()
    @test_throws ErrorException download_models(bad; directory=other, hub=url)
    @test !isfile(joinpath(other, "a.txt")) && !isfile(joinpath(other, "a.txt.partial"))
    @test TEXT_MODEL.revision == "de5948a364cc02f1810d943100232207c6586239"
    @test MATH_MODEL.revision == "ca8fee679ac83ccc5a423c1ca71deb6fe8e00404"
    @test all(length(s) == 64 for (_, s) in [TEXT_MODEL.files; MATH_MODEL.files])
end
