@testset "rendering" begin
    map_str = """
    xoxo
    ooxo
    xoxo
    """
    pomdp = TagPOMDP(map_str=map_str)
    render(pomdp)
    s0 = TagState(2, 4)
    render(pomdp, (s=s0, a=2))
    b0 = initialstate(pomdp)
    render(pomdp, (s=s0, a=3, b=b0))
    s0 = TagState(3, 3)
    render(pomdp, (s=s0, a=4))
    render(pomdp, (s=s0, a=5); pre_act_text="Pre-Action Text ")

    s1 = TagState(1, 2)
    s2 = TagState(2, 3)
    s3 = TagState(1, 5)
    s4 = TagState(1, 7)
    render(pomdp, (b=SparseCat([s1, s2, s3, s4], [0.1, 0.2, 0.3, 0.4]), a=4))

    # Test belief vector rendering
    b = zeros(length(pomdp))
    b[2] = 0.1
    b[10] = 0.3
    b[end-10] = 0.4
    b[end-1] = 0.2
    render(pomdp, (b=b,))

    # Test rendering with DiscreteBelief
    b_db = DiscreteBelief(pomdp, ordered_states(pomdp), b)
    render(pomdp, (b=b_db,))

    # Test error handling with invalid belief vector
    try
        b = zeros(length(pomdp) - 2)
        b[2] = 0.5
        b[3] = 0.5
        render(pomdp, (b=b,))
        @test false
    catch
        @test true
    end
end

# Center of each shape in the plot with the given color
function shape_centers(plt, color)
    shapes = [s for s in plt.series_list if s[:seriestype] == :shape && s[:fillcolor] == color]
    return [(sum(extrema(filter(!isnan, s[v]))) / 2 for v in (:x, :y)) |> Tuple for s in shapes]
end
# Text in the plot and the position of the text
plot_text(plt) = Dict((x, y) => t.str for (x, y, t) in plt[1][:annotations] if t.str != "")

@testset "rendering contents" begin
    # Columns are plotted on the x-axis and rows on the negative y-axis
    map_str = """
    xoxo
    ooxo
    xoxo
    """
    pomdp = TagPOMDP(; map_str=map_str)
    robot_color = RGBA(1.0, 0.627, 0.0, 1.0)
    target_color = RGBA(0.8, 0.1, 0.1, 1.0)
    in_cell(cell) = c -> all(abs.(c .- cell) .< 0.5)

    # Robot at row 2, column 1 and target at row 1, column 4
    plt = render(pomdp, (s=TagState(3, 2), a=3); pre_act_text="Next: ")
    @test count(in_cell((1, -2)), shape_centers(plt, robot_color)) == 3 # body and two sides
    @test length(shape_centers(plt, robot_color)) == 3
    @test count(in_cell((4, -1)), shape_centers(plt, target_color)) == 3
    @test length(shape_centers(plt, target_color)) == 3
    @test plot_text(plt) == Dict((2.5, -4.0) => "Next: a = South")

    # The action text matches the direction of the action
    for (a, name) in enumerate(("North", "East", "South", "West", "Tag"))
        @test plot_text(render(pomdp, (a=a,))) == Dict((2.5, -4.0) => "a = $name")
    end

    # Belief over the target, with the robot at a known position
    b = SparseCat([TagState(3, 2), TagState(3, 6)], [0.7, 0.3])
    plt = render(pomdp, (b=b,))
    @test plot_text(plt) == Dict((4, -1) => "0.7", (2, -3) => "0.3")
    @test all(in_cell((1, -2)), shape_centers(plt, robot_color))
    @test length(shape_centers(plt, robot_color)) == 3

    # Walls are black
    @test sort(shape_centers(plt, RGBA(0.0, 0.0, 0.0, 1.0))) ==
        [(1.0, -3.0), (1.0, -1.0), (3.0, -3.0), (3.0, -2.0), (3.0, -1.0)]

    # The robot and target are not drawn in the terminal state
    plt = render(pomdp, (s=TagState(0, 0), a=5))
    @test isempty(shape_centers(plt, robot_color))
    @test isempty(shape_centers(plt, target_color))
    @test plot_text(plt) == Dict((2.5, -4.0) => "a = Tag")

    # Maps with more rows than columns
    @test render(TagPOMDP(; map_str="o\no\no\no\no"), (s=TagState(1, 5), a=1)) isa Plots.Plot
end
