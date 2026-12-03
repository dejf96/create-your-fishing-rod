-- VOLCANOENCHANT300I2

local Core=require(
    game.ServerScriptService.CYFREnchantCore
)

local Enchanting=require(
    game.ServerScriptService.CYFREnchanting
)

local Config=require(
    game.ReplicatedStorage.CYFR
        .Enchantments.UpgradeConfig
)

local Upgrade={}

local function finite(n)

    return type(n)=="number"
        and n==n
        and n~=math.huge
        and n~=-math.huge
end

function Upgrade.Apply(
    d,uid,recipes,currentWorld,expectedLevel
)

    if d.saveOK~=true then

        return false,"Data unavailable"
    end

    if type(d.rodEnchants)~="table"
        or type(d.bag)~="table" then

        return false,"Invalid enchant data"
    end

    local index,recipeId=
        Enchanting.FindRod(d,uid)

    if not index then

        return false,"Rod not found"
    end

    local recipe=recipes[recipeId]

    if not recipe then

        return false,"Invalid recipe"
    end

    if (recipe.world or 1)~=currentWorld then

        return false,"Visit the correct island"
    end

    local enchant=d.rodEnchants[uid]

    if not Core.Validate(enchant) then

        return false,"Enchant this rod first"
    end

    local shared=require(
        game.ReplicatedStorage.CYFR
            .Enchantments.EnchantConfig
    )

    local isVolcano =
        shared.VolcanoEnchants[enchant.Id]==true

    if isVolcano ~= ((recipe.world or 1)==3) then
        return false,"Reroll enchant on correct island"
    end

    if enchant.Level~=expectedLevel then


        return false,"Enchant level changed"
    end

    if enchant.Level>=5 then

        return false,"Maximum enchant level"
    end

    local cost=Config.GetCost(recipe,enchant)

    if not cost then

        return false,"Invalid upgrade cost"
    end

    if not finite(d.cash)
        or d.cash<cost.Cash then

        return false,"Not enough cash"
    end

    for name,amount in pairs(cost.Materials) do

        local owned=d.bag[name] or 0

        if not finite(owned)
            or owned<amount then

            return false,"Missing "..name
        end
    end

    local ok,result=Core.Upgrade(enchant)

    if not ok then
        return false,result
    end

    -- COMMIT WITHOUT YIELDING

    d.cash-=cost.Cash

    for name,amount in pairs(cost.Materials) do

        d.bag[name]-=amount
    end

    d.rodEnchants[uid]=result

    Core.Discover(d,result)

    return true,result
end

return Upgrade

