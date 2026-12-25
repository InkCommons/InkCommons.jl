# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# Rich display of results: they keep stroke links, not the ink, so they are
# drawn with the ink they were computed from.

function _label_size(ink::Ink)
    return (xh=_xheight(ink); xh === nothing ? 0.25 * _reference(ink) : 0.6 * xh)
end

function _reading(c)
    c isa TextCandidate && return c.text
    c isa MathCandidate && return c.latex
    return ""
end

function _strokes_box(ink::Ink, strokes)
    return _bbox(ink, [StrokeRange(i, 1:typemax(Int)) for i in strokes])
end

function _recognition_layers!(layers, ink::Ink, r::Recognition, size, color)
    c = best(r)
    c === nothing && return layers
    words = c isa TextCandidate ? [s for s in c.spans if s.kind === :word] : TextSpan[]
    if isempty(words)
        box = _strokes_box(ink, r.strokes)
        box === nothing && return layers
        push!(layers, _Box(box, color, false))
        push!(
            layers, _Label(box.xmin, box.ymin - 0.5size, _reading(c), size, color, "start")
        )
        return layers
    end
    chars = collect(c.text)
    for s in words
        box = _bbox(ink, s.ink)
        box === nothing && continue
        text = String(chars[intersect(s.chars, eachindex(chars))])
        push!(layers, _Box(box, color, false))
        push!(layers, _Label(box.xmin, box.ymin - 0.5size, text, size, color, "start"))
    end
    return layers
end

"""
    render(ink, r::Recognition; boxcolor, kwargs...) -> Rendering

Draw `ink` with the reading `r` made from it: a box and the recognised
text over each word when the best candidate links words to the ink, over
the whole reading otherwise. A formula is labelled with its LaTeX. For a
page read with [`Auto`](@ref), every text line and formula is drawn this
way, and drawings get a dashed box. `boxcolor` is the colour of the boxes
and labels (Okabe-Ito blue `"#0072b2"` by default), given like the
`color` of [`render`](@ref): a CSS string, a `Symbol` or a `Colorant`.
The other keywords are those of [`render`](@ref).

```julia
r = recognize(ink, TextContent())
render(ink, r)
```
"""
function render(ink::Ink, r::Recognition; boxcolor=_OKABE_ITO_BLUE, kwargs...)
    _haspoints(ink) || throw(ArgumentError("nothing to render: the ink has no point"))
    color = _css(boxcolor)
    layers = _Layer[_InkLayer(ink, 0.0, 0.0)]
    size = _label_size(ink)
    if r isa Recognition{Auto}
        for region in r.regions
            _recognition_layers!(layers, ink, region, size, color)
        end
        for d in r.drawings
            box = _strokes_box(ink, d)
            box === nothing || push!(layers, _Box(box, color, true))
        end
    else
        _recognition_layers!(layers, ink, r, size, color)
    end
    return _rendering(layers; title=_title(ink), kwargs...)
end

function _severity(l::LetterReport)
    any(f -> f.severity === :major, l.findings) && return :major
    return :minor
end

_kind_text(k::Symbol) = replace(String(k), '_' => ' ')

"""
    render(ink, report::GestureReport; minorcolor, majorcolor, kwargs...) -> Rendering

Draw `ink` with the letters of a gesture comparison that have findings
highlighted, in `minorcolor` for minor and `majorcolor` for major
findings (Okabe-Ito orange `"#e69f00"` and vermilion `"#d55e00"` by
default, readable with colour vision deficiencies; a CSS string, a
`Symbol` or a `Colorant`), and a
legend that lists each letter with the kinds of its findings. Withheld
letters are not highlighted: they have no finding. `report` must come from
`compare(ink, hand; …)` on this ink. The keywords are those of
[`render`](@ref).

```julia
report = compare(ink, Ecole(); text = "lune")
render(ink, report)
```
"""
function render(
    ink::Ink,
    report::GestureReport;
    minorcolor=_OKABE_ITO_ORANGE,
    majorcolor=_OKABE_ITO_VERMILLION,
    kwargs...,
)
    _haspoints(ink) || throw(ArgumentError("nothing to render: the ink has no point"))
    colors = (minor=_css(minorcolor), major=_css(majorcolor))
    _severity_color(s::Symbol) = s === :major ? colors.major : colors.minor
    layers = _Layer[]
    flagged = [l for l in report.letters if !isempty(l.findings)]
    for l in flagged
        push!(layers, _Highlight(ink, l.source, _severity_color(_severity(l)), 3.5, 0.45))
    end
    push!(layers, _InkLayer(ink, 0.0, 0.0))
    b = boundingbox(ink)
    size = _label_size(ink)
    for l in flagged
        box = _bbox(ink, l.source)
        box === nothing && continue
        push!(
            layers,
            _Label(
                (box.xmin + box.xmax) / 2,
                b.ymax + 1.4size,
                string(l.character),
                size,
                _severity_color(_severity(l)),
                "middle",
            ),
        )
    end
    y = b.ymax + 3.2size
    x = b.xmin
    for (name, s) in (("major", :major), ("minor", :minor))
        push!(layers, _Swatch(x, y, 0.8size, _severity_color(s)))
        push!(layers, _Label(x + 1.1size, y, name, size, "currentColor", "start"))
        x += (2 + length(name) * 0.6) * size
    end
    if isempty(flagged)
        push!(layers, _Label(x, y, "no finding", size, "currentColor", "start"))
    end
    for l in flagged
        y += 1.5size
        kinds = join(unique(_kind_text(f.kind) for f in l.findings), ", ")
        text = string(l.character, " (letter ", l.index, "): ", kinds)
        push!(layers, _Label(b.xmin, y, text, size, "currentColor", "start"))
    end
    return _rendering(layers; title=_title(ink), kwargs...)
end

# Mean shapes of the most frequent allograph of each letter, as strokes in
# x-height units (`y` up in the profile, down in the drawing).
function _letter_strokes(entry)
    entry isa AbstractDict || return Stroke[]
    allographs = get(entry, "allographs", nothing)
    allographs isa AbstractDict || return Stroke[]
    isempty(allographs) && return Stroke[]
    key = argmax(
        k -> (Float64(something(get(allographs[k], "frequency", 0.0), 0.0)), k),
        collect(keys(allographs)),
    )
    out = Stroke[]
    for s in get(allographs[key], "strokes", [])
        shape = s isa AbstractDict ? get(s, "shape", nothing) : nothing
        shape isa AbstractDict || continue
        mean = get(shape, "mean", nothing)
        mean isa AbstractVector || continue
        pts = Point[
            Point(Float64(p[1]), -Float64(p[2])) for
            p in mean if p isa AbstractVector && length(p) >= 2
        ]
        isempty(pts) || push!(out, Stroke(pts))
    end
    return out
end

"""
    render(p::StyleProfile; columns = 10, kwargs...) -> Rendering

Draw the mean shape of each letter of a style profile, as small multiples
on a baseline and x-height line, in x-height units: the most frequent form
of each letter, with its character under it. Letters without a mean shape
are left out. The keywords are those of [`render`](@ref) but `ruling`.
"""
function render(p::StyleProfile; columns::Integer=10, kwargs...)
    columns > 0 || throw(ArgumentError("columns must be positive, got $columns"))
    entries = letters(p)
    entries isa AbstractDict || throw(ArgumentError("the profile has no letters"))
    cellw, cellh = 2.0, 3.6
    layers = _Layer[]
    n = 0
    for key in sort!(collect(keys(entries)))
        strokes = _letter_strokes(entries[key])
        isempty(strokes) && continue
        col, row = n % columns, n ÷ columns
        x0, y0 = col * cellw, row * cellh
        n += 1
        guide = Ink([
            Stroke([Point(x0 - 0.2, y0), Point(x0 + 1.6, y0)]),
            Stroke([Point(x0 - 0.2, y0 - 1), Point(x0 + 1.6, y0 - 1)]),
        ])
        push!(
            layers,
            _Highlight(
                guide, [StrokeRange(1, 1:2), StrokeRange(2, 1:2)], "currentColor", 0.3, 0.3
            ),
        )
        push!(layers, _InkLayer(Ink(strokes), x0, y0))
        push!(
            layers, _Label(x0 + 0.7, y0 + 1.1, String(key), 0.5, "currentColor", "middle")
        )
    end
    n == 0 && throw(ArgumentError("the profile has no letter with a mean shape"))
    return _rendering(layers; linewidth=0.06, pressure=false, kwargs...)
end
