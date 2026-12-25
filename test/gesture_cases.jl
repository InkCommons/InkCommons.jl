# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# Parity cases of the gesture tests: the same ink compared by `compare` and
# by the `gesture` example of crates/gesture, the native reference, with
# the same hand, seed 7 and settings. The documents in test/fixtures/gesture
# are the controlled perturbations of the gesture tests of the recognition
# repository (its `perturbations` example); the expected reports in
# test/fixtures/gesture/expected come from `just parity-gesture`.

"""
One parity case: `name` of the expected report, `fixture` path under
test/fixtures, `mode` (`:truth` compares with the truth spans of the ink,
`:align` aligns `text` with the published text model) and the keywords of
[`GestureSettings`](@ref).
"""
const GESTURE_CASES = [
    [
        (
            name="truth-$name",
            fixture="gesture/$name.inkml",
            mode=:truth,
            text=nothing,
            settings=(;),
        ) for name in (
            "ecole-scaled",
            "traditionnelle-scaled",
            "connected-lit",
            "t-reversed-bar",
            "i-swapped-dot",
            "l-split-stroke",
            "i-missing-dot",
            "t-continuous-bar",
            "t-distant-bar",
            "al-short-ascender",
            "lit-sheared",
            "lee-distorted",
        )
    ]
    (
        name="truth-t-reversed-bar-left-to-right",
        fixture="gesture/t-reversed-bar.inkml",
        mode=:truth,
        text=nothing,
        settings=(; crossbar=:left_to_right),
    )
    (
        name="truth-ecole-scaled-marks-after-letters",
        fixture="gesture/ecole-scaled.inkml",
        mode=:truth,
        text=nothing,
        settings=(; accents=:letter, dots=:letter, tbars=:letter, handedness=:left),
    )
    [
        (
            name="align-$name",
            fixture="gesture/$name.inkml",
            mode=:align,
            text=text,
            settings=(;),
        ) for (name, text) in (
            ("connected-lit", "lit"),
            ("t-reversed-bar", "t"),
            ("i-swapped-dot", "i"),
            ("l-split-stroke", "l"),
            ("t-distant-bar", "t"),
            ("al-short-ascender", "al"),
            ("lit-sheared", "lit"),
            ("lee-distorted", "lee"),
        )
    ]
    (
        name="align-ecole-bonjour",
        fixture="recognition/ecole-bonjour.inkml",
        mode=:align,
        text="bonjour",
        settings=(;),
    )
    (
        name="align-everyday-hello-world",
        fixture="recognition/everyday-hello-world.inkml",
        mode=:align,
        text="Hello world",
        settings=(;),
    )
    (
        name="align-connected-ete",
        fixture="connected-ete.inkml",
        mode=:align,
        text="été",
        settings=(;),
    )
    # A wrong transcript: the line alignment is rejected.
    (
        name="align-ecole-bonjour-wrong-text",
        fixture="recognition/ecole-bonjour.inkml",
        mode=:align,
        text="bonjoir",
        settings=(;),
    )
]
