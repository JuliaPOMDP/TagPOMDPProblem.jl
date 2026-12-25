using Documenter, TagPOMDPProblem, POMDPTools
using Plots # loads the extension with `render`

makedocs(
    sitename = "TagPOMDPProblem.jl",
    authors="Dylan Asmar",
    modules = [
        TagPOMDPProblem,
        Base.get_extension(TagPOMDPProblem, :TagPOMDPProblemPlotsExt)
    ],
    format = Documenter.HTML(),
    doctest=false,
    checkdocs=:exports
)

deploydocs(
    repo = "github.com/JuliaPOMDP/TagPOMDPProblem.jl.git"
)
