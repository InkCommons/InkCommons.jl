<!--
SPDX-FileCopyrightText: 2026 InkCommons contributors
SPDX-License-Identifier: MIT
-->

# Contributing to InkCommons.jl

Thank you for your interest. This guide explains how the project works.
Everyone taking part follows the
[code of conduct](https://github.com/InkCommons/InkCommons.jl/blob/main/CODE_OF_CONDUCT.md).
Report vulnerabilities as described in the
[security policy](https://github.com/InkCommons/InkCommons.jl/blob/main/SECURITY.md),
never in a public issue.

## Language

Write code, identifiers, comments, tests, documentation, commit messages,
issues and pull requests in English. Keep the language of linguistic test
data (for example French words in InkML samples).

## Setup

You need [juliaup](https://github.com/JuliaLang/juliaup) with Julia 1.10
and 1.13, [just](https://github.com/casey/just),
[pre-commit](https://pre-commit.com/) and
[reuse](https://reuse.software/) (for example through `pipx`).

```sh
juliaup add 1.10
juliaup add 1.13
pre-commit install
just instantiate
```

Main entry points (run `just` for the full list):

| Command | Purpose |
| --- | --- |
| `just test` | Run the test suite on the current Julia (`just test 1.10` for the LTS) |
| `just jet` | Run JET.jl static analysis on Julia 1.13 |
| `just docs` | Build the documentation and fail on any warning |
| `just format` | Format the Julia code with JuliaFormatter.jl |
| `just lint` | Run the pre-commit hooks on all files |
| `just reuse` | Check REUSE compliance |

## Development method

- **Test first.** Write a failing test, then the code that makes it pass,
  then refactor. Use unit tests for each function and integration tests for
  whole workflows (for example an InkML round trip). Tests are
  `@testitem`s run by TestItemRunner.jl, in files ending with `_tests.jl`
  under `test/`.
- **Clean code and SOLID.** Keep functions small and named after what they
  do. Each file has one responsibility (types, geometry, InkML reading,
  InkML writing). Extend behaviour through new methods and types (open and
  closed principle) rather than `if` chains on types. Depend on abstractions
  such as `IO` rather than on files.
- **Multiple dispatch.** Name functions after the operation and let the
  argument types select the method: `read(io, Ink)`, not `read_ink(io)`.
- **Pure-Julia core.** Types, InkML and metrics must not need a binary
  dependency. See [ADR 0001](https://github.com/InkCommons/InkCommons.jl/blob/main/docs/adr/0001-native-engine-delivery.md).
- **No network, no personal data.** The package never accesses the network.
  Tests and examples use synthetic ink only.
- **No brand names** in code, documentation or data.

## Requirements and decisions

New behaviour starts as a requirement in
[docs/requirements.md](https://github.com/InkCommons/InkCommons.jl/blob/main/docs/requirements.md),
in EARS syntax with a MoSCoW priority. Significant design choices get an
architecture decision record in `docs/adr/`.

## Documentation and changelog

- Document every new feature in `docs/src/` and every public name with a
  docstring.
- Record every notable change in `CHANGELOG.md` under `[Unreleased]`,
  following [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).
- `just docs` must finish without warnings. It also writes `llms.txt` and
  `llms-full.txt` into `docs/build/`.

## Licensing

The project follows the [REUSE](https://reuse.software/) specification.
Every new file needs an SPDX header (or an entry in `REUSE.toml` for files
that cannot hold comments), and `just reuse` must pass. Contributions are
accepted under the MIT licence. Do not add dependencies whose licence
forbids commercial use.

## Upstream bugs

When a dependency or a tool misbehaves, record it in
[upstream-bugs.md](https://github.com/InkCommons/InkCommons.jl/blob/main/upstream-bugs.md)
with the exact versions, before adding any workaround.

## Commits and pull requests

- Use [Conventional Commits](https://www.conventionalcommits.org/):
  `feat:`, `fix:`, `docs:`, `test:`, `refactor:`, `chore:`, `ci:`, …
- Run `just test` before committing code, and `just docs` before
  committing documentation.
- If an AI tool assisted you, end the commit message or pull request
  description with the line `Assisted-by: AI`, without naming the tool or
  model, and without `Co-Authored-By` lines for tools.
- Work on a branch and open a pull request against `main`. A pull request is
  merged with a merge commit once CI is green.

## Versions

The project follows [Semantic Versioning](https://semver.org/). Roadmap
phases are milestones `0.0.x`, not releases: they are neither registered
nor tagged.
