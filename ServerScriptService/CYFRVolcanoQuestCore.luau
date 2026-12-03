
local RS = game:GetService("ReplicatedStorage")

local C = require(
    RS.CYFR.VolcanoQuests.QuestConfig
)

local Core = {}

local events = {
    Catch=true,
    Craft=true,
    Chest=true,
    Hatch=true,
    Enchant=true,
    Boss=true
}

local function finite(n)

    return type(n)=="number"
        and n==n
        and n~=math.huge
        and n~=-math.huge
end

local function integer(n)

    return finite(n)
        and n==math.floor(n)
end

-- =====================================
-- INITIALIZE AND SANITIZE PLAYER DATA
-- =====================================

function Core.Init(d)

    assert(type(d)=="table",
        "Invalid player data")

    local oldProgress =
        type(d.volcanoQuestProgress)=="table"
        and d.volcanoQuestProgress or {}

    local oldClaims =
        type(d.volcanoQuestClaims)=="table"
        and d.volcanoQuestClaims or {}

    local progress = {}
    local claims = {}

    for _,id in ipairs(C.Order) do

        local quest = C.Quests[id]
        local value = oldProgress[id]

        if not finite(value) then
            value = 0
        end

        progress[id] = math.floor(
            math.clamp(value,0,quest.Target)
        )

        if oldClaims[id]==true then

            claims[id] = true
            progress[id] = quest.Target
        end
    end

    d.volcanoQuestProgress = progress
    d.volcanoQuestClaims = claims

    return true
end

-- =====================================
-- GET QUEST
-- =====================================

function Core.GetQuest(id)

    if type(id)~="string" then
        return nil
    end

    local quest = C.Quests[id]

    return quest and table.clone(quest)
end

-- =====================================
-- RECORD VERIFIED SERVER ACTION
-- =====================================

function Core.Record(
    d,event,world,amount,rarity
)

    if type(d)~="table"
        or d.saveOK~=true then

        return false,"Data unavailable"
    end

    if world~=C.WorldId then
        return false,"Wrong world"
    end

    if type(event)~="string"
        or not events[event] then

        return false,"Invalid event"
    end

    amount = amount or 1

    if not integer(amount)
        or amount<1
        or amount>1000 then

        return false,"Invalid amount"
    end

    local rank = 0

    if event=="Catch" then

        if type(rarity)~="string"
            or not C.RarityRanks[rarity] then

            return false,"Invalid rarity"
        end

        rank = C.RarityRanks[rarity]
    end

    if type(d.volcanoQuestProgress)~="table"
        or type(d.volcanoQuestClaims)~="table" then

        Core.Init(d)
    end

    local completed = {}

    for _,id in ipairs(C.Order) do

        local quest = C.Quests[id]

        if quest.Event~=event then
            continue
        end

        if rank<quest.MinRank then
            continue
        end

        if d.volcanoQuestClaims[id] then
            continue
        end

        local previous =
            d.volcanoQuestProgress[id]

        if not finite(previous) then
            previous = 0
        end

        previous = math.floor(
            math.clamp(previous,0,quest.Target)
        )

        local updated = math.min(
            quest.Target,previous+amount
        )

        d.volcanoQuestProgress[id] = updated

        if previous<quest.Target
            and updated>=quest.Target then

            table.insert(completed,{
                Id=id,
                Name=quest.Name,
                Reward=quest.Reward
            })
        end
    end

    return true,completed
end

-- =====================================
-- CLAIM QUEST REWARD
-- =====================================

function Core.Claim(d,id,currentWorld)

    if type(d)~="table"
        or d.saveOK~=true then

        return false,"Data unavailable"
    end

    if currentWorld~=C.WorldId then
        return false,"Visit Volcano Island"
    end

    if type(id)~="string"
        or #id>16 then

        return false,"Invalid quest"
    end

    local quest = C.Quests[id]

    if not quest then
        return false,"Unknown quest"
    end

    Core.Init(d)

    if d.volcanoQuestClaims[id] then
        return false,"Already claimed"
    end

    if d.volcanoQuestProgress[id]
        <quest.Target then

        return false,"Quest incomplete"
    end

    if not finite(d.cash)
        or d.cash<0
        or d.cash>C.MaxCash-quest.Reward then

        return false,"Cash limit reached"
    end

    -- Atomic commit: no yielding.

    d.volcanoQuestClaims[id] = true
    d.cash += quest.Reward

    return true,{
        Id=id,
        Name=quest.Name,
        Cash=quest.Reward
    }
end

-- =====================================
-- QUEST STATUS
-- =====================================

function Core.GetStatus(d,id)

    local quest = C.Quests[id]

    if not quest then return nil end

    local progress = 0
    local claimed = false

    if type(d.volcanoQuestProgress)=="table" then

        local value =
            d.volcanoQuestProgress[id]

        if finite(value) then

            progress = math.floor(
                math.clamp(
                    value,0,quest.Target
                )
            )
        end
    end

    if type(d.volcanoQuestClaims)=="table" then

        claimed =
            d.volcanoQuestClaims[id]==true
    end

    if claimed then
        progress = quest.Target
    end

    return {
        Id=id,
        Progress=progress,
        Target=quest.Target,
        Complete=progress>=quest.Target,
        Claimed=claimed,
        Reward=quest.Reward,
        Tier=quest.Tier
    }
end

-- =====================================
-- CLIENT SNAPSHOT
-- =====================================

function Core.Snapshot(d)

    local result = {
        Quests={},
        Completed=0,
        Claimed=0,
        Total=#C.Order,
        ClaimableCash=0,
        ClaimedCash=0,
        Tiers={}
    }

    for tier=1,#C.Tiers do

        result.Tiers[tier] = {
            Completed=0,
            Claimed=0,
            Total=0
        }
    end

    for _,id in ipairs(C.Order) do

        local status = Core.GetStatus(d,id)
        local tier = result.Tiers[status.Tier]

        result.Quests[id] = status
        tier.Total += 1

        if status.Complete then

            result.Completed += 1
            tier.Completed += 1
        end

        if status.Claimed then

            result.Claimed += 1
            tier.Claimed += 1

            result.ClaimedCash += status.Reward

        elseif status.Complete then

            result.ClaimableCash += status.Reward
        end
    end

    return result
end


-- VOLCANOREPEATQUEST300L4

local OriginalInit = Core.Init
local OriginalRecord = Core.Record
local OriginalClaim = Core.Claim
local OriginalSnapshot = Core.Snapshot

local DAY = 86400
local WEEK = 604800

-- Unix epoch began on Thursday.
-- Shift by three days for Monday reset.

local SHIFT = 3*DAY

local DAILY_KEY = "__DailyPeriod"
local WEEKLY_KEY = "__WeeklyPeriod"

local function periods(now)

    local daily = math.floor(now/DAY)

    local weekly =
        math.floor((now+SHIFT)/WEEK)

    return daily,weekly
end

function Core.GetResetTimes(now)

    now = now or os.time()

    local daily,weekly = periods(now)

    return {
        Daily=(daily+1)*DAY,
        Weekly=(weekly+1)*WEEK-SHIFT
    }
end

local function resetList(d,list)

    for _,id in ipairs(list) do

        d.volcanoQuestProgress[id] = 0
        d.volcanoQuestClaims[id] = nil
    end
end

-- Keep period markers inside the
-- existing saved progress table.

function Core.Init(d)

    local previous =
        type(d.volcanoQuestProgress)=="table"
        and d.volcanoQuestProgress
        or {}

    local oldDaily = previous[DAILY_KEY]
    local oldWeekly = previous[WEEKLY_KEY]

    OriginalInit(d)

    local daily,weekly = periods(os.time())

    if oldDaily~=daily then
        resetList(d,C.DailyOrder)
    end

    if oldWeekly~=weekly then
        resetList(d,C.WeeklyOrder)
    end

    d.volcanoQuestProgress[DAILY_KEY] = daily

    d.volcanoQuestProgress[WEEKLY_KEY] = weekly

    return true
end

-- Avoid rebuilding the data table
-- during every fishing action.

local function ensurePeriod(d)

    if type(d)~="table"
        or d.saveOK~=true then

        return false
    end

    local progress = d.volcanoQuestProgress

    local daily,weekly = periods(os.time())

    if type(progress)~="table"
        or type(d.volcanoQuestClaims)~="table"
        or progress[DAILY_KEY]~=daily
        or progress[WEEKLY_KEY]~=weekly then

        Core.Init(d)
    end

    return true
end

-- =====================================
-- RECURRING QUEST PROGRESSION
-- =====================================

function Core.Record(
    d,event,world,amount,rarity
)

    if not ensurePeriod(d) then
        return false,"Data unavailable"
    end

    return OriginalRecord(
        d,event,world,amount,rarity
    )
end

-- =====================================
-- REWARD CLAIM WITH PERIOD VALIDATION
-- =====================================

function Core.Claim(d,id,currentWorld)

    if not ensurePeriod(d) then
        return false,"Data unavailable"
    end

    return OriginalClaim(
        d,id,currentWorld
    )
end

-- =====================================
-- EXTENDED GUI SNAPSHOT
-- =====================================

function Core.Snapshot(d)

    ensurePeriod(d)

    local result = OriginalSnapshot(d)

    local resets = Core.GetResetTimes()

    result.DailyResetAt = resets.Daily
    result.WeeklyResetAt = resets.Weekly

    result.Permanent = {
        Completed=0,
        Claimed=0,
        Total=20
    }

    result.Daily = {
        Completed=0,
        Claimed=0,
        Total=5,
        ClaimableCash=0
    }

    result.Weekly = {
        Completed=0,
        Claimed=0,
        Total=5,
        ClaimableCash=0
    }

    for _,id in ipairs(C.Order) do

        local quest = C.Quests[id]
        local status = result.Quests[id]

        local group

        if quest.Period=="Daily" then

            group = result.Daily

        elseif quest.Period=="Weekly" then

            group = result.Weekly

        else

            group = result.Permanent
        end

        if status.Complete then
            group.Completed += 1
        end

        if status.Claimed then

            group.Claimed += 1

        elseif status.Complete
            and group.ClaimableCash~=nil then

            group.ClaimableCash += status.Reward
        end
    end

    return result
end

return Core



