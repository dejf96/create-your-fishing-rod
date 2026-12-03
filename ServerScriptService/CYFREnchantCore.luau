-- VOLCANOENCHANT300I2

-- ENCHANTCORE220A

local RS=game:GetService("ReplicatedStorage")

local Config=require(
    RS.CYFR.Enchantments.EnchantConfig
)

local Core={}

local rng=Random.new()

-- VALIDATION

function Core.Validate(enchant)

    if type(enchant)~="table" then
        return false
    end

    if type(enchant.Id)~="string" then
        return false
    end

    if not Config.Enchants[enchant.Id] then
        return false
    end

    local level=enchant.Level

    if type(level)~="number"
        or level~=level
        or level%1~=0
        or level<1
        or level>Config.MaxLevel then

        return false
    end

    return true
end

-- INITIALIZE ENCHANT DATA

function Core.Init(d)

    if type(d.rodEnchants)~="table" then
        d.rodEnchants={}
    end

    if type(d.enchantIndex)~="table" then
        d.enchantIndex={}
    end
end

-- RANDOM ENCHANT

function Core.Roll(world)

    local order = Config.GetOrder(world)


    local total=0

    for _,id in ipairs(order) do

        total+=Config.Enchants[id].Weight
    end

    local roll=rng:NextNumber(0,total)
    local current=0

    for _,id in ipairs(order) do

        current+=Config.Enchants[id].Weight

        if roll<current then

            return {
                Id=id,
                Level=1
            }
        end
    end

    return {
        Id=order[#order],
        Level=1
    }
end

-- ENCHANT NAME

function Core.GetName(enchant)

    if not Core.Validate(enchant) then
        return "Unenchanted"
    end

    return Config.Enchants[enchant.Id].Name
        .." "..Config.LevelNames[enchant.Level]
end

-- INDIVIDUAL BONUS

function Core.GetBonus(enchant,stat)

    if not Core.Validate(enchant) then
        return 0
    end

    local cfg=Config.Enchants[enchant.Id]

    return (cfg.Bonuses[stat] or 0)
        *enchant.Level
end

-- ROD INCOME MULTIPLIER

function Core.GetIncomeMultiplier(enchant)

    return 1+Core.GetBonus(
        enchant,"Income"
    )
end

-- GLOBAL PLAYER BONUSES

function Core.GetGlobalMultiplier(
    activeEnchants,stat
)

    local cap=Config.MaxGlobalBonus[stat]

    if not cap then return 1 end

    if type(activeEnchants)~="table" then
        return 1
    end

    local total=0

    for _,enchant in pairs(activeEnchants) do

        if not Config.VolcanoEnchants[enchant.Id] then
            total+=Core.GetBonus(enchant,stat)
        end

    end

    local volcanoBonus = 0

    for _,enchant in pairs(activeEnchants) do

        if Core.Validate(enchant)
            and Config.VolcanoEnchants[enchant.Id] then

            volcanoBonus += Core.GetBonus(
                enchant,stat
            )
        end
    end

    return 1+math.min(
        total+volcanoBonus,cap
    )

end

-- UPGRADE ENCHANT

function Core.Upgrade(enchant)

    if not Core.Validate(enchant) then

        return false,"Invalid enchant"
    end

    if enchant.Level>=Config.MaxLevel then

        return false,"Maximum level"
    end

    return true,{
        Id=enchant.Id,
        Level=enchant.Level+1
    }
end

-- COLLECTION

function Core.Discover(d,enchant)

    if not Core.Validate(enchant) then
        return false
    end

    Core.Init(d)

    local key=enchant.Id.."_"..enchant.Level

    d.enchantIndex[key]=true

    return true
end

function Core.GetDiscoveredCount(d)

    local count=0

    local index=d.enchantIndex or {}

    for _,id in ipairs(Config.Order) do

        for level=1,Config.MaxLevel do

            if index[id.."_"..level]==true then
                count+=1
            end
        end
    end

    return count
end

return Core

