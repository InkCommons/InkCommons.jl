# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

@testitem "Bounding box of points, strokes and ink" tags = [:unit, :geometry] begin
    s = Stroke([Point(1, 2), Point(-1, 5), Point(3, 4)])
    b = boundingbox(s)
    @test b == BoundingBox(-1, 2, 3, 5)
    @test (b.xmin, b.ymin, b.xmax, b.ymax) == (-1.0, 2.0, 3.0, 5.0)
    ink = Ink([s, Stroke([Point(10, -3)])])
    @test boundingbox(ink) == BoundingBox(-1, -3, 10, 5)
    @test_throws ArgumentError boundingbox(Stroke(Point[]))
    @test_throws ArgumentError boundingbox(Ink(Stroke[]))
    @test boundingbox(Ink([Stroke(Point[]), s])) == b
end

@testitem "Translation and scaling keep the points and their order" tags = [
    :unit, :geometry
] begin
    p = Point(1, 2; t=5, pressure=0.5, tilt=(10, 20))
    @test translate(p, 3, -1) == Point(4, 1; t=5, pressure=0.5, tilt=(10, 20))
    @test scale(p, 2) == Point(2, 4; t=5, pressure=0.5, tilt=(10, 20))
    @test scale(p, 2, -1) == Point(2, -2; t=5, pressure=0.5, tilt=(10, 20))
    s = Stroke([Point(0, 0), Point(1, 1)]; id="a")
    @test translate(s, 1, 1) == Stroke([Point(1, 1), Point(2, 2)]; id="a")
    @test scale(s, 3) == Stroke([Point(0, 0), Point(3, 3)]; id="a")
    ink = Ink([s]; annotations=[Annotation("truth", "x")])
    moved = translate(ink, 1, 0)
    @test moved[1] == Stroke([Point(1, 0), Point(2, 1)]; id="a")
    @test annotation(moved, "truth") == "x"
    @test boundingbox(scale(ink, 2, 4)) == BoundingBox(0, 0, 2, 4)
end

@testitem "Arc-length resampling" tags = [:unit, :geometry] begin
    s = Stroke([Point(0, 0; t=0, pressure=0), Point(10, 0; t=100, pressure=1)])
    r = resample(s, 2.5)
    @test length(r) == 5
    @test [p.x for p in r] ≈ [0, 2.5, 5, 7.5, 10]
    @test all(p.y == 0 for p in r)
    @test [p.t for p in r] ≈ [0, 25, 50, 75, 100]
    @test [p.pressure for p in r] ≈ [0, 0.25, 0.5, 0.75, 1]
    # The last point is kept even when the length is not a multiple of the spacing.
    r3 = resample(s, 3)
    @test [p.x for p in r3] ≈ [0, 3, 6, 9, 10]
    # Spacing follows the path around corners.
    l = Stroke([Point(0, 0), Point(1, 0), Point(1, 1)])
    rl = resample(l, 0.5)
    @test [(p.x, p.y) for p in rl] == [(0, 0), (0.5, 0), (1, 0), (1, 0.5), (1, 1)]
    # Repeated points do not create zero-length steps.
    d = Stroke([Point(0, 0), Point(0, 0), Point(2, 0)])
    @test [p.x for p in resample(d, 1)] ≈ [0, 1, 2]
    @test resample(Stroke([Point(1, 1)]), 1) == Stroke([Point(1, 1)])
    @test resample(Stroke([Point(1, 1), Point(1, 1)]), 1) ==
        Stroke([Point(1, 1), Point(1, 1)])
    @test resample(Stroke([Point(0, 0), Point(1, 0)]; id="k"), 0.5).id == "k"
    @test_throws ArgumentError resample(s, 0)
    @test_throws ArgumentError resample(s, -1)
    @test_throws ArgumentError resample(s, NaN)
end

@testitem "Tilt is interpolated when resampling" tags = [:unit, :geometry] begin
    s = Stroke([Point(0, 0; tilt=(0, 10)), Point(2, 0; tilt=(20, 30))])
    @test [p.tilt for p in resample(s, 1)] == [(0.0, 10.0), (10.0, 20.0), (20.0, 30.0)]
end

@testitem "Normalisation to x-height units" tags = [:unit, :geometry] begin
    ink = Ink([Stroke([Point(10, 20), Point(30, 60)])])
    n = normalize_xheight(ink, 20)
    @test boundingbox(n) == BoundingBox(0, 0, 1, 2)
    n2 = normalize_xheight(ink, 10; origin=(10, 60))
    @test [(p.x, p.y) for p in n2[1]] == [(0, -4), (2, 0)]
    @test_throws ArgumentError normalize_xheight(ink, 0)
    @test_throws ArgumentError normalize_xheight(ink, -1)
    @test_throws ArgumentError normalize_xheight(ink, Inf)
end

@testitem "Geometric operations invalidate the profile alignment" tags = [:unit, :geometry] begin
    json = """{"version":1,"traceIds":["t0"],"truthSpans":[{"kind":"character","chars":{"start":0,"end":1},"ink":[{"stroke":0,"start":0,"end":2}]}],"recognition":{"version":1,"partial":false,"language":"fr-FR","model":{"id":"example","version":"1"},"candidates":[]}}"""
    profile = Annotation("inkcommons-profile", json, "encoding" => "application/json")
    ink = Ink(
        [Stroke([Point(0, 0), Point(1, 0)]; id="t0")];
        annotations=[Annotation("truth", "a"), profile],
    )
    cleared = """{"version":1,"traceIds":["t0"],"truthSpans":[],"recognition":null}"""
    operations = (
        x -> translate(x, 1, 1),
        x -> scale(x, 2),
        x -> scale(x, 2, 3),
        x -> resample(x, 0.25),
        x -> normalize_xheight(x, 2),
    )
    for operation in operations
        out = operation(ink)
        @test annotation(out, "inkcommons-profile") == cleared
        @test annotation(out, "truth") == "a"
        @test out.annotations[2].attributes == ["encoding" => "application/json"]
    end
    # An alignment that is already empty is kept as written.
    empty = """{ "version": 1, "traceIds": [], "truthSpans": [], "recognition": null }"""
    ink2 = Ink(
        [Stroke([Point(0, 0)])];
        annotations=[
            Annotation("inkcommons-profile", empty, "encoding" => "application/json")
        ],
    )
    @test annotation(translate(ink2, 1, 1), "inkcommons-profile") == empty
end

@testitem "Resampling refuses a stroke with mixed channels" tags = [:unit, :geometry] begin
    mixed = Stroke([Point(0, 0; t=0), Point(1, 0)])
    @test_throws ArgumentError resample(mixed, 0.5)
end
