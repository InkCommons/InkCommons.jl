# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

@testitem "The engine library artifact covers the release platforms" tags = [
    :unit, :artifact
] begin
    load_artifacts_toml = InkCommons.Artifacts.load_artifacts_toml
    using Base.BinaryPlatforms: Platform
    toml = load_artifacts_toml(InkCommons.ARTIFACTS_TOML)
    entries = toml[InkCommons.LIBRARY_ARTIFACT]
    @test length(entries) == 5
    release = "https://github.com/InkCommons/inkcommons-recognition/releases/download/"
    tags = Set{String}()
    for e in entries
        @test e["lazy"] === true
        @test occursin(r"^[0-9a-f]{40}$", e["git-tree-sha1"])
        d = only(e["download"])
        @test occursin(r"^[0-9a-f]{64}$", d["sha256"])
        m = match(
            r"^(.*)/(capi-v[0-9]+\.[0-9]+\.[0-9]+)/inkcommons-capi-([a-z0-9_-]+)\.tar\.gz$",
            d["url"],
        )
        @test m !== nothing && m.captures[1] * "/" == release
        m === nothing || push!(tags, m.captures[2])
    end
    @test length(tags) == 1
    for p in (
        Platform("x86_64", "linux"; libc="glibc"),
        Platform("aarch64", "linux"; libc="glibc"),
        Platform("x86_64", "macos"),
        Platform("aarch64", "macos"),
        Platform("x86_64", "windows"),
    )
        @test InkCommons._artifact_meta(p) !== nothing
    end
    # No build: musl, 32-bit Linux, Windows on Arm.
    for p in (
        Platform("x86_64", "linux"; libc="musl"),
        Platform("i686", "linux"; libc="glibc"),
        Platform("aarch64", "windows"),
    )
        @test InkCommons._artifact_meta(p) === nothing
    end
    hashes = [e["git-tree-sha1"] for e in entries]
    @test allunique(hashes)
    # INKCOMMONS_LIB takes precedence: no download.
    withenv("INKCOMMONS_LIB" => "/opt/engine/libinkcommons.so") do
        @test InkCommons.library_path() == "/opt/engine/libinkcommons.so"
    end
    @test InkCommons._library_file() in
        ("libinkcommons.so", "libinkcommons.dylib", "inkcommons.dll")
end

@testitem "The engine library artifact loads on this platform" tags = [
    :integration, :engine, :artifact
] begin
    if InkCommons._artifact_meta() === nothing
        @info "No prebuilt engine library for this platform: skipping"
        @test_skip false
    else
        withenv("INKCOMMONS_LIB" => nothing) do
            path = InkCommons.library_path()
            @test isfile(path) && basename(path) == InkCommons._library_file()
            build = read(joinpath(dirname(path), "build.txt"), String)
            @test occursin("abi 1", build)
            lib = InkCommons.library()
            @test lib.path == path
            @test all(
                f -> getfield(lib, f) != C_NULL,
                (:text, :math, :page, :synthesize, :gesture, :profile, :population),
            )
            # Model-free calls through the downloaded library.
            ink = synthesize("bonjour", Ecole(); seed=7)
            @test annotation(ink, "truth") == "bonjour" && !isempty(strokes(ink))
            r = compare(ink, Ecole())
            @test r isa GestureReport && length(letters(r)) == 7
            @test isempty(findings(r))
        end
    end
end
