
local C = require(
    game.ReplicatedStorage.CYFR
        .VolcanoTreasures.TreasureConfig
)

local Core = {}
local rng = Random.new()

local function safeLuck(luck)

    if type(luck) ~= "number"
        or luck ~= luck then

        return 1
    end

    return math.clamp(luck,1,8)
end

local function roll(order,entries)

    local total = 0

    for _,id in ipairs(order) do
        total += entries[id].Weight
    end

    local value = rng:NextNumber(0,total)

    for _,id in ipairs(order) do

        value -= entries[id].Weight

        if value < 0 then
            return id
        end
    end

    return order[#order]
end

function Core.GetChest(id)

    return C.Chests[id]
end

function Core.GetKey(id)

    return C.Keys[id]
end

function Core.RollChest()

    return roll(C.Order,C.Chests)
end

function Core.RollKey()

    return roll(C.KeyOrder,C.Keys)
end

function Core.GetChestChance(luck)

    return math.min(
        C.MaxChestChance,
        C.BaseChestChance * safeLuck(luck)
    )
end

function Core.GetKeyChance(luck)

    return math.min(
        C.MaxKeyChance,
        C.BaseKeyChance * safeLuck(luck)
    )
end

function Core.TryChestDrop(world,luck)

    if world ~= 3 then return nil end

    if rng:NextNumber() < Core.GetChestChance(luck) then

        return Core.RollChest()
    end
end

function Core.TryKeyDrop(world,luck)

    if world ~= 3 then return nil end

    if rng:NextNumber() < Core.GetKeyChance(luck) then

        return Core.RollKey()
    end
end

function Core.RollCash(id)

    local chest = C.Chests[id]

    if not chest then return nil end

    return rng:NextInteger(
        chest.MinCash,chest.MaxCash
    )
end

function Core.RollMaterials(id)

    local chest = C.Chests[id]

    if not chest then return nil end

    return rng:NextInteger(
        chest.MinMaterials,
        chest.MaxMaterials
    ),chest.MaxRank
end

function Core.GetRequiredKey(id)

    local chest = C.Chests[id]

    return chest and chest.Key
end

return Core

