# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# Style profiles without the native library: a stub engine answers with the
# expected results of the parity cases (synthetic writers only).

@testmodule StubStyle begin
    using InkCommons
    const JSON = InkCommons.JSON

    include(joinpath(pkgdir(InkCommons), "test", "graphometry_cases.jl"))

    const FIXTURES = joinpath(pkgdir(InkCommons), "test", "fixtures")
    const EXPECTED = joinpath(FIXTURES, "graphometry")

    expected(name) = JSON.parse(read(joinpath(EXPECTED, name * ".json"), String))
    individual(name) = StyleProfile(expected(name)["profile"])

    """A synthetic line of the synthesis fixtures."""
    line(hand="ecole") = read(joinpath(FIXTURES, "synthesis", "$hand-la-plume.inkml"), Ink)

    """Answers with the expected results and records the requests."""
    struct StubStyleEngine <: AbstractEngine
        requests::Vector{Any}
    end
    StubStyleEngine() = StubStyleEngine(Any[])

    function InkCommons.request(e::StubStyleEngine, call::Symbol, req::AbstractDict)
        push!(e.requests, call => req)
        call === :profile && return expected("w1")
        if call === :population
            reply = expected("population")
            # The comparisons of the reference are for w6, then w1.
            n = length(get(req, "compare", ()))
            reply["comparisons"] = reply["comparisons"][1:n]
            return reply
        end
        call === :synthesize && return Dict{String,Any}(
            "version" => 1,
            "inkml" => read(joinpath(EXPECTED, "synthesis-w1.inkml"), String),
            "lines" => Any["bonjour"],
        )
        return error("unexpected call $call")
    end

    """A profile document with one change at a `/` path."""
    function mutated(doc, path, value)
        d = deepcopy(doc)
        parts = split(path, '/')
        at = d
        for p in parts[1:(end - 1)]
            at = at[p]
        end
        value === :delete ? delete!(at, parts[end]) : (at[parts[end]] = value)
        return d
    end

    function refused(doc)
        return try
            StyleProfile(doc)
            false
        catch e
            e isa ArgumentError && occursin("not a valid style profile v1", e.msg)
        end
    end
end

@testitem "Style profiles follow the schema" tags = [:unit, :graphometry] setup = [
    StubStyle
] begin
    using InkCommons: _schema_error, _check_keywords
    for w in StubStyle.GRAPHOMETRY_WRITERS
        p = StubStyle.individual(w.name)
        @test p.scope === :individual && p.classification === :personal
        @test !p.publishable && p.created == "2026-12"
        @test p.catalogue == "inkcommons-graphometry-measures/1"
    end
    pop = StubStyle.expected("population")
    p = StyleProfile(pop["export"])
    @test p.scope === :population && p.classification === :aggregate && p.publishable
    @test InkCommons._stripped(p.document)
    # The pooled profile in memory keeps what the exported form strips.
    @test StubStyle.refused(pop["population"])
    @test !InkCommons._stripped(pop["population"])
    doc = StubStyle.individual("w1").document
    @test _schema_error(doc) === nothing
    for (path, value) in (
        ("format", "other"),
        ("version", 2),
        ("version", true),
        ("created", "2026-12-25"),
        ("created", "2026-13"),
        ("scope", "group"),
        ("privacy", :delete),
        ("tool/path", "/home/someone"),
        ("measures/word.slant/status", "great"),
        ("measures/word.slant/n", -1),
        ("measures/word.slant/n", 1.5),
        ("measures/word.slant/unit", 3),
        ("letters/a/colour", "blue"),
        ("measures/Word.Slant", Dict("status" => "ok")),
        ("frame", :delete),
        ("name", "A writer"),
    )
        @test StubStyle.refused(StubStyle.mutated(doc, path, value))
    end
    # Integers may be written as whole floats.
    @test !StubStyle.refused(StubStyle.mutated(doc, "measures/word.slant/n", 8.0))
    @test_throws ArgumentError StyleProfile(Dict("format" => "inkcommons-style-profile"))
    # The validator knows every keyword of the schema and refuses others.
    @test InkCommons._style_schema() isa InkCommons.Schema
    @test_throws ErrorException _check_keywords(Dict("format" => "date"))
    @test_throws ErrorException _check_keywords(
        Dict("properties" => Dict("a" => Dict("patternProperties" => Dict())))
    )
    @test _check_keywords(Dict("anyOf" => [true, Dict("type" => "string")])) === nothing
end

@testitem "Measures, letters and joins are copies of the profile" tags = [
    :unit, :graphometry
] setup = [StubStyle] begin
    p = StubStyle.individual("w1")
    m = measures(p)
    @test m == p.document["measures"] && haskey(m, "word.slant")
    @test m["word.slant"]["status"] == "ok"
    m["word.slant"]["status"] = "changed"
    @test p.document["measures"]["word.slant"]["status"] != "changed"
    @test letters(p) == p.document["letters"] && haskey(letters(p), "a")
    @test joins(p) == p.document["joins"]
    n = length(p.document["measures"])
    @test n > 1
    @test sprint(show, p) == "StyleProfile(individual, 2026-12, personal, $n measures)"
end

@testitem "Profiles are built from lines of ink and their texts" tags = [
    :unit, :graphometry
] setup = [StubStyle] begin
    e = StubStyle.StubStyleEngine()
    lines = [StubStyle.line("ecole"), StubStyle.line("connected")]
    p = profile(lines; created="2026-12", seed=3, bootstrap=50, engine=e)
    @test p == StubStyle.individual("w1")
    call, req = only(e.requests)
    @test call === :profile
    @test req["version"] == 1 && req["created"] == "2026-12"
    @test req["seed"] === UInt64(3) && req["bootstrap"] == 50
    @test length(req["samples"]) == 2
    s = req["samples"][1]
    @test s["text"] == annotation(lines[1], "truth")
    @test s["language"] == "fr"
    @test s["ink"]["flat"]["offsets"] == [0; cumsum(length.(strokes(lines[1])))]
    # Explicit texts and language; defaults leave seed and bootstrap out.
    profile(lines; texts=["a", "b"], language="en", engine=e)
    req = e.requests[end].second
    @test [s["text"] for s in req["samples"]] == ["a", "b"]
    @test all(s -> s["language"] == "en", req["samples"])
    @test !haskey(req, "seed") && !haskey(req, "bootstrap")
    @test occursin(r"^[0-9]{4}-[0-9]{2}$", req["created"])
    n = length(e.requests)
    plain = Ink([Stroke([Point(0, 0), Point(1, 1)])])
    @test_throws ArgumentError profile(Ink[]; engine=e)
    @test_throws ArgumentError profile(lines; texts=["a"], engine=e)
    @test_throws ArgumentError profile(lines; texts=["a", " "], engine=e)
    @test_throws ArgumentError profile([plain]; engine=e)
    @test_throws ArgumentError profile([Ink(Stroke[])]; texts=["a"], engine=e)
    @test_throws ArgumentError profile(lines; created="2026-12-25", engine=e)
    @test_throws ArgumentError profile(lines; seed=-1, engine=e)
    @test_throws ArgumentError profile(lines; bootstrap=-1, engine=e)
    @test length(e.requests) == n
end

@testitem "Populations pool individual profiles" tags = [:unit, :graphometry] setup = [
    StubStyle
] begin
    e = StubStyle.StubStyleEngine()
    members = [StubStyle.individual(w.name) for w in StubStyle.GRAPHOMETRY_MEMBERS]
    pop = population(members; created="2026-12", engine=e)
    expected = StubStyle.expected("population")
    @test pop.profile.document == expected["population"]
    @test pop.profile.scope === :population && pop.profile.publishable
    @test pop.exported == StyleProfile(expected["export"])
    @test pop.members == members && nwriters(pop) == 5
    @test pop.writers["measures/word.slant"] == 5
    @test all(v -> 0 <= v <= 5, values(pop.writers))
    @test pop.writers == expected["writers"]
    @test measures(pop) == measures(pop.profile)
    @test letters(pop) == letters(pop.profile) && joins(pop) == joins(pop.profile)
    @test sprint(show, pop) == "PopulationProfile(5 writers, 2026-12, publishable)"
    call, req = only(e.requests)
    @test call === :population && length(req["profiles"]) == 5
    @test req["profiles"][1] == members[1].document && !haskey(req, "compare")
    @test_throws ArgumentError population(StyleProfile[]; engine=e)
    @test_throws ArgumentError population([pop.profile]; engine=e)
    @test_throws ArgumentError population(members; created="12-2026", engine=e)
    @test length(e.requests) == 1
end

@testitem "A writer is compared with a population" tags = [:unit, :graphometry] setup = [
    StubStyle
] begin
    e = StubStyle.StubStyleEngine()
    members = [StubStyle.individual(w.name) for w in StubStyle.GRAPHOMETRY_MEMBERS]
    pop = population(members; created="2026-12", engine=e)
    w6 = StubStyle.individual("w6")
    c = compare(w6, pop; engine=e)
    call, req = e.requests[end]
    @test call === :population && req["compare"] == [w6.document]
    @test req["profiles"] == [m.document for m in members]
    expected = StubStyle.expected("population")["comparisons"][1]
    @test Set(keys(c)) == Set(keys(expected)) && haskey(c, "measures/word.slant")
    for (k, v) in expected
        @test c[k] == MeasureComparison(v["value"], v["z"], v["percentile"])
    end
    @test any(m -> m.z === nothing, values(c))
    @test all(m -> m.percentile !== nothing && 0 <= m.percentile <= 100, values(c))
    # A population read from a file: z from its between-writer summaries,
    # no percentiles. On the full pooled profile it is the native rule.
    full = PopulationProfile(pop.profile, pop.exported, Dict{String,Int}(), StyleProfile[])
    z = compare(w6, full)
    @test Set(keys(z)) == Set(keys(c))
    @test all(k -> z[k].value == c[k].value && z[k].z == c[k].z, keys(c))
    @test all(m -> m.percentile === nothing, values(z))
    exported = PopulationProfile(
        pop.exported, pop.exported, Dict{String,Int}(), StyleProfile[]
    )
    zx = compare(w6, exported)
    @test !isempty(zx) && issubset(keys(zx), keys(c))
    @test_throws ArgumentError compare(pop.profile, pop; engine=e)
    other = StubStyle.mutated(w6.document, "catalogue", "inkcommons-graphometry-measures/2")
    @test_throws ArgumentError compare(StyleProfile(other), pop; engine=e)
end

@testitem "Profiles are written privately and read back" tags = [:unit, :graphometry] setup = [
    StubStyle
] begin
    p = StubStyle.individual("w1")
    members = [StubStyle.individual(w.name) for w in StubStyle.GRAPHOMETRY_MEMBERS]
    pop = population(members; created="2026-12", engine=StubStyle.StubStyleEngine())
    mktempdir() do dir
        path = joinpath(dir, "w1.json")
        n = write(path, p)
        @test n == filesize(path)
        Sys.iswindows() || @test filemode(path) & 0o777 == 0o600
        @test read(path, StyleProfile) == p
        bytes = read(path, String)
        @test endswith(bytes, "}\n")
        write(path, p)
        @test read(path, String) == bytes
        @test_throws ArgumentError read(path, PopulationProfile)
        # A population is written in its exported form, publishable only.
        ppath = joinpath(dir, "population.json")
        write(ppath, pop)
        Sys.iswindows() || @test filemode(ppath) & 0o777 == 0o600
        back = read(ppath, PopulationProfile)
        @test back.profile == pop.exported && back.exported == pop.exported
        @test isempty(back.members) && isempty(back.writers) && nwriters(back) == 5
        @test read(ppath, StyleProfile) == pop.exported
        # The pooled profile itself is never written.
        @test_throws ArgumentError write(joinpath(dir, "pooled.json"), pop.profile)
        @test !isfile(joinpath(dir, "pooled.json"))
        small = PopulationProfile(pop.profile, nothing, pop.writers, members[1:4])
        err = try
            write(joinpath(dir, "small.json"), small)
        catch x
            x
        end
        @test err isa ArgumentError && occursin("only from 5 writers", err.msg)
        @test !isfile(joinpath(dir, "small.json"))
        # A path inside a git work tree is refused unless forced.
        repo = joinpath(dir, "repo")
        mkpath(joinpath(repo, ".git"))
        mkpath(joinpath(repo, "data"))
        inside = joinpath(repo, "data", "w1.json")
        err = try
            write(inside, p)
        catch x
            x
        end
        @test err isa ArgumentError && occursin("git work tree", err.msg)
        @test !isfile(inside)
        write(inside, p; force=true)
        @test read(inside, StyleProfile) == p
        @test_throws ArgumentError write(joinpath(dir, "missing", "w1.json"), p)
        @test sort(readdir(dir)) == ["population.json", "repo", "w1.json"]
        # A document changed after construction is checked again.
        broken = StyleProfile(p.document)
        broken.document["created"] = "2026"
        @test_throws ArgumentError write(joinpath(dir, "broken.json"), broken)
        bad = joinpath(dir, "bad.json")
        Base.write(bad, "{\"format\": \"inkcommons-style-profile\"}")
        @test_throws ArgumentError read(bad, StyleProfile)
    end
end

@testitem "Synthesis in a profile's style" tags = [:unit, :graphometry, :synthesis] setup = [
    StubStyle
] begin
    e = StubStyle.StubStyleEngine()
    p = StubStyle.individual("w1")
    ink = synthesize("bonjour", p; seed=3, linewidth=30, engine=e)
    @test annotation(ink, "hand") == "style-profile"
    call, req = only(e.requests)
    @test call === :synthesize && req["profile"] == p.document && !haskey(req, "hand")
    @test req["seed"] === UInt64(3) && req["lineWidth"] == 30
    @test_throws ArgumentError synthesize("a", p; seed=-1, engine=e)
    # An older library reports that it predates style profiles.
    old = InkCommons.Library(ntuple(i -> i == 2 ? "old.so" : C_NULL, 12)...)
    for call in (:profile, :population)
        err = try
            InkCommons._function(old, call)
        catch x
            x
        end
        @test err isa ErrorException && occursin("predates style profiles", err.msg)
    end
    @test_throws ArgumentError InkCommons.request(
        NativeLibrary(), :profile, Dict{String,Any}()
    )
end
