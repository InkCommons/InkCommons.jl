# SPDX-FileCopyrightText: 2026 InkCommons contributors
# SPDX-License-Identifier: MIT

# The hands of the cursive engine (inkcommons-cursive), one type each. The
# engine names are kept; only the two models of the 2013 national guide get
# a name of their own (`Ecriture2013A`, `Ecriture2013B`).

"""
    SchoolHand

A handwriting model of the cursive engine. Each subtype is one hand, with
its own letter shapes and stroke order; [`enginename`](@ref) gives the name
the engine uses. [`SCHOOL_HANDS`](@ref) lists them all and
[`schoolhand`](@ref) finds one by its engine name.

See also [`synthesize`](@ref).
"""
abstract type SchoolHand end

"""
    enginename(hand::SchoolHand) -> String

The name of `hand` in the cursive engine, also written in the `hand`
annotation of the synthesized ink.
"""
function enginename end

for (T, name, doc) in (
    (:Connected, "connected", "The default joined hand of the engine, with a looped k."),
    (
        :Everyday,
        "everyday",
        "Contemporary writing: shorter loops, more variation between letters, faster motion.",
    ),
    (:Anglaise, "anglaise", "A slanted pointed-pen hand after 19th-century plates."),
    (:Ronde, "ronde", "An upright broad-nib round hand after 18th-century plates."),
    (:Manuscript, "manuscript", "A compact calligraphic hand with extended ascenders."),
    (
        :Ecole,
        "ecole",
        "The current French school cursive: pen lifts before round letters and marks after the word.",
    ),
    (:Anglaise1900, "anglaise-1900", "The slanted school cursive of about 1880 to 1950."),
    (:Traditionnelle, "traditionnelle", "The upright school models of 1965 to 1990."),
    (
        :Ecriture2013A,
        "eduscol-2013-a",
        "An approximation of model A of the 2013 national guide: mid-height entries, no eyelets.",
    ),
    (
        :Ecriture2013B,
        "eduscol-2013-b",
        "An approximation of model B of the 2013 national guide: no lead-ins or looped stems.",
    ),
)
    docstring = "    $T()\n\n$doc Engine name `$name`.\n"
    @eval begin
        @doc $docstring struct $T <: SchoolHand end
        enginename(::$T) = $name
    end
end

"""
All the hands of the cursive engine, in its order: the five everyday and
calligraphic hands, then the five school models.
"""
const SCHOOL_HANDS = (
    Connected(),
    Everyday(),
    Anglaise(),
    Ronde(),
    Manuscript(),
    Ecole(),
    Anglaise1900(),
    Traditionnelle(),
    Ecriture2013A(),
    Ecriture2013B(),
)

"""
    schoolhand(name::AbstractString) -> SchoolHand

The hand with the engine name `name`, for example `schoolhand("ecole") ==
Ecole()`. Throws an `ArgumentError` for an unknown name.
"""
function schoolhand(name::AbstractString)
    for h in SCHOOL_HANDS
        enginename(h) == name && return h
    end
    known = join(map(enginename, SCHOOL_HANDS), ", ")
    return throw(ArgumentError("unknown hand $(repr(name)); the hands are $known"))
end

Base.show(io::IO, h::SchoolHand) = print(io, nameof(typeof(h)), "()")
