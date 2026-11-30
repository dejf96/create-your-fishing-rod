local Players=game:GetService("Players")
local RS=game:GetService("RunService")
local bases=workspace.CYFRWorld2.Bases

local assigned={}

local function assign(p)
    if assigned[p] then return end
    if p:GetAttribute("CurrentWorld")~=2 then return end

    if not RS:IsStudio()
        and (p:GetAttribute("Rebirths") or 0)<5 then
        return
    end

    for _,base in ipairs(bases:GetChildren()) do
        if not base:GetAttribute("Owner") then
            base:SetAttribute("Owner",p.UserId)
            assigned[p]=base

            p:SetAttribute("World2Base",base.Name)

            base.Sign.BillboardGui.TextLabel.Text=
                p.DisplayName.."'s Crystal Base"

            return
        end
    end

    warn("No free Crystal Base for "..p.Name)
end

local function setup(p)
    p:GetAttributeChangedSignal("CurrentWorld"):Connect(function()
        assign(p)
    end)

    assign(p)
end

Players.PlayerAdded:Connect(setup)

for _,p in ipairs(Players:GetPlayers()) do
    setup(p)
end

Players.PlayerRemoving:Connect(function(p)
    local base=assigned[p]

    if base then
        base:SetAttribute("Owner",nil)

        base.Sign.BillboardGui.TextLabel.Text=
            "FREE CRYSTAL BASE"
    end

    assigned[p]=nil
end)

print("CYFR WORLD 2 BASE SYSTEM LOADED!")
