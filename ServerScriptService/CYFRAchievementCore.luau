local RS = game:GetService("ReplicatedStorage")

local C = require(
    RS.CYFR.Achievements.AchievementConfig
)

local Core = {}

Core.Version = "3.1.0B"

Core.MaxStat = 9e15

local validStats = {}

for _,id in ipairs(C.CategoryOrder) do

    local category = C.Categories[id]

    validStats[category.Stat] = true
end

local function finite(value)

    return type(value)=="number"
        and value==value
        and math.abs(value)<math.huge
end

local function sanitize(value)

    if not finite(value) then
        return 0
    end

    return math.floor(
        math.clamp(value,0,Core.MaxStat)
    )
end

-- INITIALIZE PLAYER DATA

function Core.Init(d)

    if type(d)~="table" then
        return false
    end

    if type(d.achievementStats)~="table" then
        d.achievementStats = {}
    end

    if type(d.achievementClaims)~="table" then
        d.achievementClaims = {}
    end

    if type(d.achievementTitles)~="table" then
        d.achievementTitles = {}
    end

    if type(d.achievementMaterials)~="table" then
        d.achievementMaterials = {}
    end

    -- CLEAN INVALID STATISTICS

    for stat in pairs(d.achievementStats) do

        if not validStats[stat] then
            d.achievementStats[stat] = nil
        end
    end

    for stat in pairs(validStats) do

        d.achievementStats[stat] =
            sanitize(d.achievementStats[stat])
    end

    -- CLEAN INVALID CLAIMS

    for id,value in pairs(d.achievementClaims) do

        if not C.Achievements[id]
            or value~=true then

            d.achievementClaims[id] = nil
        end
    end

    -- RESTORE TITLES FROM CLAIMED ACHIEVEMENTS

    table.clear(d.achievementTitles)

    for id in pairs(d.achievementClaims) do

        local a = C.Achievements[id]

        d.achievementTitles[a.TitleId] = true
    end

    -- CLEAN EQUIPPED TITLE

    if type(d.achievementEquippedTitle)~="string"
        or not d.achievementTitles[
            d.achievementEquippedTitle
        ] then

        d.achievementEquippedTitle = ""
    end

    return true
end

-- GET STATISTIC

function Core.GetStat(d,stat)

    if not validStats[stat] then
        return 0
    end

    if type(d)~="table"
        or type(d.achievementStats)~="table" then

        return 0
    end

    return sanitize(
        d.achievementStats[stat]
    )
end

-- FIND COMPLETED ACHIEVEMENTS

function Core.GetCompleted(d)

    local completed = {}

    for _,id in ipairs(C.Order) do

        local a = C.Achievements[id]

        if Core.GetStat(d,a.Stat)>=a.Target then

            table.insert(completed,id)
        end
    end

    return completed
end

-- FIND NEWLY COMPLETED ACHIEVEMENTS

local function crossed(stat,before,after)

    local unlocked = {}

    for _,id in ipairs(C.Order) do

        local a = C.Achievements[id]

        if a.Stat==stat
            and before<a.Target
            and after>=a.Target then

            table.insert(unlocked,id)
        end
    end

    return unlocked
end

-- ADD LIFETIME PROGRESS

function Core.Record(d,stat,amount)

    if type(d)~="table"
        or d.saveOK~=true then

        return false,"Data unavailable"
    end

    if not validStats[stat] then
        return false,"Invalid statistic"
    end

    -- Unique materials use DiscoverMaterial.

    if stat=="UniqueMaterials" then
        return false,"Use DiscoverMaterial"
    end

    if not finite(amount)
        or amount<=0
        or amount%1~=0
        or amount>Core.MaxStat then

        return false,"Invalid amount"
    end

    if type(d.achievementStats)~="table" then
        Core.Init(d)
    end

    local before = Core.GetStat(d,stat)

    local after = math.min(
        Core.MaxStat,
        before+amount
    )

    d.achievementStats[stat] = after

    return true,crossed(stat,before,after)
end

-- IMPORT EXISTING LIFETIME PROGRESS
-- Never decrease an existing statistic.

function Core.ImportStat(d,stat,value)

    if type(d)~="table"
        or d.saveOK~=true then

        return false,"Data unavailable"
    end

    if not validStats[stat]
        or stat=="UniqueMaterials" then

        return false,"Invalid statistic"
    end

    if not finite(value)
        or value<0
        or value%1~=0 then

        return false,"Invalid value"
    end

    if type(d.achievementStats)~="table" then
        Core.Init(d)
    end

    local before = Core.GetStat(d,stat)

    local after = math.max(
        before,sanitize(value)
    )

    d.achievementStats[stat] = after

    return true,crossed(stat,before,after)
end

-- UNIQUE MATERIAL DISCOVERY

function Core.DiscoverMaterial(d,materialId)

    if type(d)~="table"
        or d.saveOK~=true then

        return false,"Data unavailable"
    end

    if type(materialId)~="string"
        or #materialId<1
        or #materialId>128 then

        return false,"Invalid material"
    end

    if type(d.achievementMaterials)~="table"
        or type(d.achievementStats)~="table" then

        Core.Init(d)
    end

    if d.achievementMaterials[materialId]==true then

        return true,{}
    end

    local before = Core.GetStat(
        d,"UniqueMaterials"
    )

    d.achievementMaterials[materialId] = true

    local after = math.min(
        before+1,Core.MaxStat
    )

    d.achievementStats.UniqueMaterials = after

    return true,crossed(
        "UniqueMaterials",before,after
    )
end

-- ACHIEVEMENT STATUS

function Core.GetStatus(d,id)

    local a = C.Achievements[id]

    if not a then
        return nil
    end

    local value = Core.GetStat(d,a.Stat)

    local claimed =
        type(d.achievementClaims)=="table"
        and d.achievementClaims[id]==true

    return {
        Id = id,
        Name = a.Name,
        Category = a.Category,
        Tier = a.Tier,

        Current = value,
        Target = a.Target,

        Progress = math.clamp(
            value/a.Target,0,1
        ),

        Completed = value>=a.Target,
        Claimed = claimed,

        CanClaim = value>=a.Target
            and not claimed,

        RewardCash = a.RewardCash,
        TitleId = a.TitleId
    }
end

-- PLAYER SNAPSHOT FOR FUTURE GUI

function Core.Snapshot(d)

    if type(d)~="table" then
        return nil
    end

    local result = {
        Version = Core.Version,
        Total = #C.Order,
        Completed = 0,
        Claimed = 0,
        Available = 0,
        AvailableCash = 0,

        Stats = {},
        Achievements = {},
        Categories = {},
        Titles = {},

        EquippedTitle =
            d.achievementEquippedTitle or ""
    }

    for stat in pairs(validStats) do

        result.Stats[stat] =
            Core.GetStat(d,stat)
    end

    for _,id in ipairs(C.CategoryOrder) do

        result.Categories[id] = {
            Total = #C.Categories[id].Order,
            Completed = 0,
            Claimed = 0
        }
    end

    for _,id in ipairs(C.Order) do

        local status = Core.GetStatus(d,id)

        result.Achievements[id] = status

        local category =
            result.Categories[status.Category]

        if status.Completed then

            result.Completed += 1
            category.Completed += 1
        end

        if status.Claimed then

            result.Claimed += 1
            category.Claimed += 1
        end

        if status.CanClaim then

            result.Available += 1

            result.AvailableCash +=
                status.RewardCash
        end
    end

    for id in pairs(C.Titles) do

        result.Titles[id] =
            type(d.achievementTitles)=="table"
            and d.achievementTitles[id]==true
    end

    result.Percent = math.floor(
        result.Completed/result.Total*100
    )

    return result
end

-- TITLE OWNERSHIP

function Core.HasTitle(d,id)

    return type(d)=="table"
        and C.Titles[id]~=nil
        and type(d.achievementTitles)=="table"
        and d.achievementTitles[id]==true
end

return Core
