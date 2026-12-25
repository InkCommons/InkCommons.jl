# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# Generate llms.txt (an index) and llms-full.txt (the full text) for the
# documentation, following https://llmstxt.org/.

"""First level-one heading of a Markdown file, or its file name."""
function page_title(src::AbstractString, path::AbstractString)
    for line in eachline(joinpath(src, path))
        startswith(line, "# ") && return String(strip(line[3:end]))
    end
    return basename(path)
end

"""Flatten Documenter `pages` into `(title, path)` pairs."""
function flatten_pages(src, pages, acc=Pair{String,String}[])
    for entry in pages
        if entry isa Pair && entry.second isa AbstractString
            push!(acc, entry.first => entry.second)
        elseif entry isa Pair
            flatten_pages(src, entry.second, acc)
        elseif entry isa AbstractString
            push!(acc, page_title(src, entry) => entry)
        end
    end
    return acc
end

"""URL of a page with pretty URLs."""
function page_url(site::AbstractString, path::AbstractString)
    path == "index.md" && return site
    return site * replace(path, r"\.md$" => "/")
end

"""Plain text of the docstrings of the exported names of `mod`."""
function docstrings_text(mod::Module)
    io = IOBuffer()
    println(io, string(Base.Docs.doc(mod)))
    for name in sort!(names(mod))
        name === nameof(mod) && continue
        println(io, "\n---\n")
        println(io, string(Base.Docs.doc(getfield(mod, name))))
    end
    return String(take!(io))
end

"""
Turn a Documenter Markdown source into plain Markdown. The docstrings of
`mod` are written once, at the first `@autodocs` block (`emitted` records
it), even when the reference spans several pages.
"""
function plain_markdown(text::AbstractString, mod::Module, emitted=Ref(false))
    out = IOBuffer()
    lines = split(text, '\n')
    i = 1
    while i <= length(lines)
        line = lines[i]
        m = match(r"^```@(\w+)", line)
        if m === nothing
            println(out, line)
            i += 1
            continue
        end
        kind = m.captures[1]
        j = i + 1
        while j <= length(lines) && !startswith(lines[j], "```")
            j += 1
        end
        body = join(lines[(i + 1):(j - 1)], '\n')
        if kind == "example" || kind == "repl" || kind == "setup"
            println(out, "```julia\n", body, "\n```")
        elseif kind == "docs" || kind == "autodocs"
            if (kind == "autodocs" || !occursin(r"^\s*InkCommons\s*$", body)) && !emitted[]
                println(out, docstrings_text(mod))
                emitted[] = true
            end
        end
        # @meta and @raw blocks carry no prose for readers.
        i = j + 1
    end
    text = String(take!(out))
    text = replace(text, r"<!--.*?-->\n*"s => "")
    return strip(text) * "\n"
end

function write_llms(build, src, pages, site, mod::Module)
    entries = flatten_pages(src, pages)
    summary = strip(split(string(Base.Docs.doc(mod)), "\n\n")[2])
    open(joinpath(build, "llms.txt"), "w") do io
        println(io, "# ", nameof(mod), ".jl\n")
        println(io, "> ", replace(summary, '\n' => ' '), "\n")
        println(io, "## Documentation\n")
        for (title, path) in entries
            println(io, "- [", title, "](", page_url(site, path), ")")
        end
        println(io, "\n## Optional\n")
        return println(io, "- [Full documentation](", site, "llms-full.txt)")
    end
    open(joinpath(build, "llms-full.txt"), "w") do io
        println(io, "# ", nameof(mod), ".jl\n")
        emitted = Ref(false)
        for (title, path) in entries
            println(io, "\n<!-- page: ", title, " (", page_url(site, path), ") -->\n")
            print(io, plain_markdown(read(joinpath(src, path), String), mod, emitted))
        end
    end
    return nothing
end
