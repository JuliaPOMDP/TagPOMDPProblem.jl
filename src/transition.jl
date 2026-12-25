"""
    POMDPs.transition(pomdp::TagPOMDP, s::TagState, a::Int)

Transition function for the TagPOMDP.
"""
function POMDPs.transition(pomdp::TagPOMDP, s::TagState, a::Int)
    if isterminal(pomdp, s)
        return Deterministic(TagState(0, 0))
    end

    if pomdp.transition_option == :orig
        return orig_transition(pomdp, s, a)
    elseif pomdp.transition_option == :modified
        return modified_transition(pomdp, s, a)
    else
        return error("Invalid transition option. $(pomdp.transition_option) is not implemented.")
    end
end

"""
    modified_transition(pomdp::TagPOMDP, s::TagState, a::Int)

Modified transition function for the TagPOMDP. This transition is similar to the original
paper but differs with how it redistributes the probabilities of actions where the
opponent would hit a wall and stay in place. The original implementation redistributed
those probabilities to the stay in place state. This implementation keeps the
probability of moving away from the agent at the defined threshold if there is a valid
movement option (away and not into a wall). The movement of the agent is deterministic
in the direction of the action.
"""
function modified_transition(pomdp::TagPOMDP, s::TagState, a::Int)
    # Check if tagged first. If so, move to the terminal state
    if a == ACTIONS_DICT[:tag]
        if s.r_pos == s.t_pos
            return Deterministic(TagState(0, 0))
        end
    end

    # Robot position is deterministic
    r_pos′ = move_direction(pomdp, s.r_pos, a)

    # Find nodes that are within one step of the target from the graph
    target_neighbors = neighbors(pomdp.mg, s.t_pos)

    # Distance from the target neighbors to the robot position on the graph
    target_neigh_to_robot_dist = pomdp.dist_matrix[s.r_pos, target_neighbors]
    current_dist = pomdp.dist_matrix[s.r_pos, s.t_pos]

    # `init` handles a target in an isolated cell (no neighbors)
    max_dist = maximum(target_neigh_to_robot_dist; init=current_dist)
    t_move_pos_options = target_neighbors[target_neigh_to_robot_dist .>= max_dist]

    # If there are no valid moves, stay in place
    if length(t_move_pos_options) == 0
        return Deterministic(TagState(r_pos′, s.t_pos))
    end

    # Create the transition probability array
    t_probs = ones(length(t_move_pos_options) + 1)
    t_probs[1:end-1] .= pomdp.move_away_probability / length(t_move_pos_options)

    # Add the stay in place probability
    push!(t_move_pos_options, s.t_pos)
    t_probs[end] = 1.0 - pomdp.move_away_probability

    new_states = Vector{TagState}(undef, length(t_move_pos_options))
    for (ii, t_pos′) in enumerate(t_move_pos_options)
        new_states[ii] = TagState(r_pos′, t_pos′)
    end
    return SparseCat(new_states, t_probs)
end

"""
    orig_transition(pomdp::TagPOMDP, s::TagState, a::Int)

Alternative transition function for the TagPOMDP. This transition mimics the original paper.
The move away probability is split equally between the north/south and east/west pairs. A
direction is "away" based only on the map coordinates of the robot and the target (walls are
ignored). If the robot and target are aligned along an axis, both directions of that axis are
"away" and they split that axis' probability. If moving away would hit a wall, the target
stays in place, thus increasing the probability of staying in place.

Graph distances are intentionally not used, as they differ from the original rule on maps
with obstacles.
"""
function orig_transition(pomdp::TagPOMDP, s::TagState, a::Int)
    # Check if tagged first. If so, move to the terminal state
    if a == ACTIONS_DICT[:tag]
        if s.r_pos == s.t_pos
            return Deterministic(TagState(0, 0))
        end
    end

    # Robot position is deterministic
    r_pos′ = move_direction(pomdp, s.r_pos, a)

    node_pos_mapping = get_prop(pomdp.mg, :node_pos_mapping)
    r_row, r_col = node_pos_mapping[s.r_pos]
    t_row, t_col = node_pos_mapping[s.t_pos]

    # Directions for each axis and if moving in that direction is away from the robot
    ns_dirs = ((:north, r_row >= t_row), (:south, r_row <= t_row))
    ew_dirs = ((:west, r_col >= t_col), (:east, r_col <= t_col))

    new_states = TagState[]
    t_probs = Float64[]
    for dirs in (ns_dirs, ew_dirs)
        dir_prob = pomdp.move_away_probability / 2 / count(last, dirs)
        for (dir, is_away) in dirs
            is_away || continue
            t_pos′ = move_direction(pomdp, s.t_pos, ACTIONS_DICT[dir])
            # Hit a wall, so the probability is allocated to staying in place
            t_pos′ == s.t_pos && continue
            push!(new_states, TagState(r_pos′, t_pos′))
            push!(t_probs, dir_prob)
        end
    end

    # If there are no valid moves, stay in place
    if isempty(new_states)
        return Deterministic(TagState(r_pos′, s.t_pos))
    end

    # Add the stay in place probability
    stay_prob = 1.0 - sum(t_probs)
    push!(new_states, TagState(r_pos′, s.t_pos))
    push!(t_probs, stay_prob)

    return SparseCat(new_states, t_probs)
end

"""
    move_direction(pomdp::TagPOMDP, v::Int, a::Int)

Move the robot in the direction of the action. Finds the neighbors of the current node
and checks if the action is valid (edge with corresponding action exists). If so, returns
the node index of the valid action.
"""
function move_direction(pomdp::TagPOMDP, v::Int, a::Int)
    neighs = neighbors(pomdp.mg, v)
    for n_i in neighs
        if ACTIONS_DICT[get_prop(pomdp.mg, v, n_i, :action)] == a
            return n_i
        end
    end
    return v
end
