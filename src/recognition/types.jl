# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

"""
    ContentKind

What to read in ink. [`recognize`](@ref) dispatches on it:
[`TextContent`](@ref) reads a line or a word, [`MathContent`](@ref) reads one
formula and [`Auto`](@ref) analyses a page first.
"""
abstract type ContentKind end

"""
    Auto() <: ContentKind

Analyse the page into text lines, formulas and drawings, then read each
region with its own kind. Drawings and unresolved strokes stay in the result,
unread.
"""
struct Auto <: ContentKind end

"""
    TextContent() <: ContentKind

Read every stroke as one line or word of text.
"""
struct TextContent <: ContentKind end

"""
    MathContent() <: ContentKind

Read every stroke as one formula.
"""
struct MathContent <: ContentKind end

"""
    StrokeRange(stroke, points)

A stroke link: the samples `points` (a range of 1-based sample indices) of
stroke number `stroke` (1-based, in `strokes(ink)` order) of the ink that was
read.
"""
struct StrokeRange
    stroke::Int
    points::UnitRange{Int}
end

"""
    TextSpan(kind, chars, ink)

Links the characters `chars` (1-based indices of Unicode characters in the
candidate text) to stroke ranges. `kind` is `:word` or `:character`.
"""
struct TextSpan
    kind::Symbol
    chars::UnitRange{Int}
    ink::Vector{StrokeRange}
end

"""
    TextCandidate

One reading of text: `text`, a `score` in `[0, 1]` comparable within one
result only, and `spans` linking words and characters to the ink (empty when
no alignment is available).
"""
struct TextCandidate
    text::String
    score::Float64
    spans::Vector{TextSpan}
end

"""
    MathSymbol

One symbol of a formula reading: its LaTeX `label`, `score`, stroke ranges
`ink` and ranked `alternatives` (label => score).
"""
struct MathSymbol
    label::String
    score::Float64
    ink::Vector{StrokeRange}
    alternatives::Vector{Pair{String,Float64}}
end

"""
    MathRelation

A layout relation between two symbols of a [`MathCandidate`](@ref), by
1-based symbol index: `relation` is one of `:right`, `:superscript`,
`:subscript`, `:above`, `:below` or `:inside`.
"""
struct MathRelation
    parent::Int
    child::Int
    relation::Symbol
end

"""
    MathCandidate

One reading of a formula: canonical `latex` and Presentation `mathml`, a
`score` in `[0, 1]`, the `symbols` with their stroke links, their layout
`relations`, and the `unassigned` stroke ranges.
"""
struct MathCandidate
    latex::String
    mathml::String
    score::Float64
    symbols::Vector{MathSymbol}
    relations::Vector{MathRelation}
    unassigned::Vector{StrokeRange}
end

"""
    ModelId(id, version)

Identity of the model that produced a reading.
"""
struct ModelId
    id::String
    version::String
end

"""
    Recognition{K<:ContentKind}

The result of [`recognize`](@ref) for content kind `K`.

- `strokes`: the strokes read, as 1-based indices in `strokes(ink)`.
- `candidates`: the N-best readings, best first: [`TextCandidate`](@ref)s for
  `TextContent`, [`MathCandidate`](@ref)s for `MathContent`, none for `Auto`.
- `model`: the [`ModelId`](@ref), or `nothing` for `Auto`.
- `language`: the BCP 47 decoding language of text, `""` otherwise.
- `vocabulary`: the maths vocabulary of formulas, `""` otherwise.
- `regions`: for `Auto`, one `Recognition{TextContent}` per text line (top
  to bottom), then one `Recognition{MathContent}` per formula.
- `drawings` and `unresolved`: for `Auto`, the strokes left unread.

Every stroke link refers to the strokes of the ink passed to `recognize`.
"""
struct Recognition{K<:ContentKind,C}
    strokes::Vector{Int}
    candidates::Vector{C}
    model::Union{Nothing,ModelId}
    language::String
    vocabulary::String
    regions::Vector{Recognition}
    drawings::Vector{Vector{Int}}
    unresolved::Vector{Int}
end

function Recognition{K}(
    strokes::Vector{Int},
    candidates::Vector{C};
    model=nothing,
    language="",
    vocabulary="",
    regions=Recognition[],
    drawings=Vector{Int}[],
    unresolved=Int[],
) where {K<:ContentKind,C}
    return Recognition{K,C}(
        strokes, candidates, model, language, vocabulary, regions, drawings, unresolved
    )
end

"""
    candidates(r::Recognition)

The N-best readings of `r`, best first.
"""
candidates(r::Recognition) = r.candidates

"""
    best(r::Recognition)

The best reading of `r`, or `nothing` if there is none.
"""
best(r::Recognition) = isempty(r.candidates) ? nothing : first(r.candidates)

"""
    regions(r::Recognition{Auto})

The text and formula readings of a page, text lines first.
"""
regions(r::Recognition{Auto}) = r.regions

"""
    unresolved(r::Recognition{Auto})

Strokes that page analysis could not place in a text line, formula or
drawing.
"""
unresolved(r::Recognition{Auto}) = r.unresolved

"""
    drawings(r::Recognition{Auto})

Strokes grouped as drawings by page analysis. They are not read.
"""
drawings(r::Recognition{Auto}) = r.drawings

function Base.show(io::IO, r::Recognition{K}) where {K}
    print(io, "Recognition{", nameof(K), "}(")
    if K === Auto
        print(io, length(r.regions), " regions, ", length(r.unresolved), " unresolved")
    else
        b = best(r)
        print(io, length(r.candidates), " candidates")
        b === nothing || print(io, ", best ", repr(b isa TextCandidate ? b.text : b.latex))
    end
    return print(io, ")")
end

Base.:(==)(a::StrokeRange, b::StrokeRange) = a.stroke == b.stroke && a.points == b.points
for T in (TextSpan, TextCandidate, MathSymbol, MathRelation, MathCandidate, ModelId)
    @eval Base.:(==)(a::$T, b::$T) =
        all(f -> getfield(a, f) == getfield(b, f), fieldnames($T))
    @eval Base.hash(x::$T, h::UInt) = hash(ntuple(i -> getfield(x, i), fieldcount($T)), h)
end
Base.hash(x::StrokeRange, h::UInt) = hash((x.stroke, x.points), h)
function Base.:(==)(a::Recognition{K}, b::Recognition{K}) where {K}
    return all(f -> getfield(a, f) == getfield(b, f), fieldnames(Recognition))
end
function Base.hash(r::Recognition{K}, h::UInt) where {K}
    return hash((K, ntuple(i -> getfield(r, i), fieldcount(Recognition))), h)
end
