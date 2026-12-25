# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

@testmodule StubGesture begin
    using InkCommons
    const JSON = InkCommons.JSON

    const FIXTURES = joinpath(pkgdir(InkCommons), "test", "fixtures")

    reply(name) =
        JSON.parse(read(joinpath(FIXTURES, "gesture", "expected", name * ".json"), String))

    """Answers `:gesture` with a canned report and records the requests."""
    struct StubComparer <: AbstractEngine
        reply::Any
        requests::Vector{Any}
    end
    StubComparer(name::AbstractString) = StubComparer(reply(name), Any[])

    function InkCommons.request(e::StubComparer, call::Symbol, req::AbstractDict)
        push!(e.requests, call => req)
        return e.reply
    end

    ink(name) = read(joinpath(FIXTURES, "gesture", name * ".inkml"), Ink)
end

@testitem "Gesture settings" tags = [:unit, :gesture] begin
    s = GestureSettings(; crossbar=:left_to_right, penangle=10)
    @test s.penangle === 10.0 && s.accents === nothing
    @test InkCommons._settings_json(s) == Dict(
        "marks" => Dict{String,Any}(),
        "writer" => Dict{String,Any}("crossbar" => "left-to-right", "penAngle" => 10.0),
    )
    @test InkCommons._settings(InkCommons._settings_json(s)) == s
    @test GestureSettings() == GestureSettings()
    @test sprint(show, s) == "GestureSettings(crossbar=:left_to_right, penangle=10.0)"
    @test_throws ArgumentError GestureSettings(; crossbar=:up)
    @test_throws ArgumentError GestureSettings(; dots=:later)
    @test_throws ArgumentError GestureSettings(; paperrotation=Inf)
end

@testitem "Truth comparison sends the truth spans" tags = [:unit, :gesture] setup = [
    StubGesture
] begin
    ink = StubGesture.ink("t-reversed-bar")
    e = StubGesture.StubComparer("truth-t-reversed-bar-left-to-right")
    s = GestureSettings(; crossbar=:left_to_right)
    r = compare(ink, Ecole(); settings=s, engine=e)
    call, req = only(e.requests)
    @test call === :gesture
    @test req["text"] == "t" && req["hand"] == "ecole" && req["seed"] === UInt64(7)
    @test req["settings"] == InkCommons._settings_json(s)
    @test req["spans"] == InkCommons._spans_json(truthspans(ink))
    span = only(req["spans"])
    @test span["chars"] == Dict("start" => 0, "end" => 1)
    @test first(span["ink"])["stroke"] == 0 && first(span["ink"])["start"] == 0
    @test sort!(collect(keys(req["ink"]))) == ["flat"]
    # The report, with one-based indices.
    @test r isa GestureReport && r.version == 4 && r.hand === Ecole()
    @test r.seed === UInt64(7) && r.text == "t"
    l = only(letters(r))
    @test l.index == 1 && l.character == 't' && l.status === :compared
    @test [x.stroke for x in l.source] == [1, 2] && first(l.source).points[1] == 1
    @test [m.source for m in l.matches] == [1, 2] && last(l.matches).reversed
    @test findings(r) == [1 => GestureFinding(:stroke_direction, :major, 2)]
    @test findings(l) == l.findings && isempty(abstentions(r))
    @test r.settings.crossbar === :left_to_right && r.settings.accents === :word
    @test occursin("1 finding)", sprint(show, r))
    @test occursin(":stroke_direction", sprint(show, only(l.findings)))
    # The seed of the call wins over the ink's.
    compare(ink, Ecole(); seed=42, engine=e)
    @test last(e.requests).second["seed"] === UInt64(42)
end

@testitem "Text comparison sends only the text" tags = [:unit, :gesture] setup = [
    StubGesture
] begin
    ink = StubGesture.ink("lit-sheared")
    e = StubGesture.StubComparer("align-lit-sheared")
    r = compare(ink, Ecole(); text=SubString("lit", 1), seed=7, engine=e)
    req = only(e.requests).second
    @test req["text"] == "lit" && !haskey(req, "spans")
    @test req["settings"] ==
        Dict("marks" => Dict{String,Any}(), "writer" => Dict{String,Any}())
    @test any(l -> l.status === :unconfirmed_mark, abstentions(r))
    @test all(l -> l.status in GESTURE_STATUSES, letters(r))
    @test all(f -> f.second.kind in FINDING_KINDS, findings(r))
end

@testitem "Gesture comparison refuses what it cannot compare" tags = [:unit, :gesture] setup = [
    StubGesture
] begin
    e = StubGesture.StubComparer("truth-connected-lit")
    plain = Ink([Stroke([Point(0, 0), Point(1, 1)])])
    @test_throws ArgumentError compare(plain, Ecole(); engine=e)
    @test_throws ArgumentError compare(Ink(Stroke[]), Ecole(); text="a", engine=e)
    @test_throws ArgumentError compare(plain, Ecole(); text="a", seed=-1, engine=e)
    @test isempty(e.requests)
    # Unknown report versions and vocabularies are refused.
    ink = StubGesture.ink("connected-lit")
    for (key, value) in (("version", 5), ("hand", "Ecole"))
        reply = deepcopy(e.reply)
        reply[key] = value
        bad = StubGesture.StubComparer(reply, Any[])
        @test_throws Exception compare(ink, Connected(); engine=bad)
    end
    reply = deepcopy(e.reply)
    reply["characters"][1]["status"] = "guessed"
    @test_throws EngineError compare(
        ink, Connected(); engine=StubGesture.StubComparer(reply, Any[])
    )
    # An older library reports that it predates gesture comparison.
    old = InkCommons.Library(ntuple(i -> i == 2 ? "old.so" : C_NULL, 12)...)
    err = try
        InkCommons._function(old, :gesture)
    catch x
        x
    end
    @test err isa ErrorException && occursin("predates gesture comparison", err.msg)
end
