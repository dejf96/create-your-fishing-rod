
local C = require(
    game.ReplicatedStorage.CYFR
        .VolcanoPets.PetConfig
)

local Core = {}
local rng = Random.new()

local function weighted(weights)

    local total = 0

    for _,w in ipairs(weights) do
        total += w
    end

    local roll = rng:NextNumber(0,total)

    for i,w in ipairs(weights) do

        roll -= w

        if roll<0 then
            return i
        end
    end

    return #weights
end

function Core.GetPet(id)

    if type(id)~="string" then
        return nil
    end

    return C.Pets[id]
end

function Core.GetEgg(id)

    if type(id)~="string" then
        return nil
    end

    return C.Eggs[id]
end

function Core.Roll(id)

    local egg = Core.GetEgg(id)

    if not egg then
        return nil,"Invalid egg"
    end

    local pet = C.Pets[
        egg.Pets[weighted(egg.Weights)]
    ]

    local variant = C.VariantOrder[
        weighted(C.VariantWeights)
    ]

    return {
        Id=pet.Id,
        Name=pet.Name,
        Rarity=pet.Rarity,
        Variant=variant,
        Bonus=pet.Bonus,
        Power=pet.Power*C.Variants[variant]
    }
end

function Core.GetChance(eggId,petId)

    local egg = Core.GetEgg(eggId)

    if not egg then
        return 0
    end

    local total = 0
    local weight = 0

    for i,id in ipairs(egg.Pets) do

        total += egg.Weights[i]

        if id==petId then
            weight = egg.Weights[i]
        end
    end

    return weight/total
end

function Core.GetPower(id,variant)

    local pet = Core.GetPet(id)
    local mult = C.Variants[variant]

    if not pet or not mult then
        return 0
    end

    return pet.Power*mult
end

return Core

