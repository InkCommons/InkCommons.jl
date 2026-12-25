# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# Style profiles (graphometry, ADR 0043 of the recognition repository)
# through `inkcommons_style_profile` and `inkcommons_style_population` of the
# C interface (ADR 0048). Profiles stay JSON documents of the style profile
# format v1: the measures, the pooling rules and the fit belong to the
# native engine, and this file only checks, stores and reads them.

"""The fewest writers of a publishable population (ADR 0043)."""
const MIN_POPULATION_WRITERS = 5

# Marks a pooled population profile, built without the schema check.
struct Unchecked end

"""
    StyleProfile(document::AbstractDict)

A handwriting style profile in the format `inkcommons-style-profile`
version 1 (`schema/style-profile.v1.json` of the recognition repository):
measures of how one writer writes, or of a population of writers. No ink,
no text and no per-sample values are kept, only summaries.

The constructor checks `document` against the schema and throws an
`ArgumentError` when it is not a valid profile. Build one with
[`profile`](@ref), read one with `read(path, StyleProfile)`.

# Fields

- `scope`: `:individual` (one writer) or `:population`.
- `catalogue`: the measure catalogue, such as
  `"inkcommons-graphometry-measures/1"`.
- `created`: the month of creation, `"YYYY-MM"`.
- `classification`: `:personal` (an individual profile) or `:aggregate`.
- `publishable`: whether the profile may leave the machine (a population
  of at least 5 writers).
- `document`: the whole profile as JSON (`Dict{String,Any}`).

An individual profile is personal data: keep it on the writer's machine.
See also [`measures`](@ref), [`letters`](@ref), [`joins`](@ref),
[`population`](@ref), [`compare`](@ref), [`synthesize`](@ref).
"""
struct StyleProfile
    scope::Symbol
    catalogue::String
    created::String
    classification::Symbol
    publishable::Bool
    document::Dict{String,Any}
    function StyleProfile(document::AbstractDict)
        doc = _plain(document)
        e = _schema_error(doc)
        e === nothing || throw(ArgumentError("not a valid style profile v1: $e"))
        return StyleProfile(Unchecked(), doc)
    end
    # The pooled profile of a population in memory, which keeps the values
    # of elements measured by fewer than 5 writers: not a file format.
    function StyleProfile(::Unchecked, doc::Dict{String,Any})
        privacy = doc["privacy"]
        return new(
            Symbol(doc["scope"]),
            doc["catalogue"],
            doc["created"],
            Symbol(privacy["classification"]),
            privacy["publishable"],
            doc,
        )
    end
end

Base.:(==)(a::StyleProfile, b::StyleProfile) = a.document == b.document
Base.hash(p::StyleProfile, h::UInt) = hash(p.document, hash(:StyleProfile, h))

function Base.show(io::IO, p::StyleProfile)
    n = length(get(p.document, "measures", Dict()))
    return print(
        io,
        "StyleProfile(",
        p.scope,
        ", ",
        p.created,
        ", ",
        p.classification,
        ", ",
        n,
        n == 1 ? " measure)" : " measures)",
    )
end

"""
    PopulationProfile

A population of writers pooled from individual [`StyleProfile`](@ref)s by
[`population`](@ref), or read from a file with
`read(path, PopulationProfile)`.

# Fields

- `profile`: the pooled [`StyleProfile`](@ref) (scope `:population`).
  Built by [`population`](@ref), it keeps the values of elements measured
  by fewer than 5 writers, so it stays in memory: only `exported` is ever
  written.
- `exported`: the publishable form of the population (elements measured
  by fewer than 5 writers reduced to their status), or `nothing` below 5
  writers.
- `writers`: per element path (such as `"measures/word.slant"`), the
  number of writers who measured it. Empty for a population read from a
  file.
- `members`: the individual profiles of the writers, kept in memory only
  (never written) so that [`compare`](@ref) can give percentiles. Empty
  for a population read from a file.
"""
struct PopulationProfile
    profile::StyleProfile
    exported::Union{Nothing,StyleProfile}
    writers::Dict{String,Int}
    members::Vector{StyleProfile}
end

function Base.:(==)(a::PopulationProfile, b::PopulationProfile)
    return a.profile == b.profile &&
           a.exported == b.exported &&
           a.writers == b.writers &&
           a.members == b.members
end
function Base.hash(p::PopulationProfile, h::UInt)
    return hash((p.profile, p.exported, p.writers, p.members), hash(:PopulationProfile, h))
end

"""
    nwriters(pop::PopulationProfile) -> Int

The number of writers pooled in `pop`.
"""
nwriters(pop::PopulationProfile) = Int(pop.profile.document["population"]["writers"])

function Base.show(io::IO, pop::PopulationProfile)
    n = nwriters(pop)
    return print(
        io,
        "PopulationProfile(",
        n,
        n == 1 ? " writer, " : " writers, ",
        pop.profile.created,
        pop.exported === nothing ? ", not publishable)" : ", publishable)",
    )
end

"""
    measures(p) -> Dict{String,Any}

The scalar measures of a [`StyleProfile`](@ref) or
[`PopulationProfile`](@ref), by name (such as `"word.slant"`): each a
summary with `status` (`"ok"` when there is enough ink), `kind`, `unit`,
`n` and, when measured, `within` (`mean`, `sd` over the samples) and, for
a population, `between` (over the writers). A copy: changing it does not
change the profile.
"""
measures(p::StyleProfile) = _section(p, "measures")
measures(pop::PopulationProfile) = measures(pop.profile)

"""
    letters(p::StyleProfile) -> Dict{String,Any}
    letters(pop::PopulationProfile) -> Dict{String,Any}

The letter forms of a style profile, by letter: allographs with their
frequency, geometry (height, width, baseline offset in x-heights), stroke
count and stroke shapes. A copy of that section of the profile.
"""
letters(p::StyleProfile) = _section(p, "letters")
letters(pop::PopulationProfile) = letters(pop.profile)

"""
    joins(p) -> Dict{String,Any}

The joins of a style profile, by letter pair (such as `"an"`) or letter
class pair (such as `"ascender>body"`): connection rate, entry and exit
heights, with the class a pair falls back to when it has too few
instances. A copy of that section of the profile.
"""
joins(p::StyleProfile) = _section(p, "joins")
joins(pop::PopulationProfile) = joins(pop.profile)

function _section(p::StyleProfile, key)
    return deepcopy(get(p.document, key, Dict{String,Any}()))::Dict{String,Any}
end

# ---------------------------------------------------------------------------
# Building profiles and populations.

const MONTH = r"^[0-9]{4}-(0[1-9]|1[0-2])$"

_this_month() = Libc.strftime("%Y-%m", time())

function _month(created)
    occursin(MONTH, created) ||
        throw(ArgumentError("created must be a month \"YYYY-MM\", got $(repr(created))"))
    return String(created)
end

"""
    profile(samples; texts=nothing, language=nothing, created, seed=nothing,
            bootstrap=nothing, engine=default_engine()) -> StyleProfile

Measure the handwriting style of one writer from lines of their ink.

`samples` is a vector of [`Ink`](@ref), one line each, and `texts` the
text of each line (by default the `truth` annotation of each ink). Each
line is aligned to its text by the engine's text model, which finds the
ink of every letter, then the lines are measured together: slant,
proportions, spacing, baseline, letter forms, joins, marks and, when the
ink has them, timing and pressure. Lines that cannot be aligned still give
the line and word measures; `p.document["input"]["alignment"]` is
`"forced"` when at least one line was aligned, `"none"` otherwise.

`language` (such as `"fr"`) applies to every line; by default each ink's
`language` annotation is used. `created` is the month `"YYYY-MM"` (this
month by default; no day is ever stored). `seed` and `bootstrap` set the
confidence intervals (1 and 200 by default).

Everything runs locally: the ink never leaves the machine. The result is
an individual profile, personal data of the writer. The same samples and
settings always give the same profile.

# Examples

```julia
lines = [synthesize(t, Ecole(); seed=i) for (i, t) in enumerate(texts)]
p = profile(lines)        # a synthetic writer
measures(p)["word.slant"]["within"]["mean"]
```
"""
function profile(
    samples::AbstractVector{<:Ink};
    texts::Union{Nothing,AbstractVector{<:AbstractString}}=nothing,
    language::Union{Nothing,AbstractString}=nothing,
    created::AbstractString=_this_month(),
    seed::Union{Nothing,Integer}=nothing,
    bootstrap::Union{Nothing,Integer}=nothing,
    engine::AbstractEngine=default_engine(),
)
    req = _profile_request(samples, texts, language, created, seed, bootstrap)
    return StyleProfile(request(engine, :profile, req)["profile"])
end

function _profile_request(samples, texts, language, created, seed, bootstrap)
    isempty(samples) && throw(ArgumentError("a profile needs at least one line of ink"))
    texts === nothing ||
        length(texts) == length(samples) ||
        throw(
            ArgumentError("got $(length(texts)) texts for $(length(samples)) lines of ink")
        )
    seed === nothing ||
        0 <= seed <= typemax(UInt64) ||
        throw(ArgumentError("the seed must be in 0:typemax(UInt64), got $seed"))
    bootstrap === nothing ||
        bootstrap >= 0 ||
        throw(ArgumentError("bootstrap must be non-negative, got $bootstrap"))
    lines = Any[]
    for (i, ink) in enumerate(samples)
        isempty(ink.strokes) && throw(ArgumentError("line $i has no stroke"))
        text = texts === nothing ? annotation(ink, "truth") : texts[i]
        text === nothing && throw(
            ArgumentError("line $i has no truth annotation: give its text in `texts`")
        )
        isempty(strip(text)) && throw(ArgumentError("line $i has an empty text"))
        sample = Dict{String,Any}(
            "ink" => _flat(ink, collect(eachindex(ink.strokes))), "text" => String(text)
        )
        lang = language === nothing ? annotation(ink, "language") : language
        lang === nothing || (sample["language"] = String(lang))
        push!(lines, sample)
    end
    req = Dict{String,Any}("version" => 1, "samples" => lines, "created" => _month(created))
    seed === nothing || (req["seed"] = UInt64(seed))
    bootstrap === nothing || (req["bootstrap"] = Int(bootstrap))
    return req
end

"""
    population(profiles; created, engine=NativeLibrary()) -> PopulationProfile

Pool individual style profiles of distinct writers into a population:
every measure gets its mean within writers and its spread between
writers. `created` is the month `"YYYY-MM"` (this month by default).

The population is publishable (`pop.exported` is not `nothing`) only from
5 writers; elements measured by fewer writers keep only their status in
the exported form. All profiles must come from the same measure
catalogue. Runs locally, without any model.

See also [`compare`](@ref), [`nwriters`](@ref).
"""
function population(
    profiles::AbstractVector{StyleProfile};
    created::AbstractString=_this_month(),
    engine::AbstractEngine=NativeLibrary(),
)
    isempty(profiles) && throw(ArgumentError("a population needs at least one profile"))
    for (i, p) in enumerate(profiles)
        p.scope === :individual || throw(
            ArgumentError("profile $i is a $(p.scope) profile, not an individual one")
        )
    end
    req = Dict{String,Any}(
        "version" => 1,
        "profiles" => Any[p.document for p in profiles],
        "created" => _month(created),
    )
    reply = request(engine, :population, req)
    exported = reply["export"]
    return PopulationProfile(
        StyleProfile(Unchecked(), _plain(reply["population"])),
        exported === nothing ? nothing : StyleProfile(exported),
        Dict{String,Int}(String(k) => Int(v) for (k, v) in reply["writers"]),
        collect(profiles),
    )
end

# ---------------------------------------------------------------------------
# Comparison with a population.

"""
    MeasureComparison

One measure of a writer against a population, from [`compare`](@ref):

- `value`: the writer's mean;
- `z`: its z-score against the between-writer distribution of the
  population, or `nothing` when the writers do not vary;
- `percentile`: the share of the population's writers below it, in
  percent (ties counted half), or `nothing` for a population read from a
  file, which keeps no writer's values.
"""
struct MeasureComparison
    value::Float64
    z::Union{Nothing,Float64}
    percentile::Union{Nothing,Float64}
end

function Base.:(==)(a::MeasureComparison, b::MeasureComparison)
    return a.value == b.value && a.z == b.z && a.percentile == b.percentile
end
function Base.hash(m::MeasureComparison, h::UInt)
    return hash((m.value, m.z, m.percentile), hash(:MeasureComparison, h))
end

"""
    compare(p::StyleProfile, pop::PopulationProfile; engine=NativeLibrary())
        -> Dict{String,MeasureComparison}

Place one writer's individual profile in a population: for every measure
the population summarises between writers and the writer has measured,
the writer's value, z-score and percentile, by path (such as
`"measures/word.slant"` or `"joins/an/p_connect"`). The writer may or may
not be one of the population's writers.

With a population built by [`population`](@ref) in this session, the
native engine gives z-scores and percentiles. With a population read from
a file, the z-scores are computed from its between-writer means and
spreads, and the percentiles are `nothing`.
"""
function compare(
    p::StyleProfile, pop::PopulationProfile; engine::AbstractEngine=NativeLibrary()
)
    p.scope === :individual ||
        throw(ArgumentError("only an individual profile is compared with a population"))
    p.catalogue == pop.profile.catalogue || throw(
        ArgumentError(
            "the profile uses $(p.catalogue) and the population $(pop.profile.catalogue)",
        ),
    )
    isempty(pop.members) && return _between_z(p.document, pop.profile.document)
    req = Dict{String,Any}(
        "version" => 1,
        "profiles" => Any[m.document for m in pop.members],
        "created" => pop.profile.created,
        "compare" => Any[p.document],
    )
    reply = request(engine, :population, req)
    return Dict{String,MeasureComparison}(
        String(k) => MeasureComparison(
            Float64(v["value"]), _optional(v["z"]), _optional(v["percentile"])
        ) for (k, v) in only(reply["comparisons"])
    )
end

const POPULATION_SECTIONS = (
    "measures",
    "letters",
    "marks",
    "joins",
    "layout",
    "kinematics",
    "pressure",
    "tilt",
    "math",
)

# The native rule of `population::compare`, without the writers' values:
# every summary with a numeric between-writer mean and spread, against the
# writer's mean of a measured (`ok`) summary at the same path.
function _between_z(writer::AbstractDict, pooled::AbstractDict)
    out = Dict{String,MeasureComparison}()
    for section in POPULATION_SECTIONS
        haskey(pooled, section) && _between_z!(out, writer, pooled[section], section)
    end
    return out
end

function _between_z!(out, writer, v, path)
    if v isa AbstractDict
        b = get(v, "between", nothing)
        if b isa AbstractDict &&
            _finite(get(b, "mean", nothing)) &&
            _finite(get(b, "sd", nothing))
            own = _at(writer, path)
            if own isa AbstractDict && get(own, "status", nothing) == "ok"
                w = get(own, "within", nothing)
                if w isa AbstractDict && _finite(get(w, "mean", nothing))
                    value = Float64(w["mean"])
                    m, s = Float64(b["mean"]), Float64(b["sd"])
                    z = s > 0 ? _round4((value - m) / s) : nothing
                    out[path] = MeasureComparison(value, z, nothing)
                end
            end
        end
        for (k, c) in v
            k == "between" || _between_z!(out, writer, c, string(path, "/", k))
        end
    elseif v isa AbstractVector
        for (i, c) in enumerate(v)
            _between_z!(out, writer, c, string(path, "/", i - 1))
        end
    end
    return out
end

_finite(x) = _isnumber(x) && isfinite(x)
_round4(x) = round(x * 1e4, RoundNearestTiesAway) / 1e4

function _at(root, path)
    at = root
    for part in split(path, '/')
        if at isa AbstractDict
            at = get(at, part, nothing)
        elseif at isa AbstractVector
            i = tryparse(Int, part)
            at = i !== nothing && 0 <= i < length(at) ? at[i + 1] : nothing
        else
            return nothing
        end
        at === nothing && return nothing
    end
    return at
end

# ---------------------------------------------------------------------------
# Files.

function Base.read(io::IO, ::Type{StyleProfile})
    return StyleProfile(JSON.parse(read(io, String)))
end

function Base.read(io::IO, ::Type{PopulationProfile})
    p = read(io, StyleProfile)
    p.scope === :population ||
        throw(ArgumentError("the file holds an individual profile, not a population"))
    return PopulationProfile(
        p, p.publishable ? p : nothing, Dict{String,Int}(), StyleProfile[]
    )
end

"""
    write(path, p::StyleProfile; force=false) -> Int
    write(path, pop::PopulationProfile; force=false) -> Int

Save a style profile as JSON, checked against the schema, and return the
number of bytes written. The file is created with mode 600 (owner only).

A path inside a git work tree is refused unless `force=true`, so that a
profile is not committed by mistake. A population is written in its
exported form, and only when it is publishable (at least 5 writers).
Read the file back with `read(path, StyleProfile)` or
`read(path, PopulationProfile)`.
"""
function Base.write(path::AbstractString, p::StyleProfile; force::Bool=false)
    e = _schema_error(p.document)
    e === nothing || throw(ArgumentError("not a valid style profile v1: $e"))
    if p.scope === :population
        p.publishable && _stripped(p.document) || throw(
            ArgumentError(
                "only the exported form of a publishable population is written: " *
                "write the PopulationProfile itself",
            ),
        )
    end
    return _write_private(path, p.document, force)
end

# Fields an element measured by too few writers keeps in the exported form
# of a population (`population::export` of the native engine).
const STRIPPED_KEEP = Set([
    "n",
    "n_of",
    "status",
    "reason",
    "fallback",
    "level",
    "kind",
    "unit",
    "coverage",
    "class",
])

# Whether every element of a population that is not `ok` keeps only its
# status, as in the exported form.
function _stripped(doc::AbstractDict)
    return all(s -> !haskey(doc, s) || _stripped_element(doc[s]), POPULATION_SECTIONS)
end

function _stripped_element(v)
    if v isa AbstractDict
        if haskey(v, "status") && v["status"] != "ok"
            return all(in(STRIPPED_KEEP), keys(v))
        end
        return all(_stripped_element, values(v))
    elseif v isa AbstractVector
        return all(_stripped_element, v)
    end
    return true
end

function Base.write(path::AbstractString, pop::PopulationProfile; force::Bool=false)
    pop.exported === nothing && throw(
        ArgumentError(
            "a population is publishable only from $MIN_POPULATION_WRITERS writers " *
            "(this one has $(nwriters(pop)))",
        ),
    )
    return write(path, pop.exported; force)
end

# The git work tree holding `path`, or `nothing`.
function _git_tree(path::AbstractString)
    dir = dirname(abspath(path))
    while true
        ispath(joinpath(dir, ".git")) && return dir
        parent = dirname(dir)
        parent == dir && return nothing
        dir = parent
    end
end

function _write_private(path::AbstractString, document, force::Bool)
    tree = _git_tree(path)
    tree === nothing ||
        force ||
        throw(
            ArgumentError(
                "$path is inside the git work tree $tree: a style profile is personal " *
                "data; write it elsewhere or pass force=true",
            ),
        )
    dir = dirname(abspath(path))
    isdir(dir) || throw(ArgumentError("no directory $dir"))
    bytes = _canonical_json(document)
    tmp, io = mktemp(dir)
    try
        chmod(tmp, 0o600)
        write(io, bytes)
        close(io)
        mv(tmp, path; force=true)
        chmod(path, 0o600)
    catch
        close(io)
        rm(tmp; force=true)
        rethrow()
    end
    return sizeof(bytes)
end

# JSON with sorted keys, two-space indentation and a final newline: the
# same profile always gives the same bytes.
function _canonical_json(x)
    io = IOBuffer()
    _canonical(io, x, 0)
    write(io, '\n')
    return String(take!(io))
end

function _canonical(io::IO, x::AbstractDict, indent::Int)
    isempty(x) && return print(io, "{}")
    print(io, "{")
    for (i, k) in enumerate(sort!(collect(keys(x))))
        i > 1 && print(io, ",")
        print(io, "\n", " "^(indent + 2), JSON.json(String(k)), ": ")
        _canonical(io, x[k], indent + 2)
    end
    return print(io, "\n", " "^indent, "}")
end

function _canonical(io::IO, x::AbstractVector, indent::Int)
    isempty(x) && return print(io, "[]")
    print(io, "[")
    for (i, v) in enumerate(x)
        i > 1 && print(io, ",")
        print(io, "\n", " "^(indent + 2))
        _canonical(io, v, indent + 2)
    end
    return print(io, "\n", " "^indent, "]")
end

_canonical(io::IO, x, ::Int) = print(io, JSON.json(x))

# ---------------------------------------------------------------------------
# Synthesis in a profile's style.

"""
    synthesize(text, p::StyleProfile; seed, language="fr", linewidth=nothing,
               linespacing=nothing, engine=NativeLibrary()) -> Ink

Write `text` in the style of a profile: the cursive engine is fitted to
the profile's measures (slant, proportions, spacing, joins, letter forms)
and writes the text as with a [`SchoolHand`](@ref), with the same wrapping,
seeds and InkML profile v1 output. The `hand` annotation is
`style-profile`; it never names a writer. Line spacing defaults to the
profile's own.

Ink written from an individual profile imitates that writer: it is
personal data like the profile. Only a publishable population may be used
for ink that leaves the machine.
"""
function synthesize(
    text::AbstractString,
    p::StyleProfile;
    seed::Integer,
    language::AbstractString="fr",
    linewidth::Union{Nothing,Integer}=nothing,
    linespacing::Union{Nothing,Real}=nothing,
    engine::AbstractEngine=NativeLibrary(),
)
    req = _synthesis_request(
        text, "profile" => p.document, seed, language, linewidth, linespacing
    )
    reply = request(engine, :synthesize, req)
    return read(IOBuffer(String(reply["inkml"])), Ink)
end
