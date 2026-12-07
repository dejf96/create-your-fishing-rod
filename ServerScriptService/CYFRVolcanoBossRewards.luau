
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Players = game:GetService("Players")

local folder = RS.CYFR.VolcanoBosses
local C = require(folder.BossConfig)

local Combat = require(
    SSS.CYFRVolcanoBossCombat
)

local Magnets = require(
    SSS.CYFRVolcanoMagnets
)

local Pets = require(
    SSS.CYFRPetCore
)

local Enchants = require(
    SSS.CYFREnchantBonuses
)

local Treasures = require(
    SSS.CYFRTreasureCore
)

local TC = require(
    RS.CYFR.Treasures.TreasureConfig
)

local event = folder.RewardResult
local leaderboard = folder.DamageLeaderboard

local Rewards = {}

local started = false
local processed = {}
local MAX_CASH = 9e15

local function number(n,default)

    if type(n)~="number"
        or n~=n
        or n==math.huge
        or n==-math.huge then

        return default
    end

    return n
end

-- =====================================
-- PLAYER DATA
-- =====================================

function Rewards.Init(d)

    local oldIndex =
        type(d.volcanoBossIndex)=="table"
        and d.volcanoBossIndex or {}

    local oldStats =
        type(d.volcanoBossStats)=="table"
        and d.volcanoBossStats or {}

    d.volcanoBossIndex = {}

    for _,id in ipairs(C.Order) do

        if oldIndex[id]==true then
            d.volcanoBossIndex[id] = true
        end
    end

    
local oldClaims =
    type(oldStats.IndexClaims)=="table"
    and oldStats.IndexClaims or {}

local claims = {}

for goal=1,6 do

    if oldClaims[tostring(goal)]==true then
        claims[tostring(goal)] = true
    end
end

d.volcanoBossStats = {
    IndexClaims=claims,

        Kills=math.floor(math.clamp(
            number(oldStats.Kills,0),0,1e9
        )),

        Damage=math.floor(math.clamp(
            number(oldStats.Damage,0),0,MAX_CASH
        )),

        CashEarned=math.floor(math.clamp(
            number(oldStats.CashEarned,0),
            0,MAX_CASH
        ))
    }
end

-- =====================================
-- DAMAGE SCALING
-- =====================================

function Rewards.GetDamage(d,hasBase)

    if type(d)~="table"
        or d.saveOK~=true then

        return 0
    end

    local boosts = Magnets.GetBoosts(d,3)

    local strength = math.clamp(
        number(boosts.Strength,1),1,12
    )

    local pet = math.clamp(
        number(Pets.GetBoost(
            d,"Strength"
        ),1),1,10
    )

    local enchant = math.clamp(
        number(Enchants.Global(
            d,"Strength",hasBase
        ),1),1,3
    )

    local upgrade = math.clamp(
        number(
            d.up and d.up.Strength,1
        ),1,20
    )

    local damage =
        1500
        *strength
        *pet
        *enchant
        *(1+(upgrade-1)*.05)

    return math.floor(
        math.clamp(damage,1500,250000)
    )
end

-- =====================================
-- RANKING
-- =====================================

local function ranking(record)

    local list = {}

    if not record then return list end

    for userId,damage in pairs(record.Damage) do

        if type(userId)=="number"
            and number(damage,0)>0 then

            table.insert(list,{
                UserId=userId,
                Damage=damage
            })
        end
    end

    table.sort(list,function(a,b)

        if a.Damage==b.Damage then
            return a.UserId<b.UserId
        end

        return a.Damage>b.Damage
    end)

    return list
end

local function publish(record)

    local list = ranking(record)

    for i=1,5 do

        local row = leaderboard["Rank"..i]
        local entry = list[i]

        local p = entry and
            Players:GetPlayerByUserId(entry.UserId)

        row:SetAttribute(
            "UserId",entry and entry.UserId or 0
        )

        row:SetAttribute(
            "PlayerName",
            p and p.DisplayName
                or (entry and tostring(entry.UserId)
                or "---")
        )

        row:SetAttribute(
            "Damage",entry and entry.Damage or 0
        )
    end
end

-- =====================================
-- CHEST BONUS
-- =====================================

local function giveChest(d,id)

    if not TC.Chests[id] then
        return nil
    end

    local ok,added = pcall(
        Treasures.AddChest,d,id
    )

    if ok and added==true then
        return id
    end

    return nil
end

-- =====================================
-- PAYOUT
-- =====================================

local function distribute(record,getData,notify,save)

    if type(record)~="table"
        or record.Defeated~=true then

        return
    end

    local uid = record.BossUID

    if type(uid)~="string"
        or processed[uid] then

        return
    end

    local cfg = C.Bosses[record.BossId]

    if not cfg then return end

    local total = number(record.TotalDamage,0)

    if total<=0 then return end

    -- Prevent duplicate payouts.

    processed[uid] = os.clock()

    local list = ranking(record)
    local notifications = {}

    publish(record)

    for rank,entry in ipairs(list) do

        local p = Players:GetPlayerByUserId(
            entry.UserId
        )

        if not p then continue end

        local d = getData(p)

        if not d or d.saveOK~=true then
            continue
        end

        local cash = number(d.cash,-1)

        if cash<0 or cash>MAX_CASH then
            continue
        end

        -- Minimum 1% contribution.

        local share = math.clamp(
            entry.Damage/total,0,1
        )

        if share<.01 then continue end

        Rewards.Init(d)

        local payout = math.floor(
            cfg.Cash*share
        )

        payout = math.min(
            payout,MAX_CASH-cash
        )

        -- Commit rewards to existing player data.

        d.cash += payout

        
d.volcanoBossIndex[record.BossId] = true

-- VOLCANOQUEST300L2 BOSSES

require(
    game.ServerScriptService
        .CYFRVolcanoQuestCore
).Record(d,"Boss",3,1)


        local stats = d.volcanoBossStats

        stats.Kills = math.min(
            1e9,stats.Kills+1
        )
        -- ACHIEVEMENTS310H

        do
            local ok,err = pcall(function()

                local core = require(
                    game.ServerScriptService
                        .CYFRAchievementCore
                )

                core.Record(d,"TotalBossKills",1)

                if payout>0 then

                    core.Record(
                        d,"LifetimeCashEarned",
                        math.floor(payout)
                    )
                end
            end)

            if not ok then
                warn("Boss achievement:",err)
            end
        end



        stats.Damage = math.min(
            MAX_CASH,stats.Damage+entry.Damage
        )

        stats.CashEarned = math.min(
            MAX_CASH,stats.CashEarned+payout
        )

        local chest

        -- TOP 1: guaranteed chest.
        -- TOP 2-3: 35% chest chance.

        if rank==1
            or (rank<=3 and math.random()<.35) then

            chest = giveChest(d,cfg.Chest)
        end

        table.insert(notifications,{
            Player=p,
            Payload={
                BossId=record.BossId,
                BossName=cfg.Name,
                Cash=payout,
                Damage=entry.Damage,
                Rank=rank,
                Share=share,
                Chest=chest
            }
        })
    end

    -- All in-memory rewards committed
    -- before notifications and DataStore calls.

    for _,entry in ipairs(notifications) do

        local p = entry.Player
        local payload = entry.Payload

        if p.Parent==Players then

            event:FireClient(p,payload)

            local ok,err = pcall(
                notify,p,
                "BOSS DEFEATED! +$"..payload.Cash
            )

            if not ok then
                warn("Boss notification:",err)
            end

            task.spawn(function()

                local success,saveError =
                    pcall(save,p)

                if not success then
                    warn("Boss save:",saveError)
                end
            end)
        end
    end
end

-- =====================================
-- START
-- =====================================

function Rewards.Start(getData,notify,save,hasBase)

    if started then return end

    
started = true

-- VOLCANOBOSSINDEX300K6

local IndexConfig = require(folder.IndexConfig)
local IndexRequest = folder.IndexRequest

local indexCooldown = {}

local function snapshot(d)

    local discovered = {}
    local count = 0

    for _,id in ipairs(C.Order) do

        if d.volcanoBossIndex[id]==true then

            discovered[id] = true
            count += 1
        end
    end

    local stats = d.volcanoBossStats

    return {
        OK=true,
        Discovered=discovered,
        Count=count,
        Total=#C.Order,

        Claims=table.clone(
            stats.IndexClaims
        ),

        Kills=stats.Kills,
        Damage=stats.Damage,
        CashEarned=stats.CashEarned
    }
end

IndexRequest.OnServerInvoke = function(p,action,goal)

    local now = os.clock()

    if now-(indexCooldown[p] or -100)<.35 then

        return {
            OK=false,
            Message="Please wait."
        }
    end

    indexCooldown[p] = now

    if action~="Get" and action~="Claim" then

        return {
            OK=false,
            Message="Invalid request."
        }
    end

    local d = getData(p)

    if not d or d.saveOK~=true then

        return {
            OK=false,
            Message="Player data unavailable."
        }
    end

    Rewards.Init(d)

    if action=="Get" then
        return snapshot(d)
    end

    if p:GetAttribute("CurrentWorld")~=3 then

        return {
            OK=false,
            Message="Visit Volcano Island."
        }
    end

    if type(goal)~="number"
        or goal~=math.floor(goal)
        or not IndexConfig.Rewards[goal] then

        return {
            OK=false,
            Message="Invalid reward."
        }
    end

    local key = tostring(goal)
    local stats = d.volcanoBossStats

    if stats.IndexClaims[key] then

        return {
            OK=false,
            Message="Already claimed."
        }
    end

    local count = 0

    for _,id in ipairs(C.Order) do

        if d.volcanoBossIndex[id]==true then
            count += 1
        end
    end

    if count<goal then

        return {
            OK=false,
            Message="Discover more bosses."
        }
    end

    local cash = number(d.cash,-1)
    local amount = IndexConfig.Rewards[goal]

    if cash<0 or cash>MAX_CASH-amount then

        return {
            OK=false,
            Message="Cash limit reached."
        }
    end

    -- Atomic in-memory commit.

    stats.IndexClaims[key] = true
    d.cash += amount

    local result = snapshot(d)

    result.Reward = amount
    result.Message = "Reward claimed!"

    task.defer(function()

        if p.Parent==Players then

            pcall(
                notify,p,
                "BOSS INDEX +$"..amount
            )

            local ok,err = pcall(save,p)

            if not ok then
                warn("Boss index save:",err)
            end
        end
    end)

    return result
end

Players.PlayerRemoving:Connect(function(p)

    indexCooldown[p] = nil
end)



    Combat.SetDamageProvider(function(p)

        return Rewards.GetDamage(
            getData(p),hasBase(p)
        )
    end)

    Combat.Defeated.Event:Connect(function(record)

        local ok,err = pcall(
            distribute,
            record,getData,notify,save
        )

        if not ok then
            warn("Volcano boss rewards:",err)
        end
    end)

    task.spawn(function()

        while started do

            local state = folder.EventState

            if state:GetAttribute("Active") then

                local record =
                    Combat.GetCurrentRecord()

                if record and record.BossUID
                    ==state:GetAttribute("BossUID") then

                    publish(record)
                else
                    publish(nil)
                end
            end

            for uid,t in pairs(processed) do

                if os.clock()-t>3600 then
                    processed[uid] = nil
                end
            end

            task.wait(1)
        end
    end)

    print("VOLCANO BOSS REWARDS READY!")
end

return Rewards

