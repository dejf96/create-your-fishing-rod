
local C = require(
    game.ReplicatedStorage.CYFR
        .VolcanoEnchantments.EnchantConfig
)

local Core = {}
local rng = Random.new()

function Core.GetEnchant(id)

    if type(id) ~= "string" then
        return nil
    end

    return C.Enchants[id]
end

function Core.Validate(enchant)

    if type(enchant) ~= "table" then
        return false
    end

    if not Core.GetEnchant(enchant.Id) then
        return false
    end

    local level = enchant.Level

    return type(level) == "number"
        and level >= 1
        and level <= C.MaxLevel
        and level % 1 == 0
end

function Core.Roll()

    local total = 0

    for _,id in ipairs(C.Order) do
        total += C.Enchants[id].Weight
    end

    local roll = rng:NextNumber(0,total)

    for _,id in ipairs(C.Order) do

        roll -= C.Enchants[id].Weight

        if roll < 0 then

            return {
                Id = id,
                Level = 1
            }
        end
    end

    return {
        Id = C.Order[#C.Order],
        Level = 1
    }
end

function Core.GetChance(id)

    local cfg = Core.GetEnchant(id)

    if not cfg then
        return 0
    end

    local total = 0

    for _,key in ipairs(C.Order) do
        total += C.Enchants[key].Weight
    end

    return cfg.Weight / total
end

function Core.GetBonus(enchant,stat)

    if not Core.Validate(enchant) then
        return 0
    end

    local cfg = C.Enchants[enchant.Id]

    return (cfg.Bonuses[stat] or 0)
        * enchant.Level
end

function Core.GetIncomeMultiplier(enchant)

    return 1 + Core.GetBonus(
        enchant,"Income"
    )
end

function Core.GetGlobalMultiplier(enchants,stat)

    local limit = C.MaxGlobalBonus[stat]

    if not limit then
        return 1
    end

    if type(enchants) ~= "table" then
        return 1
    end

    local bonus = 0

    for _,enchant in pairs(enchants) do

        bonus += Core.GetBonus(
            enchant,stat
        )
    end

    return math.min(1 + bonus,limit)
end

function Core.GetUpgradePrice(enchant)

    if not Core.Validate(enchant) then
        return nil
    end

    return C.UpgradePrices[enchant.Level]
end

function Core.Upgrade(enchant)

    if not Core.Validate(enchant) then
        return nil,"Invalid enchant"
    end

    if enchant.Level >= C.MaxLevel then
        return nil,"Max level"
    end

    return {
        Id = enchant.Id,
        Level = enchant.Level + 1
    }
end

function Core.GetName(enchant)

    if not Core.Validate(enchant) then
        return "None"
    end

    return string.format(
        "%s Lv.%d",
        C.Enchants[enchant.Id].Name,
        enchant.Level
    )
end

return Core

