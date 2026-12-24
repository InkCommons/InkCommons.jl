# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

using TestItemRunner

# `Pkg.test(; test_args = ["parity"])` runs only the test items with one of
# the given tags.
@run_package_tests verbose = true filter =
    ti -> isempty(ARGS) || any(t -> String(t) in ARGS, ti.tags)
