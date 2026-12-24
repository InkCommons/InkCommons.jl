# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

@testitem "Path length of strokes and ink" tags = [:unit, :metrics] begin
    s = Stroke([Point(0, 0), Point(3, 4), Point(3, 10)])
    @test pathlength(s) == 11
    @test pathlength(Stroke([Point(1, 1)])) == 0
    @test pathlength(Stroke(Point[])) == 0
    ink = Ink([s, Stroke([Point(0, 0), Point(0, 2)])])
    @test pathlength(ink) == 13
end

@testitem "Pen-down duration, speed and sampling rate" tags = [:unit, :metrics] begin
    s = Stroke([Point(0, 0; t=100), Point(3, 4; t=110), Point(6, 8; t=120)])
    @test duration(s) == 20
    @test speed(s) == 0.5
    @test samplingrate(s) == 0.1
    s2 = Stroke([Point(0, 0; t=500), Point(0, 5; t=530)])
    ink = Ink([s, s2])
    # Pen-up time between strokes is not counted.
    @test duration(ink) == 50
    @test speed(ink) == 15 / 50
    @test samplingrate(ink) == 3 / 50
    # Unavailable without time, or without elapsed time.
    untimed = Stroke([Point(0, 0), Point(1, 0)])
    @test duration(untimed) === nothing
    @test speed(untimed) === nothing
    @test samplingrate(untimed) === nothing
    @test duration(Ink([untimed])) === nothing
    @test duration(Stroke([Point(0, 0; t=3)])) == 0
    @test speed(Stroke([Point(0, 0; t=3)])) === nothing
    @test samplingrate(Stroke([Point(0, 0; t=3)])) === nothing
    @test duration(Stroke(Point[])) === nothing
    @test duration(Ink(Stroke[])) === nothing
end

@testitem "Pressure range" tags = [:unit, :metrics] begin
    s = Stroke([
        Point(0, 0; pressure=0.2), Point(1, 0; pressure=0.7), Point(2, 0; pressure=0.5)
    ])
    @test pressurerange(s) == (0.2, 0.7)
    ink = Ink([s, Stroke([Point(0, 0; pressure=0.9)])])
    @test pressurerange(ink) == (0.2, 0.9)
    @test pressurerange(Stroke([Point(0, 0)])) === nothing
    @test pressurerange(Ink([Stroke([Point(0, 0)])])) === nothing
    @test pressurerange(Stroke(Point[])) === nothing
end

@testitem "Statistics of a synthetic capture" tags = [:integration, :metrics] begin
    ink = read(joinpath(pkgdir(InkCommons), "test", "fixtures", "connected-ete.inkml"), Ink)
    @test pathlength(ink) ≈ sum(pathlength, ink)
    @test duration(ink) ≈ sum(s -> last(s).t - first(s).t, ink)
    @test speed(ink) ≈ pathlength(ink) / duration(ink)
    @test 0 < samplingrate(ink) < 1  # samples per millisecond
    lo, hi = pressurerange(ink)
    @test 0 <= lo < hi <= 1
end
