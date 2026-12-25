# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

@testitem "Recognition results are drawn over their ink" tags = [:unit, :display] setup = [
    DisplayFixtures
] begin
    using InkCommons: XML
    ink = DisplayFixtures.synthetic("ecole-la-plume")
    words = [
        TextSpan(:word, 1:2, [StrokeRange(1, 1:260), StrokeRange(2, 1:168)]),
        TextSpan(:word, 4:8, [StrokeRange(3, 1:963)]),
    ]
    r = Recognition{TextContent}([1, 2, 3], [TextCandidate("La plume", 0.9, words)])
    svg = DisplayFixtures.root(render(ink, r).svg)
    texts = [
        XML.value(only(XML.children(t))) for t in DisplayFixtures.elements(svg, "text")
    ]
    @test texts == ["La", "plume"]
    @test length(DisplayFixtures.elements(svg, "rect")) == 2

    plain = Recognition{TextContent}(
        [1, 2, 3], [TextCandidate("La plume", 0.9, TextSpan[])]
    )
    svg = DisplayFixtures.root(render(ink, plain).svg)
    @test [
        XML.value(only(XML.children(t))) for t in DisplayFixtures.elements(svg, "text")
    ] == ["La plume"]

    math = Recognition{MathContent}(
        [1],
        [MathCandidate("x^{2} < 1", "", 0.8, MathSymbol[], MathRelation[], StrokeRange[])],
    )
    label = only(
        DisplayFixtures.elements(DisplayFixtures.root(render(ink, math).svg), "text")
    )
    @test XML.value(only(XML.children(label))) == "x^{2} < 1"

    page = Recognition{Auto}(
        [1, 2, 3], Union{}[]; regions=Recognition[plain], drawings=[[3]], unresolved=Int[]
    )
    svg = DisplayFixtures.root(render(ink, page).svg)
    rects = DisplayFixtures.elements(svg, "rect")
    @test length(rects) == 2
    @test count(r -> DisplayFixtures.attr(r, "stroke-dasharray") !== nothing, rects) == 1
    @test render(ink, Recognition{TextContent}([1], TextCandidate[])).svg == render(ink).svg
end

@testitem "Gesture reports highlight the letters with findings" tags = [:unit, :display] setup = [
    DisplayFixtures, StubGesture
] begin
    using InkCommons: XML
    ink = StubGesture.ink("lit-sheared")
    report = compare(ink, Ecole(); engine=StubGesture.StubComparer("truth-lit-sheared"))
    flagged = [l for l in letters(report) if !isempty(findings(l))]
    @test !isempty(flagged)
    svg = DisplayFixtures.root(render(ink, report).svg)
    groups = DisplayFixtures.elements(svg, "g")
    highlights = filter(g -> DisplayFixtures.attr(g, "stroke-opacity") == "0.45", groups)
    @test length(highlights) == length(flagged)
    texts = [
        XML.value(only(XML.children(t))) for t in DisplayFixtures.elements(svg, "text")
    ]
    @test "major" in texts && "minor" in texts
    for l in flagged
        @test any(t -> startswith(t, "$(l.character) (letter $(l.index)): "), texts)
    end
    clean = compare(ink, Ecole(); engine=StubGesture.StubComparer("truth-connected-lit"))
    if isempty(findings(clean))
        svg = DisplayFixtures.root(render(StubGesture.ink("connected-lit"), clean).svg)
        texts = [
            XML.value(only(XML.children(t))) for t in DisplayFixtures.elements(svg, "text")
        ]
        @test "no finding" in texts
    end
end

@testitem "Style profiles show letter mean shapes" tags = [:unit, :display] setup = [
    DisplayFixtures
] begin
    using InkCommons: XML, JSON
    path = joinpath(DisplayFixtures.FIXTURES, "graphometry", "w1.json")
    p = StyleProfile(JSON.parse(read(path, String))["profile"])
    r = render(p; columns=5)
    svg = DisplayFixtures.root(r.svg)
    texts = [
        XML.value(only(XML.children(t))) for t in DisplayFixtures.elements(svg, "text")
    ]
    @test !isempty(texts) && issorted(texts)
    @test all(t -> haskey(letters(p), t), texts)
    @test_throws ArgumentError render(p; columns=0)
end

@testitem "Result colours are configurable" tags = [:unit, :display] setup = [
    DisplayFixtures, StubGesture
] begin
    using InkCommons: XML
    using Colors: @colorant_str
    ink = DisplayFixtures.synthetic("ecole-la-plume")
    r = Recognition{TextContent}([1, 2, 3], [TextCandidate("La plume", 0.9, TextSpan[])])
    attrs(svg, tag, name) = [
        DisplayFixtures.attr(e, name) for
        e in DisplayFixtures.elements(DisplayFixtures.root(svg), tag)
    ]
    @test attrs(render(ink, r).svg, "rect", "stroke") == ["#0072b2"]
    purple = render(ink, r; boxcolor=colorant"purple").svg
    @test attrs(purple, "rect", "stroke") == ["#800080"]
    @test attrs(purple, "text", "fill") == ["#800080"]
    @test render(ink, r; boxcolor=:purple).svg != render(ink, r).svg
    @test_throws ArgumentError render(ink, r; boxcolor=3)

    sheared = StubGesture.ink("lit-sheared")
    report = compare(sheared, Ecole(); engine=StubGesture.StubComparer("truth-lit-sheared"))
    @test all(f -> f.severity === :minor, last.(findings(report)))
    svg = render(sheared, report; minorcolor=:teal, majorcolor=colorant"crimson").svg
    highlights = filter(
        g -> DisplayFixtures.attr(g, "stroke-opacity") == "0.45",
        DisplayFixtures.elements(DisplayFixtures.root(svg), "g"),
    )
    @test all(g -> DisplayFixtures.attr(g, "stroke") == "teal", highlights)
    # The legend shows both swatches.
    fills = attrs(svg, "rect", "fill")
    @test "#dc143c" in fills && "teal" in fills
    @test_throws ArgumentError render(sheared, report; majorcolor=nothing)
end
