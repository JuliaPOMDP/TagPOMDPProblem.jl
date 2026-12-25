"""
    TagState

Represents the state in a TagPOMDP problem.

# Fields
- `r_pos::Int`: vertex of graph representing the position of the robot
- `t_pos::Int`: vertex of graph representing the position of the target
"""
struct TagState
    r_pos::Int
    t_pos::Int
end

const TRANSITION_OPTIONS = (:orig, :modified)

"""
    TagPOMDP <: POMDP{TagState, Int, Int}

POMDP type for the Tag POMDP.

# Fields
- `graph::SimpleDiGraph{Int}`: graph of the open cells in the map. Each open cell is a node and
    edges connect neighboring open cells
- `node_mapping::Matrix{Int}`: node number for each (row, column) position in the map, 0 for walls
- `node_pos::Vector{Tuple{Int, Int}}`: (row, column) position in the map for each node
- `next_pos::Matrix{Int}`: node reached by taking action `a` from node `v`, indexed as `[a, v]`
- `dist_matrix::Matrix{Float64}`: distance between each pair of nodes, `Inf` if not connected
- `tag_reward::Float64`: reward for the agent tagging the opponent
- `tag_penalty::Float64`: reward for the agent using the tag action and not being in the same grid cell as the opponent
- `step_penalty::Float64`: reward for each movement action (negative = penalty)
- `discount_factor::Float64`: discount factor
- `move_away_probability::Float64`: probability associated with the opponent srategy. This probability is the chance it moves away versus stays in place.
- `transition_option::Symbol`: option for the transition function
"""
struct TagPOMDP <: POMDP{TagState, Int, Int}
    graph::SimpleDiGraph{Int}
    node_mapping::Matrix{Int}
    node_pos::Vector{Tuple{Int, Int}}
    next_pos::Matrix{Int}
    dist_matrix::Matrix{Float64}
    tag_reward::Float64
    tag_penalty::Float64
    step_penalty::Float64
    discount_factor::Float64
    move_away_probability::Float64
    transition_option::Symbol
end

"""
    TagPOMDP(; kwargs...)

Returns a `TagPOMDP <: POMDP{TagState, Int, Int}`.
Default values are from the original paper:
Pineau, Joelle et al. “Point-based value iteration: An anytime algorithm for POMDPs.” IJCAI (2003).

The main difference in this implementation is the use of only 1 terminal state
and an opponent transition function that aims to keep the probability of moving away to the
specified value if there is a valid action (versus allowing the action and thus increasing
the probability of remaining in place). To use the transition function from the original
implementation, pass `transition_option=:orig`.

# Keywords
- `map_str::String`: String representing the map, 'x' for walls, 'o' for open space.
    Default is the standard map from the original paper.\n
    Default: \"\"\"
    xxxxxoooxx\n
    xxxxxoooxx\n
    xxxxxoooxx\n
    oooooooooo\n
    oooooooooo\"\"\"
- `tag_reward::Real`: Reward for the agent tagging the opponent, default = +10.0
- `tag_penalty::Real`: Reward for the agent using the tag action and not being in the same grid cell as the opponent, default = -10.0
- `step_penalty::Real`: Reward for each movement action, default = -1.0
- `discount_factor::Real`: Discount factor between 0 and 1, default = 0.95
- `move_away_probability::Real`: Probability associated with the opponent srategy. This probability is the chance it moves away, default = 0.8
- `transition_option::Symbol`: Option for the transition function. Options are `:orig` and `:modified`. Default is `:modified`.
"""
function TagPOMDP(;
    map_str::String = """xxxxxoooxx
                         xxxxxoooxx
                         xxxxxoooxx
                         oooooooooo
                         oooooooooo
                         """,
    tag_reward::Real = 10.0,
    tag_penalty::Real = -10.0,
    step_penalty::Real = -1.0,
    discount_factor::Real = 0.95,
    move_away_probability::Real = 0.8,
    transition_option::Symbol = :modified,
)
    if !(0 <= discount_factor <= 1)
        throw(ArgumentError("`discount_factor` must be between 0 and 1, got $discount_factor"))
    end
    if !(0 <= move_away_probability <= 1)
        throw(ArgumentError("`move_away_probability` must be between 0 and 1, got $move_away_probability"))
    end
    if transition_option ∉ TRANSITION_OPTIONS
        throw(ArgumentError("`transition_option` must be one of $TRANSITION_OPTIONS, got :$transition_option"))
    end

    # Remove whitespace from map_str but leave line breaks and check for valid characters
    map_str = replace(map_str, r"[ \t]+" => "")
    if !all(c -> c ∈ ('x', 'o', '\n'), map_str)
        throw(ArgumentError("Invalid character in map_str. Only 'x', 'o', and '\\n' are allowed."))
    end

    node_mapping, node_pos = parse_map(map_str)
    next_pos = create_next_pos(node_mapping, node_pos)
    graph = create_graph(next_pos)
    dist_matrix = create_dist_matrix(graph)

    return TagPOMDP(
        graph, node_mapping, node_pos, next_pos, dist_matrix, tag_reward, tag_penalty, step_penalty,
        discount_factor, move_away_probability, transition_option
    )
end

"""
    parse_map(map_str::String)

Parse a string representing the map. 'x' for walls, 'o' for open space. Open cells are
numbered from left to right, top to bottom.

Returns
- `node_mapping::Matrix{Int}`: node number for each (row, column) position, 0 for walls
- `node_pos::Vector{Tuple{Int, Int}}`: (row, column) position for each node

# Example map_str for the original TagPOMDP (the one in the original paper)
xxxxxoooxx\n
xxxxxoooxx\n
xxxxxoooxx\n
oooooooooo\n
oooooooooo\n
"""
function parse_map(map_str::String)
    lines = split(map_str, '\n')
    if lines[end] == ""
        pop!(lines)
    end

    if !all(length(line) == length(lines[1]) for line in lines)
        throw(ArgumentError("Map is not rectangular"))
    end
    if !any(contains('o'), lines)
        throw(ArgumentError("Map must have at least one open space ('o')"))
    end

    node_mapping = zeros(Int, length(lines), length(lines[1]))
    node_pos = Tuple{Int, Int}[]
    for (i, line) in enumerate(lines)
        for (j, char) in enumerate(line)
            if char == 'o'
                push!(node_pos, (i, j))
                node_mapping[i, j] = length(node_pos)
            end
        end
    end
    return node_mapping, node_pos
end

"""
    create_next_pos(node_mapping::Matrix{Int}, node_pos::Vector{Tuple{Int, Int}})

Returns a matrix with the node reached by taking action `a` from node `v`, indexed as
`[a, v]`. The node does not change if the action results in hitting a wall or for the tag
action.
"""
function create_next_pos(node_mapping::Matrix{Int}, node_pos::Vector{Tuple{Int, Int}})
    next_pos = Matrix{Int}(undef, length(ACTION_DIRS), length(node_pos))
    for (v, pos) in enumerate(node_pos)
        for (a, dir) in enumerate(ACTION_DIRS)
            v′ = get(node_mapping, pos .+ dir, 0)
            next_pos[a, v] = v′ == 0 ? v : v′
        end
    end
    return next_pos
end

"""
    create_graph(next_pos::Matrix{Int})

Returns a `SimpleDiGraph` with an edge between each pair of neighboring open cells.
"""
function create_graph(next_pos::Matrix{Int})
    graph = SimpleDiGraph(size(next_pos, 2))
    for v in axes(next_pos, 2), a in axes(next_pos, 1)
        if next_pos[a, v] != v
            add_edge!(graph, v, next_pos[a, v])
        end
    end
    return graph
end

"""
    create_dist_matrix(graph::SimpleDiGraph{Int})

Returns a matrix with the number of moves between each pair of nodes. The distance is `Inf` if
the nodes are not connected.
"""
function create_dist_matrix(graph::SimpleDiGraph{Int})
    dist_matrix = Matrix{Float64}(undef, nv(graph), nv(graph))
    for v in vertices(graph)
        for (u, dist) in enumerate(gdistances(graph, v))
            dist_matrix[u, v] = dist == typemax(dist) ? Inf : dist
        end
    end
    return dist_matrix
end

"""
    create_map_str(pomdp::TagPOMDP)

Returns a string representing the map. 'x' for walls, 'o' for open space.
"""
function create_map_str(pomdp::TagPOMDP)
    return join((join(v == 0 ? 'x' : 'o' for v in row) for row in eachrow(pomdp.node_mapping)), '\n')
end

"""
    num_grid_pos(pomdp::TagPOMDP)

Returns the number of open cells in the map.
"""
num_grid_pos(pomdp::TagPOMDP) = length(pomdp.node_pos)

POMDPs.isterminal(pomdp::TagPOMDP, s::TagState) = s.r_pos == 0 && s.t_pos == 0
POMDPs.discount(pomdp::TagPOMDP) = pomdp.discount_factor

function Base.show(io::IO, pomdp::TagPOMDP)
    println(io, "TagPOMDPProblem")
    println(io, "\tgraph: ", typeof(pomdp.graph), ", $(nv(pomdp.graph)) nodes, $(ne(pomdp.graph)) edges")
    println(io, "\tdist_matrix: ", typeof(pomdp.dist_matrix), size(pomdp.dist_matrix))
    for name in (
        :tag_reward, :tag_penalty, :step_penalty, :discount_factor, :move_away_probability,
        :transition_option
    )
        println(io, "\t", name, ": ", getfield(pomdp, name))
    end

    # Print the map as a string
    print(io, "\tmap:\n")
    for line in split(create_map_str(pomdp), '\n')
        print(io, "\t\t", line, "\n")
    end
end
