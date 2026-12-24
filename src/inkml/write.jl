# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# InkML writer for the InkCommons profile v1.

"""
    write(io::IO, ink::Ink) -> Int
    write(path::AbstractString, ink::Ink) -> Int

Write `ink` as an InkML document of the InkCommons profile v1 and return the
number of bytes written. Every stroke, point value, channel, trace
identifier, trace attribute, trace group, annotation, preserved element
(verbatim) and the capture timestamp are written, so that `read(io, Ink)`
gives back an equal `Ink`. Numbers use plain decimal notation that reads
back as the same `Float64`; values of `type="integer"` channels are
rounded to the nearest integer (they only differ after resampling).

The layout is normalised: the context with the default trace format first,
then the annotations, the preserved elements and the traces.

Throws an `ArgumentError` for a non-finite coordinate or channel value.
"""
function Base.write(io::IO, ink::Ink)
    out = IOBuffer()
    println(out, """<?xml version="1.0" encoding="UTF-8"?>""")
    println(out, """<ink xmlns="$INKML_NS">""")
    _write_context(out, ink)
    for a in ink.annotations
        _write_annotation(out, a, 1)
    end
    for xml in ink.preserved
        println(out, "  ", xml)
    end
    for item in ink.layout
        _write_item(out, ink, item, 1)
    end
    println(out, "</ink>")
    return write(io, take!(out))
end

_indent(io::IO, level::Int) = print(io, "  "^level)

function _write_context(io::IO, ink::Ink)
    println(io, "  <context>")
    println(io, "    <traceFormat>")
    for c in ink.channels
        _indent(io, 3)
        print(io, "<channel name=\"", _escape_attribute(c.name), "\"")
        _write_attributes(io, c.attributes)
        println(io, "/>")
    end
    println(io, "    </traceFormat>")
    if ink.timestamp !== nothing
        println(
            io,
            "    <timestamp xml:id=\"start\" timeString=\"",
            _escape_attribute(ink.timestamp),
            "\"/>",
        )
    end
    println(io, "  </context>")
    return nothing
end

function _write_attributes(io::IO, attributes)
    for (k, v) in attributes
        print(io, " ", k, "=\"", _escape_attribute(v), "\"")
    end
    return nothing
end

function _write_annotation(io::IO, a::Annotation, level::Int)
    _indent(io, level)
    print(io, "<annotation type=\"", _escape_attribute(a.type), "\"")
    _write_attributes(io, a.attributes)
    println(io, ">", _escape_text(a.text), "</annotation>")
    return nothing
end

function _write_item(io::IO, ink::Ink, i::Int, level::Int)
    s = ink.strokes[i]
    _indent(io, level)
    print(io, "<trace")
    s.id === nothing || print(io, " xml:id=\"", _escape_attribute(s.id), "\"")
    _write_attributes(io, s.attributes)
    print(io, ">")
    _write_points(io, s, channels(ink, i))
    println(io, "</trace>")
    return nothing
end

function _write_item(io::IO, ink::Ink, g::TraceGroup, level::Int)
    _indent(io, level)
    print(io, "<traceGroup")
    g.id === nothing || print(io, " xml:id=\"", _escape_attribute(g.id), "\"")
    println(io, ">")
    for a in g.annotations
        _write_annotation(io, a, level + 1)
    end
    for member in g.members
        _write_item(io, ink, member, level + 1)
    end
    _indent(io, level)
    println(io, "</traceGroup>")
    return nothing
end

function _write_points(io::IO, s::Stroke, channels::Vector{TraceChannel})
    for (k, p) in enumerate(s.points)
        k > 1 && print(io, ", ")
        for (j, c) in enumerate(channels)
            j > 1 && print(io, " ")
            print(io, _format_value(_channel_value(p, c.name), c))
        end
    end
    return nothing
end

function _channel_value(p::Point, name::String)
    name == "X" && return p.x
    name == "Y" && return p.y
    name == "T" && return something(p.t)
    name == "F" && return something(p.pressure)
    name == "OTx" && return something(p.tilt)[1]
    return something(p.tilt)[2]
end

"""Value text for a channel: rounded to an integer for `type="integer"` channels."""
function _format_value(v::Float64, c::TraceChannel)
    integer = any(p -> p == ("type" => "integer"), c.attributes)
    return _decimal(integer && isfinite(v) ? round(v) : v)
end

"""
Plain decimal text of `v` (no exponent) that parses back to the same
`Float64`, without a trailing `.0`.
"""
function _decimal(v::Float64)
    isfinite(v) || throw(ArgumentError("InkML cannot hold the value $v"))
    s = string(v)
    m = match(r"^(-?)(\d+)(?:\.(\d+))?e(-?\d+)$", s)
    if m === nothing
        return endswith(s, ".0") ? s[1:(end - 2)] : s
    end
    sign = something(m[1])
    whole = something(m[2])
    frac = something(m[3], "")
    exponent = something(m[4])
    ds = whole * frac
    point = length(whole) + parse(Int, exponent)
    body = if point <= 0
        "0." * "0"^(-point) * ds
    elseif point >= length(ds)
        ds * "0"^(point - length(ds))
    else
        ds[1:point] * "." * ds[(point + 1):end]
    end
    if occursin('.', body)
        body = rstrip(rstrip(body, '0'), '.')
    end
    return sign * body
end

function _escape_text(s::AbstractString)
    return replace(s, '&' => "&amp;", '<' => "&lt;", '>' => "&gt;", '\r' => "&#13;")
end

function _escape_attribute(s::AbstractString)
    return replace(
        s,
        '&' => "&amp;",
        '<' => "&lt;",
        '>' => "&gt;",
        '"' => "&quot;",
        '\r' => "&#13;",
        '\n' => "&#10;",
        '\t' => "&#9;",
    )
end
