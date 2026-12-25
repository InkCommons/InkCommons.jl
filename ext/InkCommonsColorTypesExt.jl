# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

"""
Colours of Julia's colour packages for the rich display: any `Colorant`
is written as CSS, `#rrggbb` or `rgba(r, g, b, a)` when it is transparent.
Colour spaces other than RGB and gray are converted by Colors.jl, which
must then be loaded.
"""
module InkCommonsColorTypesExt

using ColorTypes: ColorTypes, Colorant, RGBA, red, green, blue, alpha
using InkCommons: InkCommons

_byte(x) = round(Int, 255 * clamp(Float64(x), 0.0, 1.0))

function InkCommons._css(c::Colorant)
    rgba = try
        convert(RGBA{Float64}, c)
    catch err
        err isa MethodError || rethrow()
        throw(
            ArgumentError(
                "cannot convert $(typeof(c)) to RGB: load Colors.jl for colour spaces other than RGB and gray",
            ),
        )
    end
    r, g, b, a = _byte(red(rgba)), _byte(green(rgba)), _byte(blue(rgba)), alpha(rgba)
    a >= 1 && return "#" * join(string.((r, g, b); base=16, pad=2))
    return string("rgba(", r, ",", g, ",", b, ",", InkCommons._fmt(clamp(a, 0, 1), 3), ")")
end

end
