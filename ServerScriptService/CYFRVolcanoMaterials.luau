
local Config=require(
    game.ReplicatedStorage.CYFR
        .VolcanoMaterials.MaterialConfig
)

local Core={}

local rng=Random.new()

local function finite(n)

    return type(n)=="number"
        and n==n
        and n~=math.huge
        and n~=-math.huge
end

function Core.GetItem(id)

    if type(id)~="string" then
        return nil
    end

    return Config.ById[id]
        or Config.ByName[id]
end

function Core.GetWeights(luck)

    if not finite(luck) then
        luck=1
    end

    luck=math.clamp(luck,1,4)

    local weights={}
    local total=0

    for _,item in ipairs(Config.Items) do

        local weight=item.Weight

        if item.Rank>=3 then

            weight*=luck^(
                (item.Rank-2)/7
            )
        end

        table.insert(weights,weight)
        total+=weight
    end

    return weights,total
end

function Core.Roll(luck)

    local weights,total=Core.GetWeights(luck)

    local roll=rng:NextNumber(0,total)
    local cumulative=0

    for i,item in ipairs(Config.Items) do

        cumulative+=weights[i]

        if roll<cumulative then
            return table.clone(item)
        end
    end

    return table.clone(
        Config.Items[#Config.Items]
    )
end

function Core.GetChance(id,luck)

    local item=Core.GetItem(id)

    if not item then return 0 end

    local weights,total=Core.GetWeights(luck)

    for i,entry in ipairs(Config.Items) do

        if entry.Id==item.Id then
            return weights[i]/total
        end
    end

    return 0
end

function Core.GetItems()

    local result={}

    for _,item in ipairs(Config.Items) do
        table.insert(result,table.clone(item))
    end

    return result
end

function Core.GetValue(id,amount)

    local item=Core.GetItem(id)

    if not item
        or not finite(amount)
        or amount<1
        or amount%1~=0
        or amount>1000000 then

        return nil
    end

    return item.Price*amount
end

return Core

