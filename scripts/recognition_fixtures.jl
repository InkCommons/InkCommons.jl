# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# Write the synthetic formula and page fixtures of the recognition tests:
#
#     julia --project=. scripts/recognition_fixtures.jl
#
# Every stroke is drawn here from straight segments, then resampled: no real
# writer. The text fixtures are copies of inkcommons-recognition
# eval/fixtures (see their headers).

using InkCommons

const DIR = joinpath(dirname(@__DIR__), "test", "fixtures", "recognition")

polyline(xy) = Stroke([Point(Float64(x), Float64(y)) for (x, y) in xy])

# x^2 + 1 with a body height of 0.6: a cross, a small 2 up right, a plus and
# a one.
power = [
    [(0.0, 0.0), (0.5, 0.6)],
    [(0.5, 0.0), (0.0, 0.6)],
    [(0.6, -0.4), (0.8, -0.5), (0.7, -0.2), (0.9, -0.2)],
    [(1.2, 0.3), (1.7, 0.3)],
    [(1.45, 0.05), (1.45, 0.55)],
    [(2.1, 0.0), (2.1, 0.6)],
]

# 1 over 2: a one, a fraction bar, a two.
fraction = [
    [(0.5, -1.4), (0.5, -0.8)],
    [(0.0, -0.6), (1.0, -0.6)],
    [(0.2, -0.3), (0.5, -0.45), (0.8, -0.3), (0.2, 0.2), (0.8, 0.2)],
]

function save(name, ink, note)
    io = IOBuffer()
    write(io, ink)
    xml = String(take!(io))
    declaration, rest = split(xml, '\n'; limit=2)
    header = """
    <!--
    SPDX-FileCopyrightText: 2026 InkCommons contributors
    SPDX-License-Identifier: MIT

    $note
    Written by scripts/recognition_fixtures.jl; no real writer.
    -->
    """
    path = joinpath(DIR, name)
    open(io -> print(io, declaration, '\n', header, rest), path, "w")
    return println(path)
end

drawn(strokes) = resample(Ink([polyline(s) for s in strokes]), 0.02)

save(
    "formula-power.inkml", drawn(power), "Synthetic formula x^2 + 1, six straight strokes."
)
save(
    "formula-fraction.inkml", drawn(fraction), "Synthetic formula 1 over 2, three strokes."
)

# A text line, then the power formula below it.
hello = read(joinpath(DIR, "everyday-hello-world.inkml"), Ink)
# The page has the time and pressure channels of the text line: the formula
# is written after it, one sample every 10 ms, at a constant pressure.
t0 = maximum(p.t for s in strokes(hello) for p in s) + 500
k = Ref(0)
timed(p) = Point(p.x, p.y; t=t0 + 10 * (k[] += 1), pressure=0.5)
formula = [Stroke(map(timed, s)) for s in strokes(translate(drawn(power), 0.5, 2.0))]
page = Ink([strokes(hello); formula])
save(
    "page-text-math.inkml",
    page,
    "Synthetic page: the line of everyday-hello-world.inkml, then x^2 + 1 below it.",
)
