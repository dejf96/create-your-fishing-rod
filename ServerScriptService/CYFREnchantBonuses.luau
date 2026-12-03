
-- ENCHANTBONUSES220D

local Core=require(
    game.ServerScriptService.CYFREnchantCore
)

local Bonuses={}

function Bonuses.GetRodEnchant(d,index)

    if type(d.rods)~="table"
        or type(d.rodUIDs)~="table"
        or type(d.rodEnchants)~="table" then

        return nil
    end

    if not d.rods[index] then return nil end

    local uid=d.rodUIDs[index]

    if type(uid)~="string" then return nil end

    local enchant=d.rodEnchants[uid]

    if Core.Validate(enchant) then
        return enchant
    end

    return nil
end

-- INDIVIDUAL ROD INCOME

function Bonuses.Income(d,index,baseIncome)

    if type(baseIncome)~="number"
        or baseIncome~=baseIncome
        or baseIncome<0
        or baseIncome==math.huge then

        return 0
    end

    local enchant=Bonuses.GetRodEnchant(
        d,index
    )

    return baseIncome
        *Core.GetIncomeMultiplier(enchant)
end

-- ACTIVE BASE ENCHANTMENTS

function Bonuses.Global(d,stat,hasBase)

    if not hasBase then return 1 end

    if type(d.rods)~="table" then
        return 1
    end

    local active={}
    local seen={}

    for index in ipairs(d.rods) do

        local enchant=Bonuses.GetRodEnchant(
            d,index
        )

        local uid=(d.rodUIDs or {})[index]

        if enchant and not seen[uid] then

            seen[uid]=true

            table.insert(active,enchant)
        end
    end

    return Core.GetGlobalMultiplier(
        active,stat
    )
end

return Bonuses

