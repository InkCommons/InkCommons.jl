# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

@testmodule DisplayFixtures begin
    using InkCommons
    using Test
    const XML = InkCommons.XML

    const FIXTURES = joinpath(pkgdir(InkCommons), "test", "fixtures")
    const SNAPSHOTS = joinpath(FIXTURES, "display")

    synthetic(name) = read(joinpath(FIXTURES, "synthesis", name * ".inkml"), Ink)
    gesture(name) = read(joinpath(FIXTURES, "gesture", name * ".inkml"), Ink)

    """The element tree of an SVG or XHTML string, or an error if it is not well-formed."""
    tree(s::AbstractString) = XML.parse(s, XML.Node)

    """Every element of `node`, depth first."""
    function elements(node, acc=Any[])
        for c in XML.children(node)
            XML.nodetype(c) == XML.Element || continue
            push!(acc, c)
            elements(c, acc)
        end
        return acc
    end
    elements(node, tag::AbstractString) = filter(e -> XML.tag(e) == tag, elements(node))
    attr(e, name) = get(XML.attributes(e), name, nothing)
    root(s) = only(filter(e -> XML.nodetype(e) == XML.Element, XML.children(tree(s))))

    """
    Compare `text` with the snapshot `name` under test/fixtures/display.
    `INKCOMMONS_UPDATE_SNAPSHOTS=1` rewrites the snapshots instead.
    """
    function snapshot(name, text)
        path = joinpath(SNAPSHOTS, name)
        if get(ENV, "INKCOMMONS_UPDATE_SNAPSHOTS", "") == "1"
            mkpath(SNAPSHOTS)
            write(path, text)
        end
        return isfile(path) && read(path, String) == text
    end

    # A pen stroke with rising pressure and time, then a dot after a long
    # pause.
    function pressed()
        a = Stroke([Point(i, 0; t=100i, pressure=i / 4) for i in 0:4])
        dot = Stroke([Point(2, -2; t=10_000, pressure=0.5)])
        return Ink([a, dot])
    end
end

@testitem "Ink shows briefly as text" tags = [:unit, :display] setup = [DisplayFixtures] begin
    ink = DisplayFixtures.synthetic("ecole-la-plume")
    @test sprint(show, ink) == "Ink(3 strokes, 1291 points, \"La plume\")"
    @test repr(MIME"text/plain"(), ink) == sprint(show, ink)
    @test sprint(show, Ink(Stroke[])) == "Ink(0 strokes, 0 points)"
end

@testitem "Ink is showable as SVG and HTML only when it has points" tags = [:unit, :display] setup = [
    DisplayFixtures
] begin
    ink = DisplayFixtures.synthetic("ecole-la-plume")
    @test showable(MIME"image/svg+xml"(), ink)
    @test showable(MIME"text/html"(), ink)
    for empty in (Ink(Stroke[]), Ink([Stroke(Point[])]))
        @test !showable(MIME"image/svg+xml"(), empty)
        @test !showable(MIME"text/html"(), empty)
        @test_throws ArgumentError render(empty)
    end
    @test repr(MIME"image/svg+xml"(), ink) == render(ink).svg
    @test repr(MIME"text/html"(), ink) == render(ink).svg
end

@testitem "The SVG is well-formed and fitted to a view box" tags = [:unit, :display] setup = [
    DisplayFixtures
] begin
    using InkCommons: XML
    ink = DisplayFixtures.synthetic("ecole-la-plume")
    r = render(ink)
    svg = DisplayFixtures.root(r.svg)
    @test XML.tag(svg) == "svg"
    @test DisplayFixtures.attr(svg, "xmlns") == "http://www.w3.org/2000/svg"
    x, y, w, h = parse.(Float64, split(DisplayFixtures.attr(svg, "viewBox")))
    b = boundingbox(ink)
    # Y points down: the view box holds the ink with a margin on every side.
    @test x < b.xmin && y < b.ymin && x + w > b.xmax && y + h > b.ymax
    @test parse(Float64, DisplayFixtures.attr(svg, "width")) ≈ r.width atol = 0.05
    @test r.width / r.height ≈ w / h rtol = 1e-3
    @test r.width <= 720
    paths = DisplayFixtures.elements(svg, "path")
    @test !isempty(paths)
    group = only(DisplayFixtures.elements(svg, "g"))
    @test DisplayFixtures.attr(group, "stroke") == "currentColor"
    @test DisplayFixtures.elements(svg, "title")[1] |> XML.children |> only |> XML.value ==
        "Ink: La plume"
    @test isempty(DisplayFixtures.elements(svg, "style"))
    @test !occursin("<!--", r.svg)
    @test sprint(show, r) == "Rendering(370×149 px)"

    s = render(ink; width=300)
    @test s.width == 300 && s.height ≈ 300 * r.height / r.width
    t = render(ink; height=50)
    @test t.height == 50
    both = render(ink; width=200, height=200)
    @test (both.width, both.height) == (200.0, 200.0)
    @test_throws ArgumentError render(ink; width=0)
end

@testitem "Stroke width follows pressure" tags = [:unit, :display] setup = [DisplayFixtures] begin
    using InkCommons: XML
    w = InkCommons._pressurewidth
    @test w(1.0, 0.0, 1.0) == 0.25
    @test w(1.0, 1.0, 1.0) == 1.75
    @test w(2.0, 0.5, 1.0) == 2.0
    @test w(1.0, 3.0, 1.0) == 1.75
    @test w(1.0, 0.5, 0.0) == 1.0
    @test issorted([w(1.0, p, 1.0) for p in 0:0.1:1])

    ink = DisplayFixtures.pressed()
    svg = DisplayFixtures.root(render(ink).svg)
    widths = [
        parse(Float64, something(DisplayFixtures.attr(p, "stroke-width"), "NaN")) for
        p in DisplayFixtures.elements(svg, "path")
    ]
    # Four segments of rising pressure, then the dot.
    @test length(widths) == 5
    @test issorted(widths[1:4]) && widths[1] < widths[4]
    flat = DisplayFixtures.root(render(ink; pressure=false).svg)
    @test length(DisplayFixtures.elements(flat, "path")) == 2
    @test all(
        p -> DisplayFixtures.attr(p, "stroke-width") === nothing,
        DisplayFixtures.elements(flat, "path"),
    )
end

@testitem "Rulings, background and colour" tags = [:unit, :display] setup = [
    DisplayFixtures
] begin
    using InkCommons: XML
    ink = DisplayFixtures.synthetic("ecole-la-plume")
    lines(r) = DisplayFixtures.elements(DisplayFixtures.root(r.svg), "line")
    @test isempty(lines(render(ink)))
    for ruling in (:baseline, :lines, :grid, :seyes)
        @test !isempty(lines(render(ink; ruling)))
    end
    @test render(ink; ruling=:squares).svg == render(ink; ruling=:grid).svg
    # The baseline of the ink is a main line of the Seyès ruling.
    bl = baseline(ink)
    seyes = lines(render(ink; ruling=:seyes))
    @test any(
        l -> isapprox(parse(Float64, DisplayFixtures.attr(l, "y1")), bl; atol=1e-3), seyes
    )
    @test length(lines(render(ink; ruling=:grid, spacing=0.1))) >
        length(lines(render(ink; ruling=:grid)))
    @test_throws ArgumentError render(ink; ruling=:dotted)
    @test_throws ArgumentError render(ink; ruling=:grid, spacing=-1)

    r = DisplayFixtures.root(render(ink; background="white").svg)
    rect = first(DisplayFixtures.elements(r, "rect"))
    @test DisplayFixtures.attr(rect, "fill") == "white"
    @test DisplayFixtures.attr(only(DisplayFixtures.elements(r, "g")), "stroke") ==
        "#1a1a1a"
    c = DisplayFixtures.root(render(ink; color="navy").svg)
    @test DisplayFixtures.attr(only(DisplayFixtures.elements(c, "g")), "stroke") == "navy"
end

@testitem "Animated replay follows the T channel" tags = [:unit, :display] setup = [
    DisplayFixtures
] begin
    using InkCommons: XML
    ink = DisplayFixtures.pressed()
    r = render(ink; animate=true)
    @test r.animated
    @test !showable(MIME"image/svg+xml"(), r)
    @test showable(MIME"text/html"(), r)
    @test sprint(show, r) ==
        "Rendering($(round(Int, r.width))×$(round(Int, r.height)) px, animated)"
    html = repr(MIME"text/html"(), r)
    div = DisplayFixtures.root(html)
    @test XML.tag(div) == "div"
    input = only(DisplayFixtures.elements(div, "input"))
    @test DisplayFixtures.attr(input, "type") == "checkbox"
    @test DisplayFixtures.attr(only(DisplayFixtures.elements(div, "label")), "for") ==
        DisplayFixtures.attr(input, "id") ==
        r.id * "-r"
    style = XML.value(only(XML.children(only(DisplayFixtures.elements(div, "style")))))
    @test occursin("@keyframes $(r.id)-a", style) && occursin("@keyframes $(r.id)-b", style)
    @test occursin("#$(r.id)-r:checked", style)
    @test occursin("prefers-reduced-motion", style)
    @test !occursin("<script", html) &&
        !occursin("http://", replace(html, "http://www.w3.org/2000/svg" => ""))

    timing(p) = parse.(
        Float64,
        match(
            r"animation-delay:([\d.]+)s;animation-duration:([\d.]+)s",
            DisplayFixtures.attr(p, "style"),
        ).captures,
    )
    paths = DisplayFixtures.elements(div, "path")
    @test [DisplayFixtures.attr(p, "class") for p in paths] == ["s", "s", "s", "s", "d"]
    @test all(p -> DisplayFixtures.attr(p, "pathLength") == "1", paths[1:4])
    # Segments every 100 ms; the 9.6 s pause before the dot is capped at 0.5 s.
    @test [timing(p) for p in paths] == [[0.0, 0.1], [0.1, 0.1], [0.2, 0.1], [0.3, 0.1], [0.9, 0.001]]
    fast = DisplayFixtures.elements(
        DisplayFixtures.root(render(ink; animate=true, speed=2).svg), "path"
    )
    @test [timing(p) for p in fast] == [[0.0, 0.05], [0.05, 0.05], [0.1, 0.05], [0.15, 0.05], [0.45, 0.001]]
    long = DisplayFixtures.elements(
        DisplayFixtures.root(render(ink; animate=true, maxpause=2).svg), "path"
    )
    @test timing(long[end])[1] == 2.4
    @test_throws ArgumentError render(ink; animate=true, speed=0)

    # Without time, strokes are drawn at a steady pace.
    still = Ink([Stroke([Point(0, 0), Point(1, 0)]), Stroke([Point(0, 1), Point(2, 1)])])
    p = DisplayFixtures.elements(
        DisplayFixtures.root(render(still; animate=true).svg), "path"
    )
    (d1, l1), (d2, l2) = timing(p[1]), timing(p[2])
    @test d1 == 0 && d2 > d1 + l1
    @test l2 ≈ 2l1 atol = 0.002
end

@testitem "Renderings are written as SVG and HTML files" tags = [:unit, :display] setup = [
    DisplayFixtures
] begin
    ink = DisplayFixtures.synthetic("ecole-la-plume")
    mktempdir() do dir
        svg = joinpath(dir, "ink.svg")
        @test write(svg, render(ink)) > 0
        text = read(svg, String)
        @test startswith(text, "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<svg ")
        @test DisplayFixtures.root(text) !== nothing
        html = joinpath(dir, "ink.html")
        write(html, render(ink; animate=true))
        page = read(html, String)
        @test startswith(page, "<!DOCTYPE html>\n<html lang=\"en\">")
        @test occursin("<meta charset=\"utf-8\">", page) && occursin("Replay", page)
        @test DisplayFixtures.root(render(ink; animate=true).svg) !== nothing
        @test_throws ArgumentError write(joinpath(dir, "ink.png"), render(ink))
    end
end

@testitem "Golden SVG snapshots of synthetic ink" tags = [:unit, :display] setup = [
    DisplayFixtures
] begin
    ink = DisplayFixtures.synthetic("ecole-la-plume")
    cases = [
        "ecole-la-plume.svg" => render(ink).svg,
        "ecole-la-plume-seyes.svg" => render(ink; ruling=:seyes, background="white").svg,
        "everyday-letter-lines.svg" => render(
            DisplayFixtures.synthetic("everyday-letter"); ruling=:lines, pressure=false
        ).svg,
        "pressed.svg" => render(DisplayFixtures.pressed()).svg,
        "pressed-animated.html" =>
            repr(MIME"text/html"(), render(DisplayFixtures.pressed(); animate=true)),
    ]
    for (name, text) in cases
        DisplayFixtures.root(text)
        @test DisplayFixtures.snapshot(name, text)
    end
end

@testitem "Side by side at the same scale" tags = [:unit, :display] setup = [
    DisplayFixtures
] begin
    using InkCommons: XML
    a = DisplayFixtures.synthetic("ecole-la-plume")
    b = DisplayFixtures.synthetic("everyday-la-plume")
    r = sidebyside(a, b; labels=["writer", "model"])
    svg = DisplayFixtures.root(r.svg)
    @test length(DisplayFixtures.elements(svg, "g")) == 2
    texts = [
        XML.value(only(XML.children(t))) for t in DisplayFixtures.elements(svg, "text")
    ]
    @test texts == ["writer", "model"]
    # The same ink units per pixel as each ink alone, without its margins.
    _, _, w, _ = parse.(Float64, split(DisplayFixtures.attr(svg, "viewBox")))
    wa = boundingbox(a).xmax - boundingbox(a).xmin
    wb = boundingbox(b).xmax - boundingbox(b).xmin
    @test w > wa + wb
    @test_throws ArgumentError sidebyside()
    @test_throws ArgumentError sidebyside(a, b; labels=["one"])
    @test sidebyside(a; animate=true).animated
end

@testitem "Colours as CSS strings, symbols or Colorants" tags = [:unit, :display] setup = [
    DisplayFixtures
] begin
    using InkCommons: XML
    using ColorTypes: RGB, RGBA, Gray
    using Colors: @colorant_str, HSL, Lab
    css = InkCommons._css
    @test css("navy") == "navy" && css(:ivory) == "ivory"
    @test css(RGB(1, 0, 0)) == "#ff0000"
    @test css(colorant"steelblue") == "#4682b4"
    @test css(Gray(0.5)) == "#808080"
    @test css(RGBA(0, 0, 1, 0.25)) == "rgba(0,0,255,0.25)"
    @test css(HSL(120, 1, 0.25)) == "#008000"
    @test css(Lab(53.24, 80.09, 67.2)) == "#ff0000"
    @test_throws ArgumentError css(42)

    ink = DisplayFixtures.synthetic("ecole-la-plume")
    a = render(ink; color=colorant"navy", background=colorant"ivory", ruling=:lines)
    b = render(ink; color="#000080", background="#fffff0", ruling=:lines)
    @test a.svg == b.svg
    svg = DisplayFixtures.root(a.svg)
    @test DisplayFixtures.attr(first(DisplayFixtures.elements(svg, "rect")), "fill") ==
        "#fffff0"
    groups = DisplayFixtures.elements(svg, "g")
    # The ruling takes the ink colour on a background.
    @test all(g -> DisplayFixtures.attr(g, "stroke") == "#000080", groups)
    @test_throws ArgumentError render(ink; color=1)
end

@testitem "Renderings without the colour extension" tags = [:unit, :display] begin
    # A fresh process that never loads ColorTypes.jl: the extension stays
    # unloaded, strings and symbols work unchanged, and other values are
    # refused with a message that names the packages to load.
    script = """
    using InkCommons
    @assert Base.get_extension(InkCommons, :InkCommonsColorTypesExt) === nothing
    @assert !any(m -> nameof(m) === :ColorTypes, values(Base.loaded_modules))
    ink = Ink([Stroke([Point(0, 0), Point(10, 5)])])
    r = render(ink; color = "navy", background = :ivory)
    @assert occursin("stroke=\\"navy\\"", r.svg) && occursin("fill=\\"ivory\\"", r.svg)
    err = try
        render(ink; color = (0, 0, 1))
        nothing
    catch e
        e
    end
    @assert err isa ArgumentError && occursin("ColorTypes.jl", sprint(showerror, err))
    print("ok")
    """
    cmd = `$(Base.julia_cmd()) --startup-file=no --project=$(Base.active_project()) -e $script`
    @test readchomp(cmd) == "ok"
end

@testitem "Transparent colours become rgba()" tags = [:unit, :display] setup = [
    DisplayFixtures
] begin
    using ColorTypes: RGBA
    using Colors: @colorant_str
    ink = DisplayFixtures.synthetic("ecole-la-plume")
    svg = DisplayFixtures.root(
        render(ink; color=RGBA(0.1, 0.2, 0.6, 0.8), background=RGBA(1, 1, 1, 0.5)).svg
    )
    @test DisplayFixtures.attr(first(DisplayFixtures.elements(svg, "rect")), "fill") ==
        "rgba(255,255,255,0.5)"
    @test DisplayFixtures.attr(only(DisplayFixtures.elements(svg, "g")), "stroke") ==
        "rgba(26,51,153,0.8)"
    # An opaque Colorant gives the same drawing as its hex string.
    @test render(ink; color=colorant"#1a3399").svg == render(ink; color="#1a3399").svg
end
