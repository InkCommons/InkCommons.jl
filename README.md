<!--
SPDX-FileCopyrightText: 2026 InkCommons contributors
SPDX-License-Identifier: MIT
-->

# InkCommons.jl

[![Docs (dev)](https://img.shields.io/badge/docs-dev-blue.svg)](https://inkcommons.github.io/InkCommons.jl/dev/)
[![Test](https://github.com/InkCommons/InkCommons.jl/actions/workflows/Test.yml/badge.svg?branch=main)](https://github.com/InkCommons/InkCommons.jl/actions/workflows/Test.yml)
[![Lint](https://github.com/InkCommons/InkCommons.jl/actions/workflows/Lint.yml/badge.svg?branch=main)](https://github.com/InkCommons/InkCommons.jl/actions/workflows/Lint.yml)
[![Aqua QA](https://raw.githubusercontent.com/JuliaTesting/Aqua.jl/master/badge.svg)](https://github.com/JuliaTesting/Aqua.jl)
[![REUSE](https://img.shields.io/badge/REUSE-compliant-green.svg)](https://reuse.software/)

InkCommons.jl is the public Julia entry point to the InkCommons ink and
gesture tools. It reads and writes handwriting ink in the InkCommons InkML
profile v1 and transforms it, in pure Julia.

It is not a font project, and it does not contain the training code of the
recognition models, which lives in the
[recognition repository](https://github.com/InkCommons/inkcommons-recognition).

## Status

Milestones 0.0.1 to 0.0.4 are complete: ink types, geometry, lossless
InkML read and write (including the files of the InkCommons editor), stroke
statistics, x-height, baseline, slant, the error rates of the evaluation
protocol, local recognition of text, formulas and pages, and synthesis of
any text in the ten hands of the cursive engine, both with the native
engine (set `INKCOMMONS_LIB` to a build of the engine library; see the
Recognition and Synthesis pages of the documentation). The next milestone
is 0.0.5 (gesture comparison). The package is not registered.
See the [roadmap](https://github.com/InkCommons/InkCommons.jl/blob/main/ROADMAP.md)
for metrics, recognition, synthesis, gesture comparison and graphometry.

## Installation

```julia
using Pkg
Pkg.add(url = "https://github.com/InkCommons/InkCommons.jl")
```

InkCommons.jl supports Julia 1.10 (LTS) and later.

## Contributing

See [CONTRIBUTING.md](https://github.com/InkCommons/InkCommons.jl/blob/main/CONTRIBUTING.md),
the [code of conduct](https://github.com/InkCommons/InkCommons.jl/blob/main/CODE_OF_CONDUCT.md)
and the [security policy](https://github.com/InkCommons/InkCommons.jl/blob/main/SECURITY.md).

## Licence

MIT, see [LICENSE.md](https://github.com/InkCommons/InkCommons.jl/blob/main/LICENSE.md).
The repository follows the [REUSE](https://reuse.software/) specification.
