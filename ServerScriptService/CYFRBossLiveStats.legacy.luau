
local RS=game:GetService("ReplicatedStorage")
local SSS=game:GetService("ServerScriptService")
local Players=game:GetService("Players")

local folder=RS.CYFR.Bosses
local Events=require(SSS.CYFRBossEvents)
local Rewards=require(SSS.CYFRBossRewards)
local remote=folder:WaitForChild("LiveStats")

while true do

    local ok,err=pcall(function()

        for world=1,2 do

            local boss=Events.GetActive(world)

            if not boss then continue end

            local ranking=Rewards.GetRanking(boss)
            local top={}
            local personal={}

            for i,entry in ipairs(ranking) do

                personal[entry.UserId]={
                    Damage=entry.Damage,
                    Rank=i,
                    Contribution=entry.Contribution
                }

                if i<=5 then

                    local p=Players:GetPlayerByUserId(
                        entry.UserId
                    )

                    table.insert(top,{
                        Rank=i,
                        UserId=entry.UserId,
                        Name=p and p.DisplayName
                            or "Disconnected",
                        Damage=entry.Damage,
                        Contribution=entry.Contribution
                    })
                end
            end

            for _,p in ipairs(Players:GetPlayers()) do

                if (p:GetAttribute("CurrentWorld")
                    or 1)~=world then

                    continue
                end

                remote:FireClient(p,{
                    UID=boss.UID,
                    World=world,
                    Ranking=top,
                    Mine=personal[p.UserId] or {
                        Damage=0,
                        Rank=0,
                        Contribution=0
                    }
                })
            end
        end
    end)

    if not ok then
        warn("[BOSS LIVE STATS]",err)
    end

    task.wait(1)
end

