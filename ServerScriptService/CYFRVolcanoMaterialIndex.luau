local RS = game:GetService("ReplicatedStorage")

local C = require(
    RS.CYFR.VolcanoIndex.MaterialIndexConfig
)

local Core = {}

function Core.Init(d)

    local old = d.volcanoMaterialIndex
    local clean = {}

    if type(old) == "table" then

        for id,value in pairs(old) do

            if C.Items[id] and value == true then
                clean[id] = true
            end
        end
    end

    for name,id in pairs(C.ByName) do

        local discovered = type(d.index) == "table"
            and d.index[name]

        local owned = type(d.bag) == "table"
            and d.bag[name]

        if discovered == true
            or (
                type(discovered) == "number"
                and discovered > 0
            )
            or (
                type(owned) == "number"
                and owned > 0
            ) then

            clean[id] = true
        end
    end

    d.volcanoMaterialIndex = clean
end

function Core.Discover(d,name)

    if type(d) ~= "table"
        or d.saveOK ~= true then

        return false
    end

    local id = C.ByName[name]

    if not id then
        return false
    end

    if type(d.volcanoMaterialIndex) ~= "table" then
        Core.Init(d)
    end

    if d.volcanoMaterialIndex[id] == true then
        return false
    end

    d.volcanoMaterialIndex[id] = true

    return true
end

function Core.Count(d)

    local count = 0
    local index = d.volcanoMaterialIndex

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
            d.volcanoMaterialIndex
        ),
        Count = Core.Count(d),
        Total = C.Total
    }
end

return Core
