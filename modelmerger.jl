using Markovify, JLD2, JSON

function combine_but_good(chain, others...)
    return Model(
        chain.order,
        mergewith(
            (x, y...) -> mergewith(+, x, y...),
            chain.nodes,
            map(ch -> ch.nodes, others)...
        )
    )
end

function remove_symbols(s::Union{String,Symbol})::String
    s == :begin && return "\02"
    s == :end && return "\03"
    s
end

function clean_model(model)::Dict{String,Dict{String,Int}}
    Dict(remove_symbols(k[1]) => Dict((remove_symbols(str), n) for (str, n) in v) for (k, v) in model)
end

models = Vector(undef, 15)
for i in 1:15
    models[i] = load("models/model$i.jld2")["model"]
end

n = 16
while n > 1
    global n = n÷2
    things = Vector(undef, n)
    println(n)
    for i in 1:n
        # special funny hardcoded case
        if i == 8
            things[8] = models[15]
            continue
        end
        things[i] = combine_but_good(models[2i-1], models[2i])
    end
    global models = things
end

model = models[1]
# second pass to ensure no exceptions are thrown
@time (
    for (k, v) in model.nodes
        if length(v) == 0
            v[:end] = 1
        end
    end
)

model = clean_model(model.nodes)
write("models/bigmodel.json", json(model))
