# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# The writer and mark settings of the gesture report (crates/gesture,
# settings.rs; docs/spec/gesture-report.md of the recognition repository).

const MARK_TIMINGS = (:letter, :lift, :word)
const HANDEDNESS = (:right, :left)
const HAND_POSITIONS = (:below, :beside, :above)
const CROSSBARS = (:auto, :left_to_right, :right_to_left)

"""
    GestureSettings(; accents, dots, tbars, handedness, position, crossbar,
                    paperrotation, penangle)

The writer and mark settings of the model that [`compare`](@ref) compares
the ink with. Each field left at `nothing` takes the default of the hand;
the report holds the resolved settings, with every field set.

- `accents`, `dots`, `tbars`: when the model writes accents, i and j dots
  and t bars: `:letter` (right after the letter's body), `:lift` (at the
  next pen lift) or `:word` (after the whole word).
- `handedness`: `:right` or `:left`.
- `position`: hand position relative to the line, `:below`, `:beside` or
  `:above`.
- `crossbar`: direction of the t bar. `:auto` follows the recommended
  direction and accepts either one; `:left_to_right` and `:right_to_left`
  flag the other direction.
- `paperrotation`, `penangle`: clockwise angles in degrees. They change
  only pressure, never the shapes compared.
"""
struct GestureSettings
    accents::Union{Nothing,Symbol}
    dots::Union{Nothing,Symbol}
    tbars::Union{Nothing,Symbol}
    handedness::Union{Nothing,Symbol}
    position::Union{Nothing,Symbol}
    crossbar::Union{Nothing,Symbol}
    paperrotation::Union{Nothing,Float64}
    penangle::Union{Nothing,Float64}

    function GestureSettings(
        accents, dots, tbars, handedness, position, crossbar, paperrotation, penangle
    )
        for (name, value, allowed) in (
            (:accents, accents, MARK_TIMINGS),
            (:dots, dots, MARK_TIMINGS),
            (:tbars, tbars, MARK_TIMINGS),
            (:handedness, handedness, HANDEDNESS),
            (:position, position, HAND_POSITIONS),
            (:crossbar, crossbar, CROSSBARS),
        )
            value === nothing ||
                value in allowed ||
                throw(ArgumentError("$name must be one of $allowed, got $(repr(value))"))
        end
        for (name, value) in ((:paperrotation, paperrotation), (:penangle, penangle))
            value === nothing ||
                isfinite(value) ||
                throw(ArgumentError("$name must be finite, got $value"))
        end
        return new(
            accents, dots, tbars, handedness, position, crossbar, paperrotation, penangle
        )
    end
end

function GestureSettings(;
    accents=nothing,
    dots=nothing,
    tbars=nothing,
    handedness=nothing,
    position=nothing,
    crossbar=nothing,
    paperrotation=nothing,
    penangle=nothing,
)
    float(x) = x === nothing ? nothing : Float64(x)
    return GestureSettings(
        accents,
        dots,
        tbars,
        handedness,
        position,
        crossbar,
        float(paperrotation),
        float(penangle),
    )
end

const _SETTINGS_FIELDS = fieldnames(GestureSettings)

function Base.:(==)(a::GestureSettings, b::GestureSettings)
    return all(f -> getfield(a, f) == getfield(b, f), _SETTINGS_FIELDS)
end
function Base.hash(s::GestureSettings, h::UInt)
    return hash(map(f -> getfield(s, f), _SETTINGS_FIELDS), hash(:GestureSettings, h))
end

function Base.show(io::IO, s::GestureSettings)
    set = [f => getfield(s, f) for f in _SETTINGS_FIELDS if getfield(s, f) !== nothing]
    print(io, "GestureSettings(")
    join(io, ("$(f)=$(repr(v))" for (f, v) in set), ", ")
    return print(io, ")")
end

_kebab(s::Symbol) = replace(String(s), '_' => '-')
_snake(s::AbstractString) = Symbol(replace(s, '-' => '_'))

# The JSON of the C interface: {"marks": {...}, "writer": {...}}, without
# the fields left to the hand.
function _settings_json(s::GestureSettings)
    marks = Dict{String,Any}()
    for (key, value) in (("accents", s.accents), ("dots", s.dots), ("tBars", s.tbars))
        value === nothing || (marks[key] = _kebab(value))
    end
    writer = Dict{String,Any}()
    for (key, value) in
        (("handedness", s.handedness), ("position", s.position), ("crossbar", s.crossbar))
        value === nothing || (writer[key] = _kebab(value))
    end
    s.paperrotation === nothing || (writer["paperRotation"] = s.paperrotation)
    s.penangle === nothing || (writer["penAngle"] = s.penangle)
    return Dict{String,Any}("marks" => marks, "writer" => writer)
end

function _settings(d::AbstractDict)
    marks = get(d, "marks", Dict{String,Any}())
    writer = get(d, "writer", Dict{String,Any}())
    sym(x) = x === nothing ? nothing : _snake(String(x))
    num(x) = x === nothing ? nothing : Float64(x)
    return GestureSettings(;
        accents=sym(get(marks, "accents", nothing)),
        dots=sym(get(marks, "dots", nothing)),
        tbars=sym(get(marks, "tBars", nothing)),
        handedness=sym(get(writer, "handedness", nothing)),
        position=sym(get(writer, "position", nothing)),
        crossbar=sym(get(writer, "crossbar", nothing)),
        paperrotation=num(get(writer, "paperRotation", nothing)),
        penangle=num(get(writer, "penAngle", nothing)),
    )
end
