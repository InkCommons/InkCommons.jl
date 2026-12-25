# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# A JSON Schema (draft 2020-12) validator for exactly the keywords of the
# style profile schema v1 (`style-profile.v1.json`, vendored from the
# recognition repository). It has no dependency. A keyword outside this set
# is an error, so that a schema update cannot be half-checked silently.

const SCHEMA_ANNOTATIONS = Set(["\$schema", "\$id", "\$defs", "title", "description"])

const SCHEMA_KEYWORDS = Set([
    "\$ref",
    "type",
    "const",
    "enum",
    "minimum",
    "maximum",
    "minLength",
    "maxLength",
    "pattern",
    "items",
    "minItems",
    "maxItems",
    "uniqueItems",
    "properties",
    "additionalProperties",
    "required",
    "minProperties",
    "propertyNames",
    "dependentRequired",
    "allOf",
    "anyOf",
    "oneOf",
    "not",
    "if",
    "then",
    "else",
    "unevaluatedProperties",
])

"""The parsed style profile schema v1 and a cache of its patterns."""
struct Schema
    root::Dict{String,Any}
    patterns::Dict{String,Regex}
end

const STYLE_SCHEMA_PATH = joinpath(@__DIR__, "style-profile.v1.json")
const STYLE_SCHEMA = Ref{Union{Nothing,Schema}}(nothing)
const STYLE_SCHEMA_LOCK = ReentrantLock()

function _style_schema()
    return lock(STYLE_SCHEMA_LOCK) do
        s = STYLE_SCHEMA[]
        if s === nothing
            root = _plain(JSON.parsefile(STYLE_SCHEMA_PATH))
            _check_keywords(root)
            s = Schema(root, Dict{String,Regex}())
            STYLE_SCHEMA[] = s
        end
        return s
    end
end

# JSON values as plain `Dict{String,Any}` and `Vector{Any}`.
_plain(x::AbstractDict) = Dict{String,Any}(String(k) => _plain(v) for (k, v) in x)
_plain(x::AbstractVector) = Any[_plain(v) for v in x]
_plain(x::AbstractString) = String(x)
_plain(x) = x

# Every keyword of the schema is one this validator implements.
function _check_keywords(s)
    s isa Bool && return nothing
    s isa AbstractDict || error("a schema must be an object or a boolean")
    for (k, v) in s
        if k in SCHEMA_ANNOTATIONS
            k == "\$defs" && foreach(_check_keywords, values(v))
        elseif k in SCHEMA_KEYWORDS
            if k in (
                "items",
                "additionalProperties",
                "propertyNames",
                "not",
                "if",
                "then",
                "else",
                "unevaluatedProperties",
            )
                _check_keywords(v)
            elseif k in ("allOf", "anyOf", "oneOf")
                foreach(_check_keywords, v)
            elseif k == "properties"
                foreach(_check_keywords, values(v))
            end
        else
            error("unsupported JSON Schema keyword \"$k\" in the style profile schema")
        end
    end
    return nothing
end

_isnumber(x) = x isa Real && !(x isa Bool)

# JSON equality: numbers by value, booleans apart from numbers.
_jsoneq(a, b) = false
_jsoneq(a::Bool, b::Bool) = a == b
_jsoneq(a::Real, b::Real) = _isnumber(a) && _isnumber(b) && a == b
_jsoneq(a::AbstractString, b::AbstractString) = a == b
_jsoneq(::Nothing, ::Nothing) = true
function _jsoneq(a::AbstractVector, b::AbstractVector)
    return length(a) == length(b) && all(_jsoneq(x, y) for (x, y) in zip(a, b))
end
function _jsoneq(a::AbstractDict, b::AbstractDict)
    return length(a) == length(b) && all(haskey(b, k) && _jsoneq(v, b[k]) for (k, v) in a)
end

function _hastype(x, t::AbstractString)
    t == "object" && return x isa AbstractDict
    t == "array" && return x isa AbstractVector
    t == "string" && return x isa AbstractString
    t == "boolean" && return x isa Bool
    t == "null" && return x === nothing
    t == "number" && return _isnumber(x)
    t == "integer" && return _isnumber(x) && isfinite(x) && isinteger(x)
    return error("unknown JSON type \"$t\" in the style profile schema")
end

function _resolve(schema::Schema, ref::AbstractString)
    startswith(ref, "#/") || error("unsupported schema reference \"$ref\"")
    at = schema.root
    for part in split(ref[3:end], '/')
        at = at[replace(part, "~1" => "/", "~0" => "~")]
    end
    return at
end

function _regex(schema::Schema, pattern::String)
    return get!(() -> Regex(pattern), schema.patterns, pattern)
end

_pointer(path, key) = string(path, "/", replace(string(key), "~" => "~0", "/" => "~1"))

# Validate `x` against the subschema `s`. Returns `(error, evaluated)`: the
# first error message (or `nothing`) and the object properties evaluated by
# `s`, for `unevaluatedProperties`.
function _validate(schema::Schema, s, x, path::String)
    evaluated = Set{String}()
    s === true && return (nothing, evaluated)
    s === false && return ("$path: no value is allowed here", evaluated)
    fail(msg) = (string(isempty(path) ? "/" : path, ": ", msg), evaluated)
    function absorb(r)
        r[1] === nothing && union!(evaluated, r[2])
        return r[1]
    end
    if haskey(s, "\$ref")
        e = absorb(_validate(schema, _resolve(schema, s["\$ref"]), x, path))
        e === nothing || return (e, evaluated)
    end
    if haskey(s, "type")
        types = s["type"] isa AbstractVector ? s["type"] : [s["type"]]
        any(t -> _hastype(x, t), types) ||
            return fail("expected $(join(types, " or ")), got $(_jsontype(x))")
    end
    haskey(s, "const") &&
        !_jsoneq(x, s["const"]) &&
        return fail("expected $(JSON.json(s["const"]))")
    haskey(s, "enum") &&
        !any(v -> _jsoneq(x, v), s["enum"]) &&
        return fail("expected one of $(JSON.json(s["enum"]))")
    if _isnumber(x)
        haskey(s, "minimum") && x < s["minimum"] && return fail("below $(s["minimum"])")
        haskey(s, "maximum") && x > s["maximum"] && return fail("above $(s["maximum"])")
    end
    if x isa AbstractString
        n = length(x)
        haskey(s, "minLength") &&
            n < s["minLength"] &&
            return fail("shorter than $(s["minLength"]) characters")
        haskey(s, "maxLength") &&
            n > s["maxLength"] &&
            return fail("longer than $(s["maxLength"]) characters")
        haskey(s, "pattern") &&
            !occursin(_regex(schema, s["pattern"]), x) &&
            return fail("does not match $(s["pattern"])")
    end
    if x isa AbstractVector
        haskey(s, "minItems") &&
            length(x) < s["minItems"] &&
            return fail("fewer than $(s["minItems"]) items")
        haskey(s, "maxItems") &&
            length(x) > s["maxItems"] &&
            return fail("more than $(s["maxItems"]) items")
        if get(s, "uniqueItems", false) === true
            for i in eachindex(x), j in firstindex(x):(i - 1)
                _jsoneq(x[i], x[j]) && return fail("items $j and $i are equal")
            end
        end
        if haskey(s, "items")
            for (i, v) in enumerate(x)
                e = _validate(schema, s["items"], v, _pointer(path, i - 1))[1]
                e === nothing || return (e, evaluated)
            end
        end
    end
    if x isa AbstractDict
        for k in get(s, "required", ())
            haskey(x, k) || return fail("missing property \"$k\"")
        end
        haskey(s, "minProperties") &&
            length(x) < s["minProperties"] &&
            return fail("fewer than $(s["minProperties"]) properties")
        for (k, deps) in get(s, "dependentRequired", Dict())
            haskey(x, k) || continue
            for d in deps
                haskey(x, d) || return fail("\"$k\" requires property \"$d\"")
            end
        end
        if haskey(s, "propertyNames")
            for k in keys(x)
                e = _validate(schema, s["propertyNames"], k, _pointer(path, k))[1]
                e === nothing || return fail("property name \"$k\": $e")
            end
        end
        properties = get(s, "properties", Dict())
        for (k, v) in x
            if haskey(properties, k)
                e = _validate(schema, properties[k], v, _pointer(path, k))[1]
                e === nothing || return (e, evaluated)
                push!(evaluated, k)
            elseif haskey(s, "additionalProperties")
                e = _validate(schema, s["additionalProperties"], v, _pointer(path, k))[1]
                e === nothing || return if s["additionalProperties"] === false
                    fail("unexpected property \"$k\"")
                else
                    (e, evaluated)
                end
                push!(evaluated, k)
            end
        end
    end
    for sub in get(s, "allOf", ())
        e = absorb(_validate(schema, sub, x, path))
        e === nothing || return (e, evaluated)
    end
    if haskey(s, "anyOf")
        errors = String[]
        for sub in s["anyOf"]
            e = absorb(_validate(schema, sub, x, path))
            e === nothing || push!(errors, e)
        end
        length(errors) == length(s["anyOf"]) &&
            return fail("matches none of the alternatives ($(first(errors)))")
    end
    if haskey(s, "oneOf")
        passed = [_validate(schema, sub, x, path) for sub in s["oneOf"]]
        ok = filter(r -> r[1] === nothing, passed)
        length(ok) == 1 || return fail(
            if isempty(ok)
                "matches none of the alternatives ($(first(passed)[1]))"
            else
                "matches $(length(ok)) alternatives, expected exactly one"
            end,
        )
        union!(evaluated, ok[1][2])
    end
    if haskey(s, "not")
        _validate(schema, s["not"], x, path)[1] === nothing &&
            return fail("matches a forbidden form")
    end
    if haskey(s, "if")
        cond = _validate(schema, s["if"], x, path)
        if cond[1] === nothing
            union!(evaluated, cond[2])
            if haskey(s, "then")
                e = absorb(_validate(schema, s["then"], x, path))
                e === nothing || return (e, evaluated)
            end
        elseif haskey(s, "else")
            e = absorb(_validate(schema, s["else"], x, path))
            e === nothing || return (e, evaluated)
        end
    end
    if x isa AbstractDict && haskey(s, "unevaluatedProperties")
        for (k, v) in x
            k in evaluated && continue
            e = _validate(schema, s["unevaluatedProperties"], v, _pointer(path, k))[1]
            e === nothing || return if s["unevaluatedProperties"] === false
                fail("unexpected property \"$k\"")
            else
                (e, evaluated)
            end
            push!(evaluated, k)
        end
    end
    return (nothing, evaluated)
end

function _jsontype(x)
    x isa AbstractDict && return "object"
    x isa AbstractVector && return "array"
    x isa AbstractString && return "string"
    x isa Bool && return "boolean"
    x === nothing && return "null"
    _isnumber(x) && return isinteger(x) ? "integer" : "number"
    return string(typeof(x))
end

"""
    _schema_error(document) -> Union{Nothing,String}

The first violation of the style profile schema v1 in `document`, or
`nothing` when it is valid.
"""
function _schema_error(document)
    schema = _style_schema()
    return _validate(schema, schema.root, document, "")[1]
end
