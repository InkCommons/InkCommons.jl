# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# These tests need the native engine library (INKCOMMONS_LIB); profiles
# download the published text model on first use, for the text-to-ink
# alignment. Without the library they are skipped. Every writer is
# synthetic (test/graphometry_cases.jl).

@testmodule StyleCases begin
    using InkCommons
    const JSON = InkCommons.JSON

    include(joinpath(pkgdir(InkCommons), "test", "graphometry_cases.jl"))

    const EXPECTED = joinpath(pkgdir(InkCommons), "test", "fixtures", "graphometry")

    available() = engine_available()

    function skipped(what)
        @info "No engine library (INKCOMMONS_LIB): skipping $what"
        return nothing
    end

    expected(name) = JSON.parse(read(joinpath(EXPECTED, name * ".json"), String))

    lines(writer) = [read(IOBuffer(doc), Ink) for doc in graphometry_lines(writer)]

    const PROFILES = Dict{String,StyleProfile}()

    """The profile of a synthetic writer, built once per session."""
    function writer_profile(writer)
        return get!(PROFILES, writer.name) do
            profile(lines(writer); created=GRAPHOMETRY_CREATED)
        end
    end

    writer(name) = only(filter(w -> w.name == name, GRAPHOMETRY_WRITERS))
end

@testitem "Style profiles equal the native reference" tags = [
    :integration, :engine, :parity, :graphometry
] setup = [StyleCases] begin
    if !StyleCases.available()
        StyleCases.skipped("style profile parity")
        @test_skip false
    else
        for w in StyleCases.GRAPHOMETRY_WRITERS
            p = StyleCases.writer_profile(w)
            ref = StyleCases.expected(w.name)
            @test StyleCases.profile_approx(p.document, ref["profile"])
            @test p.document["input"]["alignment"] == ref["profile"]["input"]["alignment"]
            @test p.scope === :individual && p.classification === :personal
            @test !p.publishable
        end
    end
end

@testitem "Populations and comparisons equal the native reference" tags = [
    :integration, :engine, :parity, :graphometry
] setup = [StyleCases] begin
    if !StyleCases.available()
        StyleCases.skipped("population parity")
        @test_skip false
    else
        members = map(StyleCases.writer_profile, StyleCases.GRAPHOMETRY_MEMBERS)
        pop = population(members; created=StyleCases.GRAPHOMETRY_CREATED)
        ref = StyleCases.expected("population")
        @test StyleCases.profile_approx(pop.profile.document, ref["population"])
        @test StyleCases.profile_approx(pop.exported.document, ref["export"])
        @test pop.writers == ref["writers"]
        @test nwriters(pop) == 5 && pop.exported.publishable
        for (name, expected) in zip(StyleCases.GRAPHOMETRY_COMPARED, ref["comparisons"])
            c = compare(StyleCases.writer_profile(StyleCases.writer(name)), pop)
            @test Set(keys(c)) == Set(keys(expected))
            got = Dict(
                k => Dict("value" => m.value, "z" => m.z, "percentile" => m.percentile) for
                (k, m) in c
            )
            @test StyleCases.profile_approx(got, expected)
        end
        # Fewer than 5 writers: pooled, never exported.
        small = population(members[1:4]; created=StyleCases.GRAPHOMETRY_CREATED)
        @test small.exported === nothing && !small.profile.publishable
        @test nwriters(small) == 4
        @test_throws ArgumentError write(joinpath(mktempdir(), "p.json"), small)
    end
end

@testitem "Synthesis from a profile equals the native reference" tags = [
    :integration, :engine, :parity, :graphometry, :synthesis
] setup = [StyleCases] begin
    if !StyleCases.available()
        StyleCases.skipped("profile synthesis parity")
        @test_skip false
    else
        (; text, seed) = StyleCases.GRAPHOMETRY_SYNTHESIS
        w1 = StyleCases.writer_profile(StyleCases.writer("w1"))
        expected(name) = read(joinpath(StyleCases.EXPECTED, "synthesis-$name.inkml"), Ink)
        # The reference fits the profile of the committed fixture.
        ref = StyleProfile(StyleCases.expected("w1")["profile"])
        @test synthesize(text, ref; seed) == expected("w1")
        ink = synthesize(text, w1; seed)
        @test annotation(ink, "hand") == "style-profile"
        @test annotation(ink, "truth") == text
        @test synthesize(text, w1; seed) == ink
        pooled = InkCommons.StyleProfile(
            InkCommons.Unchecked(),
            InkCommons._plain(StyleCases.expected("population")["population"]),
        )
        @test synthesize(text, pooled; seed) == expected("population")
        # Long texts are wrapped into lines as with a school hand.
        long = synthesize(join(StyleCases.GRAPHOMETRY_TEXTS, " "), w1; seed, linewidth=30)
        @test count(==('\n'), annotation(long, "truth")) >= 1
    end
end

@testitem "Style profiles are deterministic" tags = [:integration, :engine, :graphometry] setup = [
    StyleCases
] begin
    if !StyleCases.available()
        StyleCases.skipped("profile determinism")
        @test_skip false
    else
        w = StyleCases.writer("w2")
        a = profile(StyleCases.lines(w); created="2026-11", seed=5, bootstrap=20)
        b = profile(StyleCases.lines(w); created="2026-11", seed=5, bootstrap=20)
        @test a == b && a.created == "2026-11"
        @test a.document["tool"]["parameters"]["bootstrap"] == 20
        # A text that does not match the ink is still measured, unaligned.
        texts = fill("zzz", length(StyleCases.GRAPHOMETRY_TEXTS))
        u = profile(StyleCases.lines(w); texts, created="2026-11")
        @test u.document["input"]["alignment"] == "none"
        @test a.document["input"]["alignment"] == "forced"
    end
end
