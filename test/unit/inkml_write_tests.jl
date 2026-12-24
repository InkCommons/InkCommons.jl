# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

@testitem "Write a minimal InkML document" tags = [:unit, :inkml] begin
    ink = Ink([Stroke([Point(0, 0.5), Point(-1, 2)]; id="t0")])
    io = IOBuffer()
    n = write(io, ink)
    text = String(take!(io))
    @test n == sizeof(text)
    @test startswith(
        text,
        """<?xml version="1.0" encoding="UTF-8"?>\n<ink xmlns="http://www.w3.org/2003/InkML">""",
    )
    @test occursin("""<channel name="X"/>""", text)
    @test occursin("""<trace xml:id="t0">0 0.5, -1 2</trace>""", text)
    @test endswith(text, "</ink>\n")
end

@testitem "Write numbers in plain decimal notation" tags = [:unit, :inkml] begin
    values = [
        0.0, -0.0, 6.0, 6.62, -0.00426, 1e-7, 1.5e-12, 1e20, 123456.789, 2.0^60, 0.1 + 0.2
    ]
    ink = Ink([Stroke([Point(v, v) for v in values])])
    io = IOBuffer()
    write(io, ink)
    text = String(take!(io))
    trace = match(r"<trace>([^<]*)</trace>", text).captures[1]
    @test !occursin(r"[eE]", trace)
    @test startswith(
        trace, "0 0, -0 -0, 6 6, 6.62 6.62, -0.00426 -0.00426, 0.0000001 0.0000001"
    )
    back = read(IOBuffer(text), Ink)
    @test [p.x for p in back[1]] == values
    @test all(p -> signbit(p.x) == signbit(p.y), back[1])
    @test signbit(back[1][2].x)
    @test_throws ArgumentError write(IOBuffer(), Ink([Stroke([Point(NaN, 0)])]))
    @test_throws ArgumentError write(IOBuffer(), Ink([Stroke([Point(Inf, 0)])]))
end

@testitem "Escape annotation and attribute text" tags = [:unit, :inkml] begin
    weird = "a & b < c > d \"q\" 'r' ]]> line\r\nnext\ttab é 𝒳"
    ink = Ink(
        [Stroke([Point(0, 0)]; id="x&y")];
        annotations=[
            Annotation("truth", weird), Annotation("note", "", "lang" => "f\"r\n")
        ],
    )
    io = IOBuffer()
    write(io, ink)
    text = String(take!(io))
    @test occursin("&#13;", text)
    @test !occursin("]]>", text)
    back = read(IOBuffer(text), Ink)
    @test back == ink
    @test annotation(back, "truth") == weird
end
