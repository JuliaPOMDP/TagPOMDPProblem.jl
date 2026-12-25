@testset "transition" begin
    pomdp = TagPOMDP()

    @test has_consistent_transition_distributions(pomdp)

    map_str = """
    ooo
    ooo
    ooo
    """

    try
        pomdp = TagPOMDP(; transition_option=:invalid)
        td = transition(pomdp, TagState(1, 2), 1)
        @test false
    catch
        @test true
    end

    # Test transition function with the default transition option (modified)
    pomdp = TagPOMDP(; map_str=map_str, transition_option=:modified)

    td = transition(pomdp, TagState(0, 0), 1)
    @test isa(td, Deterministic{TagState})
    @test isterminal(pomdp, td.val)

    td = transition(pomdp, TagState(5, 5), 1)
    @test all([s.r_pos == 2 for s in td.vals])

    td = transition(pomdp, TagState(5, 5), 2)
    @test all([s.r_pos == 6 for s in td.vals])

    td = transition(pomdp, TagState(5, 5), 3)
    @test all([s.r_pos == 8 for s in td.vals])

    td = transition(pomdp, TagState(5, 5), 4)
    @test all([s.r_pos == 4 for s in td.vals])

    td = transition(pomdp, TagState(5, 5), 5)
    @test isa(td, Deterministic{TagState})
    @test isterminal(pomdp, td.val)

    td = transition(pomdp, TagState(2, 5), 2)
    @test length(td.vals) == 4
    @test sum(td.probs) == 1.0
    @test all([s.r_pos == 3 for s in td.vals])
    for (ii, s) in enumerate(td.vals)
        if s.t_pos != 5
            @test isapprox(td.probs[ii], pomdp.move_away_probability/3; atol=1e-6)
        else
            @test isapprox(td.probs[ii], 1.0 - pomdp.move_away_probability; atol=1e-6)
        end
    end

    td = transition(pomdp, TagState(5, 6), 5)
    @test all([s.r_pos == 5 for s in td.vals])
    @test length(td.vals) == 3
    @test sum(td.probs) == 1.0
    for (ii, s) in enumerate(td.vals)
        if s.t_pos != 6
            @test isapprox(td.probs[ii], pomdp.move_away_probability/2; atol=1e-6)
        else
            @test isapprox(td.probs[ii], 1.0 - pomdp.move_away_probability; atol=1e-6)
        end
    end

    td = transition(pomdp, TagState(7, 3), 1)
    @test isa(td, Deterministic{TagState})
    @test td.val.r_pos == 4
    @test td.val.t_pos == 3

    # Test original paper transition function
    pomdp = TagPOMDP(; map_str=map_str, transition_option=:orig)

    td = transition(pomdp, TagState(5, 5), 1)
    @test all([s.r_pos == 2 for s in td.vals])

    td = transition(pomdp, TagState(5, 5), 2)
    @test all([s.r_pos == 6 for s in td.vals])

    td = transition(pomdp, TagState(5, 5), 3)
    @test all([s.r_pos == 8 for s in td.vals])

    td = transition(pomdp, TagState(5, 5), 4)
    @test all([s.r_pos == 4 for s in td.vals])

    td = transition(pomdp, TagState(5, 5), 5)
    @test isa(td, Deterministic{TagState})
    @test isterminal(pomdp, td.val)

    td = transition(pomdp, TagState(2, 5), 2)
    @test length(td.vals) == 4
    @test sum(td.probs) == 1.0
    @test all([s.r_pos == 3 for s in td.vals])
    for (ii, s) in enumerate(td.vals)
        if s.t_pos != 5
            if s.t_pos == 8
                @test isapprox(td.probs[ii], pomdp.move_away_probability/2; atol=1e-6)
            else
                @test isapprox(td.probs[ii], pomdp.move_away_probability/2/2; atol=1e-6)
            end
        else
            @test isapprox(td.probs[ii], 1.0 - pomdp.move_away_probability; atol=1e-6)
        end
    end

    td = transition(pomdp, TagState(5, 6), 5)
    @test all([s.r_pos == 5 for s in td.vals])
    @test length(td.vals) == 3
    @test sum(td.probs) == 1.0
    for (ii, s) in enumerate(td.vals)
        if s.t_pos != 6
            @test isapprox(td.probs[ii], pomdp.move_away_probability/2/2; atol=1e-6)
        else
            @test isapprox(td.probs[ii], 1.0 - pomdp.move_away_probability/2; atol=1e-6)
        end
    end

    map_str = """
    xoxo
    ooxo
    xoxo
    """
    pomdp = TagPOMDP(; map_str=map_str, transition_option=:modified)

    td = transition(pomdp, TagState(1, 2), 4)
    @test length(td.vals) == 2
    @test all([s.r_pos == 1 for s in td.vals])
    for (ii, s) in enumerate(td.vals)
        if s.t_pos != 2
            @test s.t_pos == 5
            @test isapprox(td.probs[ii], pomdp.move_away_probability; atol=1e-6)
        else
            @test isapprox(td.probs[ii], 1.0 - pomdp.move_away_probability; atol=1e-6)
        end
    end

    td = transition(pomdp, TagState(6, 4), 1)
    @test length(td.vals) == 3
    @test all([s.r_pos == 4 for s in td.vals])
    for (ii, s) in enumerate(td.vals)
        if s.t_pos != 4
            @test (s.t_pos == 1 || s.t_pos == 3)
            @test isapprox(td.probs[ii], pomdp.move_away_probability/2; atol=1e-6)
        else
            @test isapprox(td.probs[ii], 1.0 - pomdp.move_away_probability; atol=1e-6)
        end
    end
end

# Target position probabilities from the original paper, computed directly from the map string.
# Each axis gets half of the move away probability, which is split if the robot and target are
# aligned on that axis. Moves into a wall result in staying in place.
function paper_target_probs(map_str::String, s::TagState, move_away_probability::Float64)
    lines = split(map_str, '\n'; keepempty=false)
    cells = [(i, j) for i in eachindex(lines) for j in eachindex(lines[i]) if lines[i][j] == 'o']
    robot, target = cells[s.r_pos], cells[s.t_pos]
    probs = Dict(s.t_pos => 1.0 - move_away_probability)
    for (axis, step) in ((1, (1, 0)), (2, (0, 1)))
        diff = sign(target[axis] - robot[axis])
        signs = diff == 0 ? (-1, 1) : (diff,)
        for sgn in signs
            node = findfirst(==(target .+ sgn .* step), cells)
            t_pos = isnothing(node) ? s.t_pos : node
            probs[t_pos] = get(probs, t_pos, 0.0) + move_away_probability / 2 / length(signs)
        end
    end
    return probs
end

@testset "transition with walls" begin
    map_str = """
    xoxo
    ooxo
    xoxo
    """
    pomdp = TagPOMDP(; map_str=map_str, transition_option=:orig)

    # The robot (node 2) is north and east of the target (node 4), so only south and west are
    # away. North is open and increases the graph distance, but it is toward the robot.
    td = transition(pomdp, TagState(2, 4), 1)
    @test all(s.r_pos == 2 for s in td.vals)
    t_probs = Dict(s.t_pos => p for (s, p) in weighted_iterator(td))
    @test length(t_probs) == 3
    @test t_probs[6] ≈ pomdp.move_away_probability / 2 # south
    @test t_probs[3] ≈ pomdp.move_away_probability / 2 # west
    @test t_probs[4] ≈ 1.0 - pomdp.move_away_probability # stay

    # The robot (node 1) is directly north of the target (node 4). East is blocked by a wall,
    # so its share of the probability goes to staying in place.
    td = transition(pomdp, TagState(1, 4), 5)
    t_probs = Dict(s.t_pos => p for (s, p) in weighted_iterator(td))
    @test length(t_probs) == 3
    @test t_probs[6] ≈ pomdp.move_away_probability / 2 # south
    @test t_probs[3] ≈ pomdp.move_away_probability / 2 / 2 # west
    @test t_probs[4] ≈ 1.0 - 3 * pomdp.move_away_probability / 4 # stay

    # Every transition should be a valid distribution
    map_strs = [
        map_str,
        "ooo\nooo\nooo",
        "ooooo\noxxxo\nooooo",
        "oxo\nxxo",
        "xxxxxoooxx\nxxxxxoooxx\nxxxxxoooxx\noooooooooo\noooooooooo",
        "xxxxxxxxxx\nxoooooooox\nxoxoxxxxox\nxoxoxxxxox\nxoxooooxox\n" *
            "xoxoxxoxox\nxoxoxxoxox\nxoxoxxoxox\nxoooooooox\nxxxxxxxxxx",
    ]
    for map_str_i in map_strs, option in (:orig, :modified)
        pomdp = TagPOMDP(; map_str=map_str_i, transition_option=option)
        valid = all(Iterators.product(states(pomdp), actions(pomdp))) do (s, a)
            td = transition(pomdp, s, a)
            probs = [p for (_, p) in weighted_iterator(td)]
            return all(>=(0.0), probs) && isapprox(sum(probs), 1.0; atol=1e-9)
        end
        @test valid

        # The original transition should match the rule from the paper on every map
        if option == :orig
            matches = all(Iterators.product(states(pomdp), actions(pomdp))) do (s, a)
                isterminal(pomdp, s) && return true
                a == 5 && s.r_pos == s.t_pos && return true
                expected = paper_target_probs(map_str_i, s, pomdp.move_away_probability)
                actual = Dict(sp.t_pos => p for (sp, p) in weighted_iterator(transition(pomdp, s, a)))
                return all(union(keys(expected), keys(actual))) do t_pos
                    isapprox(get(expected, t_pos, 0.0), get(actual, t_pos, 0.0); atol=1e-9)
                end
            end
            @test matches
        end
    end
end

@testset "transition with isolated cell" begin
    # Node 1 has no neighbors
    map_str = """
    oxo
    xxo
    """
    for option in (:orig, :modified)
        pomdp = TagPOMDP(; map_str=map_str, transition_option=option)

        # An isolated target stays in place while the robot still moves
        td = transition(pomdp, TagState(2, 1), 3)
        @test td == Deterministic(TagState(3, 1))

        # An isolated robot stays in place for every action
        for a in 1:4
            td = transition(pomdp, TagState(1, 2), a)
            @test all(s.r_pos == 1 for s in support(td))
        end

        # Tagging still works in an isolated cell
        @test isterminal(pomdp, transition(pomdp, TagState(1, 1), 5).val)
    end
end
