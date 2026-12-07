local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")

local C = require(
    RS.CYFR.Achievements.AchievementConfig
)

local Core = require(
    SSS.CYFRAchievementCore
)

local Titles = {}

Titles.Version = "3.1.0E"

local started = false
local connections = {}

local function removeTitle(character)

    if not character then return end

    local head = character:FindFirstChild("Head")

    if not head then return end

    local old = head:FindFirstChild(
        "CYFRAchievementTitle"
    )

    if old then
        old:Destroy()
    end
end

function Titles.Apply(player,d)

    local character = player.Character

    removeTitle(character)

    player:SetAttribute("CYFRTitle","")
    player:SetAttribute("CYFRTitleId","")

    if type(d)~="table"
        or d.saveOK~=true then

        return false
    end

    local id = d.achievementEquippedTitle

    if not Core.HasTitle(d,id) then
        return false
    end

    local title = C.Titles[id]

    player:SetAttribute("CYFRTitle",title.Name)
    player:SetAttribute("CYFRTitleId",id)

    if not character then return true end

    local head = character:FindFirstChild("Head")

    if not head then return true end

    local billboard = Instance.new("BillboardGui")

    billboard.Name = "CYFRAchievementTitle"
    billboard.Adornee = head
    billboard.Size = UDim2.fromOffset(230,34)
    billboard.StudsOffsetWorldSpace =
        Vector3.new(0,3.2,0)

    billboard.MaxDistance = 70
    billboard.AlwaysOnTop = true
    billboard.LightInfluence = 0

    local text = Instance.new("TextLabel")

    text.Size = UDim2.fromScale(1,1)
    text.BackgroundTransparency = 1

    text.Text = title.Tier==5
        and "★ "..title.Name.." ★"
        or title.Name

    text.TextColor3 = title.Color
    text.TextSize = 17
    text.Font = Enum.Font.GothamBold
    text.TextStrokeColor3 = Color3.new(0,0,0)
    text.TextStrokeTransparency = .2

    text.Parent = billboard
    billboard.Parent = head

    return true
end

function Titles.Start(getData)

    assert(type(getData)=="function")

    if started then return end
    started = true

    local function bind(player)

        if connections[player] then return end

        local function applyCharacter(character)

            local head = character:WaitForChild(
                "Head",10
            )

            if not head
                or player.Character~=character then

                return
            end

            -- Wait for existing player data.

            for _=1,60 do

                if player.Parent~=Players
                    or player.Character~=character then

                    return
                end

                local d = getData(player)

                if d and d.saveOK==true then

                    Titles.Apply(player,d)
                    return
                end

                task.wait(.5)
            end
        end

        connections[player] =
            player.CharacterAdded:Connect(
                applyCharacter
            )

        if player.Character then

            task.spawn(
                applyCharacter,
                player.Character
            )
        end
    end

    Players.PlayerAdded:Connect(bind)

    Players.PlayerRemoving:Connect(function(player)

        local connection = connections[player]

        if connection then

            connection:Disconnect()
            connections[player] = nil
        end
    end)

    for _,player in ipairs(Players:GetPlayers()) do
        bind(player)
    end
end

return Titles
