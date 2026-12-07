
local RS=game:GetService("ReplicatedStorage")
local SSS=game:GetService("ServerScriptService")
local Players=game:GetService("Players")

local folder=RS.CYFR.Bosses

local Core=require(SSS.CYFRBossCore)
local Config=require(folder.BossConfig)
local Events=require(SSS.CYFRBossEvents)

local Treasure=require(
    SSS.CYFRTreasureCore
)

local Rewards={}

local started=false

-- SORT ALL BOSS PARTICIPANTS

function Rewards.GetRanking(boss)

    local ranking={}

    for userId,participant in pairs(
        boss.Participants
    ) do

        table.insert(ranking,{

            UserId=userId,

            Damage=participant.Damage,

            Hits=participant.Hits,

            Contribution=Core.GetContribution(
                boss,userId
            )
        })
    end

    table.sort(ranking,function(a,b)

        if a.Damage==b.Damage then

            return a.UserId<b.UserId
        end

        return a.Damage>b.Damage
    end)

    for i,entry in ipairs(ranking) do

        entry.Rank=i
    end

    return ranking
end

-- APPLY A REWARD EXACTLY ONCE

function Rewards.Grant(boss,userId,d)

    if type(d)~="table"
        or d.saveOK~=true then

        return false,"Data unavailable"
    end

    local ok,result=Core.Claim(
        boss,userId,d
    )

    if not ok then

        return false,result
    end

    result.ChestGranted=false
    result.ChestSkipped=false

    -- OPTIONAL TREASURE REWARD

    if result.ChestWon then

        local success,added=pcall(function()

            return Treasure.AddChest(

                d,
                result.Chest,
                1
            )
        end)

        if success and added==true then

            result.ChestGranted=true

        else

            result.ChestSkipped=true

            if not success then

                warn(
                    "[BOSS TREASURE]",added
                )
            end
        end
    end

    return true,result
end

-- SAFE PUBLIC RANKING

function Rewards.PublicRanking(boss)

    local ranking=Rewards.GetRanking(boss)

    local public={}

    for i=1,math.min(10,#ranking) do

        local entry=ranking[i]

        local player=Players:GetPlayerByUserId(
            entry.UserId
        )

        table.insert(public,{

            Rank=i,

            UserId=entry.UserId,

            Name=player
                and player.DisplayName
                or ("Player "..entry.UserId),

            Damage=entry.Damage,

            Hits=entry.Hits,

            Contribution=entry.Contribution
        })
    end

    return public
end

-- PROCESS COMPLETED BOSS EVENT

function Rewards.Process(
    boss,getData,notify
)

    if boss.State~="Defeated" then

        return 0
    end

    local ranking=Rewards.GetRanking(boss)

    local public=Rewards.PublicRanking(boss)

    local granted=0

    for _,entry in ipairs(ranking) do

        local player=Players:GetPlayerByUserId(
            entry.UserId
        )

        if player and player.Parent==Players then

            local success,err=pcall(function()

                local d=getData(player)

                if not d or d.saveOK~=true then

                    return
                end

                local ok,result=Rewards.Grant(

                    boss,
                    player.UserId,
                    d
                )

                if not ok then

                    return
                end

                granted+=1

                local message=

                    "BOSS DEFEATED: +$"
                    ..result.Cash

                if result.ChestGranted then

                    message..=" | +1 "
                        ..result.Chest.." Chest"

                elseif result.ChestSkipped then

                    message..=" | Chest unavailable"
                end

                -- SEND REWARD DETAILS

                folder.RewardResult:FireClient(

                    player,

                    {

                        UID=boss.UID,

                        Boss=boss.Id,

                        Name=Config.Bosses[
                            boss.Id
                        ].Name,

                        Cash=result.Cash,

                        Damage=result.Damage,

                        Contribution=
                            result.Contribution,

                        Rank=entry.Rank,

                        Participants=#ranking,

                        Chest=result.ChestGranted
                            and result.Chest
                            or nil,

                        ChestSkipped=
                            result.ChestSkipped,

                        Ranking=public
                    }
                )

                -- UPDATE EXISTING PLAYER GUI

                notify(player,message)
            end)

            if not success then

                warn(
                    "[BOSS REWARD]",
                    player.UserId,
                    err
                )
            end
        end
    end

    print(

        "[BOSS REWARDS] "

        ..boss.Id

        .." | Rewarded players: "

        ..granted
    )

    return granted
end

-- CONNECT TO BOSS EVENT MANAGER

function Rewards.Start(getData,notify)

    assert(type(getData)=="function")
    assert(type(notify)=="function")

    if started then return end

    started=true

    Events.Finished:Connect(function(world,boss)

        if boss.State~="Defeated" then

            return
        end

        local success,err=pcall(function()

            Rewards.Process(
                boss,getData,notify
            )
        end)

        if not success then

            warn("[BOSS REWARDS]",err)
        end
    end)

    print("[BOSS REWARDS] Connected")
end


-- ACHIEVEMENTS310H

do
    local AchievementCore = require(
        game.ServerScriptService.CYFRAchievementCore
    )

    local original = Rewards.Grant

    assert(type(original)=="function")

    function Rewards.Grant(...)
        local args = table.pack(...)
        local results = table.pack(original(...))

        if results[1]==true then

            local ok,err = pcall(function()

                        local d = args[3]

        AchievementCore.Record(
            d,"TotalBossKills",1
        )
    

            end)

            if not ok then
                warn("Achievement hook:",err)
            end
        end

        return table.unpack(results,1,results.n)
    end
end

return Rewards

