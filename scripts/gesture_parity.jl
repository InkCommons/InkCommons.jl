# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# Write the fixtures and expected reports of the gesture parity tests with
# the examples of crates/gesture, built at the commit of the C interface
# library under test:
#
#     cargo build --release -p inkcommons-gesture --features serde \
#         --example gesture --example perturbations
#     julia --project=. scripts/gesture_parity.jl path/to/perturbations path/to/gesture
#
# The published text model is downloaded to the package scratch space first.

using InkCommons
const JSON = InkCommons.JSON

include(joinpath(dirname(@__DIR__), "test", "gesture_cases.jl"))

const FIXTURES = joinpath(dirname(@__DIR__), "test", "fixtures")
const GESTURE = joinpath(FIXTURES, "gesture")
const EXPECTED = joinpath(GESTURE, "expected")

function command(gesture, case, model_dir)
    fixture = joinpath(FIXTURES, case.fixture)
    hand = annotation(read(fixture, Ink), "hand")
    settings = JSON.json(InkCommons._settings_json(GestureSettings(; case.settings...)))
    mode = case.mode === :truth ? ["truth"] : ["align", model_dir, case.text]
    return `$gesture --settings $settings $fixture $hand $mode`
end

function main(perturbations, gesture)
    run(pipeline(`$perturbations $GESTURE`; stdout=devnull))
    model_dir = download_models(TEXT_MODEL)
    mkpath(EXPECTED)
    for case in GESTURE_CASES
        path = joinpath(EXPECTED, case.name * ".json")
        write(path, read(command(gesture, case, model_dir), String))
        println(path)
    end
end

length(ARGS) == 2 || error(
    "usage: julia --project=. scripts/gesture_parity.jl PERTURBATIONS_EXAMPLE GESTURE_EXAMPLE",
)
main(ARGS...)
