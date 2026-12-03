
local RS=game:GetService("ReplicatedStorage")
local HTTP=game:GetService("HttpService")

local Config=require(
    RS.CYFR.VolcanoRods.RodConfig
)

local Core={}

Core.MaxRods=100

local function finite(n)

    return type(n)=="number"
        and n==n
        and n~=math.huge
        and n~=-math.huge
end

function Core.GetRecipe(id)

    if type(id)~="string" then
        return nil
    end

    return Config.Rods[id]
        or Config.ByName[id]
end

function Core.GetIncome(id)

    local recipe=Core.GetRecipe(id)

    return recipe and recipe.Income or 0
end

function Core.CanCraft(d,id,currentWorld)

    if type(d)~="table"
        or d.saveOK~=true then

        return false,"Data unavailable"
    end

    if currentWorld~=3 then

        return false,"Travel to Volcano Island"
    end

    local recipe=Core.GetRecipe(id)

    if not recipe then

        return false,"Invalid recipe"
    end

    if type(d.bag)~="table"
        or type(d.rods)~="table"
        or type(d.rodUIDs)~="table" then

        return false,"Invalid inventory"
    end

    if #d.rods>=Core.MaxRods then

        return false,"Rod inventory full"
    end

    if #d.rodUIDs~=#d.rods then

        return false,"Rod UID mismatch"
    end

    for index=1,#d.rods do

        if type(d.rods[index])~="string"
            and type(d.rods[index])~="number" then

            return false,"Invalid rod inventory"
        end

        if type(d.rodUIDs[index])~="string"
            or d.rodUIDs[index]=="" then

            return false,"Invalid rod UID"
        end
    end

    for name,amount in pairs(recipe.Cost) do

        local owned=d.bag[name] or 0

        if not finite(owned)
            or owned<0
            or owned%1~=0
            or owned<amount then

            return false,"Missing "..name
        end
    end

    return true,recipe
end

function Core.Craft(d,id,currentWorld)

    local ok,recipe=Core.CanCraft(
        d,id,currentWorld
    )

    if not ok then
        return false,recipe
    end

    -- Generate UID before modifying inventory

    local uid=HTTP:GenerateGUID(false)

    for _,existing in ipairs(d.rodUIDs) do

        if existing==uid then

            return false,"Duplicate UID"
        end
    end

    -- No yielding during inventory commit

    for name,amount in pairs(recipe.Cost) do

        d.bag[name]-=amount
    end

    table.insert(d.rods,recipe.Id)
    table.insert(d.rodUIDs,uid)

    return true,{

        Id=recipe.Id,
        UID=uid,
        Name=recipe.Name,
        Income=recipe.Income,
        Rarity=recipe.Rarity
    }
end

function Core.GetTotalIncome(rods)

    if type(rods)~="table" then
        return 0
    end

    local income=0

    for _,id in ipairs(rods) do

        income+=Core.GetIncome(id)
    end

    return math.min(income,9e15)
end

return Core

