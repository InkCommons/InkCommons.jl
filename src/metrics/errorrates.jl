# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# Character and word error rates of the InkCommons evaluation protocol
# (recognition repository: ADR 0004 and docs/evaluation.md), with the same
# results as its Rust scorer (`inkrec score`).

"""
    TextVariant

Text normalisation of the evaluation protocol: [`Strict`](@ref),
[`Lenient`](@ref) or [`Separator`](@ref). See [`normalize_text`](@ref).
"""
abstract type TextVariant end

"""
    Strict() <: TextVariant

Strict normalisation: NFC; `‘ ’ ʼ` become `'` and `« » “ ”` become `"`;
white space trimmed and each internal run replaced by one space. Case,
accents, ligatures and punctuation are kept. The primary measure.
"""
struct Strict <: TextVariant end

"""
    Lenient() <: TextVariant

Lenient normalisation, applied to the strict text: Unicode lowercase,
NFD and removal of all marks; `œ` and `æ` expanded to `oe` and `ae`; ASCII
apostrophes deleted and every other punctuation character replaced by a
space; white space trimmed and collapsed again. Digits and symbols are kept.
"""
struct Lenient <: TextVariant end

"""
    Separator() <: TextVariant

The strict text with decimal separators folded: a comma, a point or the
LaTeX decimal comma `{,}` between two ASCII digits becomes `.`.
"""
struct Separator <: TextVariant end

_variant_name(::Strict) = "strict"
_variant_name(::Lenient) = "lenient"
_variant_name(::Separator) = "separator"

const _VARIANTS = (Strict(), Lenient(), Separator())

# ------------------------------------------------------------ normalisation

# Unicode White_Space, as Rust's char::is_whitespace (Julia's isspace leaves
# out U+2028 and U+2029).
function _is_white_space(c::Char)
    u = UInt32(c)
    return 0x09 <= u <= 0x0d ||
           u == 0x20 ||
           u == 0x85 ||
           u == 0xa0 ||
           u == 0x1680 ||
           0x2000 <= u <= 0x200a ||
           u == 0x2028 ||
           u == 0x2029 ||
           u == 0x202f ||
           u == 0x205f ||
           u == 0x3000
end

function _collapse_whitespace(text::AbstractString)
    return join(split(text, _is_white_space; keepempty=false), ' ')
end

function _map_quotes(c::Char)
    (c == '‘' || c == '’' || c == 'ʼ') && return '\''
    (c == '«' || c == '»' || c == '“' || c == '”') && return '"'
    return c
end

"""
    normalize_text(text, variant::TextVariant) -> String

Normalise `text` as the scorer does for `variant`: [`Strict`](@ref),
[`Lenient`](@ref) or [`Separator`](@ref). The original text is unchanged.

# Examples

```jldoctest
julia> normalize_text("« Mon cœur ! »", Strict())
"\\" Mon cœur ! \\""

julia> normalize_text("« Mon cœur ! »", Lenient())
"mon coeur"

julia> normalize_text("0{,}25", Separator())
"0.25"
```
"""
function normalize_text(text::AbstractString, ::Strict)
    return _collapse_whitespace(
        map(_map_quotes, Base.Unicode.normalize(String(text), :NFC))
    )
end

function normalize_text(text::AbstractString, ::Lenient)
    lower = _lowercase(normalize_text(text, Strict()))
    io = IOBuffer()
    for c in Base.Unicode.normalize(lower, :NFD)
        if c == 'œ'
            print(io, "oe")
        elseif c == 'æ'
            print(io, "ae")
        elseif c == '\''
            # Keep contractions and elisions in one word.
        else
            category = Base.Unicode.category_abbrev(c)
            if startswith(category, 'M')
                # Marks are removed.
            elseif startswith(category, 'P')
                print(io, ' ')
            else
                print(io, c)
            end
        end
    end
    return _collapse_whitespace(String(take!(io)))
end

function normalize_text(text::AbstractString, ::Separator)
    chars = collect(normalize_text(text, Strict()))
    digit(i) = 1 <= i <= length(chars) && isdigit(chars[i])  # ASCII digits
    io = IOBuffer()
    i = 1
    while i <= length(chars)
        after_digit = digit(i - 1)
        if after_digit && (chars[i] == ',' || chars[i] == '.') && digit(i + 1)
            print(io, '.')
            i += 1
        elseif after_digit &&
            i + 2 <= length(chars) &&
            chars[i:(i + 2)] == ['{', ',', '}'] &&
            digit(i + 3)
            print(io, '.')
            i += 3
        else
            print(io, chars[i])
            i += 1
        end
    end
    return String(take!(io))
end

# Unicode lowercase with the Final_Sigma rule of the full mapping, as
# Rust's str::to_lowercase. The other full (multi-scalar) lowercase mapping,
# U+0130, only differs by a combining mark, which lenient scoring removes.
function _lowercase(text::String)
    chars = collect(text)
    io = IOBuffer()
    for (i, c) in pairs(chars)
        if c == 'Σ'
            final =
                _ignorable_then_cased(Iterators.reverse(view(chars, 1:(i - 1)))) &&
                !_ignorable_then_cased(view(chars, (i + 1):length(chars)))
            print(io, final ? 'ς' : 'σ')
        else
            print(io, lowercase(c))
        end
    end
    return String(take!(io))
end

function _ignorable_then_cased(chars)
    for c in chars
        _case_ignorable(c) && continue
        return _cased(c)
    end
    return false
end

function _cased(c::Char)
    return islowercase(c) || isuppercase(c) || Base.Unicode.category_abbrev(c) == "Lt"
end

# Word_Break MidLetter, MidNumLet and Single_Quote characters.
const _MID_LETTER = Set{Char}([
    '\'',
    '.',
    ':',
    '·',
    '\u0387',
    '՟',
    '״',
    '‘',
    '’',
    '․',
    '‧',
    '︓',
    '﹒',
    '﹕',
    '＇',
    '．',
    '：',
])

function _case_ignorable(c::Char)
    c in _MID_LETTER && return true
    return Base.Unicode.category_abbrev(c) in ("Mn", "Me", "Cf", "Lm", "Sk")
end

# ------------------------------------------------------------ error counts

"""Levenshtein distance with unit costs."""
function _edit_distance(a::AbstractVector, b::AbstractVector)
    row = collect(0:length(b))
    for (i, x) in enumerate(a)
        diagonal = row[1]
        row[1] = i
        for (j, y) in enumerate(b)
            above = row[j + 1]
            row[j + 1] = x == y ? diagonal : 1 + min(diagonal, above, row[j])
            diagonal = above
        end
    end
    return row[end]
end

"""
    ErrorRates

Error counts of a sample or a test set for one [`TextVariant`](@ref):
`samples`, `missing` hypotheses, `char_errors` over `chars` reference
characters (Unicode scalars, spaces included) and `word_errors` over
`words` reference words. Rates come from [`cer`](@ref) and [`wer`](@ref).
"""
struct ErrorRates
    samples::Int
    missing::Int
    char_errors::Int
    chars::Int
    word_errors::Int
    words::Int
end

function Base.:+(a::ErrorRates, b::ErrorRates)
    return ErrorRates(
        a.samples + b.samples,
        a.missing + b.missing,
        a.char_errors + b.char_errors,
        a.chars + b.chars,
        a.word_errors + b.word_errors,
        a.words + b.words,
    )
end

function _rate(errors::Int, reference::Int)
    return reference == 0 ? (errors == 0 ? 0.0 : 1.0) : errors / reference
end

"""
    cer(r::ErrorRates) -> Float64

Character error rate: character edits over reference characters, summed
before dividing. With no reference character, 0 without edits and 1
otherwise. Insertions can make it larger than 1.
"""
cer(r::ErrorRates) = _rate(r.char_errors, r.chars)

"""
    wer(r::ErrorRates) -> Float64

Word error rate: word edits over reference words (non-empty
whitespace-separated tokens), with the same rules as [`cer`](@ref).
"""
wer(r::ErrorRates) = _rate(r.word_errors, r.words)

"""
    errorrates(reference, hypothesis, variant::TextVariant) -> ErrorRates
    errorrates(reference, hypothesis) -> (strict, lenient, separator)
    errorrates(references, hypotheses, variant) -> ErrorRates
    errorrates(references, hypotheses) -> (strict, lenient, separator)

Error counts after normalising both texts with `variant` (see
[`normalize_text`](@ref)). Without a variant, return a named tuple with
the three variants, since strict and lenient rates are reported together.

With dictionaries (or [`Transcripts`](@ref)) from sample IDs to texts, the
counts are summed over the references (micro-average). A reference without
a hypothesis is scored against an empty text and counted in `missing`;
hypotheses without a reference are ignored.

# Examples

```jldoctest
julia> r = errorrates("été", "ete");

julia> cer(r.strict), cer(r.lenient)
(0.6666666666666666, 0.0)
```
"""
function errorrates(reference::AbstractString, hypothesis::AbstractString, v::TextVariant)
    r = normalize_text(reference, v)
    h = normalize_text(hypothesis, v)
    rc, hc = collect(r), collect(h)
    rw, hw = split(r, ' '; keepempty=false), split(h, ' '; keepempty=false)
    return ErrorRates(
        1, 0, _edit_distance(rc, hc), length(rc), _edit_distance(rw, hw), length(rw)
    )
end

function errorrates(references::AbstractDict, hypotheses::AbstractDict, v::TextVariant)
    total = ErrorRates(0, 0, 0, 0, 0, 0)
    for id in sort!(collect(String, keys(references)))
        total += _sample(references[id], get(hypotheses, id, nothing), v)
    end
    return total
end

function errorrates(reference, hypothesis)
    return NamedTuple{(:strict, :lenient, :separator)}(
        map(v -> errorrates(reference, hypothesis, v), _VARIANTS)
    )
end

function _sample(reference::AbstractString, hypothesis, v::TextVariant)
    r = errorrates(reference, something(hypothesis, ""), v)
    hypothesis === nothing || return r
    return ErrorRates(r.samples, 1, r.char_errors, r.chars, r.word_errors, r.words)
end

# ------------------------------------------------------------ transcripts

"""
    Transcripts <: AbstractDict{String,String}

Texts by sample ID, read from a headerless UTF-8 table of `id<TAB>text`
lines with `read(path_or_io, Transcripts)`, with the rules of the Rust
scorer: blank lines are skipped, the first tab separates a non-empty,
unique ID from the text (which may be empty), and further tabs belong to
the text. Iteration is in ID order. Throws an `ArgumentError` for a line
without a tab, an empty ID or a duplicate ID.
"""
struct Transcripts <: AbstractDict{String,String}
    texts::Dict{String,String}
end

Transcripts() = Transcripts(Dict{String,String}())

Base.length(t::Transcripts) = length(t.texts)
Base.getindex(t::Transcripts, id) = t.texts[id]
Base.get(t::Transcripts, id, default) = get(t.texts, id, default)
Base.haskey(t::Transcripts, id) = haskey(t.texts, id)
function Base.iterate(t::Transcripts, state=(sort!(collect(keys(t.texts))), 1))
    ids, i = state
    i > length(ids) && return nothing
    return ids[i] => t.texts[ids[i]], (ids, i + 1)
end

function Base.read(io::IO, ::Type{Transcripts})
    texts = Dict{String,String}()
    for (n, line) in enumerate(eachline(io))
        isempty(line) && continue
        tab = findfirst('\t', line)
        tab === nothing && throw(ArgumentError("line $n: expected id<TAB>text"))
        id = line[1:prevind(line, tab)]
        isempty(id) && throw(ArgumentError("line $n: empty id"))
        haskey(texts, id) && throw(ArgumentError("line $n: duplicate id $id"))
        texts[id] = line[nextind(line, tab):end]
    end
    return Transcripts(texts)
end

# ------------------------------------------------------------ reports

"""
    ScoreReport(references, hypotheses; per_sample = false)

Scores of a test set for the three variants, written by
`write(io, report)` as the TSV of `inkrec score` in the recognition
repository: a header, then for each variant (strict, lenient, separator)
one row per sample in ID order when `per_sample` is true, and a total row
with an empty ID. Rates are rounded to four decimals.
"""
struct ScoreReport
    rows::Vector{Tuple{String,String,ErrorRates}}
end

function ScoreReport(references::AbstractDict, hypotheses::AbstractDict; per_sample=false)
    rows = Tuple{String,String,ErrorRates}[]
    for v in _VARIANTS
        total = ErrorRates(0, 0, 0, 0, 0, 0)
        for id in sort!(collect(String, keys(references)))
            r = _sample(references[id], get(hypotheses, id, nothing), v)
            per_sample && push!(rows, (id, _variant_name(v), r))
            total += r
        end
        push!(rows, ("", _variant_name(v), total))
    end
    return ScoreReport(rows)
end

function Base.write(io::IO, report::ScoreReport)
    out = IOBuffer()
    println(
        out,
        "id\tvariant\tsamples\tmissing\tchar_errors\tchars\tcer\tword_errors\twords\twer",
    )
    for (id, name, r) in report.rows
        println(
            out,
            join(
                (
                    id,
                    name,
                    r.samples,
                    r.missing,
                    r.char_errors,
                    r.chars,
                    Printf.@sprintf("%.4f", cer(r)),
                    r.word_errors,
                    r.words,
                    Printf.@sprintf("%.4f", wer(r)),
                ),
                '\t',
            ),
        )
    end
    return write(io, take!(out))
end
