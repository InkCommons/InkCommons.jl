# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# These tests need the native engine library (INKCOMMONS_LIB); the text
# alignment cases download the published text model on first use. Without
# the library they are skipped.

@testmodule GestureCases begin
    using InkCommons
    const JSON = InkCommons.JSON

    include(joinpath(pkgdir(InkCommons), "test", "gesture_cases.jl"))

    const FIXTURES = joinpath(pkgdir(InkCommons), "test", "fixtures")

    available() = engine_available()

    function skipped(what)
        @info "No engine library (INKCOMMONS_LIB): skipping $what"
        return nothing
    end

    fixture(case) = read(joinpath(FIXTURES, case.fixture), Ink)

    function expected(case, ink)
        path = joinpath(FIXTURES, "gesture", "expected", case.name * ".json")
        reply = JSON.parse(read(path, String))
        return InkCommons._gesture_report(reply, collect(eachindex(strokes(ink))))
    end

    function compared(case, ink)
        settings = GestureSettings(; case.settings...)
        hand = schoolhand(annotation(ink, "hand"))
        case.mode === :truth && return compare(ink, hand; settings)
        return compare(ink, hand; text=case.text, seed=7, settings)
    end

    kinds(r) = [(i, f.kind) for (i, f) in findings(r)]

    # Field by field, with the float tolerance of `approx`.
    const REPORT_TYPES = Union{
        GestureReport,LetterReport,StrokeMatch,GestureFinding,GestureSettings
    }
    approx(a::T, b::T) where {T<:REPORT_TYPES} =
        all(f -> approx(getfield(a, f), getfield(b, f)), fieldnames(T))
    approx(a::AbstractVector{<:REPORT_TYPES}, b::AbstractVector{<:REPORT_TYPES}) =
        length(a) == length(b) && all(map(approx, a, b))
end

@testitem "Gesture reports equal the native reference" tags = [
    :integration, :engine, :parity, :gesture
] setup = [GestureCases] begin
    if !GestureCases.available()
        GestureCases.skipped("gesture parity")
        @test_skip false
    else
        for case in GestureCases.GESTURE_CASES
            ink = GestureCases.fixture(case)
            @test GestureCases.approx(
                GestureCases.compared(case, ink), GestureCases.expected(case, ink)
            )
        end
    end
end

@testitem "Controlled perturbations give their findings" tags = [
    :integration, :engine, :gesture
] setup = [GestureCases] begin
    if !GestureCases.available()
        GestureCases.skipped("gesture perturbations")
        @test_skip false
    else
        dir = joinpath(GestureCases.FIXTURES, "gesture")
        truth(name; kw...) =
            compare(read(joinpath(dir, name * ".inkml"), Ink), Ecole(); kw...)
        kinds = GestureCases.kinds
        # The same hand is quiet after scaling and translation.
        for hand in (Ecole(), Traditionnelle())
            name = enginename(hand) * "-scaled"
            r = compare(read(joinpath(dir, name * ".inkml"), Ink), hand)
            @test isempty(findings(r)) && isempty(abstentions(r))
            @test r.scale ≈ 24 atol = 0.001
            @test all(l -> l.source == l.model, letters(r))
            @test count(l -> l.status === :no_model_ink, letters(r)) == 4
        end
        # The automatic crossbar accepts a reversed bar; an explicit one flags it.
        r = truth("t-reversed-bar")
        @test isempty(findings(r)) && last(only(letters(r)).matches).reversed
        r = truth("t-reversed-bar"; settings=GestureSettings(; crossbar=:left_to_right))
        @test findings(r) == [1 => GestureFinding(:stroke_direction, :major, 2)]
        @test only(letters(r)).shapedistance < 0.001
        @test r.settings.crossbar === :left_to_right
        @test kinds(truth("i-swapped-dot")) == [(1, :stroke_order)]
        @test [m.model for m in only(letters(truth("i-swapped-dot"))).matches] == [2, 1]
        @test kinds(truth("l-split-stroke")) == [(1, :stroke_count), (1, :extra_lift)]
        @test last(findings(truth("l-split-stroke"))).second.stroke == 2
        @test kinds(truth("i-missing-dot")) == [(1, :stroke_count)]
        @test kinds(truth("t-continuous-bar")) == [(1, :stroke_count), (1, :missing_lift)]
        @test last(findings(truth("t-continuous-bar"))).second.stroke == 1
        r = truth("al-short-ascender")
        @test (2, :proportions) in kinds(r) && isempty(letters(r)[1].findings)
        @test letters(r)[2].heightratio ≈ 0.5 atol = 0.001
        r = truth("lit-sheared")
        @test r.slantdelta ≈ 0.3 atol = 0.001
        @test all(l -> findings(l) == [GestureFinding(:slant, :minor, nothing)], letters(r))
        r = truth("lee-distorted")
        @test (1, :shape) in kinds(r) && letters(r)[1].shapedistance > 0.18
        @test all(l -> isempty(l.findings), letters(r)[2:end])
    end
end

@testitem "Text alignment abstains instead of guessing" tags = [
    :integration, :engine, :gesture
] setup = [GestureCases] begin
    if !GestureCases.available()
        GestureCases.skipped("gesture text alignment")
        @test_skip false
    else
        fixtures = GestureCases.FIXTURES
        ink = read(joinpath(fixtures, "recognition", "ecole-bonjour.inkml"), Ink)
        # A wrong transcript fails the line test: every letter is withheld.
        r = compare(ink, Ecole(); text="bonjoir")
        @test all(l -> l.status === :rejected_alignment, letters(r))
        @test all(l -> isempty(l.source) && !isempty(l.model), letters(r))
        @test r.scale === nothing && isempty(findings(r))
        # A distant bar lacks support from page analysis.
        t = read(joinpath(fixtures, "gesture", "t-distant-bar.inkml"), Ink)
        @test only(letters(compare(t, Ecole(); text="t"))).status === :unconfirmed_mark
        # Withheld letters keep no measurement and no finding.
        for l in abstentions(compare(ink, Ecole(); text="bonjour"))
            @test l.status in GESTURE_STATUSES
            @test l.heightratio === nothing && isempty(l.matches) && isempty(l.findings)
        end
        # The engine refuses a character its text model cannot align.
        scaled = read(joinpath(fixtures, "gesture", "ecole-scaled.inkml"), Ink)
        @test_throws EngineError compare(scaled, Ecole(); text=annotation(scaled, "truth"))
    end
end
