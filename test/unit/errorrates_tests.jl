# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

@testitem "Strict normalisation" tags = [:unit, :errorrates] begin
    @test normalize_text("L’été", Strict()) == "L'été"
    @test normalize_text("« Mon cœur ! »", Strict()) == "\" Mon cœur ! \""
    @test normalize_text("e\u0301te\u0301", Strict()) == "été"
    @test normalize_text("  a\u00a0b\u202fc\u2009d  ", Strict()) == "a b c d"
    # Line and paragraph separators are white space, as in the Rust scorer.
    @test normalize_text("x\u2028y\u2029z\u0085w", Strict()) == "x y z w"
    @test normalize_text("Don’t ʼ‘", Strict()) == "Don't ''"
end

@testitem "Lenient normalisation follows the evaluation protocol" tags = [
    :unit, :errorrates
] begin
    # The examples of docs/evaluation.md in the recognition repository.
    @test normalize_text("L’été", Lenient()) == "lete"
    @test normalize_text("Don’t", Lenient()) == "dont"
    @test normalize_text("« Mon cœur ! »", Lenient()) == "mon coeur"
    @test normalize_text("“Encyclopædia”", Lenient()) == "encyclopaedia"
    @test normalize_text("Jean-Paul,hello…world", Lenient()) == "jean paul hello world"
    @test normalize_text("ŒUVRE Æ", Lenient()) == "oeuvre ae"
    @test normalize_text("+5 € = x²", Lenient()) == "+5 € = x²"
    # Unicode lowercasing with the final sigma rule.
    @test normalize_text("ΟΔΟΣ ΣΑΣ. Σ", Lenient()) == "οδος σας σ"
    @test normalize_text("İstanbul", Lenient()) == "istanbul"
end

@testitem "Separator normalisation" tags = [:unit, :errorrates] begin
    @test normalize_text("3,14", Separator()) == "3.14"
    @test normalize_text("0{,}25", Separator()) == "0.25"
    @test normalize_text("a, b. 3, 1", Separator()) == "a, b. 3, 1"
    @test normalize_text("1,2,3", Separator()) == "1.2.3"
end

@testitem "Error rates of one sample" tags = [:unit, :errorrates] begin
    r = errorrates("été", "ete", Strict())
    @test (r.char_errors, r.chars, r.word_errors, r.words) == (2, 3, 1, 1)
    @test cer(r) ≈ 2 / 3
    @test wer(r) == 1
    l = errorrates("été", "ete", Lenient())
    @test (cer(l), wer(l)) == (0, 0)
    all3 = errorrates("été", "ete")
    @test all3.strict == r && all3.lenient == l
    @test all3.separator == errorrates("été", "ete", Separator())
    # Empty references: rates are 0 without edits, 1 otherwise.
    @test cer(errorrates("", "", Strict())) == 0
    @test cer(errorrates("", "abc", Strict())) == 1
    # Insertions can push a rate above 1.
    @test wer(errorrates("Jean-Paul,hello…world", "jean paul hello world", Strict())) == 4
end

@testitem "Corpus error rates are micro-averaged" tags = [:unit, :errorrates] begin
    refs = Dict("a" => "été", "b" => "bonjour", "c" => "chat")
    hyps = Dict("a" => "ete", "b" => "", "z" => "ignored")
    r = errorrates(refs, hyps, Strict())
    @test r.samples == 3
    @test r.missing == 1  # "c"; the explicitly empty "b" is not missing
    @test (r.char_errors, r.chars) == (2 + 7 + 4, 3 + 7 + 4)
    @test (r.word_errors, r.words) == (3, 3)
    @test cer(r) == 13 / 14
end

@testitem "Transcript tables follow the inkrec rules" tags = [:unit, :errorrates] begin
    t = read(IOBuffer("b\tsecond\n\na\tfirst\twith tab\nc\t\n"), Transcripts)
    @test collect(keys(t)) == ["a", "b", "c"]
    @test t["a"] == "first\twith tab"
    @test t["c"] == ""
    @test length(t) == 3
    @test_throws ArgumentError read(IOBuffer("no tab here\n"), Transcripts)
    @test_throws ArgumentError read(IOBuffer("\tempty id\n"), Transcripts)
    @test_throws ArgumentError read(IOBuffer("a\tx\na\ty\n"), Transcripts)
end
