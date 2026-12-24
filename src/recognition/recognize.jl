# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

const MARK_ORDERS = (:off, :strokes, :split)
const OUTPUT_TYPES = (:auto, :text, :number, :alphanumeric, :inline_math)
const RELATIONS = Dict(
    "Right" => :right,
    "Sup" => :superscript,
    "Sub" => :subscript,
    "Above" => :above,
    "Below" => :below,
    "Inside" => :inside,
)

# The flat channels of the C interface for the strokes `selection` of `ink`.
function _flat(ink::Ink, selection::AbstractVector{Int})
    x, y = Float64[], Float64[]
    t = Union{Nothing,Float64}[]
    pressure = Union{Nothing,Float64}[]
    offsets = [0]
    for i in selection
        for p in ink.strokes[i]
            push!(x, p.x)
            push!(y, p.y)
            push!(t, p.t)
            push!(pressure, p.pressure)
        end
        push!(offsets, length(x))
    end
    flat = Dict{String,Any}("x" => x, "y" => y, "offsets" => offsets)
    any(!isnothing, t) && (flat["t"] = t)
    any(!isnothing, pressure) && (flat["pressure"] = pressure)
    return Dict{String,Any}("flat" => flat)
end

_ints(v) = Int[Int(i) for i in v]

function _stroke_ranges(v, map::Vector{Int})
    return StrokeRange[
        StrokeRange(map[Int(r["stroke"]) + 1], (Int(r["start"]) + 1):Int(r["end"])) for
        r in v
    ]
end

_model(d) = ModelId(String(d["id"]), String(d["version"]))

function _final(reply)
    reply["partial"] === false || throw(EngineError(4, "expected a final reading"))
    return reply
end

function _text_result(reply, map::Vector{Int})
    _final(reply)
    candidates = TextCandidate[
        TextCandidate(
            String(c["text"]),
            Float64(c["score"]),
            TextSpan[
                TextSpan(
                    Symbol(s["kind"]),
                    (Int(s["chars"]["start"]) + 1):Int(s["chars"]["end"]),
                    _stroke_ranges(s["ink"], map),
                ) for s in c["spans"]
            ],
        ) for c in reply["candidates"]
    ]
    return Recognition{TextContent}(
        copy(map),
        candidates;
        model=_model(reply["model"]),
        language=String(reply["language"]),
    )
end

function _math_result(reply, map::Vector{Int})
    _final(reply)
    candidates = MathCandidate[
        MathCandidate(
            String(c["latex"]),
            String(c["mathml"]),
            Float64(c["score"]),
            MathSymbol[
                MathSymbol(
                    String(s["label"]),
                    Float64(s["score"]),
                    _stroke_ranges(s["ink"], map),
                    Pair{String,Float64}[
                        String(a["label"]) => Float64(a["score"]) for a in s["alternatives"]
                    ],
                ) for s in c["symbols"]
            ],
            MathRelation[
                MathRelation(
                    Int(r["parent"]) + 1, Int(r["child"]) + 1, RELATIONS[r["relation"]]
                ) for r in c["relations"]
            ],
            _stroke_ranges(c["unassigned"], map),
        ) for c in reply["candidates"]
    ]
    return Recognition{MathContent}(
        copy(map),
        candidates;
        model=_model(reply["model"]),
        vocabulary=String(reply["vocabulary"]),
    )
end

function _choice(name, value::Symbol, allowed)
    value in allowed || throw(ArgumentError("$name must be one of $(join(allowed, ", "))"))
    return replace(String(value), "_" => "-")
end

function _set!(req, key, value)
    value === nothing || (req[key] = value)
    return req
end

function _text_request(
    ink_json;
    language=nothing,
    candidates=nothing,
    markorder=nothing,
    output=nothing,
    greedy=false,
    beamwidth=nothing,
    lmorder=nothing,
    lmweight=nothing,
    wordbonus=nothing,
    charbonus=nothing,
)
    req = Dict{String,Any}("version" => 1, "ink" => ink_json)
    _set!(req, "language", language === nothing ? nothing : String(language))
    _set!(req, "maxCandidates", candidates)
    markorder === nothing ||
        (req["markOrder"] = _choice("markorder", markorder, MARK_ORDERS))
    output === nothing || (req["outputType"] = _choice("output", output, OUTPUT_TYPES))
    greedy && (req["greedy"] = true)
    _set!(req, "beamWidth", beamwidth)
    _set!(req, "lmOrder", lmorder)
    _set!(req, "lmWeight", lmweight)
    _set!(req, "wordBonus", wordbonus)
    _set!(req, "charBonus", charbonus)
    return req
end

function _math_request(ink_json; candidates=nothing, prior=nothing)
    req = Dict{String,Any}("version" => 1, "ink" => ink_json)
    _set!(req, "maxCandidates", candidates)
    _set!(req, "prior", prior)
    return req
end

function _read_text(engine, ink, selection; kwargs...)
    reply = request(engine, :text, _text_request(_flat(ink, selection); kwargs...))
    return _text_result(reply, selection)
end

function _read_math(engine, ink, selection; kwargs...)
    reply = request(engine, :math, _math_request(_flat(ink, selection); kwargs...))
    return _math_result(reply, selection)
end

const TEXT_KEYWORDS = (
    :language,
    :candidates,
    :markorder,
    :output,
    :greedy,
    :beamwidth,
    :lmorder,
    :lmweight,
    :wordbonus,
    :charbonus,
)

function _split_keywords(kwargs)
    text = (; (k => v for (k, v) in pairs(kwargs) if k in TEXT_KEYWORDS)...)
    math = (; (k => v for (k, v) in pairs(kwargs) if k in (:candidates, :prior))...)
    return text, math
end

function _check_keywords(kwargs, allowed)
    for k in keys(kwargs)
        k in allowed || throw(ArgumentError("unsupported keyword argument $k"))
    end
end

_all_strokes(ink::Ink) = collect(1:length(ink.strokes))

"""
    recognize(ink::Ink, kind::ContentKind=Auto(); engine=default_engine(), kwargs...)

Read `ink` locally with the native engine and return a
[`Recognition{K}`](@ref Recognition) for `kind`:

- `recognize(ink, TextContent())` reads every stroke as one line or word.
  Keywords: `language` (BCP 47 tag, selects the LM; `"fr"` by default),
  `candidates` (5 by default), `markorder` (`:off`, `:strokes` or `:split`,
  `:strokes` by default), `output` (`:auto`, `:text`, `:number`,
  `:alphanumeric` or `:inline_math`), `greedy`, `beamwidth`, `lmorder`,
  `lmweight`, `wordbonus` and `charbonus`. Unset keywords take the defaults
  of the engine, those of the model card: beam 4, LM order 4, weight 0.35,
  word bonus 1.5 and character bonus 1.0.
- `recognize(ink, MathContent())` reads every stroke as one formula, with
  the LaTeX prior of the model card. Keywords: `candidates` (1 to 16, 5 by
  default) and `prior` (`false` reads without the prior).
- `recognize(ink)` and `recognize(ink, Auto())` analyse the page, read each
  text line as `TextContent` and each formula as `MathContent`, and keep
  drawings and unresolved strokes marked. They accept the keywords of both.

Strokes without points are kept in the stroke indices but carry no
samples. The ink is never sent anywhere. The first call of the default
engine downloads the published models; see [`default_engine`](@ref). Throws
an error naming `INKCOMMONS_LIB` when no engine library is available, and
an [`EngineError`](@ref) when the engine refuses a request.
"""
recognize(ink::Ink; kwargs...) = recognize(ink, Auto(); kwargs...)

function recognize(
    ink::Ink, ::TextContent; engine::AbstractEngine=default_engine(), kwargs...
)
    _check_keywords(kwargs, TEXT_KEYWORDS)
    return _read_text(engine, ink, _all_strokes(ink); kwargs...)
end

function recognize(
    ink::Ink, ::MathContent; engine::AbstractEngine=default_engine(), kwargs...
)
    _check_keywords(kwargs, (:candidates, :prior))
    return _read_math(engine, ink, _all_strokes(ink); kwargs...)
end

function recognize(ink::Ink, ::Auto; engine::AbstractEngine=default_engine(), kwargs...)
    _check_keywords(kwargs, (TEXT_KEYWORDS..., :prior))
    text, math = _split_keywords(kwargs)
    page = Dict{String,Any}("version" => 1, "ink" => _flat(ink, _all_strokes(ink)))
    layout = request(engine, :page, page)
    # Page ordinals are zero-based indices of the strokes of `ink`.
    page_strokes(v) = _ints(v) .+ 1
    found = Recognition[]
    for line in layout["lines"]
        push!(found, _read_text(engine, ink, page_strokes(line["strokes"]); text...))
    end
    for region in layout["math"]
        push!(found, _read_math(engine, ink, page_strokes(region); math...))
    end
    return Recognition{Auto}(
        _all_strokes(ink),
        Nothing[];
        regions=found,
        drawings=Vector{Int}[page_strokes(d) for d in layout["drawings"]],
        unresolved=page_strokes(layout["unresolved"]),
    )
end
