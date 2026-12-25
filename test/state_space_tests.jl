@testset "state space" begin
    pomdp = TagPOMDP()
    state_iterator = states(pomdp)
    ss = ordered_states(pomdp)
    @test length(ss) == length(pomdp)
    @test test_state_indexing(pomdp, ss)

    @test isterminal(pomdp, TagState(0, 0))
    @test stateindex(pomdp, TagState(0, 0)) == length(pomdp)
    @test stateindex(pomdp, TagState(1, 1)) == 1

    map_str = """
    xxxxxxxxxx
    xoooooooox
    xoxoxxxxox
    xoxoxxxxox
    xoxooooxox
    xoxoxxoxox
    xoxoxxoxox
    xoxoxxoxox
    xoooooooox
    xxxxxxxxxx
    """

    pomdp = TagPOMDP(; map_str=map_str)
    state_iterator = states(pomdp)
    ss = ordered_states(pomdp)
    @test length(ss) == length(pomdp)
    @test length(pomdp) == 40 * 40 + 1
    @test test_state_indexing(pomdp, ss)
    @test isterminal(pomdp, TagState(0, 0))
    @test !isterminal(pomdp, TagState(23, 12))
    @test has_consistent_initial_distribution(pomdp)

    try # test invalid state
        stateindex(pomdp, TagState(41, 41))
        @test false
    catch
        @test true
    end

    try # test invalid state
        stateindex(pomdp, TagState(0, 1))
        @test false
    catch
        @test true
    end

    try # test invalid state
        stateindex(pomdp, TagState(1, 0))
        @test false
    catch
        @test true
    end

    @test TagPOMDPProblem.move_direction(pomdp, 1, actionindex(pomdp, :east)) == 2
    @test TagPOMDPProblem.move_direction(pomdp, 1, actionindex(pomdp, :south)) == 9
    @test TagPOMDPProblem.move_direction(pomdp, 17, actionindex(pomdp, :west)) == 16
    @test TagPOMDPProblem.move_direction(pomdp, 20, actionindex(pomdp, :north)) == 14

    # Hitting a wall and the tag action do not change the position
    @test TagPOMDPProblem.move_direction(pomdp, 1, actionindex(pomdp, :north)) == 1
    @test TagPOMDPProblem.move_direction(pomdp, 1, actionindex(pomdp, :west)) == 1
    @test TagPOMDPProblem.move_direction(pomdp, 1, actionindex(pomdp, :tag)) == 1
end

@testset "initial state distribution" begin
    # Uniform over every state except the terminal state
    pomdp = TagPOMDP()
    b0 = initialstate(pomdp)
    @test b0.vals == ordered_states(pomdp)[1:end-1]
    @test all(b0.probs .≈ 1 / 29^2)
end

@testset "state space indexing" begin
    pomdp = TagPOMDP()
    ss = ordered_states(pomdp)
    space = states(pomdp)

    @test eltype(space) == TagState
    @test collect(space) isa Vector{TagState}
    @test collect(space) == ss

    @test firstindex(space) == 1
    @test lastindex(space) == length(space) == 29^2 + 1
    @test space[1] == space[begin] == TagState(1, 1)
    @test isterminal(pomdp, space[end])
    @test all(space[stateindex(pomdp, s)] == s for s in space)

    @test space[2:5] == ss[2:5]
    @test space[2:5] isa Vector{TagState}
    @test space[begin:end] == ss
    @test space[end:-1:1] == reverse(ss)
    @test isempty(space[1:0])

    @test_throws BoundsError space[0]
    @test_throws BoundsError space[length(space) + 1]
    @test_throws BoundsError space[1:length(space) + 1]
end

@testset "type stability" begin
    for option in (:orig, :modified)
        pomdp = TagPOMDP(; transition_option=option)
        s = TagState(1, 2)
        @test @inferred(length(pomdp)) == 29^2 + 1
        @test @inferred(stateindex(pomdp, s)) == 30
        @test @inferred(pomdp[30]) == s
        @test @inferred(observations(pomdp)) == 1:30
        @test @inferred(observation(pomdp, 1, s)) == Deterministic(1)
        @test @inferred(reward(pomdp, s, 5)) == -10.0
        @test @inferred(initialstate(pomdp)) isa SparseCat{Vector{TagState}, Vector{Float64}}
        # Small union since `transition` can also return a `Deterministic`
        @test Base.return_types(transition, typeof((pomdp, s, 1))) ==
            [Union{Deterministic{TagState}, SparseCat{Vector{TagState}, Vector{Float64}}}]
    end
end
