local RS = game:GetService("ReplicatedStorage")

local C = require(
    RS.CYFR.VolcanoIndex.RodIndexConfig
)

local Core = {}

function Core.Init(d)

    local old = d.volcanoRodIndex
    local clean = {}

    if type(old) == "table" then

        for id,value in pairs(old) do

            if C.Items[id] and value == true then
                clean[id] = true
            end
        end
    end

    d.volcanoRodIndex = clean
end

function Core.Discover(d,nameOrId)

    if type(d) ~= "table"
        or d.saveOK ~= true
        or type(nameOrId) ~= "string" then

        return false
    end

    local id = C.ByName[nameOrId]

    if not id and C.Items[nameOrId] then
        id = nameOrId
    end

    if not id then
        return false
    end

    if type(d.volcanoRodIndex) ~= "table" then
        Core.Init(d)
    end

    if d.volcanoRodIndex[id] == true then
        return false
    end

    d.volcanoRodIndex[id] = true

    return true
end

-- IMPORT EXISTING RODS

function Core.Import(d,recipes)

    if type(d) ~= "table"
        or d.saveOK ~= true
        or type(d.rods) ~= "table"
        or type(recipes) ~= "table" then

        return 0
    end

    local added = 0

    for _,recipeId in ipairs(d.rods) do

        local recipe = recipes[recipeId]

        if type(recipe) == "table"
            and (recipe.world or recipe.World) == 3 then

            local name = recipe.name or recipe.Name

            if Core.Discover(d,name) then
                added += 1
            end
        end
    end

    return added
end

function Core.Count(d)

    local count = 0
    local index = d.volcanoRodIndex

    if type(index) ~= "table" then
        return 0
    end

    for _,id in ipairs(C.Order) do

        if index[id] == true then
            count += 1
        end
    end

    return count
end

function Core.Snapshot(d)

    Core.Init(d)

    return {
        Discovered = table.clone(
            d.volcanoRodIndex
        ),
        Count = Core.Count(d),
        Total = C.Total
    }
end

return Core
