
local Players=game:GetService("Players")
local RunService=game:GetService("RunService")

local root=workspace:WaitForChild("VolcanoTravel300G")

local bases=workspace.CYFRWorld3
    .VolcanoStructures300C.Bases

local enter=root.EnterVolcano
local exit=root.ReturnCrystal

local assigned={}
local cooldown={}

local function setOwner(base,p)

    base:SetAttribute(
        "OwnerUserId",p and p.UserId or 0
    )

    local sign=base:FindFirstChild("OwnerSign")

    local label=sign and
        sign:FindFirstChild("OwnerText",true)

    if label then
        label.Text=p and
            (p.DisplayName.."'s Base")
            or "FREE BASE"
    end
end

local function release(p)

    local base=assigned[p]

    if base then

        setOwner(base,nil)
        assigned[p]=nil
    end

    p:SetAttribute("World3Base",nil)
end

local function assign(p)

    if assigned[p] then
        return assigned[p]
    end

    for i=1,8 do

        local base=bases["Base"..i]

        if base:GetAttribute("OwnerUserId")==0 then

            assigned[p]=base
            setOwner(base,p)

            p:SetAttribute("World3Base",i)

            return base
        end
    end

    return nil
end

local function eligible(p)

    if RunService:IsStudio() then
        return true
    end

    local stats=p:FindFirstChild("leaderstats")

    local rebirths=stats and (
        stats:FindFirstChild("Rebirths")
        or stats:FindFirstChild("Rebirth")
    )

    return rebirths
        and (rebirths:IsA("IntValue")
            or rebirths:IsA("NumberValue"))
        and rebirths.Value>=15
end

local function travel(p,portal,source,destination)

    if p.Parent~=Players then return end

    if (p:GetAttribute("CurrentWorld") or 1)
        ~=source then

        return
    end

    local character=p.Character

    local hrp=character and
        character:FindFirstChild("HumanoidRootPart")

    local humanoid=character and
        character:FindFirstChildOfClass("Humanoid")

    if not hrp or not humanoid
        or humanoid.Health<=0 then

        return
    end

    if (hrp.Position-portal.PortalEnergy.Position)
        .Magnitude>15 then

        return
    end

    local now=os.clock()

    if now-(cooldown[p] or -100)<3 then
        return
    end

    cooldown[p]=now

    local target

    if destination==3 then

        if not eligible(p) then
            return
        end

        local base=assign(p)

        if not base then
            return
        end

        target=base.PlayerSpawn.CFrame
            *CFrame.new(0,3,0)

    else

        target=enter.Arrival.CFrame
    end

    p:SetAttribute("CurrentWorld",destination)

    character:PivotTo(target)

    hrp.AssemblyLinearVelocity=Vector3.zero
    hrp.AssemblyAngularVelocity=Vector3.zero
end

for _,base in ipairs(bases:GetChildren()) do
    setOwner(base,nil)
end

enter.PortalEnergy.VolcanoTravelPrompt
    .Triggered:Connect(function(p)

        travel(p,enter,2,3)
    end)

exit.PortalEnergy.VolcanoTravelPrompt
    .Triggered:Connect(function(p)

        travel(p,exit,3,2)
    end)

local function setup(p)

    p.CharacterAdded:Connect(function(character)

        local hrp=character:WaitForChild(
            "HumanoidRootPart",10
        )

        if not hrp then return end

        task.wait(.5)

        if p.Character~=character then return end

        if p:GetAttribute("CurrentWorld")==3 then

            local base=assign(p)

            if base then

                character:PivotTo(
                    base.PlayerSpawn.CFrame
                    *CFrame.new(0,3,0)
                )
            end
        end
    end)
end

Players.PlayerAdded:Connect(setup)

for _,p in ipairs(Players:GetPlayers()) do
    setup(p)
end

Players.PlayerRemoving:Connect(function(p)

    release(p)
    cooldown[p]=nil
end)

print("CYFR VOLCANO TRAVEL LOADED!")

