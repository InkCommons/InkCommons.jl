# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

@testmodule AlignedInk begin
    using InkCommons
    """A vertical bar of `n` points from y = `top` down to y = `bottom` at x."""
    bar(x, top, bottom; n=5) =
        [Point(x, top + (bottom - top) * k / (n - 1)) for k in 0:(n - 1)]
    inkrange((s, a, b)) = """{"stroke":$s,"start":$a,"end":$b}"""
    span(c, ranges) = """{"kind":"character","chars":{"start":$c,"end":$(c + 1)},"ink":[$(join(map(inkrange, ranges), ","))]}"""
    function ink(truth, strokes, spans; extra="")
        profile = """{"version":1,"traceIds":[],"truthSpans":[$(join(spans, ","))],"recognition":null}"""
        return Ink(
            strokes;
            annotations=[
                Annotation("truth", truth),
                Annotation("inkcommons-profile", profile, "encoding" => "application/json"),
            ],
        )
    end
    # "nlué": n, u and é are body letters; l is not. The é has a short
    # accent stroke that is left out. Stroke 0 holds n (samples 0:5) and
    # l (5:10); stroke 1 holds u; stroke 2 the e of é, stroke 3 its accent.
    example() = ink(
        "nlué",
        [
            Stroke(vcat(bar(0, 60, 100), bar(10, 10, 100))),
            Stroke(bar(20, 58, 104)),
            Stroke(bar(30, 61, 101)),
            Stroke([Point(30, 40), Point(32, 38)]),
        ],
        [
            span(0, [(0, 0, 5)]),
            span(1, [(0, 5, 10)]),
            span(2, [(1, 0, 5)]),
            span(3, [(2, 0, 5), (3, 0, 2)]),
        ],
    )
end

@testitem "x-height and baseline from the truth alignment" tags = [:unit, :metrics] setup = [
    AlignedInk
] begin
    ink = AlignedInk.example()
    # Body extents 40 (n), 46 (u), 40 (e of é): median 40; bottoms 100, 104, 101.
    @test xheight(ink) == 40
    @test baseline(ink) == 101
end

@testitem "x-height is unavailable without a usable alignment" tags = [:unit, :metrics] setup = [
    AlignedInk
] begin
    s = [Stroke(AlignedInk.bar(0, 0, 90))]
    @test xheight(Ink(s)) === nothing
    @test baseline(Ink(s)) === nothing
    # Only letters outside the body set.
    l = AlignedInk.ink("l", s, [AlignedInk.span(0, [(0, 0, 5)])])
    @test xheight(l) === nothing
    # An alignment cleared by a geometric operation.
    @test xheight(translate(AlignedInk.example(), 1, 1)) === nothing
    # Ranges outside the ink are refused.
    bad = AlignedInk.ink("n", s, [AlignedInk.span(0, [(0, 0, 9)])])
    @test_throws ArgumentError xheight(bad)
    bad2 = AlignedInk.ink("n", s, [AlignedInk.span(0, [(4, 0, 1)])])
    @test_throws ArgumentError xheight(bad2)
end

@testitem "Normalise with the estimated x-height and baseline" tags = [
    :unit, :metrics, :geometry
] setup = [AlignedInk] begin
    ink = AlignedInk.example()
    n = normalize_xheight(ink)
    @test n == normalize_xheight(ink, 40; origin=(0, 101))
    @test boundingbox(n).ymax ≈ (104 - 101) / 40
    @test_throws ArgumentError normalize_xheight(Ink([Stroke(AlignedInk.bar(0, 0, 9))]))
end

@testitem "x-height of a synthetic capture" tags = [:integration, :metrics] begin
    ink = read(joinpath(pkgdir(InkCommons), "test", "fixtures", "connected-ete.inkml"), Ink)
    # "été": the bodies of the two e, without their accents (y points down).
    @test 0.3 < xheight(ink) < 0.6
    @test -0.05 < baseline(ink) < 0.05
    unit = normalize_xheight(ink)
    @test boundingbox(unit).ymax < 0.2
end
