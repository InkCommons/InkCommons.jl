# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

@testitem "Slant of near-vertical strokes" tags = [:unit, :metrics] begin
    # Top right, bottom left: leaning right (y points down).
    right = Stroke([Point(10, 0), Point(0, 40)])
    @test slant(right) ≈ atan(10, 40)
    @test slant(Stroke([Point(0, 0), Point(10, 40)])) ≈ -atan(10, 40)
    # The direction of writing does not matter.
    @test slant(Stroke([Point(0, 40), Point(10, 0)])) ≈ atan(10, 40)
    @test slant(Stroke([Point(0, 0), Point(0, 5)])) == 0
    # Near-horizontal segments are left out; segments are weighted by length.
    zig = Stroke([Point(0, 0), Point(30, 1), Point(20, 41)])
    @test slant(zig) ≈ atan(10, 40)
    ink = Ink([Stroke([Point(10, 0), Point(0, 40)]), Stroke([Point(0, 0), Point(0, 40)])])
    @test slant(ink) ≈ hypot(10, 40) * atan(10, 40) / (hypot(10, 40) + 40)
    @test slant(Stroke([Point(0, 0), Point(10, 0)])) === nothing
    @test slant(Stroke([Point(0, 0)])) === nothing
    @test slant(Ink(Stroke[])) === nothing
end

@testitem "Deslant removes the slant" tags = [:unit, :metrics, :geometry] begin
    θ = 0.3
    bars = [Stroke([Point(x + 40tan(θ), 0), Point(x, 40)]) for x in 0:20:60]
    ink = Ink(bars)
    @test slant(ink) ≈ θ
    straight = deslant(ink)
    @test abs(slant(straight)) < 1e-12
    # Shear about y0: points on that line do not move.
    @test deslant(ink, θ; y0=40)[1][2] == Point(0, 40)
    @test deslant(ink, θ)[1][1] == Point(40tan(θ), 0)
    @test deslant(bars[1], θ; y0=40) == Stroke([Point(0, 0), Point(0, 40)])
    @test_throws ArgumentError deslant(Ink([Stroke([Point(0, 0), Point(1, 0)])]))
end

@testitem "Deslant keeps channels and clears the alignment" tags = [:integration, :metrics] begin
    ink = read(joinpath(pkgdir(InkCommons), "test", "fixtures", "connected-ete.inkml"), Ink)
    θ = slant(ink)
    @test θ !== nothing && abs(θ) < pi / 4
    d = deslant(ink)
    @test abs(slant(d)) < abs(θ)
    @test [p.t for p in d[1]] == [p.t for p in ink[1]]
    @test annotation(d, "inkcommons-profile") ==
        """{"version":1,"traceIds":["t0","t1","t2","t3"],"truthSpans":[],"recognition":null}"""
end
