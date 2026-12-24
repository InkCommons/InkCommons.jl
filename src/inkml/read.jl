# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# InkML reader for the InkCommons profile v1. It keeps everything it reads
# and throws an InkMLError for any construct it could not keep.

const INKML_NS = "http://www.w3.org/2003/InkML"

# Annotation types of the profile that occur at most once in a document.
const _PROFILE_ANNOTATIONS = ("truth", "source", "hand", "seed", "language", PROFILE_TYPE)

const _NUMBER = r"^[+-]?(?:\d+\.?\d*|\.\d+)(?:[eE][+-]?\d+)?$"

"""
    read(io::IO, ::Type{Ink}) -> Ink
    read(path::AbstractString, ::Type{Ink}) -> Ink

Read an InkML document of the InkCommons profile v1. Every physical trace
becomes one [`Stroke`](@ref), in document order through nested trace
groups; channels, trace identifiers, groups, annotations (with their text
unchanged) and the capture timestamp are kept.

Throws an [`InkMLError`](@ref) for malformed documents, profile
inconsistencies (such as a `traceIds` table that does not match the
traces), and constructs that cannot be kept without loss: difference or
wildcard encodings, channels other than `X`, `Y`, `T`, `F`, `OTx` and
`OTy`, definitions, brushes, context references, DTDs and annotation XML.
XML comments are not kept. No external data is ever fetched.
"""
function Base.read(io::IO, ::Type{Ink})
    text = read(io, String)
    doc = try
        XML.parse(text, XML.Node)
    catch err
        err isa InterruptException && rethrow()
        throw(InkMLError("malformed XML: " * sprint(showerror, err)))
    end
    return _read_document(doc)
end

mutable struct _ReadState
    channels::Union{Nothing,Vector{TraceChannel}}
    timestamp::Union{Nothing,String}
    strokes::Vector{Stroke}
    ids::Set{String}
end

function _read_document(doc::XML.Node)
    root = nothing
    for node in XML.children(doc)
        kind = XML.nodetype(node)
        if kind === XML.Element
            root === nothing || throw(InkMLError("more than one root element"))
            root = node
        elseif kind === XML.DTD
            throw(InkMLError("document type declarations are not supported"))
        elseif kind === XML.Text
            _blank(node) || throw(InkMLError("text outside the root element"))
        end
    end
    root === nothing && throw(InkMLError("no root element"))
    XML.tag(root) == "ink" || throw(InkMLError("the root element is not ink"))
    _check_attributes(root, ("xmlns",))
    _attribute(root, "xmlns") == INKML_NS ||
        throw(InkMLError("the ink element is not in the InkML namespace $INKML_NS"))

    state = _ReadState(nothing, nothing, Stroke[], Set{String}())
    annotations = Annotation[]
    layout = LayoutItem[]
    for node in _elements(root)
        name = XML.tag(node)
        if name == "annotation"
            push!(annotations, _read_annotation(node))
        elseif name == "context"
            _read_context!(state, node)
        elseif name == "traceFormat"
            _set_format!(state, node)
        elseif name == "trace" || name == "traceGroup"
            push!(layout, _read_trace_or_group!(state, node))
        else
            throw(InkMLError("unsupported element <$name>"))
        end
    end
    _check_unique_annotations(annotations)
    channels = something(state.channels, [TraceChannel("X"), TraceChannel("Y")])
    ink = try
        Ink(state.strokes, channels, annotations, layout, state.timestamp)
    catch err
        err isa ArgumentError || rethrow()
        throw(InkMLError(err.msg))
    end
    _check_profile(ink)
    return ink
end

# ------------------------------------------------------------------ helpers

_blank(node::XML.Node) = all(isspace, something(XML.value(node), ""))

_attribute(node::XML.Node, key::AbstractString) = get(node, key, nothing)

function _attribute_pairs(node::XML.Node)
    attrs = XML.attributes(node)
    attrs === nothing && return Pair{String,String}[]
    return Pair{String,String}[String(k) => String(v) for (k, v) in attrs]
end

function _check_attributes(node::XML.Node, allowed)
    for (k, _) in _attribute_pairs(node)
        k in allowed || throw(InkMLError("unsupported attribute $k on <$(XML.tag(node))>"))
    end
    return nothing
end

"""Elements directly inside `node`; comments are skipped, other content is refused."""
function _elements(node::XML.Node)
    out = XML.Node[]
    for sub in XML.children(node)
        kind = XML.nodetype(sub)
        if kind === XML.Element
            push!(out, sub)
        elseif kind === XML.Text || kind === XML.CData
            kind === XML.Text && _blank(sub) ||
                throw(InkMLError("unexpected text in <$(XML.tag(node))>"))
        elseif kind !== XML.Comment
            throw(InkMLError("unsupported $(kind) in <$(XML.tag(node))>"))
        end
    end
    return out
end

"""Character data of an element (text and CDATA, comments skipped)."""
function _text(node::XML.Node)
    io = IOBuffer()
    for sub in XML.children(node)
        kind = XML.nodetype(sub)
        if kind === XML.Text || kind === XML.CData
            print(io, something(XML.value(sub), ""))
        elseif kind !== XML.Comment
            throw(InkMLError("unexpected markup in <$(XML.tag(node))>"))
        end
    end
    return String(take!(io))
end

function _register_id!(state::_ReadState, id)
    id === nothing && return nothing
    id in state.ids && throw(InkMLError("duplicate xml:id $(repr(id))"))
    push!(state.ids, id)
    return nothing
end

# -------------------------------------------------------------- elements

function _read_annotation(node::XML.Node)
    type = _attribute(node, "type")
    type === nothing && throw(InkMLError("annotation without a type"))
    attrs = filter(p -> p.first != "type", _attribute_pairs(node))
    return Annotation(String(type), _text(node), attrs)
end

function _check_unique_annotations(annotations::Vector{Annotation})
    for type in _PROFILE_ANNOTATIONS
        count(a -> a.type == type, annotations) <= 1 ||
            throw(InkMLError("more than one $type annotation"))
    end
    return nothing
end

function _read_context!(state::_ReadState, node::XML.Node)
    _check_attributes(node, ())
    for sub in _elements(node)
        name = XML.tag(sub)
        if name == "traceFormat"
            _set_format!(state, sub)
        elseif name == "timestamp"
            _check_attributes(sub, ("xml:id", "timeString"))
            _attribute(sub, "xml:id") == "start" ||
                throw(InkMLError("the capture timestamp must have the xml:id \"start\""))
            ts = _attribute(sub, "timeString")
            ts === nothing && throw(InkMLError("timestamp without timeString"))
            state.timestamp === nothing || throw(InkMLError("more than one timestamp"))
            _register_id!(state, "start")
            state.timestamp = String(ts)
        else
            throw(InkMLError("unsupported element <$name> in <context>"))
        end
    end
    return nothing
end

function _set_format!(state::_ReadState, node::XML.Node)
    isempty(state.strokes) ||
        throw(InkMLError("the trace format must come before the traces"))
    state.channels === nothing || throw(InkMLError("only one trace format is supported"))
    _check_attributes(node, ())
    channels = TraceChannel[]
    for sub in _elements(node)
        XML.tag(sub) == "channel" ||
            throw(InkMLError("unsupported element <$(XML.tag(sub))> in <traceFormat>"))
        attrs = _attribute_pairs(sub)
        i = findfirst(p -> p.first == "name", attrs)
        i === nothing && throw(InkMLError("channel without a name"))
        push!(channels, TraceChannel(attrs[i].second, deleteat!(attrs, i)))
    end
    try
        _check_channels(channels)
    catch err
        err isa ArgumentError || rethrow()
        throw(InkMLError(err.msg))
    end
    state.channels = channels
    return nothing
end

function _read_trace_or_group!(state::_ReadState, node::XML.Node)
    if XML.tag(node) == "trace"
        _check_attributes(node, ("xml:id",))
        id = _attribute(node, "xml:id")
        _register_id!(state, id)
        channels = something(state.channels, [TraceChannel("X"), TraceChannel("Y")])
        state.channels = channels
        stroke = Stroke(
            _parse_points(_text(node), channels), id === nothing ? nothing : String(id)
        )
        push!(state.strokes, stroke)
        return length(state.strokes)
    end
    _check_attributes(node, ("xml:id",))
    id = _attribute(node, "xml:id")
    _register_id!(state, id)
    members = LayoutItem[]
    annotations = Annotation[]
    for sub in _elements(node)
        name = XML.tag(sub)
        if name == "annotation"
            push!(annotations, _read_annotation(sub))
        elseif name == "trace" || name == "traceGroup"
            push!(members, _read_trace_or_group!(state, sub))
        else
            throw(InkMLError("unsupported element <$name> in <traceGroup>"))
        end
    end
    return TraceGroup(id, members; annotations)
end

function _parse_points(text::AbstractString, channels::Vector{TraceChannel})
    points = Point[]
    all(isspace, text) && return points
    names = [c.name for c in channels]
    slot(name) = something(findfirst(==(name), names), 0)
    ix, iy, it, iF, itx, ity = slot.(("X", "Y", "T", "F", "OTx", "OTy"))
    values = Vector{Float64}(undef, length(names))
    for sample in eachsplit(text, ',')
        k = 0
        for token in eachsplit(sample)
            k += 1
            k <= length(values) || break
            occursin(_NUMBER, token) || throw(
                InkMLError(
                    "unsupported trace value $(repr(token)) (only explicit numbers)"
                ),
            )
            values[k] = parse(Float64, token)
        end
        k == length(values) || throw(
            InkMLError(
                "a trace sample has a wrong number of values for $(length(names)) channels",
            ),
        )
        t = it == 0 ? nothing : values[it]
        f = iF == 0 ? nothing : values[iF]
        tilt = itx == 0 ? nothing : (values[itx], values[ity])
        push!(points, Point(values[ix], values[iy], t, f, tilt))
    end
    return points
end

function _check_profile(ink::Ink)
    i = findfirst(a -> a.type == PROFILE_TYPE, ink.annotations)
    i === nothing && return nothing
    a = ink.annotations[i]
    a.attributes == ["encoding" => "application/json"] || throw(
        InkMLError("the $PROFILE_TYPE annotation needs encoding=\"application/json\" only"),
    )
    ids = _profile_trace_ids(a.text)
    isempty(ids) && return nothing
    length(ids) == length(ink) ||
        throw(InkMLError("traceIds has $(length(ids)) entries for $(length(ink)) traces"))
    for (k, (expected, s)) in enumerate(zip(ids, ink.strokes))
        expected == s.id || throw(
            InkMLError(
                "traceIds entry $(k - 1) is $(repr(expected)), the trace has $(repr(s.id))",
            ),
        )
    end
    return nothing
end
