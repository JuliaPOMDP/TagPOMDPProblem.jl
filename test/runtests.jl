using Test
using POMDPs
using POMDPTools
using TagPOMDPProblem
using Graphs

function test_state_indexing(pomdp::TagPOMDP, ss::Vector{TagState})
    for (ii, s) in enumerate(states(pomdp))
        if s != ss[ii]
            return false
        end
    end
    return true
end

# Plots is loaded after this test since rendering is in a package extension
@testset "render without Plots" begin
    @test isnothing(Base.get_extension(TagPOMDPProblem, :TagPOMDPProblemPlotsExt))
    @test_throws "using Plots" render(TagPOMDP(), (s=TagState(1, 2), a=1))
end

using Plots

@testset verbose=true "All Tests" begin
    include("constructor_tests.jl")
    include("state_space_tests.jl")
    include("action_space_tests.jl")
    include("reward_tests.jl")
    include("observation_tests.jl")
    include("transition_tests.jl")
    include("rendering_tests.jl")
end
