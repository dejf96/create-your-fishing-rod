
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local Players = game:GetService("Players")

local folder = RS.CYFR.VolcanoQuests

local Core = require(
    SSS.CYFRVolcanoQuestCore
)

local request = folder:WaitForChild("QuestRequest")

local Service = {}

local started = false
local cooldown = {}

-- =====================================
-- SERVER RESPONSE
-- =====================================

local function failure(message)

    return {
        OK=false,
        Message=message
    }
end

local function snapshot(d)

    local result = Core.Snapshot(d)

    result.OK = true

    return result
end

-- =====================================
-- START QUEST SERVICE
-- =====================================

function Service.Start(getData,notify,save)

    if started then return end

    assert(type(getData)=="function")
    assert(type(notify)=="function")
    assert(type(save)=="function")

    started = true

    request.OnServerInvoke = function(
        p,action,id
    )

        local now = os.clock()

        if now-(cooldown[p] or -100)<.3 then

            return failure("Please wait.")
        end

        cooldown[p] = now

        if action~="Get"
            and action~="Claim"
            and action~="ClaimAll" then

            return failure("Invalid action.")
        end

        local d = getData(p)

        if type(d)~="table"
            or d.saveOK~=true then

            return failure("Data unavailable.")
        end

        if p:GetAttribute("CurrentWorld")~=3 then

            return failure("Visit Volcano Island.")
        end

        Core.Init(d)

        -- READ QUEST PROGRESS

        if action=="Get" then

            return snapshot(d)
        end

        -- CLAIM ONE QUEST

        local cash = 0
        local count = 0

        if action=="Claim" then

            local ok,result = Core.Claim(
                d,id,3
            )

            if not ok then

                return failure(result)
            end

            cash = result.Cash
            count = 1

        -- CLAIM ALL COMPLETED QUESTS

        elseif action=="ClaimAll" then

            local current = Core.Snapshot(d)

            local C = require(
                folder.QuestConfig
            )

            if current.ClaimableCash<=0 then

                return failure(
                    "No completed quests."
                )
            end

            if type(d.cash)~="number"
                or d.cash~=d.cash
                or d.cash<0
                or d.cash>
                    C.MaxCash-current.ClaimableCash then

                return failure(
                    "Cash limit reached."
                )
            end

            for _,questId in ipairs(C.Order) do

                local status =
                    current.Quests[questId]

                if status.Complete
                    and not status.Claimed then

                    local ok,result = Core.Claim(
                        d,questId,3
                    )

                    if ok then

                        cash += result.Cash
                        count += 1
                    end
                end
            end
        end

        if count==0 then

            return failure(
                "No rewards available."
            )
        end

        -- Rewards committed before saving.

        local result = snapshot(d)

        result.Reward = cash
        result.ClaimedNow = count
        result.Message = "Reward claimed!"

        task.defer(function()

            if p.Parent~=Players
                or getData(p)~=d then

                return
            end

            local ok,err = pcall(
                notify,p,
                "VOLCANO QUEST +"..cash.." CASH"
            )

            if not ok then
                warn("Quest notification:",err)
            end

            local saved,saveError =
                pcall(save,p)

            if not saved then
                warn("Quest save:",saveError)
            end
        end)

        return result
    end

    Players.PlayerRemoving:Connect(function(p)

        cooldown[p] = nil
    end)

    print("VOLCANO QUEST SERVICE READY!")
end

return Service

