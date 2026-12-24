# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

@testitem "Point keeps optional channels" tags = [:unit, :types] begin
    p = Point(1, 2)
    @test p.x === 1.0 && p.y === 2.0
    @test p.t === nothing && p.pressure === nothing && p.tilt === nothing
    q = Point(1.5, -2; t=10, pressure=0.25, tilt=(3, -4))
    @test q.t === 10.0
    @test q.pressure === 0.25
    @test q.tilt === (3.0, -4.0)
    @test Point(1, 2; t=3) == Point(1.0, 2.0; t=3.0)
    @test Point(1, 2; t=3) != Point(1, 2)
end

@testitem "Stroke is an ordered point collection" tags = [:unit, :types] begin
    s = Stroke([Point(0, 0), Point(1, 0), Point(1, 1)]; id="t0")
    @test length(s) == 3
    @test s[2] == Point(1, 0)
    @test collect(s) == [Point(0, 0), Point(1, 0), Point(1, 1)]
    @test eltype(Stroke) == Point
    @test s.id == "t0"
    @test Stroke([Point(0, 0)]).id === nothing
    @test isempty(Stroke(Point[]))
    @test s == Stroke([Point(0, 0), Point(1, 0), Point(1, 1)]; id="t0")
    @test s != Stroke([Point(0, 0), Point(1, 0), Point(1, 1)])
end

@testitem "Ink infers channels from its points" tags = [:unit, :types] begin
    ink = Ink([Stroke([Point(0, 0; t=0, pressure=0.5)])])
    @test [c.name for c in channels(ink)] == ["X", "Y", "T", "F"]
    @test length(ink) == 1
    @test ink[1] == strokes(ink)[1]
    @test collect(ink) == strokes(ink)
    tilted = Ink([Stroke([Point(0, 0; tilt=(1, 2))])])
    @test [c.name for c in channels(tilted)] == ["X", "Y", "OTx", "OTy"]
    @test [c.name for c in channels(Ink(Stroke[]))] == ["X", "Y"]
end

@testitem "Ink rejects points that do not match its channels" tags = [:unit, :types] begin
    mixed = [Stroke([Point(0, 0; t=0)]), Stroke([Point(1, 1)])]
    @test_throws ArgumentError Ink(mixed)
    @test_throws ArgumentError Ink(
        [Stroke([Point(0, 0)])];
        channels=[TraceChannel("X"), TraceChannel("Y"), TraceChannel("T")],
    )
    @test_throws ArgumentError Ink(
        Stroke[]; channels=[TraceChannel("X"), TraceChannel("Y"), TraceChannel("Z")]
    )
    @test_throws ArgumentError Ink(Stroke[]; channels=[TraceChannel("X")])
end

@testitem "Ink keeps annotations and groups" tags = [:unit, :types] begin
    s = [Stroke([Point(1, 2), Point(1, 4)]), Stroke([Point(1, 0)]; id="dot")]
    ink = Ink(
        s; annotations=[Annotation("truth", "i")], layout=[TraceGroup("letter", [1, 2])]
    )
    @test annotation(ink, "truth") == "i"
    @test annotation(ink, "seed") === nothing
    @test only(ink.layout).id == "letter"
    @test Ink(s).layout == [1, 2]
    @test_throws ArgumentError Ink(s; layout=[1])
    @test_throws ArgumentError Ink(s; layout=[1, 1, 2])
    @test_throws ArgumentError Ink(s; layout=[1, 3])
    @test_throws ArgumentError Ink(s; layout=[2, 1])
end

@testitem "TraceChannel keeps its attributes in order" tags = [:unit, :types] begin
    c = TraceChannel("F", "type" => "decimal", "min" => "0", "max" => "1")
    @test c.name == "F"
    @test c.attributes == ["type" => "decimal", "min" => "0", "max" => "1"]
    @test c == TraceChannel("F", "type" => "decimal", "min" => "0", "max" => "1")
end

@testitem "Stroke keeps unmodelled trace attributes" tags = [:unit, :types] begin
    s = Stroke([Point(0, 0)]; id="a", attributes=["brushRef" => "#b"])
    @test s.attributes == ["brushRef" => "#b"]
    @test Stroke([Point(0, 0)]).attributes == Pair{String,String}[]
    @test s != Stroke([Point(0, 0)]; id="a")
    @test s == Stroke([Point(0, 0)]; id="a", attributes=["brushRef" => "#b"])
end

@testitem "Ink resolves the channels of referenced contexts" tags = [:unit, :types] begin
    xy = [TraceChannel("X"), TraceChannel("Y")]
    xyf = [TraceChannel("X"), TraceChannel("Y"), TraceChannel("F")]
    s1 = Stroke([Point(0, 0; pressure=0.5)]; attributes=["contextRef" => "#c"])
    s2 = Stroke([Point(1, 1)])
    ink = Ink(
        [s1, s2]; channels=xy, contexts=Dict("#c" => xyf), preserved=["<definitions/>"]
    )
    @test channels(ink, 1) == xyf
    @test channels(ink, 2) == xy
    @test ink.preserved == ["<definitions/>"]
    @test Ink([s2]).contexts == Dict{String,Vector{TraceChannel}}()
    @test Ink([s2]).preserved == String[]
    # A reference without a resolved context, or points that do not match it.
    @test_throws ArgumentError Ink([s1, s2]; channels=xy)
    @test_throws ArgumentError Ink([s1, s2]; channels=xy, contexts=Dict("#c" => xy))
end
