# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# Parity with the Rust scorer of the recognition repository: the expected
# files are the output of `inkrec score` (and `--per-sample`) on the same
# synthetic tables. Regenerate them with `just parity INKREC`.

@testitem "Score report matches inkrec score" tags = [:integration, :errorrates, :parity] begin
    dir = joinpath(pkgdir(InkCommons), "test", "fixtures", "scoring")
    refs = read(joinpath(dir, "refs.tsv"), Transcripts)
    hyps = read(joinpath(dir, "hyps.tsv"), Transcripts)
    for (per_sample, expected) in
        ((false, "expected.tsv"), (true, "expected-per-sample.tsv"))
        io = IOBuffer()
        write(io, ScoreReport(refs, hyps; per_sample))
        @test String(take!(io)) == read(joinpath(dir, expected), String)
    end
end
