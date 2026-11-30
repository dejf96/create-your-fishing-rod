local Players=game:GetService("Players")
local folder=workspace:WaitForChild("WorldTravel200B")
local world2=workspace:WaitForChild("CYFRWorld2")
local notice=game.ReplicatedStorage:WaitForChild("CYFRWorldNotice")

local REQUIRED_REBIRTHS=5
local cooldown={}

local function setup(p)
    p:SetAttribute("CurrentWorld",1)

    p.CharacterAdded:Connect(function()
        p:SetAttribute("CurrentWorld",1)
    end)
end

Players.PlayerAdded:Connect(setup)

for _,p in ipairs(Players:GetPlayers()) do
    setup(p)
end

Players.PlayerRemoving:Connect(function(p)
    cooldown[p]=nil
end)

local function travel(p,source,target,worldId)

    local char=p.Character
    local root=char and char:FindFirstChild("HumanoidRootPart")
    local hum=char and char:FindFirstChildOfClass("Humanoid")

    if not root or not hum or hum.Health<=0 then return end

    if (root.Position-source.Position).Magnitude>18 then
        return
    end

    if os.clock()-(cooldown[p] or -100)<2 then
        return
    end

    if worldId==2 then
        local rebirths=p:GetAttribute("Rebirths") or 0

        if rebirths<REQUIRED_REBIRTHS and not game:GetService("RunService"):IsStudio() then
            notice:FireClient(p,
                "Crystal Island requires "..REQUIRED_REBIRTHS.." Rebirths!",
                false
            )
            return
        end
    end

    cooldown[p]=os.clock()

    root.AssemblyLinearVelocity=Vector3.zero
    root.AssemblyAngularVelocity=Vector3.zero

    char:PivotTo(target.CFrame*CFrame.new(0,3,0))

    p:SetAttribute("CurrentWorld",worldId)

    notice:FireClient(p,
        worldId==2 and "Welcome to Crystal Island!"
        or "Welcome back to World 1!",
        true
    )
end

local enter=folder.EnterWorld2
local exit=folder.ReturnWorld1

enter.ProximityPrompt.Triggered:Connect(function(p)
    travel(p,enter,world2.ArrivalPoint,2)
end)

exit.ProximityPrompt.Triggered:Connect(function(p)
    travel(p,exit,folder.World1Arrival,1)
end)

print("CYFR WORLD TRAVEL LOADED!")
