# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# Write Artifacts.toml for a release of the C interface library
# (crates/capi of the recognition repository, tags capi-v*): one lazy entry
# per platform, with the SHA-256 of the release archive (checked against
# the release's SHA256SUMS) and the git tree hash of its contents.
#
#     julia --project=. scripts/capi_artifacts.jl capi-v0.1.0
#
# The archives are downloaded and unpacked into the local artifact store.

using Pkg
using Pkg.Artifacts: bind_artifact!, create_artifact
using Base.BinaryPlatforms: Platform
using Downloads: Downloads
using SHA: sha256

const REPOSITORY = "https://github.com/InkCommons/inkcommons-recognition"
const ARTIFACTS = joinpath(dirname(@__DIR__), "Artifacts.toml")
const NAME = "inkcommons_capi"

"""The Rust target of each release archive and its Julia platform."""
const TARGETS = [
    "x86_64-unknown-linux-gnu" => Platform("x86_64", "linux"; libc="glibc"),
    "aarch64-unknown-linux-gnu" => Platform("aarch64", "linux"; libc="glibc"),
    "x86_64-apple-darwin" => Platform("x86_64", "macos"),
    "aarch64-apple-darwin" => Platform("aarch64", "macos"),
    "x86_64-pc-windows-msvc" => Platform("x86_64", "windows"),
]

function checksums(tag, dir)
    path = Downloads.download(
        "$REPOSITORY/releases/download/$tag/SHA256SUMS", joinpath(dir, "SHA256SUMS")
    )
    sums = Dict{String,String}()
    for line in eachline(path)
        # `sha256sum` marks files read in binary mode with a leading `*`.
        sum, file = split(line)
        sums[lstrip(file, '*')] = sum
    end
    return sums
end

function main(tag)
    startswith(tag, "capi-v") || error("expected a tag capi-v*, got $tag")
    mktempdir() do dir
        sums = checksums(tag, dir)
        for (target, platform) in TARGETS
            file = "inkcommons-capi-$target.tar.gz"
            url = "$REPOSITORY/releases/download/$tag/$file"
            tarball = Downloads.download(url, joinpath(dir, file))
            sha = bytes2hex(open(sha256, tarball))
            sha == sums[file] || error("$file: SHA-256 $sha, SHA256SUMS says $(sums[file])")
            tree = create_artifact(d -> Pkg.PlatformEngines.unpack(tarball, d))
            bind_artifact!(
                ARTIFACTS,
                NAME,
                tree;
                platform,
                download_info=[(url, sha)],
                lazy=true,
                force=true,
            )
            println(target, " ", tree)
        end
    end
    return nothing
end

length(ARGS) == 1 || error("usage: julia --project=. scripts/capi_artifacts.jl capi-vX.Y.Z")
main(only(ARGS))
