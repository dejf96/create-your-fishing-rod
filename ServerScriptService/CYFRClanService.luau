
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")

local Core = require(
    script.Parent.CYFRClanCore
)

local folder = RS.CYFR.Clans
local Network = folder.Network

local Service = {}

Service.Version = "3.2.0H1"

local started = false
local getData
local onChanged
local canMutate

local requests = {}
local processing = {}

-- REQUEST PROTECTION

local function allow(player)

    local uid = player.UserId
    local now = os.clock()

    local entry = requests[uid]

    if not entry then

        entry = {
            Tokens = 8,
            Time = now
        }

        requests[uid] = entry
    end

    entry.Tokens = math.min(
        8,
        entry.Tokens+(now-entry.Time)*4
    )

    entry.Time = now

    if entry.Tokens<1 then
        return false
    end

    entry.Tokens -= 1

    return true
end

local function validId(id)

    return type(id)=="number"
        and id==id
        and id%1==0
        and math.abs(id)<9e15
        and id~=0
end

local function validString(value,maxLength)

    return type(value)=="string"
        and #value<=maxLength
end

local function dataFor(player)

    local d = getData(player)

    if type(d)~="table"
        or d.saveOK~=true then

        return nil
    end

    return d
end

-- SNAPSHOT

function Service.SendSnapshot(player)

    if player.Parent~=Players then
        return
    end

    local snapshot = Core.Snapshot(
        player.UserId
    )

    Network.Snapshot:FireClient(
        player,snapshot
    )
end

local function getAffected(clan)

    local result = {}

    if clan then

        for _,member in pairs(clan.Members) do

            result[member.UserId] = true
        end
    end

    return result
end

local function synchronize(affected)

    for uid in pairs(affected) do

        local player =
            Players:GetPlayerByUserId(uid)

        if player then

            local d = dataFor(player)

            if d then

                Core.SyncMembership(uid,d)

                local clan =
                    Core.GetPlayerClan(uid)

                player:SetAttribute(
                    "CYFRClanId",
                    clan and clan.Id or ""
                )

                player:SetAttribute(
                    "CYFRClanTag",
                    clan and clan.Tag or ""
                )

                player:SetAttribute(
                    "CYFRClanLevel",
                    clan and clan.Level or 0
                )
            end

            Service.SendSnapshot(player)
        end
    end
end

-- ACTION HANDLERS

local handlers = {}

handlers.Create = function(p,d,arg)

    if type(arg)~="table"
        or not validString(arg.Name,64)
        or not validString(arg.Tag,16) then

        return false,"Invalid clan options"
    end

    return Core.Create(p,d,{

        Name = arg.Name,
        Tag = arg.Tag,

        Emblem = arg.Emblem,
        Color = arg.Color
    })
end

handlers.Invite = function(p,d,arg)

    if not validId(arg) then
        return false,"Invalid player"
    end

    return Core.Invite(p.UserId,arg)
end

handlers.AcceptInvite = function(p,d,arg)

    if not validString(arg,64) then
        return false,"Invalid clan"
    end

    return Core.AcceptInvite(p,d,arg)
end

handlers.DeclineInvite = function(p,d,arg)

    if not validString(arg,64) then
        return false,"Invalid clan"
    end

    return Core.DeclineInvite(
        p.UserId,arg
    )
end

handlers.Leave = function(p,d)

    return Core.Leave(p.UserId,d)
end

handlers.Kick = function(p,d,arg)

    if not validId(arg) then
        return false,"Invalid player"
    end

    local target =
        Players:GetPlayerByUserId(arg)

    local targetData =
        target and dataFor(target)

    return Core.Kick(
        p.UserId,arg,targetData
    )
end

handlers.SetRole = function(p,d,arg)

    if type(arg)~="table"
        or not validId(arg.UserId)
        or not validString(arg.Role,16) then

        return false,"Invalid role"
    end

    return Core.SetRole(
        p.UserId,
        arg.UserId,
        arg.Role
    )
end

handlers.SetDescription = function(p,d,arg)

    if not validString(arg,160) then
        return false,"Invalid description"
    end

    return Core.SetDescription(p,arg)
end

handlers.SetEmblem = function(p,d,arg)

    if type(arg)~="table"
        or not validString(arg.Emblem,32) then

        return false,"Invalid emblem"
    end

    return Core.SetEmblem(
        p.UserId,
        arg.Emblem,
        arg.Color
    )
end

handlers.Transfer = function(p,d,arg)

    if not validId(arg) then
        return false,"Invalid player"
    end

    return Core.Transfer(
        p.UserId,arg
    )
end

handlers.Disband = function(p,d)

    return Core.Disband(p.UserId)
end

handlers.ClaimQuest = function(p,d,arg)

    if not validString(arg,100) then
        return false,"Invalid quest"
    end

    return Core.ClaimQuest(
        p.UserId,arg
    )
end

-- REQUEST PROCESSING

local function handle(player,action,arg)

    if type(action)~="string"
        or #action>32 then

        return
    end

    if not allow(player) then

        Network.Result:FireClient(
            player,false,"Please wait"
        )

        return
    end

    if action=="Snapshot" then

        Service.SendSnapshot(player)
        return
    end

    local handler = handlers[action]

    if not handler then

        Network.Result:FireClient(
            player,false,"Unknown action"
        )

        return
    end

    local uid = player.UserId

    if processing[uid] then

        Network.Result:FireClient(
            player,false,"Request in progress"
        )

        return
    end

    processing[uid] = true

    local success,ok,result = pcall(function()

        local d = dataFor(player)

        if not d then
            return false,"Player data unavailable"
        end

        -- Do not enable mutations before
        -- persistent storage is connected.

        if not canMutate(player,d,action) then

            return false,
                "Clan storage is not ready"
        end

        local oldClan =
            Core.GetPlayerClan(uid)

        local affected =
            getAffected(oldClan)

        affected[uid] = true

        local worked,response =
            handler(player,d,arg)

        if not worked then
            return false,response
        end

        local newClan =
            Core.GetPlayerClan(uid)

        for id in pairs(
            getAffected(newClan)
        ) do

            affected[id] = true
        end

        if action=="Invite"
            and validId(arg) then

            affected[arg] = true
        end

        -- Persistence integration callback.

        onChanged(
            player,
            action,
            oldClan,
            newClan,
            affected
        )

        synchronize(affected)

        return true,response
    end)

    processing[uid] = nil

    if not success then

        warn("CYFR ClanService:",ok)

        if player.Parent==Players then

            Network.Result:FireClient(
                player,false,
                "Clan service error"
            )
        end

        return
    end

    if player.Parent==Players then

        Network.Result:FireClient(
            player,ok,result
        )
    end
end

-- GAMEPLAY API

function Service.Record(player,action,amount)

    if not started then
        return false,"Service unavailable"
    end

    local d = dataFor(player)

    if not d then
        return false,"Data unavailable"
    end

    if not canMutate(player,d,"Activity") then
        return false,"Storage unavailable"
    end

    local clan =
        Core.GetPlayerClan(player.UserId)

    if not clan then
        return false,"Not in a clan"
    end

    local ok,result = Core.AwardXP(
        player.UserId,
        action,
        amount
    )

    if ok then

        onChanged(
            player,
            "Activity",
            clan,
            clan,
            getAffected(clan)
        )

        if result.LevelUp then

            synchronize(
                getAffected(clan)
            )
        end
    end

    return ok,result
end

function Service.GetMultiplier(player,perk)

    if not started then
        return 1
    end

    local d = dataFor(player)

    if not d
        or not canMutate(player,d,"Perk") then

        return 1
    end

    return Core.GetMultiplier(
        player.UserId,perk
    )
end

-- START SERVICE

function Service.Start(
    dataProvider,
    changeCallback,
    mutationGuard
)

    if started then
        return false,"Already started"
    end

    assert(type(dataProvider)=="function")
    assert(type(changeCallback)=="function")
    assert(type(mutationGuard)=="function")

    getData = dataProvider
    onChanged = changeCallback
    canMutate = mutationGuard

    started = true

    Network.Request.OnServerEvent:Connect(
        handle
    )

    Players.PlayerRemoving:Connect(
        function(player)

            requests[player.UserId] = nil
        end
    )

    print("CYFR CLAN NETWORK STARTED!")

    return true
end

return Service

