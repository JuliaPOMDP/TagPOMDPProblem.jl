@testset "Constructor" begin
    @test TagPOMDP() isa TagPOMDP
    @test TagPOMDP(; tag_reward=20.0) isa TagPOMDP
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
    @test TagPOMDP(; map_str=map_str) isa TagPOMDP
    display(TagPOMDP(; map_str=map_str))
    @test discount(TagPOMDP()) == 0.95
    @test discount(TagPOMDP(; discount_factor=0.5)) == 0.5

    map_str = """xxx\nxox\nxyx\nooo"""
    try # test invalid map
        TagPOMDP(; map_str=map_str)
        @test false
    catch
        @test true
    end

    map_str = """xox\noxo\nooo\nxxx"""
    pomdp = TagPOMDP(; map_str=map_str)
    @test size(pomdp.node_mapping) == (4, 3)
    @test TagPOMDPProblem.num_grid_pos(pomdp) == 6
    @test nv(pomdp.graph) == 6
    @test ne(pomdp.graph) == 8
    @test TagPOMDPProblem.create_map_str(pomdp) == map_str
    @test pomdp.dist_matrix[1, 1] == 0.0
    @test isinf(pomdp.dist_matrix[1, 2])
    @test isinf(pomdp.dist_matrix[1, 3])
    @test isinf(pomdp.dist_matrix[4, 1])
    @test pomdp.dist_matrix[4, 3] == 3.0

    @test pomdp.node_pos[1] == (1, 2)
    @test pomdp.node_pos[2] == (2, 1)
    @test pomdp.node_pos[4] == (3, 1)
    @test pomdp.node_mapping[3, 3] == 6
    @test pomdp.node_mapping[2, 3] == 3
    @test pomdp.node_mapping[1, 1] == 0

    map_str = "xxx\nxox\noox\nooo\nxxox"
    try # test invalid map
        TagPOMDP(; map_str=map_str)
        @test false
    catch
        @test true
    end

    # Default values
    pomdp = TagPOMDP()
    @test pomdp.tag_reward == 10.0
    @test pomdp.tag_penalty == -10.0
    @test pomdp.step_penalty == -1.0
    @test pomdp.move_away_probability == 0.8
    @test pomdp.transition_option == :modified
    default_map = "xxxxxoooxx\nxxxxxoooxx\nxxxxxoooxx\noooooooooo\noooooooooo"
    @test TagPOMDPProblem.create_map_str(pomdp) == default_map

    # The map is printed as rows below the parameters
    @test endswith(repr(pomdp), "map:\n\t\t" * replace(default_map, "\n" => "\n\t\t") * "\n")

    # Real values are converted to Float64
    pomdp = TagPOMDP(; tag_reward=20, tag_penalty=-5, step_penalty=-1//2, discount_factor=1)
    @test pomdp.tag_reward === 20.0
    @test pomdp.tag_penalty === -5.0
    @test pomdp.step_penalty === -0.5
    @test pomdp.discount_factor === 1.0

    # Invalid arguments
    @test_throws ArgumentError TagPOMDP(; transition_option=:invalid)
    for p in (-0.1, 1.1, NaN)
        @test_throws ArgumentError TagPOMDP(; move_away_probability=p)
        @test_throws ArgumentError TagPOMDP(; discount_factor=p)
    end
    @test_throws ArgumentError TagPOMDP(; map_str="xxx\nxyo")
    @test_throws ArgumentError TagPOMDP(; map_str="xxx\nxo")
    @test_throws ArgumentError TagPOMDP(; map_str="xxx\nxxx")
    @test_throws ArgumentError TagPOMDP(; map_str="")

    # Valid limits
    for p in (0, 1), option in (:orig, :modified)
        pomdp = TagPOMDP(; move_away_probability=p, transition_option=option)
        @test has_consistent_transition_distributions(pomdp)
    end
end
