# Rendering is implemented in the Plots extension (ext/TagPOMDPProblemPlotsExt.jl). The method in
# the extension is more specific, so this method is only used if Plots is not loaded.
function POMDPTools.render(::TagPOMDP, step)
    return error(
        "Rendering a TagPOMDP requires Plots.jl and `step` to be a NamedTuple. " *
        "Run `using Plots` to load it."
    )
end
