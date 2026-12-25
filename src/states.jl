POMDPs.states(pomdp::TagPOMDP) = pomdp

# The problem is its own state space. These functions implement the Julia iteration and
# indexing interfaces for it.
Base.length(pomdp::TagPOMDP) = num_grid_pos(pomdp) ^ 2 + 1
Base.eltype(::Type{TagPOMDP}) = TagState
Base.firstindex(::TagPOMDP) = 1
Base.lastindex(pomdp::TagPOMDP) = length(pomdp)

function Base.iterate(pomdp::TagPOMDP, ii::Int=1)
    if ii > length(pomdp)
        return nothing
    end
    return (pomdp[ii], ii + 1)
end

"""
    getindex(pomdp::TagPOMDP, si::Int)
    getindex(pomdp::TagPOMDP, si_range::AbstractRange{<:Integer})

Return the state, or a vector of states, corresponding to the given index or range of indices.
The last state is the terminal state.
"""
function Base.getindex(pomdp::TagPOMDP, si::Int)
    if !(1 <= si <= length(pomdp))
        throw(BoundsError(pomdp, si))
    end
    if si == length(pomdp)
        return TagState(0, 0)
    end
    n = num_grid_pos(pomdp)
    r_pos, t_pos = Tuple(CartesianIndices((n, n))[si])
    return TagState(r_pos, t_pos)
end
function Base.getindex(pomdp::TagPOMDP, si_range::AbstractRange{<:Integer})
    return TagState[pomdp[Int(si)] for si in si_range]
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
    return SparseCat(pomdp[1:num_states], fill(1 / num_states, num_states))
end
