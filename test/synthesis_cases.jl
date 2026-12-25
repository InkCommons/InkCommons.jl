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
