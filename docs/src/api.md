<!--
SPDX-FileCopyrightText: 2026 InkCommons contributors
SPDX-License-Identifier: MIT
-->

# Reference: core

The pure-Julia core: ink types, InkML, geometry and metrics. The functions
that run in the native engine are in [Reference: engine](api-engine.md).

```@docs
InkCommons
```

```@autodocs
Modules = [InkCommons]
Private = false
Order = [:type, :function, :constant]
Pages = [
    "src/types.jl",
    "src/profile.jl",
    "geometry.jl",
    "inkml/read.jl",
    "inkml/write.jl",
    "metrics/statistics.jl",
    "metrics/errorrates.jl",
    "metrics/xheight.jl",
    "metrics/slant.jl",
]
```
