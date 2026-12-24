# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

@testitem "Normalise then resample a word" tags = [:integration, :geometry] begin
    # A synthetic zigzag "word" written 40 units high, with time and pressure.
    pts = [Point(10i, isodd(i) ? 140 : 100; t=8i, pressure=0.5) for i in 0:10]
    ink = Ink([Stroke(pts; id="t0"), Stroke([Point(50, 80; t=200, pressure=0.4)])])
    n = normalize_xheight(ink, 40; origin=(0, 140))
    @test boundingbox(n) == BoundingBox(0, -1.5, 2.5, 0)
    r = resample(n, 0.1)
    @test length(r) == 2
    @test r[1].id == "t0"
    @test r[2] == n[2]
    steps = [hypot(b.x - a.x, b.y - a.y) for (a, b) in zip(r[1].points, r[1].points[2:end])]
    @test all(s -> s <= 0.1 + 1e-12, steps)
    @test count(s -> isapprox(s, 0.1; atol=1e-9), steps) >= length(steps) - 11
    @test first(r[1]).t == 0 && last(r[1]).t == 80
end
