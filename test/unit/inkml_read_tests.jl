# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

@testmodule InkMLDocs begin
    using InkCommons
    const NS = "http://www.w3.org/2003/InkML"
    """Wrap InkML body elements in an `ink` root."""
    doc(body) = """<?xml version="1.0" encoding="UTF-8"?><ink xmlns="$NS">$body</ink>"""
    const XYT = """<context><traceFormat><channel name="X" type="decimal"/><channel name="Y" type="decimal"/><channel name="T" type="decimal" units="ms"/></traceFormat></context>"""
    profile(ids) = """<annotation type="inkcommons-profile" encoding="application/json">{"version":1,"traceIds":$ids,"truthSpans":[],"recognition":null}</annotation>"""
    parse(text) = read(IOBuffer(text), InkCommons.Ink)
end

@testitem "Read the profile example" tags = [:unit, :inkml] begin
    path = joinpath(pkgdir(InkCommons), "test", "fixtures", "profile-example.inkml")
    ink = read(path, Ink)
    @test length(ink) == 2
    @test ink[1] == Stroke([Point(1, 2), Point(1, 4)])
    @test ink[2] == Stroke([Point(1, 0)]; id="dot")
    @test [c.name for c in channels(ink)] == ["X", "Y"]
    @test ink.layout == [TraceGroup("letter", [1, 2])]
    @test [a.type for a in ink.annotations] == ["truth", "source", "hand", "seed", "language", "inkcommons-profile"]
    @test annotation(ink, "truth") == "i"
    @test annotation(ink, "seed") == "7"
    text = annotation(ink, "inkcommons-profile")
    @test startswith(text, "\n    {\n      \"version\": 1,")
    @test endswith(text, "}\n  ")
    @test ink.annotations[end].attributes == ["encoding" => "application/json"]
    @test ink.timestamp === nothing
end

@testitem "Read a capture with X, Y, T and F channels" tags = [:unit, :inkml] begin
    path = joinpath(pkgdir(InkCommons), "test", "fixtures", "connected-ete.inkml")
    ink = read(path, Ink)
    @test length(ink) == 4
    @test [s.id for s in ink] == ["t0", "t1", "t2", "t3"]
    @test channels(ink) == [
        TraceChannel("X", "type" => "decimal"),
        TraceChannel("Y", "type" => "decimal"),
        TraceChannel("T", "type" => "decimal", "units" => "ms"),
        TraceChannel("F", "type" => "decimal"),
    ]
    @test ink[1][1] == Point(-0.00426, 0.02369; t=0, pressure=0.1847)
    @test ink[1][2] == Point(0.01632, 0.00819; t=6.62, pressure=0.1898)
    @test last(ink[4]) == Point(1.16344, -0.78232; t=1550.58, pressure=0.1847)
    @test annotation(ink, "truth") == "été"
    # Every sample of the source is read: compare with a direct parse.
    source = read(path, String)
    traces = [m.captures[1] for m in eachmatch(r"<trace[^>]*>([^<]*)</trace>", source)]
    for (s, t) in zip(ink, traces)
        rows = [parse.(Float64, split(strip(r))) for r in split(t, ',')]
        @test [[p.x, p.y, p.t, p.pressure] for p in s] == rows
    end
end

@testitem "Read the capture timestamp" tags = [:unit, :inkml] setup = [InkMLDocs] begin
    ts = """<timestamp xml:id="start" timeString="2026-12-19T17:17:15.851Z"/>"""
    body = replace(InkMLDocs.XYT, "</context>" => ts * "</context>")
    ink = InkMLDocs.parse(InkMLDocs.doc(body * "<trace>0 0 0</trace>"))
    @test ink.timestamp == "2026-12-19T17:17:15.851Z"
end

@testitem "Read tilt, inline formats and nested annotations" tags = [:unit, :inkml] setup = [
    InkMLDocs
] begin
    fmt = """<traceFormat><channel name="X"/><channel name="Y"/><channel name="F" type="decimal" min="0" max="1"/><channel name="OTx" units="deg"/><channel name="OTy" units="deg"/></traceFormat>"""
    group = """<traceGroup><annotation type="note">a &amp; b</annotation><trace>1 2 0.5 10 -20, 3 4 1 0 0</trace></traceGroup>"""
    ink = InkMLDocs.parse(InkMLDocs.doc(fmt * group))
    @test ink[1][1] == Point(1, 2; pressure=0.5, tilt=(10, -20))
    @test channels(ink)[3] ==
        TraceChannel("F", "type" => "decimal", "min" => "0", "max" => "1")
    g = only(ink.layout)
    @test g.id === nothing
    @test g.members == [1]
    @test g.annotations == [Annotation("note", "a & b")]
end

@testitem "Read edge cases of trace data" tags = [:unit, :inkml] setup = [InkMLDocs] begin
    ink = InkMLDocs.parse(
        InkMLDocs.doc("<trace>\n 1 2 ,\n\t-3.5e1 .25 </trace><trace></trace>")
    )
    @test ink[1] == Stroke([Point(1, 2), Point(-35, 0.25)])
    @test isempty(ink[2])
    @test length(ink) == 2
    # Annotation text keeps whitespace, CDATA and character references.
    t = InkMLDocs.parse(
        InkMLDocs.doc("""<annotation type="truth"> a&#13;<![CDATA[<b>]]> </annotation>""")
    )
    @test annotation(t, "truth") == " a\r<b> "
end

@testitem "Check the profile trace identifiers" tags = [:unit, :inkml] setup = [InkMLDocs] begin
    traces = """<trace xml:id="a">0 0</trace><trace>1 1</trace>"""
    ok = InkMLDocs.parse(InkMLDocs.doc(InkMLDocs.profile("[\"a\",null]") * traces))
    @test length(ok) == 2
    @test length(InkMLDocs.parse(InkMLDocs.doc(InkMLDocs.profile("[]") * traces))) == 2
    for ids in ("[\"a\"]", "[\"b\",null]", "[\"a\",\"c\"]", "[null,null]")
        @test_throws InkMLError InkMLDocs.parse(
            InkMLDocs.doc(InkMLDocs.profile(ids) * traces)
        )
    end
end

@testitem "Reject invalid or lossy documents" tags = [:unit, :inkml] setup = [InkMLDocs] begin
    bad = [
        "<ink><trace>0 0</trace>",                                         # malformed XML
        """<?xml version="1.0"?><other/>""",                              # not InkML
        """<ink><trace>0 0</trace></ink>""",                              # no namespace
        InkMLDocs.doc("""<trace xml:id="a">0 0</trace><trace xml:id="a">1 1</trace>"""),
        InkMLDocs.doc("<trace>0 0 0</trace>"),                            # wrong value count
        InkMLDocs.doc("<trace>0 0, 1 'x</trace>"),                        # difference encoding
        InkMLDocs.doc("<trace>0 0, 1 \"1</trace>"),
        InkMLDocs.doc("<trace>0 0, *</trace>"),
        InkMLDocs.doc("<trace>NaN 0</trace>"),
        InkMLDocs.doc(
            """<traceFormat><channel name="X"/><channel name="Y"/><channel name="Z"/></traceFormat>""",
        ),
        InkMLDocs.doc("""<trace contextRef="#missing">0 0</trace>"""),
        InkMLDocs.doc(
            """<definitions><context xml:id="c"/></definitions><trace contextRef="#c" timeOffset="1">0 0, 1</trace>""",
        ),
        InkMLDocs.doc(
            """<definitions><context xml:id="c" traceFormatRef="#nope"/></definitions><trace contextRef="#c">0 0</trace>""",
        ),
        InkMLDocs.doc(
            """<definitions><brush xml:id="b"/></definitions><trace xml:id="b">0 0</trace>""",
        ),
        InkMLDocs.doc(
            """<context xml:id="c"><traceFormat><channel name="X"/><channel name="Y"/></traceFormat></context>""",
        ),
        InkMLDocs.doc(
            """<trace>0 0</trace><traceFormat><channel name="X"/><channel name="Y"/></traceFormat>""",
        ),
        InkMLDocs.doc(
            """<annotation type="truth">a</annotation><annotation type="truth">b</annotation>""",
        ),
        InkMLDocs.doc(
            """<annotation type="inkcommons-profile" encoding="application/json">{"version":2,"traceIds":[],"truthSpans":[],"recognition":null}</annotation>""",
        ),
        InkMLDocs.doc(
            """<annotation type="inkcommons-profile">{"version":1,"traceIds":[],"truthSpans":[],"recognition":null}</annotation>""",
        ),
        InkMLDocs.doc(
            """<annotation type="inkcommons-profile" encoding="application/json">not json</annotation>""",
        ),
        InkMLDocs.doc("""<annotation>untyped</annotation>"""),
        InkMLDocs.doc("stray text"),
        """<?xml version="1.0"?><!DOCTYPE ink SYSTEM "http://example.org/ink.dtd"><ink xmlns="http://www.w3.org/2003/InkML"/>""",
    ]
    for text in bad
        @test_throws InkMLError InkMLDocs.parse(text)
    end
end

@testitem "Keep unmodelled top-level elements verbatim" tags = [:unit, :inkml] setup = [
    InkMLDocs
] begin
    xml = """<annotationXML type="x"><a  b='1'>&amp;</a></annotationXML>"""
    view = """<traceView traceDataRef="#t" from="1" to="1"/>"""
    ink = InkMLDocs.parse(InkMLDocs.doc(xml * """<trace xml:id="t">0 0</trace>""" * view))
    @test ink.preserved == [xml, view]
    io = IOBuffer()
    write(io, ink)
    written = String(take!(io))
    @test occursin(xml, written) && occursin(view, written)
    @test read(IOBuffer(written), Ink) == ink
end
