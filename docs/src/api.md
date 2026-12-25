# Reference: core

The pure-Julia core: ink types, InkML, geometry, metrics and display. The functions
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
    "display/render.jl",
    "display/results.jl",
]
```
