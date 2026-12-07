local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local C = require(
    RS.CYFR.Achievements.AchievementConfig
)

local Core = require(
    SSS.CYFRAchievementCore
)

local Rewards = {}

Rewards.Version = "3.1.0C"

local MAX_CASH = 9e15

local function finite(value)

    return type(value)=="number"
        and value==value
        and math.abs(value)<math.huge
end

local function validData(d)

    return type(d)=="table"
        and d.saveOK==true
        and finite(d.cash)
        and d.cash>=0
        and d.cash<=MAX_CASH
end

-- CLAIM SINGLE ACHIEVEMENT

function Rewards.Claim(d,id)

    if not validData(d) then
        return false,"Data unavailable"
    end

    if type(id)~="string" or #id>64 then
        return false,"Invalid achievement"
    end

    local a = C.Achievements[id]

    if not a then
        return false,"Achievement not found"
    end

    Core.Init(d)

    if d.achievementClaims[id]==true then
        return false,"Already claimed"
    end

    if Core.GetStat(d,a.Stat)<a.Target then
        return false,"Achievement incomplete"
    end

    if d.cash>MAX_CASH-a.RewardCash then
        return false,"Cash limit reached"
    end

    -- No yielding during reward transaction.

    d.cash += a.RewardCash

    d.achievementClaims[id] = true
    d.achievementTitles[a.TitleId] = true

    return true,{
        Id = id,
        Name = a.Name,
        Cash = a.RewardCash,
        TitleId = a.TitleId,
        Title = C.Titles[a.TitleId].Name,
        Tier = a.Tier
    }
end

-- CLAIM ALL AVAILABLE REWARDS

function Rewards.ClaimAll(d)

    if not validData(d) then
        return false,"Data unavailable"
    end

    Core.Init(d)

    local pending = {}
    local totalCash = 0

    for _,id in ipairs(C.Order) do

        local a = C.Achievements[id]

        if not d.achievementClaims[id]
            and Core.GetStat(d,a.Stat)>=a.Target then

            totalCash += a.RewardCash
            table.insert(pending,a)
        end
    end

    if #pending==0 then
        return false,"No rewards available"
    end

    if d.cash>MAX_CASH-totalCash then
        return false,"Cash limit reached"
    end

    local claimed = {}

    d.cash += totalCash

    for _,a in ipairs(pending) do

        d.achievementClaims[a.Id] = true
        d.achievementTitles[a.TitleId] = true

        table.insert(claimed,{
            Id = a.Id,
            Name = a.Name,
            Cash = a.RewardCash,
            TitleId = a.TitleId,
            Title = C.Titles[a.TitleId].Name,
            Tier = a.Tier
        })
    end

    return true,{
        Count = #claimed,
        Cash = totalCash,
        Achievements = claimed
    }
end

-- EQUIP UNLOCKED TITLE

function Rewards.EquipTitle(d,id)

    if not validData(d) then
        return false,"Data unavailable"
    end

    if type(id)~="string" or #id>64 then
        return false,"Invalid title"
    end

    Core.Init(d)

    if id=="" then

        d.achievementEquippedTitle = ""

        return true,{
            Id = "",
            Name = ""
        }
    end

    local title = C.Titles[id]

    if not title then
        return false,"Title not found"
    end

    if not Core.HasTitle(d,id) then
        return false,"Title locked"
    end

    d.achievementEquippedTitle = id

    return true,{
        Id = id,
        Name = title.Name,
        Color = title.Color,
        Tier = title.Tier
    }
end

return Rewards
