#%% md id=intro
# Ink in a KaimonSlate notebook

InkCommons.jl draws ink through Julia's standard MIME display system:
KaimonSlate captures the richest standard form of a cell's value, so an
`Ink` shows as SVG and an animated replay as HTML, with nothing specific to
KaimonSlate.

Every ink here is synthetic: the synthesis fixtures of the InkCommons.jl
test suite. Never put a writer's ink in a shared notebook.

Opened from a clone of InkCommons.jl, this notebook runs in the package's
own environment.

#%% code id=imports
using InkCommons

#%% code id=fixture
fixture(name) = joinpath(pkgdir(InkCommons), "test", "fixtures", name);

#%% code id=ink
# An ink draws itself: the stroke width follows pressure.
ink = read(fixture("synthesis/ecole-la-plume.inkml"), Ink)

#%% md id=paper
## Paper and size

`render` takes a size in pixels, a ruling (`:baseline`, `:lines`, `:grid`
or `:seyes`) and a background.

#%% code id=seyes
render(ink; ruling = :seyes, background = "white", width = 480)

#%% md id=replay
## Replay

With `animate = true` the strokes are replayed with the timing of the T
channel, as self-contained HTML with a *Replay* control. Move the slider to
change the pace.

#%% code id=speedbind
@bind speed Slider(0.5:0.5:4)

#%% code id=animated
render(ink; animate = true, speed = speed, ruling = :lines)

#%% md id=compare
## Next to another hand

`sidebyside` draws inks at the same scale, aligned on their baselines.

#%% code id=everyday
everyday = read(fixture("synthesis/everyday-la-plume.inkml"), Ink);

#%% code id=side
sidebyside(ink, everyday; labels = ["Ecole", "Everyday"])

#%% md id=results
## Results

Results keep stroke links rather than the ink, so they are drawn with the
ink they come from. This reading is written by hand; `recognize(ink,
TextContent())` with the engine gives the same kind of value.

#%% code id=reading
reading = Recognition{TextContent}(
    [1, 2, 3],
    [TextCandidate("La plume", 0.97, [
        TextSpan(:word, 1:2, [StrokeRange(1, 1:260), StrokeRange(2, 1:168)]),
        TextSpan(:word, 4:8, [StrokeRange(3, 1:963)]),
    ])],
);

#%% code id=recognised
render(ink, reading)

#%% md id=profile
The mean letter shapes of a synthetic writer's style profile, as small
multiples in x-height units:

#%% code id=profiledoc
doc = InkCommons.JSON.parse(read(fixture("graphometry/w1.json"), String));

#%% code id=shapes
render(StyleProfile(doc["profile"]); columns = 9)

#%% md id=save
## Saving

`write("la-plume.svg", render(ink))` saves an SVG document and
`write("la-plume.html", render(ink; animate = true))` a page that works
offline.

# ╔═╡ Slate.config · per-notebook settings (Settings panel)
#   format = 2
# ╚═╡
