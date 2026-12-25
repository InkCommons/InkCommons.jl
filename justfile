# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# Main entry points of InkCommons.jl. Run `just` to list them.

current := "1.13"
lts := "1.10"

# List the recipes
default:
    @just --list

# Instantiate the package, test, JET and docs environments
instantiate:
    julia +{{current}} --project=. -e 'using Pkg; Pkg.instantiate()'
    julia +{{current}} --project=docs -e 'using Pkg; Pkg.instantiate()'
    julia +{{current}} --project=test/jet -e 'using Pkg; Pkg.instantiate()'

# Run the test suite (`just test 1.10` for the LTS)
test version=current:
    julia +{{version}} --project=. -e 'using Pkg; Pkg.test()'

# Run the test suite on the LTS and the current Julia
test-all: (test lts) (test current)

# Run JET.jl static analysis on the current Julia
jet:
    julia +{{current}} --project=test/jet -e 'using Pkg; Pkg.instantiate()'
    julia +{{current}} --project=test/jet test/jet/runjet.jl

# Build the documentation (fails on any warning) with llms.txt and llms-full.txt
docs:
    #!/usr/bin/env bash
    set -uo pipefail
    log="$(mktemp)"
    julia +{{current}} --project=docs -e 'using Pkg; Pkg.instantiate()' || exit 1
    julia +{{current}} --project=docs docs/make.jl 2>&1 | tee "$log"
    rc=${PIPESTATUS[0]}
    if grep -q "Warning:" "$log"; then echo "error: documentation warnings"; rc=1; fi
    rm -f "$log"
    [ "$rc" -eq 0 ] && test -s docs/build/llms.txt && test -s docs/build/llms-full.txt

# Format the Julia code
format:
    julia +{{current}} --startup-file=no --project=@juliaformatter -e 'using Pkg; Base.find_package("JuliaFormatter") === nothing && Pkg.add(name = "JuliaFormatter", version = "2"); using JuliaFormatter; format(".")'

# Run every pre-commit hook on all files
lint:
    pre-commit run --all-files

# Check REUSE compliance
reuse:
    reuse lint

# The parity fixtures come from the Rust scorer of the recognition repository.
# Regenerate the scoring parity fixtures with a built `inkrec`, then test them
parity inkrec:
    cd test/fixtures/scoring && {{inkrec}} score refs.tsv hyps.tsv > expected.tsv
    cd test/fixtures/scoring && {{inkrec}} score refs.tsv hyps.tsv --per-sample > expected-per-sample.tsv
    git diff --exit-code -- test/fixtures/scoring
    julia +{{current}} --project=. -e 'using Pkg; Pkg.test(; test_args = ["parity"])'

# Regenerate the recognition parity fixtures with `inkrec` built at the
# recognition commit of the engine CI job, then run the engine tests with
# the C interface library `lib` of the same build
parity-recognition inkrec lib:
    julia +{{current}} --project=. scripts/recognition_parity.jl {{inkrec}}
    git diff --exit-code -- test/fixtures/recognition
    INKCOMMONS_LIB={{lib}} julia +{{current}} --project=. -e 'using Pkg; Pkg.test(; test_args = ["engine"])'

# Regenerate the synthesis parity fixtures with the `synthesize` example of
# crates/capi built at the recognition commit of the engine CI job, then run
# the engine tests with the C interface library `lib` of the same build
parity-synthesis example lib:
    julia +{{current}} --project=. scripts/synthesis_parity.jl {{example}}
    git diff --exit-code -- test/fixtures/synthesis
    INKCOMMONS_LIB={{lib}} julia +{{current}} --project=. -e 'using Pkg; Pkg.test(; test_args = ["engine"])'

# Regenerate the gesture parity fixtures with the `perturbations` and
# `gesture` examples of crates/gesture built at the recognition commit of the
# engine CI job, then run the engine tests with the C interface library `lib`
# of the same build
parity-gesture perturbations gesture lib:
    julia +{{current}} --project=. scripts/gesture_parity.jl {{perturbations}} {{gesture}}
    julia +{{current}} --project=. scripts/gesture_fixture_check.jl
    INKCOMMONS_LIB={{lib}} julia +{{current}} --project=. -e 'using Pkg; Pkg.test(; test_args = ["engine"])'

# Regenerate the style profile parity fixtures with the `style` example of
# crates/capi built at the recognition commit of the engine CI job, from
# synthetic writers written by the C interface library `lib` of the same
# build, then run the engine tests with that library
parity-graphometry style lib:
    INKCOMMONS_LIB={{lib}} julia +{{current}} --project=. scripts/graphometry_parity.jl {{style}}
    julia +{{current}} --project=. scripts/graphometry_fixture_check.jl
    INKCOMMONS_LIB={{lib}} julia +{{current}} --project=. -e 'using Pkg; Pkg.test(; test_args = ["engine"])'
