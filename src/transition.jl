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
    if a == TAG
        if s.r_pos == s.t_pos
            return Deterministic(TagState(0, 0))
        end
    end

    # Robot position is deterministic
    r_pos′ = move_direction(pomdp, s.r_pos, a)

    # Positions within one step of the target
    target_neighbors = outneighbors(pomdp.graph, s.t_pos)

    # Largest distance from the robot the target can achieve by moving or staying in place
    # and the number of moves that achieve it
    max_dist = pomdp.dist_matrix[s.t_pos, s.r_pos]
    num_moves = 0
    for t_pos′ in target_neighbors
        dist = pomdp.dist_matrix[t_pos′, s.r_pos]
        if dist > max_dist
            max_dist = dist
            num_moves = 1
        elseif dist == max_dist
            num_moves += 1
        end
    end

    # If there are no valid moves, stay in place
    if num_moves == 0
        return Deterministic(TagState(r_pos′, s.t_pos))
    end

    # Split the move away probability equally between the valid moves
    new_states = Vector{TagState}(undef, num_moves + 1)
    t_probs = fill(pomdp.move_away_probability / num_moves, num_moves + 1)
    ii = 0
    for t_pos′ in target_neighbors
        if pomdp.dist_matrix[t_pos′, s.r_pos] == max_dist
            ii += 1
            new_states[ii] = TagState(r_pos′, t_pos′)
        end
    end

    # Add the stay in place probability
    new_states[end] = TagState(r_pos′, s.t_pos)
    t_probs[end] = 1.0 - pomdp.move_away_probability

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
    if a == TAG
        if s.r_pos == s.t_pos
            return Deterministic(TagState(0, 0))
        end
    end

    # Robot position is deterministic
    r_pos′ = move_direction(pomdp, s.r_pos, a)

    r_row, r_col = pomdp.node_pos[s.r_pos]
    t_row, t_col = pomdp.node_pos[s.t_pos]

    # Directions for each axis and if moving in that direction is away from the robot
    ns_dirs = ((NORTH, r_row >= t_row), (SOUTH, r_row <= t_row))
    ew_dirs = ((WEST, r_col >= t_col), (EAST, r_col <= t_col))

    new_states = TagState[]
    t_probs = Float64[]
    for dirs in (ns_dirs, ew_dirs)
        dir_prob = pomdp.move_away_probability / 2 / count(last, dirs)
        for (dir, is_away) in dirs
            is_away || continue
            t_pos′ = move_direction(pomdp, s.t_pos, dir)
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

Returns the node reached by taking action `a` from node `v`. If the action results in hitting a
wall, the node does not change.
"""
move_direction(pomdp::TagPOMDP, v::Int, a::Int) = pomdp.next_pos[a, v]
