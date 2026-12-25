# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

using Documenter
using DocumenterLandingPage
using InkCommons

const DOCS = @__DIR__
const ROOT = dirname(DOCS)
const SRC = joinpath(DOCS, "src")
const GENERATED = joinpath(SRC, "generated")
const SITE = "https://inkcommons.github.io/InkCommons.jl/dev/"

include(joinpath(DOCS, "llms.jl"))

"""
Copy a Markdown file kept outside `docs/src` into `docs/src/generated`,
with an `EditURL` pointing back to the original.
"""
function stage(from::AbstractString, to::AbstractString)
    target = joinpath(GENERATED, to)
    mkpath(dirname(target))
    edit = relpath(from, dirname(target))
    open(target, "w") do io
        println(io, "```@meta\nEditURL = \"", edit, "\"\n```\n")
        return write(io, read(from, String))
    end
    return joinpath("generated", to)
end

rm(GENERATED; force=true, recursive=true)
roadmap = stage(joinpath(ROOT, "ROADMAP.md"), "ROADMAP.md")
changelog = stage(joinpath(ROOT, "CHANGELOG.md"), "CHANGELOG.md")
contributing = stage(joinpath(ROOT, "CONTRIBUTING.md"), "CONTRIBUTING.md")
requirements = stage(joinpath(DOCS, "requirements.md"), "requirements.md")
adrs = [
    stage(joinpath(DOCS, "adr", f), joinpath("adr", f)) for
    f in sort(readdir(joinpath(DOCS, "adr"))) if endswith(f, ".md")
]

const PAGES = [
    "Home" => "index.md",
    "Getting started" => "getting-started.md",
    "InkML" => "inkml.md",
    "Metrics" => "metrics.md",
    "Recognition" => "recognition.md",
    "Synthesis" => "synthesis.md",
    "Gesture comparison" => "gesture.md",
    "Style profiles" => "graphometry.md",
    "API design" => "design.md",
    "Privacy" => "privacy.md",
    "Reference" => ["Core" => "api.md", "Engine" => "api-engine.md"],
    "Project" => [
        "Roadmap" => roadmap,
        "Requirements" => requirements,
        "Decisions" => adrs,
        "Changelog" => changelog,
        "Contributing" => contributing,
    ],
]

DocMeta.setdocmeta!(InkCommons, :DocTestSetup, :(using InkCommons); recursive=true)

makedocs(;
    modules=[InkCommons],
    sitename="InkCommons.jl",
    authors="InkCommons contributors",
    repo=Remotes.GitHub("InkCommons", "InkCommons.jl"),
    format=Documenter.HTML(;
        canonical=SITE, edit_link="main", prettyurls=get(ENV, "CI", nothing) == "true"
    ),
    plugins=[LandingPage()],
    pages=PAGES,
    checkdocs=:exports,
)

write_llms(joinpath(DOCS, "build"), SRC, PAGES, SITE, InkCommons)

if get(ENV, "CI", nothing) == "true"
    deploydocs(;
        repo="github.com/InkCommons/InkCommons.jl", devbranch="main", push_preview=false
    )
end
