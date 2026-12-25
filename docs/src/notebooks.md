# Notebooks

An [`Ink`](@ref) draws itself in notebooks. It is shown through Julia's
standard MIME display system as SVG (`image/svg+xml`) and inline HTML
(`text/html`), written by the package itself with no extra dependency. So
it shows in every frontend built on that system: Pluto, IJulia and
Jupyter, the VS Code plot pane, Documenter examples such as this page, and
KaimonSlate. [`render`](@ref) gives control over the drawing and can
replay the writing in time.

Every ink on this page is synthetic: the synthesis fixtures of the test
suite, written by the school hands of the engine. Never put a writer's
ink in a shared notebook or in documentation (see [Privacy](privacy.md)).

## Showing ink

The last value of a cell is displayed. An ink draws itself; in the REPL it
stays one short line of text.

```@example nb
using InkCommons

fixture(name) = joinpath(pkgdir(InkCommons), "test", "fixtures", name)
ink = read(fixture("synthesis/ecole-la-plume.inkml"), Ink)
```

```@example nb
show(stdout, MIME"text/plain"(), ink)
```

The drawing is fitted to a view box with a margin; `y` points down, as in
InkML. Without a background the ink is drawn in `currentColor`, the text
colour of the page, so it reads on light and dark themes. When the strokes
carry pressure, the stroke width follows it. Empty ink is not `showable`
as SVG or HTML and falls back to text.

## Paper and size

[`render`](@ref) takes a size in pixels, a paper ruling and a background.
The rulings use the paper names of the capture protocol: `:none`,
`:baseline`, `:lines`, `:grid` (or `:squares`) and `:seyes`. They sit on
the estimated baseline of the ink, with its x-height as interval.

```@example nb
render(ink; ruling = :seyes, background = "white", width = 420)
```

Colours are CSS strings or symbols (`"navy"`, `:ivory`) or, once
ColorTypes.jl or Colors.jl is loaded, any `Colorant`. Colors.jl converts
the other colour spaces, such as `HSL` or `Lab`. On a background, the
ruling and the labels take the ink colour. The support of `Colorant`s
is a package extension, loaded with ColorTypes.jl: InkCommons does not
depend on it, and without it strings and symbols work unchanged.
A transparent colour is written as `rgba()`.

```@example nb
using Colors
render(ink; color = colorant"midnightblue", background = HSL(50, 0.6, 0.94),
    ruling = :grid, width = 420)
```

## Replay

With `animate = true`, `render` returns self-contained HTML that replays
the strokes with the timing of the T channel: CSS animations, no script,
no network access. Pauses between strokes are kept but capped at
`maxpause` seconds, and `speed` multiplies the pace. Press *Replay* to see
it again.

```@example nb
render(ink; animate = true, speed = 1.5, ruling = :lines)
```

Frontends that prefer SVG to HTML still get the replay control: an
animated rendering is `showable` as `text/html` only.

## Saving

`write` saves a rendering as an SVG document or as a complete HTML page
that works offline:

```julia
write("la-plume.svg", render(ink; ruling = :grid))
write("la-plume.html", render(ink; animate = true))
```

## Results

Results keep stroke links rather than the ink, so they are drawn together
with the ink they were computed from: `render(ink, result)`.

A [`Recognition`](@ref) gets a box and the recognised text over each word
when its best candidate links words to the ink. This reading is written by
hand for the example; `recognize(ink, TextContent())` gives the same kind
of value.

```@example nb
reading = Recognition{TextContent}(
    [1, 2, 3],
    [TextCandidate("La plume", 0.97, [
        TextSpan(:word, 1:2, [StrokeRange(1, 1:260), StrokeRange(2, 1:168)]),
        TextSpan(:word, 4:8, [StrokeRange(3, 1:963)]),
    ])],
)
render(ink, reading)
```

A [`GestureReport`](@ref) highlights the letters with findings, in orange
for minor and vermilion for major ones, with a legend. The report below was
recorded from the engine on a synthetic, sheared “lit”, so that this page
builds without the engine library.

```@setup nb
struct Recorded <: AbstractEngine
    reply::Any
end
InkCommons.request(e::Recorded, ::Symbol, ::AbstractDict) = e.reply
recorded(name) = Recorded(InkCommons.JSON.parse(read(fixture("gesture/expected/$name.json"), String)))
```

```@example nb
sheared = read(fixture("gesture/lit-sheared.inkml"), Ink)
report = compare(sheared, Ecole(); engine = recorded("truth-lit-sheared"))
render(sheared, report)
```

The colours of results are keywords, given like `color`: `boxcolor` for
readings, `minorcolor` and `majorcolor` for gesture findings. The
defaults come from the Okabe-Ito palette, readable with colour vision
deficiencies.

```@example nb
render(sheared, report; minorcolor = colorant"mediumpurple", majorcolor = :crimson)
```

Ink returned by [`synthesize`](@ref) is an `Ink` and displays directly.
[`sidebyside`](@ref) draws several inks at the same scale, aligned on
their baselines, for example a writer's ink next to a school hand:

```@example nb
everyday = read(fixture("synthesis/everyday-la-plume.inkml"), Ink)
sidebyside(ink, everyday; labels = ["Ecole", "Everyday"])
```

A [`StyleProfile`](@ref) draws the mean shape of each letter as small
multiples, in x-height units. This profile is the one of a synthetic
writer in the test fixtures.

```@example nb
doc = InkCommons.JSON.parse(read(fixture("graphometry/w1.json"), String))
render(StyleProfile(doc["profile"]); columns = 9)
```

## Frontends

- **Pluto** keeps inline HTML and CSS: an ink, a rendering or an animated
  replay shows in the cell output.
- **IJulia and Jupyter** receive both the SVG and the HTML form and show
  the HTML one; exported notebooks keep the drawing.
- **VS Code** shows the SVG in the plot pane, or the HTML replay in the
  notebook output.
- **Documenter** writes the HTML form into the page, as here.
- **KaimonSlate** captures the richest standard MIME type of a value, in
  the order `image/svg+xml`, `image/png`, `text/html` after its own MIME
  types (its `src/capture.jl`). An ink shows as SVG and an animated
  rendering as HTML, so nothing specific to KaimonSlate is needed. The
  example notebook
  [`examples/kaimonslate/ink-display.jl`](https://github.com/InkCommons/InkCommons.jl/blob/main/examples/kaimonslate/ink-display.jl)
  shows an ink, its rulings, a replay with a speed slider, two hands side
  by side, a reading and the letter shapes of a style profile; opened from
  a clone of the repository, it runs in the package's own environment.

In Pluto, one cell per line:

```julia
using InkCommons

ink = read("la-plume.inkml", Ink)   # displayed as a drawing

render(ink; animate = true)         # replayed in the cell output
```

In Jupyter, with the IJulia kernel, the same cells work; use
`display(render(ink))` to show more than one drawing from a cell.
