# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# Static analysis with JET.jl. JET releases follow Julia minor versions,
# so this runs in its own environment (test/jet) on the current Julia only.
using JET
using InkCommons
using Test

@testset "JET.jl static analysis" begin
    JET.test_package(InkCommons; target_modules=(InkCommons,))
end
