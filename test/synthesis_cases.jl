# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# Parity cases of the synthesis tests: the same text, hand, seed and line
# width written by `synthesize` and by the native reference of the C
# interface (`cargo run -p inkcommons-capi --example synthesize`). The
# expected documents in test/fixtures/synthesis come from
# `just parity-synthesis <example>`.

"""
One parity case: `name` of the expected document, `text`, engine name of
the `hand`, `seed`, `language` and `linewidth` (`nothing` for the default).
"""
const SYNTHESIS_CASES = [
    [
        (
            name="$(hand)-la-plume",
            text="La plume",
            hand=hand,
            seed=7,
            language="fr",
            linewidth=nothing,
        ) for hand in (
            "connected",
            "everyday",
            "anglaise",
            "ronde",
            "manuscript",
            "ecole",
            "anglaise-1900",
            "traditionnelle",
            "eduscol-2013-a",
            "eduscol-2013-b",
        )
    ]
    (
        name="ecole-paragraphs",
        text="Le chat boit du lait, puis il dort au soleil tout le jour.\n\nLe soir, il rentre et joue avec une pelote de laine bleue près du feu.",
        hand="ecole",
        seed=11,
        language="fr",
        linewidth=nothing,
    )
    (
        name="traditionnelle-narrow",
        text="Une écriture régulière, ligne après ligne.",
        hand="traditionnelle",
        seed=3,
        language="fr",
        linewidth=16,
    )
    (
        name="everyday-letter",
        text="Dear friend,\nThank you for the postcard.",
        hand="everyday",
        seed=42,
        language="en",
        linewidth=20,
    )
]

"""
    ink_difference(a, b) -> Union{Nothing,String}

`nothing` when two inks are equal, or equal but for point channels within
one unit of the last decimal the documents are written with (x and y: 5
decimals, t: 2, pressure: 4); otherwise where they first differ. The
arithmetic of another platform's build (Windows) can move a written value
by one such unit, nothing else. Structure, annotations, stroke and point
counts must be identical.
"""
function ink_difference(a, b)
    a == b && return nothing
    for f in (:channels, :annotations, :layout, :timestamp, :contexts, :preserved)
        getfield(a, f) == getfield(b, f) || return "field $f differs"
    end
    length(a.strokes) == length(b.strokes) ||
        return "$(length(a.strokes)) strokes, expected $(length(b.strokes))"
    tolerance = (x=1.5e-5, y=1.5e-5, t=0.015, pressure=1.5e-4)
    close(f, x, y) = x === y || (x isa Real && y isa Real && abs(x - y) <= tolerance[f])
    for (i, (s, r)) in enumerate(zip(a.strokes, b.strokes))
        (s.id, s.attributes) == (r.id, r.attributes) || return "stroke $i attributes differ"
        length(s) == length(r) ||
            return "stroke $i has $(length(s)) points, expected $(length(r))"
        for (j, (p, q)) in enumerate(zip(s, r))
            p.tilt == q.tilt &&
            all(f -> close(f, getfield(p, f), getfield(q, f)), keys(tolerance)) ||
                return "stroke $i point $j: $p, expected $q"
        end
    end
    return nothing
end
