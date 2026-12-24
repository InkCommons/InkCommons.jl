# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# The published public models, pinned to a Hub commit, with the SHA-256 of
# every file. Weights are downloaded on first use to a scratch space; the
# ink never leaves the machine.

const HUB = "https://huggingface.co"
const HUB_REPOSITORY = "InkCommons/inkcommons-recognition-preview"

"""
    ModelBundle

A set of model files on the Hub at a pinned `revision` (a commit), each with
its SHA-256. [`TEXT_MODEL`](@ref) and [`MATH_MODEL`](@ref) are the published
ones.
"""
struct ModelBundle
    name::String
    repository::String
    revision::String
    files::Vector{Pair{String,String}}
end

"""
    TEXT_MODEL

The M2.9 preview line and word model (MIT): CTC weights, alphabet, the
French and English character LMs and the maths LM, at Hub tag
`m2.9-preview`.
"""
const TEXT_MODEL = ModelBundle(
    "m2.9-preview",
    HUB_REPOSITORY,
    "de5948a364cc02f1810d943100232207c6586239",
    [
        "model.safetensors" => "a9fca0f86f48871a7b47e6655a3ba1accc2a3a75f8ec8b1015244eaf57613106",
        "model.alphabet.txt" => "ed1260366d9dd503af7c00ec5aea8cbc778be2aff827bd29d033bdeefc9ccc76",
        "lm/fr-4.lm" => "34f6780021750194f4d3807ec12df0dd698030660124cb261b4f5cd8b59b6474",
        "lm/en-4.lm" => "2d53e7af2e08c7309b2a335cd645fda1766395a162db6f207e69aa1bbe3539d3",
        "lm/math-5.lm" => "4d4607c26bf40c029b440164eb86262c3db4a579b1a44d5a71d0f914df3fa25d",
    ],
)

"""
    MATH_MODEL

The M8.16 maths preview (MIT): the pair and context models, their alphabets
and the LaTeX prior, at Hub tag `m8.16-math-preview`.
"""
const MATH_MODEL = ModelBundle(
    "m8.16-math-preview",
    HUB_REPOSITORY,
    "ca8fee679ac83ccc5a423c1ca71deb6fe8e00404",
    [
        "math/pairs.safetensors" => "b4857e250dde089000346ae229209f0e16fb4f9afe9efd2fb0d9a6edc8b91f87",
        "math/pairs.alphabet.txt" => "548ed5d1cd284e9f3a1cc9ce0e83b2026a62e307a8e77ea069587d5cc4af6fa1",
        "math/context.safetensors" => "32692c4d862c67e3fe22f0e97cd1e86c496c8782b2618917af36b781cfd290f4",
        "math/context.alphabet.txt" => "446ad6989706cd0ecbbc0d47a9ec737f2c126b1a075790f787d323490e905dd2",
        "math/latex-prior.tsv" => "8ef33c4a25c53f2e814130323d3a52198dbd597af9a6c2fca18e134bbcac4dd6",
    ],
)

"""Model identity and prior weight of the M8.16 model card."""
const MATH_MODEL_ID = ModelId("inkcommons-math-stroke-model", "m8.16-2026-12-24")
const MATH_PRIOR_WEIGHT = 0.25

_sha256(path) = open(io -> bytes2hex(SHA.sha256(io)), path)

"""
    model_directory(bundle::ModelBundle) -> String

The local directory of `bundle`: a scratch space of this package, one
subdirectory per revision.
"""
function model_directory(b::ModelBundle)
    return joinpath(Scratch.@get_scratch!("models"), b.revision)
end

"""
    download_models(bundle::ModelBundle; directory=model_directory(bundle)) -> String

Download the files of `bundle` from the Hub at its pinned revision into
`directory`, unless they are already there, and check the SHA-256 of every
file. Returns `directory`. A file with another checksum is replaced; a
download with another checksum is an error and is not kept. Only model
files are downloaded: no ink or result is sent.
"""
function download_models(
    b::ModelBundle; directory::AbstractString=model_directory(b), hub::AbstractString=HUB
)
    for (file, sum) in b.files
        target = joinpath(directory, file)
        isfile(target) && _sha256(target) == sum && continue
        mkpath(dirname(target))
        url = string(hub, "/", b.repository, "/resolve/", b.revision, "/", file)
        partial = target * ".partial"
        try
            Downloads.download(url, partial)
            got = _sha256(partial)
            got == sum ||
                error("checksum mismatch for ", url, ": ", got, ", expected ", sum)
            mv(partial, target; force=true)
        finally
            rm(partial; force=true)
        end
    end
    return String(directory)
end

"""
    text_files(directory) -> Dict

The text model files of a [`TEXT_MODEL`](@ref) directory, in the load format
of the C interface.
"""
function text_files(directory::AbstractString)
    return Dict{String,Any}(
        "weights" => joinpath(directory, "model.safetensors"),
        "alphabet" => joinpath(directory, "model.alphabet.txt"),
        "lm" => Dict(
            "fr" => joinpath(directory, "lm", "fr-4.lm"),
            "en" => joinpath(directory, "lm", "en-4.lm"),
        ),
        "mathLm" => joinpath(directory, "lm", "math-5.lm"),
    )
end

"""
    math_files(directory) -> Dict

The maths model files of a [`MATH_MODEL`](@ref) directory, with the model
identity and the prior weight of its model card.
"""
function math_files(directory::AbstractString)
    math = joinpath(directory, "math")
    return Dict{String,Any}(
        "pairs" => joinpath(math, "pairs.safetensors"),
        "pairsAlphabet" => joinpath(math, "pairs.alphabet.txt"),
        "context" => joinpath(math, "context.safetensors"),
        "contextAlphabet" => joinpath(math, "context.alphabet.txt"),
        "id" => MATH_MODEL_ID.id,
        "modelVersion" => MATH_MODEL_ID.version,
        "prior" => joinpath(math, "latex-prior.tsv"),
        "priorWeight" => MATH_PRIOR_WEIGHT,
    )
end

const DEFAULT_ENGINE = Ref{Union{Nothing,Engine}}(nothing)
const DEFAULT_ENGINE_LOCK = ReentrantLock()

"""
    default_engine() -> Engine

The engine with the published models, [`TEXT_MODEL`](@ref) and
[`MATH_MODEL`](@ref), created on first use. The first call downloads the
model files (about 12 MB) if they are not in the scratch space yet.
"""
function default_engine()
    return lock(DEFAULT_ENGINE_LOCK) do
        engine = DEFAULT_ENGINE[]
        if engine === nothing
            library()
            text = text_files(download_models(TEXT_MODEL))
            math = math_files(download_models(MATH_MODEL))
            engine = Engine(; text, math)
            DEFAULT_ENGINE[] = engine
        end
        return engine
    end
end
