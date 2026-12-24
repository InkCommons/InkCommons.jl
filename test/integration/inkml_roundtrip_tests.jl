# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

@testitem "Round trip of the profile fixtures" tags = [:integration, :inkml] begin
    for name in ("profile-example.inkml", "connected-ete.inkml")
        path = joinpath(pkgdir(InkCommons), "test", "fixtures", name)
        ink = read(path, Ink)
        mktempdir() do dir
            out = joinpath(dir, name)
            write(out, ink)
            again = read(out, Ink)
            @test again == ink
            # Writing is deterministic: a second round gives the same bytes.
            out2 = joinpath(dir, "2-" * name)
            write(out2, again)
            @test read(out, String) == read(out2, String)
        end
    end
end

@testitem "Round trip keeps every channel, group and annotation" tags = [
    :integration, :inkml
] begin
    pts(k) = [Point(i + k, -i; t=10i, pressure=i / 10, tilt=(i, -i)) for i in 0:3]
    ink = Ink(
        [Stroke(pts(0); id="a"), Stroke(pts(1)), Stroke(pts(2); id="c"), Stroke(Point[])];
        channels=[
            TraceChannel("X", "type" => "decimal"),
            TraceChannel("Y", "type" => "decimal"),
            TraceChannel("F", "type" => "decimal", "min" => "0", "max" => "1"),
            TraceChannel("T", "type" => "integer", "units" => "ms"),
            TraceChannel("OTx", "type" => "decimal", "units" => "deg"),
            TraceChannel("OTy", "type" => "decimal", "units" => "deg"),
        ],
        annotations=[
            Annotation("truth", "été"),
            Annotation("custom", " keep  spaces "),
            Annotation(
                "inkcommons-profile",
                """{"version":1,"traceIds":["a",null,"c",null],"truthSpans":[],"recognition":null}""",
                "encoding" => "application/json",
            ),
        ],
        layout=[
            1,
            TraceGroup(
                "word", [2, TraceGroup(nothing, [3]; annotations=[Annotation("n", "x")])]
            ),
            4,
        ],
        timestamp="2026-12-19T17:17:15.851Z",
    )
    io = IOBuffer()
    write(io, ink)
    @test read(seekstart(io), Ink) == ink
end

@testitem "Geometry then InkML keeps a valid profile" tags = [
    :integration, :inkml, :geometry
] begin
    path = joinpath(pkgdir(InkCommons), "test", "fixtures", "connected-ete.inkml")
    ink = read(path, Ink)
    small = resample(normalize_xheight(ink, 0.5), 0.05)
    io = IOBuffer()
    write(io, small)
    back = read(seekstart(io), Ink)
    @test back == small
    @test annotation(back, "inkcommons-profile") ==
        """{"version":1,"traceIds":["t0","t1","t2","t3"],"truthSpans":[],"recognition":null}"""
    @test annotation(back, "truth") == "été"
end
