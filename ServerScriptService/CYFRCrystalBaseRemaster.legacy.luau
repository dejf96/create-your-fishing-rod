local Players=game:GetService("Players")
local bases=workspace.CYFRWorld2.Bases

local function refresh(base)

    local owner=base:GetAttribute("Owner")
    local player=owner and
        Players:GetPlayerByUserId(owner)

    local level=player and
        player:GetAttribute("CrystalBaseLevel") or 1

    level=math.clamp(level,1,5)

    base:SetAttribute("BaseLevel",level)

    local limit=2+level*2

    for i=1,12 do

        local stand=base:FindFirstChild("Stand"..i)

        if stand then

            local unlocked=i<=limit

            stand.Transparency=unlocked and 0 or 1
            stand.CanCollide=unlocked
            stand.CanTouch=unlocked
            stand.CanQuery=unlocked

            for _,o in ipairs(stand:GetChildren()) do
                if o:IsA("BasePart") then
                    o.Transparency=unlocked and 0 or 1
                end
            end
        end
    end
end

for _,base in ipairs(bases:GetChildren()) do
    base:GetAttributeChangedSignal("Owner"):Connect(function()
        refresh(base)
    end)

    refresh(base)
end

local function setup(p)

    local function update()
        for _,base in ipairs(bases:GetChildren()) do
            if base:GetAttribute("Owner")==p.UserId then
                refresh(base)
            end
        end
    end

    p:GetAttributeChangedSignal("CrystalBaseLevel"):Connect(update)
    p:GetAttributeChangedSignal("World2Base"):Connect(update)

    update()
end

Players.PlayerAdded:Connect(setup)

for _,p in ipairs(Players:GetPlayers()) do
    setup(p)
end

print("CYFR CRYSTAL BASE REMASTER LOADED!")
