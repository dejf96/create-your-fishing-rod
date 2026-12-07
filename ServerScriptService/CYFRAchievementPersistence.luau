local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local C = require(
    RS.CYFR.Achievements.AchievementConfig
)

local Core = require(
    SSS.CYFRAchievementCore
)

local Persistence = {}

Persistence.Version = 1

Persistence.Fields = {
    "achievementStats",
    "achievementClaims",
    "achievementMaterials",
    "achievementEquippedTitle"
}

local function cleanNumber(value)

    if type(value)~="number"
        or value~=value
        or math.abs(value)==math.huge then

        return 0
    end

    return math.floor(
        math.clamp(value,0,9e15)
    )
end

local function cleanStats(source)

    local result = {}

    for _,id in ipairs(C.CategoryOrder) do

        local stat = C.Categories[id].Stat

        result[stat] = cleanNumber(
            type(source)=="table"
                and source[stat] or 0
        )
    end

    return result
end

local function cleanClaims(source)

    local result = {}

    if type(source)~="table" then
        return result
    end

    for _,id in ipairs(C.Order) do

        if source[id]==true then
            result[id] = true
        end
    end

    return result
end

local function cleanMaterials(source)

    local result = {}
    local count = 0

    if type(source)~="table" then
        return result,count
    end

    for id,value in pairs(source) do

        if type(id)=="string"
            and #id>=1
            and #id<=128
            and value==true then

            result[id] = true
            count += 1
        end
    end

    return result,count
end

-- EXPORT INTO EXISTING PLAYER SAVE

function Persistence.Export(d)

    if type(d)~="table"
        or d.saveOK~=true then

        return nil,"Data unavailable"
    end

    Core.Init(d)

    local materials,count = cleanMaterials(
        d.achievementMaterials
    )

    local stats = cleanStats(
        d.achievementStats
    )

    stats.UniqueMaterials = count

    return {
        achievementVersion = Persistence.Version,

        achievementStats = stats,

        achievementClaims = cleanClaims(
            d.achievementClaims
        ),

        achievementMaterials = materials,

        achievementEquippedTitle =
            d.achievementEquippedTitle
    }
end

-- IMPORT EXISTING PLAYER SAVE

function Persistence.Import(d,saved)

    if type(d)~="table"
        or d.saveOK~=true then

        return false,"Data unavailable"
    end

    if type(saved)~="table" then
        return false,"Invalid saved data"
    end

    d.achievementStats = cleanStats(
        saved.achievementStats
    )

    d.achievementClaims = cleanClaims(
        saved.achievementClaims
    )

    local materials,count = cleanMaterials(
        saved.achievementMaterials
    )

    d.achievementMaterials = materials

    d.achievementStats.UniqueMaterials = count

    d.achievementEquippedTitle =
        type(saved.achievementEquippedTitle)=="string"
        and saved.achievementEquippedTitle
        or ""

    -- Titles are reconstructed from claims.

    d.achievementTitles = {}

    Core.Init(d)

    return true
end

-- MERGE ACHIEVEMENTS INTO MAIN SAVE TABLE

function Persistence.Write(d,target)

    if type(target)~="table" then
        return false,"Invalid save target"
    end

    local payload,err = Persistence.Export(d)

    if not payload then
        return false,err
    end

    for key,value in pairs(payload) do

        target[key] = value
    end

    return true
end

return Persistence
