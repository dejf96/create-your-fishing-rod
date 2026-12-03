local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Players = game:GetService("Players")

local M = require(SSS.CYFRVolcanoMaterialIndex)
local R = require(SSS.CYFRVolcanoRodIndex)

local Rewards = require(
    SSS.CYFRVolcanoIndexRewards
)


-- VOLCANOMASTERY300L6B

local Mastery = require(
    SSS.CYFRVolcanoMastery
)

local Service = {}


local started = false
local cooldown = {}

function Service.Snapshot(d,recipes)

    M.Init(d)
    R.Init(d)
    R.Import(d,recipes)

    local materials = M.Snapshot(d)
    local rods = R.Snapshot(d)

    return {
        OK = true,
        Materials = materials.Discovered,
        Rods = rods.Discovered,
        MaterialCount = materials.Count,
        RodCount = rods.Count,
        Mastery = Mastery.Snapshot(d),
Claims = Rewards.Snapshot(d),

MaterialTotal = 45,

        RodTotal = 45
    }
end

function Service.Start(getData,save,notify,recipes)

    if started then return end
    started = true

    local remote =
        RS.CYFR.VolcanoIndex.IndexRequest

    remote.OnServerInvoke = function(p,action,kind,goal)

        local now = os.clock()

        if now-(cooldown[p] or -100)<0.5 then
            return {
                OK=false,
                Message="Please wait."
            }
        end

        cooldown[p] = now

        if p:GetAttribute("CurrentWorld")~=3 then
            return {
                OK=false,
                Message="Visit Volcano Island."
            }
        end

        local d = getData(p)

        if not d or d.saveOK~=true then
            return {
                OK=false,
                Message="Data unavailable."
            }
        end

        if action=="Claim" then

    M.Init(d)
    R.Init(d)
    R.Import(d,recipes)

    
local ok,amount

if kind=="Mastery" then

    ok,amount = Mastery.Claim(
        d,goal,
        p:GetAttribute("CurrentWorld")
    )

else

    ok,amount = Rewards.Claim(
        d,kind,goal,
        p:GetAttribute("CurrentWorld")
    )
end



    if not ok then
        return {
            OK=false,
            Message=amount
        }
    end

    local result = Service.Snapshot(d,recipes)
    result.Reward = amount

    task.defer(function()

        if getData(p)~=d then return end

        local notified,notifyError = pcall(
            notify,p,"INDEX REWARD +$"..amount
        )

        if not notified then
            warn(notifyError)
        end

        local saved,saveError = pcall(save,p)

        if not saved then
            warn("Index save:",saveError)
        end
    end)

    return result
end

if action~="Get" then

            return {
                OK=false,
                Message="Invalid action."
            }
        end

        return Service.Snapshot(d,recipes)
    end

    Players.PlayerRemoving:Connect(function(p)
        cooldown[p] = nil
    end)

    print("VOLCANO INDEX SERVICE READY!")
end

return Service
