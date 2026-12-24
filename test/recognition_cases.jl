# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# Parity cases of the recognition tests: the same synthetic ink read by
# `recognize` and by the Rust command line (`inkrec recognize` for text,
# `inkrec math-read` for maths), with the same settings. The expected
# outputs in test/fixtures/recognition/expected come from
# `just parity-recognition <inkrec>`.

"""
One parity case: `name` of the expected file, `kind` (`:text` or `:math`),
`fixture` path under test/fixtures, `language` (text only), extra command
line flags and the matching keywords of `recognize`.
"""
const RECOGNITION_CASES = [
    (
        name="connected-ete",
        kind=:text,
        fixture="connected-ete.inkml",
        language="fr",
        flags=String[],
        keywords=(;),
    ),
    (
        name="ecole-bonjour",
        kind=:text,
        fixture="recognition/ecole-bonjour.inkml",
        language="fr",
        flags=String[],
        keywords=(;),
    ),
    (
        name="ecole-bonjour-marks-off",
        kind=:text,
        fixture="recognition/ecole-bonjour.inkml",
        language="fr",
        flags=["--mark-order", "off"],
        keywords=(; markorder=:off),
    ),
    (
        name="everyday-hello-world",
        kind=:text,
        fixture="recognition/everyday-hello-world.inkml",
        language="en",
        flags=String[],
        keywords=(;),
    ),
    (
        name="formula-power",
        kind=:math,
        fixture="recognition/formula-power.inkml",
        language="",
        flags=String[],
        keywords=(;),
    ),
    (
        name="formula-fraction",
        kind=:math,
        fixture="recognition/formula-fraction.inkml",
        language="",
        flags=String[],
        keywords=(;),
    ),
    (
        name="formula-power-no-prior",
        kind=:math,
        fixture="recognition/formula-power.inkml",
        language="",
        flags=["--no-prior", "--candidates", "3"],
        keywords=(; prior=false, candidates=3),
    ),
]
