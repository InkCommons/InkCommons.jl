```@raw html
---
layout: home

hero:
  name: InkCommons.jl
  text: Ink and gesture tools for Julia
  tagline: Read, write and transform handwriting ink, in pure Julia.
  actions:
    - theme: brand
      text: Get started
      link: /getting-started/
    - theme: alt
      text: View on GitHub
      link: https://github.com/InkCommons/InkCommons.jl

features:
  - icon: ✍️
    title: Ink types
    details: Points with time, pressure and tilt, strokes and ink samples.
    link: /getting-started/
  - icon: 📄
    title: Lossless InkML
    details: Read and write the InkCommons InkML profile v1 without dropping a trace.
    link: /inkml/
  - icon: 📐
    title: Geometry
    details: Bounding boxes, resampling, translation, scaling and x-height units.
    link: /getting-started/
  - icon: 🔒
    title: Local and private
    details: Everything runs locally; style profiles follow strict privacy rules.
    link: /privacy/
---
```

# InkCommons.jl

InkCommons.jl is the Julia entry point to the InkCommons ink and gesture
tools. Its core is pure Julia. With the native engine library it adds
recognition, synthesis, gesture comparison and style profiles
(graphometry); see the [roadmap](generated/ROADMAP.md) and the
[API design](design.md).

## Installation

The package is not registered yet. Install it from GitHub:

```julia
using Pkg
Pkg.add(url = "https://github.com/InkCommons/InkCommons.jl")
```
