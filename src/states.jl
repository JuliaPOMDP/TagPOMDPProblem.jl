POMDPs.states(pomdp::TagPOMDP) = pomdp

function Base.iterate(pomdp::TagPOMDP, ii::Int=1)
    if ii > length(pomdp)
        return nothing
    end
    s = state_from_index(pomdp, ii)
    return (s, ii + 1)
end

"""
    state_from_index(pomdp::TagPOMDP, si::Int)

Return the state corresponding to the given index.
"""
function state_from_index(pomdp::TagPOMDP, si::Int)
    @assert si <= length(pomdp) "Index out of bounds"
    @assert si > 0 "Index out of bounds"
    if si == length(pomdp)
        return TagState(0, 0)
    end
    n = num_grid_pos(pomdp)
    r_pos, t_pos = Tuple(CartesianIndices((n, n))[si])
    return TagState(r_pos, t_pos)
end

function POMDPs.stateindex(pomdp::TagPOMDP, s::TagState)
    if isterminal(pomdp, s)
        return length(pomdp)
    end
    n = num_grid_pos(pomdp)
    @assert s.r_pos > 0 && s.r_pos <= n "Invalid robot position"
    @assert s.t_pos > 0 && s.t_pos <= n "Invalid target position"

    si = LinearIndices((n, n))[s.r_pos, s.t_pos]
    return si
end

# Uniform over the entire state space except the terminal state
function POMDPs.initialstate(pomdp::TagPOMDP)
    num_states = length(pomdp) - 1
    init_states = [state_from_index(pomdp, si) for si in 1:num_states]
    return SparseCat(init_states, fill(1 / num_states, num_states))
end
