using CSV, DataFrames, Markovify, Markovify.Tokenizer, JLD2, Counters

struct Email
    message_id
    date
    from
    to
    subject::String
    body::String
    isreply::Bool
end

function parse_email(message::String)
    thing = split(message, "\n\n", limit=2)
    metadata = thing[1]
    rest = thing[2]

    message_id = ""
    date = ""
    from = ""
    to = ""
    subject = ""
    isreply = false
    for line in split(metadata, '\n')
        line = split(line, ": ", limit=2)
        if line[1] == "Message-ID"
            message_id = line[2]
        elseif line[1] == "Date"
            date = line[2]
        elseif line[1] == "From"
            from = line[2]
        elseif line[1] == "To"
            to = line[2]
        elseif line[1] == "Subject"
            subject = line[2]
        elseif line[1] == "In-Reply-To"
            isreply = true
        end
    end

    Email(message_id, date, from, to, subject, rest, isreply)
end

function filter_messages(emails::Vector{Email})
    filters = ["--- forwarded by", "--original message--", "enron"]
    filter(email -> filters
                    .|> (filter -> contains(lowercase(email.body), filter)) |> any |> !, emails) |> filter(email -> !email.isreply)
end

"""
Break text up into string tokens. Tokens are:
- words
- newlines
- punctuation (. , ! ? ;)
- email addresses
- links
- n digit numbers
"""
function awesome_tokenizer(text::String)::Vector{Vector{String}}
    email = r"\S*@\S*\.\S*"
    link = r"(https?:\/\/\S*|www\.\S*|\S*\.com)"
    punctuation = r"^[\w\d]+[\.,!\?;:]+$"
    # TODO: allow ' and redo everything 😭
    misc_chars = r"([^\s\d\w\.\?,:;!@\/]|\t)"
    text = replace(text, email => " !email! ")
    text = replace(text, "\n" => " \n ", link => " !link! ",
        misc_chars => "")
    tokens = String[]
    for token in split(text, " ", keepempty=false)
        punctuations = String[]
        while occursin(punctuation, token)
            push!(punctuations, token[end:end])
            token = token[1:end-1]
        end
        reverse!(punctuations)
        if length(token) > 2 && token[1] == '?'
            push!(tokens, "?$(length(token) - 2)?")
            continue
        end
        push!(tokens, replace(token, r"\d+" => x->"?$(length(x))?"))
        push!(tokens, punctuations...)
    end
    [tokens]
end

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

function create_tokenset(bodies::Vector{String})
    freq = bodies .|> awesome_tokenizer .|> (x -> x[1]) .|> counter |> sum
    tokenset = Set(k for (k, v) in filter(p->p[2]>=40, freq.data))
    @save "models/tokenset.jld2" tokenset
end

section = parse(Int, ARGS[1]) - 1
bodies = (CSV.read("emails.csv", DataFrame)[:, 2] 
    .|> parse_email 
    |> filter_messages
    .|> (email -> email.body)
    |> (x -> x[(1+15000section):(15000(section + 1))]))

tokenset = load("models/tokenset.jld2")["tokenset"]

@time model = (bodies
               .|> awesome_tokenizer
               .|> (x -> Model(x, order=1))
               |> x -> combine_but_good(x...))

# cleaning out infrequent tokens
@time (
    for (k, v) in model.nodes
        if !(k[1] in tokenset) && (k[1] != :begin)
            delete!(model.nodes, k)
            continue
        end

        for (k2, v2) in v
            if !(k2 in tokenset) && (k2 != :end)
                delete!(v, k2)
            end
        end
    end
)

@save "models/model$(section+1).jld2" model

# second pass to ensure no exceptions are thrown
# NOTE: Comment this out when creating the models, only apply to final
#       merged model
# @time (
#     for (k, v) in model.nodes
#         if length(v) == 0
#             v[:end] = 1
#         end
#     end
# )
