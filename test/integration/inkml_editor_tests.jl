# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

@testmodule EditorFixtures begin
    using InkCommons
    path(name) = joinpath(pkgdir(InkCommons), "test", "fixtures", name)
    """Source slice of the first `<definitions>` element of a file."""
    definitions(text) = match(r"<definitions>.*?</definitions>"s, text).match
    function roundtrip(ink)
        io = IOBuffer()
        write(io, ink)
        written = String(take!(io))
        return written, read(IOBuffer(written), Ink)
    end
end

@testitem "Read and rewrite an editor file with one format" tags = [
    :integration, :inkml, :editor
] setup = [EditorFixtures] begin
    file = EditorFixtures.path("editor-full.inkml")
    ink = read(file, Ink)
    @test length(ink) == 3
    @test channels(ink) == [
        TraceChannel("X", "type" => "decimal"),
        TraceChannel("Y", "type" => "decimal"),
        TraceChannel("F", "type" => "decimal", "min" => "0", "max" => "1"),
    ]
    @test ink[1] == Stroke(
        [
            Point(10, 20; pressure=0.5),
            Point(12.5, 21.25; pressure=0.55),
            Point(15, 23; pressure=0.6),
        ];
        attributes=["brushRef" => "#pwo-brush-1"],
    )
    @test ink[2].attributes == ["brushRef" => "#pwo-brush-2"]
    source = read(file, String)
    @test ink.preserved == [EditorFixtures.definitions(source)]
    written, again = EditorFixtures.roundtrip(ink)
    @test occursin(EditorFixtures.definitions(source), written)
    @test occursin(
        """<trace brushRef="#pwo-brush-2">30 20 0.4, 31 25.5 0.45</trace>""", written
    )
    @test again == ink
end

@testitem "Read and rewrite an editor file with contexts and sessions" tags = [
    :integration, :inkml, :editor
] setup = [EditorFixtures] begin
    file = EditorFixtures.path("editor-contexts.inkml")
    ink = read(file, Ink)
    @test length(ink) == 3
    full = "#pwo-XYFTOTxOTy-session-3"
    @test [c.name for c in channels(ink, 1)] == ["X", "Y", "F", "T", "OTx", "OTy"]
    @test [c.name for c in channels(ink, 2)] == ["X", "Y"]
    @test channels(ink, 1)[4] == TraceChannel("T", "type" => "integer", "units" => "ms")
    @test ink[1][2] == Point(11, 22; t=16, pressure=0.6, tilt=(12, -2.5))
    @test ink[2] == Stroke(
        [Point(50, 60), Point(55, 65)];
        attributes=["contextRef" => "#pwo-XY-context", "brushRef" => "#pwo-brush-1"],
    )
    @test ink[3].attributes ==
        ["contextRef" => full, "timeOffset" => "1900", "brushRef" => "#pwo-brush-1"]
    source = read(file, String)
    @test ink.preserved == [EditorFixtures.definitions(source)]
    written, again = EditorFixtures.roundtrip(ink)
    @test occursin(EditorFixtures.definitions(source), written)
    @test occursin(
        """<trace contextRef="$full" timeOffset="1250" brushRef="#pwo-brush-1">10 20 0.5 0 12.5 -3, 11 22 0.6 16 12 -2.5, 13 25 0.62 33 11.75 -2</trace>""",
        written,
    )
    @test again == ink
    # Geometry keeps the preserved definitions and the trace attributes.
    moved = translate(ink, 5, 0)
    @test moved.preserved == ink.preserved
    @test moved[3].attributes == ink[3].attributes
    @test channels(moved, 1) == channels(ink, 1)
    @test EditorFixtures.roundtrip(moved)[2] == moved
end

@testitem "Read and rewrite a compact editor ink" tags = [:integration, :inkml, :editor] setup = [
    EditorFixtures
] begin
    file = EditorFixtures.path("editor-compact.inkml")
    ink = read(file, Ink)
    @test channels(ink) == [
        TraceChannel("X"), TraceChannel("Y"), TraceChannel("F", "min" => "0", "max" => "1")
    ]
    @test ink[1] == Stroke(
        [Point(10.1, 20; pressure=0.5), Point(12.5, 21.3; pressure=0.55)];
        attributes=["brushRef" => "#pwo-brush-1"],
    )
    written, again = EditorFixtures.roundtrip(ink)
    @test occursin(EditorFixtures.definitions(read(file, String)), written)
    @test again == ink
end

@testitem "Integer channels are written as integers after resampling" tags = [
    :integration, :inkml, :editor
] setup = [EditorFixtures] begin
    ink = read(EditorFixtures.path("editor-contexts.inkml"), Ink)
    r = resample(ink, 0.7)
    written, again = EditorFixtures.roundtrip(r)
    trace = match(
        r"<trace contextRef=\"#pwo-XYFTOTxOTy-session-3\"[^>]*>([^<]*)</trace>", written
    ).captures[1]
    times = [split(strip(sample))[4] for sample in split(trace, ',')]
    @test all(t -> occursin(r"^-?\d+$", t), times)
    @test length(again[1]) == length(r[1])
end
