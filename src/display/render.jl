# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# Rich display: SVG and self-contained HTML written directly, with no
# dependency. A scene is a list of layers in ink coordinates (`y` points
# down, as in InkML); `_rendering` fits it to a view box with a margin.

"""
    Rendering

A drawing of ink returned by [`render`](@ref) and [`sidebyside`](@ref). It
displays in any frontend that uses Julia's MIME display system: Pluto,
IJulia and Jupyter, the VS Code plot pane, Documenter examples and
KaimonSlate.

- `show(io, MIME"image/svg+xml"(), r)` writes a standalone SVG document.
- `show(io, MIME"text/html"(), r)` writes inline SVG, with a replay control
  when the rendering is animated.
- `write("ink.svg", r)` saves the SVG and `write("ink.html", r)` a complete
  HTML page that works offline.

An animated rendering is `showable` as `text/html` only, so that frontends
which prefer SVG still show the replay control.
"""
struct Rendering
    svg::String
    id::String
    width::Float64
    height::Float64
    animated::Bool
end

const _OKABE_ITO_ORANGE = "#e69f00"
const _OKABE_ITO_VERMILLION = "#d55e00"
const _OKABE_ITO_BLUE = "#0072b2"
const _RULINGS = (:none, :baseline, :lines, :grid, :seyes)
const _MAX_WIDTH_PX = 720.0
const _PX_PER_HEIGHT = 120.0
const _PX_PER_XHEIGHT = 27.0

# --- Scene -----------------------------------------------------------------

# Strokes of an ink, moved by (dx, dy).
struct _InkLayer
    ink::Ink
    dx::Float64
    dy::Float64
end

# Parts of strokes drawn under the ink, in a colour, `factor` times as wide
# as the ink.
struct _Highlight
    ink::Ink
    ranges::Vector{StrokeRange}
    color::String
    factor::Float64
    opacity::Float64
end

struct _Box
    box::BoundingBox
    color::String
    dashed::Bool
end

struct _Label
    x::Float64
    y::Float64
    text::String
    size::Float64
    color::String
    anchor::String
end

struct _Swatch
    x::Float64
    y::Float64
    size::Float64
    color::String
end

const _Layer = Union{_InkLayer,_Highlight,_Box,_Label,_Swatch}

# Drawing settings shared by every layer of a scene.
struct _Style
    linewidth::Float64
    pressure::Bool
    pmax::Float64
    color::String
    quantum::Float64
end

# --- Numbers -----------------------------------------------------------------

# Decimal digits of a coordinate quantum, so that every coordinate is a
# multiple of it and prints the same on every platform.
_digits(q::Float64) = clamp(ceil(Int, -log10(q) - 1e-9), 0, 12)

function _fmt(x::Real, digits::Integer)
    s = Printf.format(Printf.Format("%.$(digits)f"), Float64(x))
    if occursin('.', s)
        s = rstrip(rstrip(s, '0'), '.')
    end
    return s == "-0" ? "0" : String(s)
end

_fmt(x::Real) = _fmt(x, 3)

"""
    InkCommons._css(color) -> String

A colour as CSS: a string or a `Symbol` is taken as a CSS colour (`"navy"`,
`:white`, `"#1a1a1a"`). With ColorTypes.jl loaded, the package extension
adds a method for any `Colorant`.
"""
_css(c::AbstractString) = String(c)
_css(c::Symbol) = String(c)
function _css(c)
    return throw(
        ArgumentError(
            "a colour is a CSS string, a Symbol or, with ColorTypes.jl or Colors.jl loaded, a Colorant; got $(repr(c))",
        ),
    )
end

# Overlays drawn in `currentColor` take the ink colour, so that they stay
# readable on a background.
_paint(c::String, style) = c == "currentColor" ? style.color : c

function _escape(s::AbstractString)
    return replace(
        s, '&' => "&amp;", '<' => "&lt;", '>' => "&gt;", '"' => "&quot;", '\'' => "&#39;"
    )
end

# --- Geometry ----------------------------------------------------------------

_points(ink::Ink) = Iterators.flatten(s.points for s in ink.strokes)
_haspoints(ink::Ink) = any(!isempty, ink.strokes)

function _union(a::Union{Nothing,BoundingBox}, b::BoundingBox)
    a === nothing && return b
    return BoundingBox(
        min(a.xmin, b.xmin), min(a.ymin, b.ymin), max(a.xmax, b.xmax), max(a.ymax, b.ymax)
    )
end

function _moved(b::BoundingBox, dx, dy)
    return BoundingBox(b.xmin + dx, b.ymin + dy, b.xmax + dx, b.ymax + dy)
end

function _extent(l::_InkLayer)
    return _haspoints(l.ink) ? _moved(boundingbox(l.ink), l.dx, l.dy) : nothing
end
_extent(l::_Highlight) = nothing
_extent(l::_Box) = l.box
_extent(l::_Swatch) = BoundingBox(l.x, l.y - l.size, l.x + l.size, l.y)
function _extent(l::_Label)
    w = 0.6 * l.size * length(l.text)
    x0 = if l.anchor == "middle"
        l.x - w / 2
    elseif l.anchor == "end"
        l.x - w
    else
        l.x
    end
    return BoundingBox(x0, l.y - 0.8 * l.size, x0 + w, l.y + 0.25 * l.size)
end

function _bbox(ink::Ink, ranges)
    box = nothing
    for r in ranges
        1 <= r.stroke <= length(ink.strokes) || continue
        pts = ink.strokes[r.stroke].points
        idx = intersect(r.points, eachindex(pts))
        isempty(idx) && continue
        box = _union(box, _boundingbox(view(pts, idx)))
    end
    return box
end

# Ramer-Douglas-Peucker: keep the points farther than `eps` from the chord.
function _simplify(xs::Vector{Float64}, ys::Vector{Float64}, eps::Float64)
    n = length(xs)
    n <= 2 && return collect(1:n)
    keep = falses(n)
    keep[1] = keep[n] = true
    stack = [(1, n)]
    while !isempty(stack)
        a, b = pop!(stack)
        b - a < 2 && continue
        dx, dy = xs[b] - xs[a], ys[b] - ys[a]
        len = hypot(dx, dy)
        far, at = -1.0, 0
        for i in (a + 1):(b - 1)
            d = if len == 0
                hypot(xs[i] - xs[a], ys[i] - ys[a])
            else
                abs(dy * (xs[i] - xs[a]) - dx * (ys[i] - ys[a])) / len
            end
            d > far && ((far, at) = (d, i))
        end
        if far > eps
            keep[at] = true
            push!(stack, (a, at), (at, b))
        end
    end
    return findall(keep)
end

# --- Pressure and time ---------------------------------------------------------

"""
    InkCommons._pressurewidth(linewidth, pressure, pmax)

Stroke width for a pressure: `linewidth * (0.25 + 1.5 * pressure / pmax)`,
from a quarter of the nominal width at no pressure to 1.75 times it at the
highest pressure of the ink.
"""
function _pressurewidth(linewidth::Real, pressure::Real, pmax::Real)
    pmax > 0 || return Float64(linewidth)
    return linewidth * (0.25 + 1.5 * clamp(pressure / pmax, 0, 1))
end

_haspressure(s::Stroke) = !isempty(s.points) && all(p -> p.pressure !== nothing, s.points)
_hastime(s::Stroke) = !isempty(s.points) && all(p -> p.t !== nothing, s.points)

function _timescale(ink::Ink)
    for c in ink.channels
        c.name == "T" || continue
        for (k, v) in c.attributes
            k == "units" || continue
            v == "s" && return 1.0
            v == "ms" && return 1e-3
        end
    end
    return 1e-3
end

# Replay times in seconds, one vector per stroke, from the T channel: the
# pauses between strokes are kept but capped at `maxpause`. Strokes without
# time are drawn at a steady pace.
function _timeline(ink::Ink, maxpause::Real, reference::Real)
    unit = _timescale(ink)
    out = Vector{Vector{Float64}}(undef, length(ink.strokes))
    clock = 0.0
    last = nothing
    for (i, s) in enumerate(ink.strokes)
        pts = s.points
        if isempty(pts)
            out[i] = Float64[]
            continue
        end
        if _hastime(s)
            raw = Float64[something(p.t) * unit for p in pts]
            gap = last === nothing ? 0.0 : clamp(raw[1] - last, 0.0, Float64(maxpause))
            start = clock + gap
            times = similar(raw)
            for k in eachindex(raw)
                times[k] = max(start + raw[k] - raw[1], k == 1 ? start : times[k - 1])
            end
            last = raw[end]
        else
            gap = last === nothing && i == 1 ? 0.0 : min(0.15, Float64(maxpause))
            start = clock + gap
            times = Vector{Float64}(undef, length(pts))
            times[1] = start
            for k in 2:length(pts)
                d = hypot(pts[k].x - pts[k - 1].x, pts[k].y - pts[k - 1].y)
                times[k] = times[k - 1] + 0.6 * d / reference
            end
            last = nothing
        end
        if length(times) > 1 && times[end] - times[1] < 0.05
            times[end] = times[1] + 0.05
        end
        clock = times[end]
        out[i] = times
    end
    return out
end

# --- Settings ------------------------------------------------------------------

_reference(ink::Ink) = _reference(boundingbox(ink))
function _reference(b::BoundingBox)
    h, w = b.ymax - b.ymin, b.xmax - b.xmin
    r = max(h, w / 8)
    return r > 0 ? r : 1.0
end

function _xheight(ink::Ink)
    xh = try
        xheight(ink)
    catch err
        err isa ArgumentError || rethrow()
        nothing
    end
    return xh === nothing || !(xh > 0) ? nothing : Float64(xh)
end

function _baseline(ink::Ink)
    b = try
        baseline(ink)
    catch err
        err isa ArgumentError || rethrow()
        nothing
    end
    return b === nothing ? nothing : Float64(b)
end

function _pmax(inks)
    m = 0.0
    for ink in inks, p in _points(ink)
        p.pressure === nothing || (m = max(m, p.pressure))
    end
    return m
end

# --- SVG ---------------------------------------------------------------------

# Round each coordinate to the quantum and write a relative path.
function _pathdata(io::IO, xs, ys, q::Float64)
    ix = round.(Int, xs ./ q)
    iy = round.(Int, ys ./ q)
    d = _digits(q)
    print(io, "M", _fmt(ix[1] * q, d), " ", _fmt(iy[1] * q, d))
    if length(ix) == 1
        print(io, "l0 0")
        return nothing
    end
    print(io, "l")
    for k in 2:length(ix)
        k > 2 && print(io, " ")
        print(io, _fmt((ix[k] - ix[k - 1]) * q, d), " ", _fmt((iy[k] - iy[k - 1]) * q, d))
    end
    return nothing
end

# Pieces of a stroke drawn as one path each: the whole stroke at the nominal
# width, or runs of segments of the same pressure width, in quarter steps.
function _pieces(s::Stroke, style::_Style)
    n = length(s.points)
    n == 0 && return Tuple{UnitRange{Int},Float64}[]
    w0 = style.linewidth
    if !(style.pressure && style.pmax > 0 && _haspressure(s)) || n == 1
        w = if n == 1 && style.pressure && _haspressure(s)
            _pressurewidth(w0, something(s.points[1].pressure), style.pmax)
        else
            w0
        end
        return [(1:n, w)]
    end
    step = w0 / 4
    widths = [
        round(
            _pressurewidth(
                w0,
                (something(s.points[k].pressure) + something(s.points[k + 1].pressure)) / 2,
                style.pmax,
            ) / step,
        ) * step for k in 1:(n - 1)
    ]
    out = Tuple{UnitRange{Int},Float64}[]
    a = 1
    for k in 2:(n - 1)
        if widths[k] != widths[a]
            push!(out, (a:k, widths[a]))
            a = k
        end
    end
    push!(out, (a:n, widths[a]))
    return out
end

function _strokepaths(io::IO, l::_InkLayer, style::_Style, times)
    q = style.quantum
    for (i, s) in enumerate(l.ink.strokes)
        isempty(s.points) && continue
        for (range, w) in _pieces(s, style)
            xs = Float64[s.points[k].x + l.dx for k in range]
            ys = Float64[s.points[k].y + l.dy for k in range]
            keep = _simplify(xs, ys, 2q)
            print(io, "<path d=\"")
            _pathdata(io, xs[keep], ys[keep], q)
            print(io, "\"")
            w == style.linewidth ||
                print(io, " stroke-width=\"", _fmt(w, _digits(q) + 1), "\"")
            if times !== nothing
                t = times[i]
                t0, t1 = t[first(range)], t[last(range)]
                dot = length(keep) == 1 || (length(range) == 1)
                print(
                    io,
                    dot ? " class=\"d\"" : " class=\"s\" pathLength=\"1\"",
                    " style=\"animation-delay:",
                    _fmt(t0),
                    "s;animation-duration:",
                    _fmt(max(t1 - t0, 0.001)),
                    "s\"",
                )
            end
            print(io, "/>")
        end
    end
    return nothing
end

function _write_layer(io::IO, l::_Highlight, style::_Style)
    q = style.quantum
    print(
        io,
        "<g fill=\"none\" stroke=\"",
        _escape(_paint(l.color, style)),
        "\" stroke-opacity=\"",
        _fmt(l.opacity, 2),
        "\" stroke-linecap=\"round\" stroke-linejoin=\"round\" stroke-width=\"",
        _fmt(l.factor * style.linewidth, _digits(q) + 1),
        "\">",
    )
    for r in l.ranges
        1 <= r.stroke <= length(l.ink.strokes) || continue
        pts = l.ink.strokes[r.stroke].points
        idx = intersect(r.points, eachindex(pts))
        isempty(idx) && continue
        xs = Float64[pts[k].x for k in idx]
        ys = Float64[pts[k].y for k in idx]
        keep = _simplify(xs, ys, 2q)
        print(io, "<path d=\"")
        _pathdata(io, xs[keep], ys[keep], q)
        print(io, "\"/>")
    end
    return print(io, "</g>")
end

function _write_layer(io::IO, l::_Box, style::_Style)
    d = _digits(style.quantum)
    b = l.box
    pad = 1.5 * style.linewidth
    print(
        io,
        "<rect x=\"",
        _fmt(b.xmin - pad, d),
        "\" y=\"",
        _fmt(b.ymin - pad, d),
        "\" width=\"",
        _fmt(b.xmax - b.xmin + 2pad, d),
        "\" height=\"",
        _fmt(b.ymax - b.ymin + 2pad, d),
        "\" fill=\"",
        _escape(_paint(l.color, style)),
        "\" fill-opacity=\"0.08\" stroke=\"",
        _escape(_paint(l.color, style)),
        "\" stroke-width=\"",
        _fmt(0.5 * style.linewidth, d + 1),
        "\"",
    )
    l.dashed && print(io, " stroke-dasharray=\"", _fmt(2 * style.linewidth, d + 1), "\"")
    return print(io, "/>")
end

function _write_layer(io::IO, l::_Label, style::_Style)
    d = _digits(style.quantum)
    print(io, "<text x=\"", _fmt(l.x, d), "\" y=\"", _fmt(l.y, d), "\" font-size=\"")
    print(io, _fmt(l.size, d + 1), "\" fill=\"", _escape(_paint(l.color, style)), "\"")
    l.anchor == "start" || print(io, " text-anchor=\"", l.anchor, "\"")
    return print(io, ">", _escape(l.text), "</text>")
end

function _write_layer(io::IO, l::_Swatch, style::_Style)
    d = _digits(style.quantum)
    return print(
        io,
        "<rect x=\"",
        _fmt(l.x, d),
        "\" y=\"",
        _fmt(l.y - l.size, d),
        "\" width=\"",
        _fmt(l.size, d),
        "\" height=\"",
        _fmt(l.size, d),
        "\" fill=\"",
        _escape(_paint(l.color, style)),
        "\" fill-opacity=\"0.6\"/>",
    )
end

function _ruling(io::IO, kind::Symbol, frame::BoundingBox, spacing, origin, style::_Style)
    kind === :none && return nothing
    d = _digits(style.quantum)
    thin = _fmt(0.25 * style.linewidth, d + 1)
    thick = _fmt(0.5 * style.linewidth, d + 1)
    line(x1, y1, x2, y2, w, op) = print(
        io,
        "<line x1=\"",
        _fmt(x1, d),
        "\" y1=\"",
        _fmt(y1, d),
        "\" x2=\"",
        _fmt(x2, d),
        "\" y2=\"",
        _fmt(y2, d),
        "\" stroke-width=\"",
        w,
        "\" stroke-opacity=\"",
        op,
        "\"/>",
    )
    print(io, "<g class=\"ruling\" stroke=\"", _escape(style.color), "\" fill=\"none\">")
    # Horizontal lines at `origin + k * step`, inside the frame.
    rows(step) =
        (ceil(Int, (frame.ymin - origin) / step)):(floor(Int, (frame.ymax - origin) / step))
    if kind === :baseline
        for k in rows(4spacing)
            y = origin + 4spacing * k
            line(frame.xmin, y, frame.xmax, y, thick, "0.35")
        end
    elseif kind === :lines
        ks =
            (ceil(Int, (frame.ymin - origin) / 4spacing)):(floor(
                Int, (frame.ymax - origin + spacing) / 4spacing
            ))
        for k in ks
            y = origin + 4spacing * k
            frame.ymin <= y <= frame.ymax &&
                line(frame.xmin, y, frame.xmax, y, thin, "0.35")
            y -= spacing
            frame.ymin <= y <= frame.ymax && line(frame.xmin, y, frame.xmax, y, thin, "0.2")
        end
    elseif kind === :grid
        for k in rows(spacing)
            y = origin + spacing * k
            line(frame.xmin, y, frame.xmax, y, thin, "0.2")
        end
        for k in (ceil(Int, frame.xmin / spacing)):(floor(Int, frame.xmax / spacing))
            line(spacing * k, frame.ymin, spacing * k, frame.ymax, thin, "0.2")
        end
    elseif kind === :seyes
        for k in rows(spacing)
            y = origin + spacing * k
            if mod(k, 4) == 0
                line(frame.xmin, y, frame.xmax, y, thick, "0.4")
            else
                line(frame.xmin, y, frame.xmax, y, thin, "0.2")
            end
        end
        for k in (ceil(Int, frame.xmin / 4spacing)):(floor(Int, frame.xmax / 4spacing))
            line(4spacing * k, frame.ymin, 4spacing * k, frame.ymax, thin, "0.3")
        end
    end
    print(io, "</g>")
    return nothing
end

function _animation_style(io::IO, id::String)
    return print(
        io,
        "<style>",
        "#$id .s{stroke-dasharray:1 2;stroke-dashoffset:1.01;animation:$id-a 1s linear both}",
        "#$id .d{opacity:0;animation:$id-o 1s step-end both}",
        "#$id-r:checked~#$id .s{animation-name:$id-b}",
        "#$id-r:checked~#$id .d{animation-name:$id-p}",
        "@keyframes $id-a{from{stroke-dashoffset:1.01}to{stroke-dashoffset:0}}",
        "@keyframes $id-b{from{stroke-dashoffset:1.01}to{stroke-dashoffset:0}}",
        "@keyframes $id-o{from{opacity:0}to{opacity:1}}",
        "@keyframes $id-p{from{opacity:0}to{opacity:1}}",
        "@media (prefers-reduced-motion:reduce){#$id .s,#$id .d{animation:none;stroke-dashoffset:0;opacity:1}}",
        "</style>",
    )
end

function _size(frame::BoundingBox, reference, xh, width, height)
    fw, fh = frame.xmax - frame.xmin, frame.ymax - frame.ymin
    if width === nothing && height === nothing
        k = xh === nothing ? _PX_PER_HEIGHT / reference : _PX_PER_XHEIGHT / xh
        fw * k > _MAX_WIDTH_PX && (k = _MAX_WIDTH_PX / fw)
        return fw * k, fh * k
    elseif height === nothing
        return Float64(width), Float64(width) * fh / fw
    elseif width === nothing
        return Float64(height) * fw / fh, Float64(height)
    end
    return Float64(width), Float64(height)
end

function _check_options(ruling, speed, maxpause, width, height)
    ruling = ruling === :squares ? :grid : ruling
    ruling in _RULINGS || throw(
        ArgumentError(
            "unknown ruling $(repr(ruling)); use one of $(join(repr.(_RULINGS), ", ")) or :squares",
        ),
    )
    speed > 0 || throw(ArgumentError("speed must be positive, got $speed"))
    maxpause >= 0 || throw(ArgumentError("maxpause must not be negative, got $maxpause"))
    for (name, v) in (("width", width), ("height", height))
        v === nothing || v > 0 || throw(ArgumentError("$name must be positive, got $v"))
    end
    return ruling
end

# Build the SVG of a scene. `inks` are the ink layers that are animated and
# measured; the other layers are overlays.
function _rendering(
    layers::Vector{_Layer};
    width=nothing,
    height=nothing,
    ruling::Symbol=:none,
    spacing=nothing,
    pressure::Bool=true,
    background=nothing,
    color=nothing,
    linewidth=nothing,
    margin=nothing,
    animate::Bool=false,
    speed::Real=1.0,
    maxpause::Real=0.5,
    title=nothing,
)
    ruling = _check_options(ruling, speed, maxpause, width, height)
    inklayers = _InkLayer[l for l in layers if l isa _InkLayer]
    any(l -> _haspoints(l.ink), inklayers) ||
        throw(ArgumentError("nothing to render: the ink has no point"))
    content = nothing
    inkbox = nothing
    for l in layers
        e = _extent(l)
        e === nothing && continue
        content = _union(content, e)
        l isa _InkLayer && (inkbox = _union(inkbox, e))
    end
    inkbox = something(inkbox)
    reference = _reference(inkbox)
    main = first(l for l in inklayers if _haspoints(l.ink))
    xh = _xheight(main.ink)
    lw = if linewidth === nothing
        (xh === nothing ? 0.04 * reference : 0.09 * xh)
    else
        Float64(linewidth)
    end
    m = margin === nothing ? 0.1 * reference + lw : Float64(margin)
    frame = BoundingBox(
        content.xmin - m, content.ymin - m, content.xmax + m, content.ymax + m
    )
    q = 10.0^floor(log10(max(frame.xmax - frame.xmin, frame.ymax - frame.ymin) / 2000))
    background = background === nothing ? nothing : _css(background)
    ink_color = if color === nothing
        (background === nothing ? "currentColor" : "#1a1a1a")
    else
        _css(color)
    end
    style = _Style(
        lw, pressure, pressure ? _pmax(l.ink for l in inklayers) : 0.0, ink_color, q
    )
    pxw, pxh = _size(frame, reference, xh, width, height)

    body = IOBuffer()
    d = _digits(q)
    if background !== nothing
        print(
            body,
            "<rect x=\"",
            _fmt(frame.xmin, d),
            "\" y=\"",
            _fmt(frame.ymin, d),
            "\" width=\"",
            _fmt(frame.xmax - frame.xmin, d),
            "\" height=\"",
            _fmt(frame.ymax - frame.ymin, d),
            "\" fill=\"",
            _escape(background),
            "\"/>",
        )
    end
    if ruling !== :none
        sp = spacing === nothing ? (xh === nothing ? reference / 3 : xh) : Float64(spacing)
        sp > 0 || throw(ArgumentError("spacing must be positive, got $sp"))
        bl = _baseline(main.ink)
        origin = bl === nothing ? inkbox.ymax : bl + main.dy
        _ruling(body, ruling, frame, sp, origin, style)
    end
    for l in layers
        (l isa _Highlight || l isa _Box) && _write_layer(body, l, style)
    end
    clock = 0.0
    for l in inklayers
        times = nothing
        if animate
            times = _timeline(l.ink, maxpause, reference)
            for t in times
                t .+= clock
            end
            ends = [t[end] for t in times if !isempty(t)]
            isempty(ends) || (clock = maximum(ends) + min(0.3, Float64(maxpause)))
            for t in times
                t ./= speed
            end
        end
        print(
            body,
            "<g fill=\"none\" stroke=\"",
            _escape(ink_color),
            "\" stroke-width=\"",
            _fmt(lw, d + 1),
            "\" stroke-linecap=\"round\" stroke-linejoin=\"round\">",
        )
        _strokepaths(body, l, style, times)
        print(body, "</g>")
    end
    for l in layers
        (l isa _Label || l isa _Swatch) && _write_layer(body, l, style)
    end
    inner = String(take!(body))
    id = "ic" * bytes2hex(SHA.sha1(inner))[1:10]

    io = IOBuffer()
    print(
        io,
        "<svg xmlns=\"http://www.w3.org/2000/svg\" id=\"",
        id,
        "\" class=\"inkcommons-ink\" width=\"",
        _fmt(pxw, 1),
        "\" height=\"",
        _fmt(pxh, 1),
        "\" viewBox=\"",
        _fmt(frame.xmin, d),
        " ",
        _fmt(frame.ymin, d),
        " ",
        _fmt(frame.xmax - frame.xmin, d),
        " ",
        _fmt(frame.ymax - frame.ymin, d),
        "\" role=\"img\" font-family=\"sans-serif\">",
    )
    title === nothing || print(io, "<title>", _escape(String(title)), "</title>")
    animate && _animation_style(io, id)
    print(io, inner, "</svg>")
    return Rendering(String(take!(io)), id, pxw, pxh, animate)
end

function _title(ink::Ink)
    truth = annotation(ink, "truth")
    return truth === nothing ? "Ink" : "Ink: " * truth
end

# --- Public API ------------------------------------------------------------------

"""
    render(ink; width, height, ruling = :none, spacing, pressure = true,
           background, color, linewidth, margin, animate = false,
           speed = 1.0, maxpause = 0.5) -> Rendering

Draw `ink` as a [`Rendering`](@ref), fitted to a view box with a margin.
`y` points down, as in InkML.

- `width`, `height`: size in pixels. With one of them the other follows the
  aspect ratio. With neither, the x-height is about 27 pixels (the ink
  about 120 pixels high without truth alignment), and the drawing at most
  720 pixels wide.
- `ruling`: paper drawn behind the ink, with the paper names of the capture
  protocol: `:none`, `:baseline` (baselines), `:lines` (writing lines: a
  baseline and an x-height line), `:grid` (squares; `:squares` is the same)
  or `:seyes` (Seyès ruling: a main line every four lines and a vertical
  line every main interline). The lines sit on the estimated
  [`baseline`](@ref) of the ink.
- `spacing`: the x-height of the ruling, in ink units: one line interval
  for `:grid` and `:seyes`, the gap between the two lines of `:lines`.
  Defaults to the estimated [`xheight`](@ref), or a third of the ink
  height without truth alignment.
- `pressure`: when `true` and the strokes carry pressure, the stroke width
  follows it, from a quarter of the nominal width to 1.75 times it.
- `background`: a colour drawn behind the ink. Without it the background
  is transparent and the ink is drawn in `currentColor`, the text colour of
  the page, so it reads on light and dark themes.
- `color`: the ink colour (`currentColor` by default, `"#1a1a1a"` on a
  background), also used for the ruling and the labels. Colours are CSS
  strings or symbols (`"navy"`, `:ivory`, `"#1a1a1a"`) or, once
  ColorTypes.jl or Colors.jl is loaded, any `Colorant`
  (`colorant"navy"`, `RGB(0.1, 0.2, 0.6)`, `RGBA(0, 0, 0, 0.8)`; with
  Colors.jl, any colour space such as `HSL` or `Lab`).
- `linewidth` and `margin` are in ink units.
- `animate`: replay the writing in time, from the T channel, as
  self-contained HTML with no script: a CSS animation of each stroke and a
  *Replay* control. Pauses between strokes are kept but capped at
  `maxpause` seconds; `speed` multiplies the pace. Strokes without time are
  drawn at a steady pace. Readers who ask for reduced motion see the
  finished ink.

```julia
ink = synthesize("La plume", Ecole(); seed = 7)
write("la-plume.svg", render(ink; ruling = :seyes))
write("la-plume.html", render(ink; animate = true, speed = 2))
```

See also [`sidebyside`](@ref). Throws an `ArgumentError` for ink with no
point.
"""
function render(ink::Ink; kwargs...)
    return _rendering(_Layer[_InkLayer(ink, 0.0, 0.0)]; title=_title(ink), kwargs...)
end

"""
    sidebyside(inks...; labels, gap, kwargs...) -> Rendering

Draw several inks in a row, at the same scale, for example the writer's
ink next to the model of a school hand. The inks are aligned on their
estimated baselines when they have truth alignment, on their bottoms
otherwise. `labels` (one string per ink) are written under them; `gap` is
the space between inks, in ink units. The other keywords are those of
[`render`](@ref); with `animate = true` the inks are replayed one after
the other.

```julia
model = synthesize("lune", Ecole(); seed = 1)
sidebyside(ink, model; labels = ["writer", "Ecole"])
```
"""
function sidebyside(inks::Ink...; labels=nothing, gap=nothing, kwargs...)
    isempty(inks) && throw(ArgumentError("sidebyside needs at least one ink"))
    labels === nothing ||
        length(labels) == length(inks) ||
        throw(ArgumentError("give one label per ink"))
    drawn = [ink for ink in inks if _haspoints(ink)]
    isempty(drawn) && throw(ArgumentError("nothing to render: the ink has no point"))
    reference = maximum(_reference(ink) for ink in drawn)
    g = gap === nothing ? 0.5 * reference : Float64(gap)
    layers = _Layer[]
    x = 0.0
    bottom = -Inf
    placed = Tuple{Float64,Float64,BoundingBox}[]
    for ink in inks
        if !_haspoints(ink)
            push!(placed, (x, 0.0, BoundingBox(x, 0, x, 0)))
            continue
        end
        b = boundingbox(ink)
        bl = _baseline(ink)
        dy = -(bl === nothing ? b.ymax : bl)
        dx = x - b.xmin
        push!(layers, _InkLayer(ink, dx, dy))
        moved = _moved(b, dx, dy)
        push!(placed, (dx, dy, moved))
        bottom = max(bottom, moved.ymax)
        x = moved.xmax + g
    end
    if labels !== nothing
        size = 0.25 * reference
        for (label, (_, _, b)) in zip(labels, placed)
            push!(
                layers,
                _Label(
                    (b.xmin + b.xmax) / 2,
                    bottom + 1.4size,
                    String(label),
                    size,
                    "currentColor",
                    "middle",
                ),
            )
        end
    end
    title = join((_title(ink) for ink in inks), " | ")
    return _rendering(layers; title=title, kwargs...)
end

# --- Display -------------------------------------------------------------------

const _SVG = MIME"image/svg+xml"
const _HTML = MIME"text/html"

Base.showable(::_SVG, r::Rendering) = !r.animated
Base.show(io::IO, ::_SVG, r::Rendering) = print(io, r.svg)

function Base.show(io::IO, ::_HTML, r::Rendering)
    if r.animated
        print(
            io,
            "<div class=\"inkcommons-replay\" style=\"display:inline-block\">",
            "<input type=\"checkbox\" id=\"",
            r.id,
            "-r\" style=\"position:absolute;opacity:0;width:1px;height:1px\"/>",
            "<label for=\"",
            r.id,
            "-r\" style=\"cursor:pointer;font:0.85em sans-serif;border:1px solid currentColor;",
            "border-radius:0.3em;padding:0 0.5em;opacity:0.7\" title=\"Replay the writing\">&#8635; Replay</label><br/>",
            r.svg,
            "</div>",
        )
    else
        print(io, r.svg)
    end
    return nothing
end

function Base.show(io::IO, r::Rendering)
    print(io, "Rendering(", round(Int, r.width), "×", round(Int, r.height), " px")
    r.animated && print(io, ", animated")
    return print(io, ")")
end

"""
    write(path, r::Rendering)

Save a rendering: an SVG document for a `.svg` path (an animated rendering
replays once when opened), a complete HTML page for `.html` or `.htm`.
Returns the number of bytes written.
"""
function Base.write(path::AbstractString, r::Rendering)
    ext = lowercase(splitext(path)[2])
    text = if ext == ".svg"
        string("<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n", r.svg, "\n")
    elseif ext == ".html" || ext == ".htm"
        string(
            "<!DOCTYPE html>\n<html lang=\"en\"><head><meta charset=\"utf-8\">",
            "<title>InkCommons ink</title></head><body>",
            sprint(show, _HTML(), r),
            "</body></html>\n",
        )
    else
        throw(ArgumentError("write a rendering to a .svg or .html file, not $(repr(path))"))
    end
    return write(path, text)
end

Base.showable(::_SVG, ink::Ink) = _haspoints(ink)
Base.showable(::_HTML, ink::Ink) = _haspoints(ink)
Base.show(io::IO, m::_SVG, ink::Ink) = show(io, m, render(ink))
Base.show(io::IO, m::_HTML, ink::Ink) = show(io, m, render(ink))

function Base.show(io::IO, ink::Ink)
    n = sum(length, ink.strokes; init=0)
    print(io, "Ink(", length(ink.strokes), " strokes, ", n, " points")
    truth = annotation(ink, "truth")
    truth === nothing || print(io, ", ", repr(truth))
    return print(io, ")")
end
