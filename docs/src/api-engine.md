<!--
SPDX-FileCopyrightText: 2026 InkCommons contributors
SPDX-License-Identifier: MIT
-->

# Reference: engine

Recognition, synthesis, gesture comparison and style profiles, which run
in the native engine library. The core types are in
[Reference: core](api.md).

```@autodocs
Modules = [InkCommons]
Private = false
Order = [:type, :function, :constant]
Pages = [
    "recognition/types.jl",
    "recognition/engine.jl",
    "recognition/models.jl",
    "recognition/recognize.jl",
    "synthesis/hands.jl",
    "synthesis/synthesize.jl",
    "gesture/settings.jl",
    "gesture/report.jl",
    "gesture/compare.jl",
    "graphometry/schema.jl",
    "graphometry/profiles.jl",
]
```
