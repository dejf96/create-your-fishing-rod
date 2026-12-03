
local RS=game:GetService("ReplicatedStorage")
local RunService=game:GetService("RunService")

local folder=RS.CYFR.Bosses

local Config=require(folder.BossConfig)

local Core=require(
    game.ServerScriptService.CYFRBossCore
)

local Events={}

local RNG=Random.new()

local active={}
local nextSpawn={}
local started=false

local container=nil

local changed=Instance.new("BindableEvent")
local finished=Instance.new("BindableEvent")

Events.Changed=changed.Event
Events.Finished=finished.Event

local function now()

    return workspace:GetServerTimeNow()
end

local function validWorld(world)

    return world==1 or world==2
end

local function getState(world)

    return folder.EventState:FindFirstChild(
        "World"..world
    )
end

-- WORLD POSITION

function Events.GetWorldOrigin(world)

    if not validWorld(world) then
        return nil
    end

    local worldModel=workspace:FindFirstChild(

        world==1
        and "CYFRWorld"
        or "CYFRWorld2"
    )

    if not worldModel then return nil end

    local origin=worldModel:GetAttribute("Origin")

    if typeof(origin)=="Vector3" then

        return origin
    end

    if typeof(origin)=="CFrame" then

        return origin.Position
    end

    local value=worldModel:FindFirstChild("Origin")

    if value and value:IsA("Vector3Value") then

        return value.Value
    end

    if value and value:IsA("CFrameValue") then

        return value.Value.Position
    end

    -- EXISTING WORLD CENTER FALLBACK

    return world==1
        and Vector3.new(0,0,0)
        or Vector3.new(2000,0,0)
end

-- DETECT LAKE WATER HEIGHT

function Events.GetSpawnPosition(world)

    local origin=Events.GetWorldOrigin(world)

    if not origin then return nil end

    local params=RaycastParams.new()

    params.FilterType=
        Enum.RaycastFilterType.Include

    params.FilterDescendantsInstances={
        workspace.Terrain
    }

    params.IgnoreWater=false

    local result=workspace:Raycast(

        origin+Vector3.new(0,150,0),

        Vector3.new(0,-300,0),

        params
    )

    local waterHeight=origin.Y+3

    if result
        and result.Material==Enum.Material.Water then

        waterHeight=result.Position.Y
    end

    return Vector3.new(

        origin.X,
        waterHeight,
        origin.Z
    )
end

-- MODEL CONTAINER

local function getContainer()

    if container and container.Parent then

        return container
    end

    container=workspace:FindFirstChild(
        "CYFRActiveBosses"
    )

    if not container then

        container=Instance.new("Folder")
        container.Name="CYFRActiveBosses"
        container.Parent=workspace
    end

    assert(container:IsA("Folder"),
        "Invalid boss container")

    return container
end

-- UPDATE REPLICATED STATE

local function publish(world)

    local state=getState(world)

    if not state then return end

    local entry=active[world]

    if not entry then

        state:SetAttribute("State","Waiting")
        state:SetAttribute("BossId","")
        state:SetAttribute("BossUID","")
        state:SetAttribute("BossName","")
        state:SetAttribute("Rarity","")
        state:SetAttribute("Health",0)
        state:SetAttribute("MaxHealth",0)
        state:SetAttribute("EndsAt",0)
        state:SetAttribute("Participants",0)

        state:SetAttribute(

            "NextSpawnAt",

            nextSpawn[world] or 0
        )

        return
    end

    local boss=entry.Boss
    local snapshot=Core.Snapshot(boss)

    state:SetAttribute("State",snapshot.State)
    state:SetAttribute("BossId",snapshot.Id)
    state:SetAttribute("BossUID",snapshot.UID)
    state:SetAttribute("BossName",snapshot.Name)
    state:SetAttribute("Rarity",snapshot.Rarity)
    state:SetAttribute("Health",snapshot.Health)
    state:SetAttribute("MaxHealth",snapshot.MaxHealth)
    state:SetAttribute("EndsAt",snapshot.EndsAt)
    state:SetAttribute("Participants",snapshot.Participants)
    state:SetAttribute("NextSpawnAt",0)

    if entry.Model and entry.Model.Parent then

        entry.Model:SetAttribute(
            "Health",snapshot.Health
        )

        entry.Model:SetAttribute(
            "State",snapshot.State
        )
    end
end

-- SCHEDULE NEXT EVENT

local function schedule(world,delayTime)

    local delay=delayTime or RNG:NextInteger(

        Config.EventIntervalMin,
        Config.EventIntervalMax
    )

    nextSpawn[world]=now()+delay

    publish(world)
end

-- TEMPORARY WORLD HEALTH BAR

local function createHealthBar(model,boss)

    local cfg=Config.Bosses[boss.Id]

    local _,size=model:GetBoundingBox()

    local gui=Instance.new("BillboardGui")

    gui.Name="BossHealthBar"
    gui.Adornee=model.PrimaryPart

    gui.Size=UDim2.fromOffset(300,92)

    gui.StudsOffsetWorldSpace=Vector3.new(

        0,size.Y+5,0
    )

    gui.AlwaysOnTop=true
    gui.MaxDistance=250
    gui.LightInfluence=0

    gui.Parent=model.PrimaryPart

    local background=Instance.new("Frame")

    background.Size=UDim2.fromScale(1,1)

    background.BackgroundColor3=
        Color3.fromRGB(17,19,29)

    background.BackgroundTransparency=.12
    background.BorderSizePixel=0

    background.Parent=gui

    local corner=Instance.new("UICorner")
    corner.CornerRadius=UDim.new(0,10)
    corner.Parent=background

    local stroke=Instance.new("UIStroke")
    stroke.Color=cfg.Color
    stroke.Thickness=2
    stroke.Parent=background

    local function label(name,text,y,height,color,size)

        local object=Instance.new("TextLabel")

        object.Name=name
        object.Text=text

        object.Size=UDim2.new(1,-12,0,height)
        object.Position=UDim2.fromOffset(6,y)

        object.BackgroundTransparency=1
        object.TextColor3=color
        object.TextSize=size
        object.Font=Enum.Font.GothamBold

        object.Parent=background

        return object
    end

    label(

        "BossName",
        string.upper(cfg.Name),
        3,25,cfg.Color,18
    )

    label(

        "Rarity",
        string.upper(cfg.Rarity).." BOSS",
        27,16,
        Color3.fromRGB(255,215,75),
        12
    )

    local track=Instance.new("Frame")

    track.Name="HealthTrack"

    track.Size=UDim2.new(1,-20,0,17)
    track.Position=UDim2.fromOffset(10,48)

    track.BackgroundColor3=
        Color3.fromRGB(50,25,30)

    track.BorderSizePixel=0
    track.ClipsDescendants=true
    track.Parent=background

    local fill=Instance.new("Frame")

    fill.Name="Fill"
    fill.Size=UDim2.fromScale(1,1)

    fill.BackgroundColor3=
        Color3.fromRGB(235,55,65)

    fill.BorderSizePixel=0
    fill.Parent=track

    local health=label(

        "Health",
        tostring(boss.Health).." HP",
        67,20,
        Color3.fromRGB(255,255,255),
        13
    )

    return {

        Fill=fill,
        Health=health
    }
end

local function updateHealthBar(entry)

    local boss=entry.Boss
    local ui=entry.HealthBar

    if not ui then return end

    ui.Fill.Size=UDim2.fromScale(

        math.clamp(
            boss.Health/boss.MaxHealth,0,1
        ),

        1
    )

    ui.Health.Text=

        tostring(boss.Health)

        .." / "

        ..tostring(boss.MaxHealth)

        .." HP"
end

-- SPAWN A BOSS

function Events.Spawn(world,id)

    if not validWorld(world) then

        return false,"Invalid world"
    end

    if active[world] then

        return false,"Boss already active"
    end

    id=id or Core.Roll(world)

    local cfg=Config.Bosses[id]

    if not cfg or cfg.World~=world then

        return false,"Invalid boss"
    end

    local template=folder.BossModels:FindFirstChild(id)

    if not template or not template.PrimaryPart then

        return false,"Missing boss model"
    end

    local position=Events.GetSpawnPosition(world)

    if not position then

        return false,"Missing lake position"
    end

    local boss=Core.Create(id,now())

    if not boss then

        return false,"Boss creation failed"
    end

    local model=template:Clone()

    model.Name=id

    model:SetAttribute("BossUID",boss.UID)
    model:SetAttribute("BossId",id)
    model:SetAttribute("WorldId",world)
    model:SetAttribute("Health",boss.Health)
    model:SetAttribute("MaxHealth",boss.MaxHealth)
    model:SetAttribute("State","Active")
    model:SetAttribute("EndsAt",boss.EndsAt)

    model:PivotTo(CFrame.new(position))

    local healthBar=createHealthBar(model,boss)

    model.Parent=getContainer()

    active[world]={

        Boss=boss,
        Model=model,
        HealthBar=healthBar
    }

    nextSpawn[world]=nil

    updateHealthBar(active[world])
    publish(world)

    changed:Fire(world,Core.Snapshot(boss))

    print(

        "[BOSS EVENT] World "..world

        .." | "..cfg.Name

        .." | "..boss.Health.." HP"
    )

    return true,boss.UID
end

-- SERVER-ONLY ACTIVE BOSS ACCESS

function Events.GetActive(world)

    local entry=active[world]

    if not entry then return nil end

    return entry.Boss,entry.Model
end

function Events.GetSnapshot(world)

    local entry=active[world]

    if not entry then return nil end

    return Core.Snapshot(entry.Boss)
end

-- FINISH AN ENCOUNTER

local function finish(world)

    local entry=active[world]

    if not entry then return end

    local boss=entry.Boss

    if boss.State=="Active" then return end

    active[world]=nil

    -- FUTURE REWARD SYSTEM HOOK

    finished:Fire(world,boss)

    changed:Fire(world,Core.Snapshot(boss))

    if entry.Model then

        entry.Model:Destroy()
    end

    print(

        "[BOSS EVENT END] "

        ..boss.Id

        .." | "..boss.State
    )

    schedule(world)
end

-- SERVER DAMAGE INTEGRATION POINT

function Events.Hit(world,uid,userId,damage)

    local entry=active[world]

    if not entry then

        return false,"No active boss"
    end

    local boss=entry.Boss

    if uid~=boss.UID then

        return false,"Encounter changed"
    end

    local ok,result=Core.Hit(

        boss,userId,damage,now()
    )

    if ok then

        updateHealthBar(entry)
        publish(world)

        changed:Fire(
            world,Core.Snapshot(boss)
        )
    end

    if boss.State~="Active" then

        finish(world)
    end

    return ok,result
end

-- EVENT SCHEDULER

function Events.Start()

    if started then return end

    started=true

    getContainer()

    for world=1,2 do

        if RunService:IsStudio() then

            schedule(world,10)

        else

            schedule(world)
        end
    end

    task.spawn(function()

        while started do

            for world=1,2 do

                local success,err=pcall(function()

                    local entry=active[world]

                    if entry then

                        if not entry.Model
                            or not entry.Model.Parent then

                            entry.Boss.State="Expired"
                        end

                        local state=Core.Tick(

                            entry.Boss,now()
                        )

                        if state~="Active" then

                            finish(world)
                        end

                    elseif nextSpawn[world]
                        and now()>=nextSpawn[world] then

                        local ok,message=Events.Spawn(world)

                        if not ok then

                            warn(
                                "[BOSS SPAWN]",message
                            )

                            schedule(world,30)
                        end
                    end
                end)

                if not success then

                    warn("[BOSS SCHEDULER]",err)

                    if not active[world] then

                        schedule(world,30)
                    end
                end
            end

            task.wait(.5)
        end
    end)

    print("[BOSS EVENTS] Scheduler started")
end

return Events

