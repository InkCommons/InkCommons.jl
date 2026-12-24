# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

@testitem "Aqua.jl package quality" tags = [:quality] begin
    using Aqua
    Aqua.test_all(InkCommons)
end
