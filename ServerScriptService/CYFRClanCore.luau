local RS = game:GetService("ReplicatedStorage")
local Http = game:GetService("HttpService")
local TextService = game:GetService("TextService")
local Players = game:GetService("Players")

local C = require(
    RS.CYFR.Clans.ClanConfig
)

local Core = {}

Core.Version = "3.2.0B"

local clans = {}
local names = {}
local tags = {}
local memberships = {}

local creating = {}
local lastCreation = {}

-- VALIDATION

local function finite(n)

    return type(n)=="number"
        and n==n
        and math.abs(n)<math.huge
end

local function validData(d)

    return type(d)=="table"
        and d.saveOK==true
        and finite(d.cash)
        and d.cash>=0
        and d.cash<=C.MaxCash
end

local function trim(value)

    return value:match("^%s*(.-)%s*$")
end

local function filterText(player,value)

    local ok,result = pcall(function()

        local filtered = TextService:FilterStringAsync(
            value,
            player.UserId,
            Enum.TextFilterContext.PublicChat
        )

        return filtered:GetNonChatStringForBroadcastAsync()
    end)

    if not ok or type(result)~="string" then
        return nil
    end

    return result
end

local function validName(name)

    return type(name)=="string"
        and #name>=C.MinNameLength
        and #name<=C.MaxNameLength
        and name:match("^[%w _%-]+$")~=nil
        and name:match("%a")~=nil
end

local function validTag(tag)

    return type(tag)=="string"
        and #tag>=C.MinTagLength
        and #tag<=C.MaxTagLength
        and tag:match("^[A-Z0-9]+$")~=nil
end

local function validColor(color)

    return finite(color)
        and color%1==0
        and C.EmblemColors[color]~=nil
end

-- CLAN LOOKUP

function Core.GetClan(id)

    if type(id)~="string" then
        return nil
    end

    return clans[id]
end

function Core.GetPlayerClan(userId)

    local id = memberships[userId]

    return id and clans[id] or nil
end

function Core.GetRole(userId)

    local clan = Core.GetPlayerClan(userId)

    if not clan then
        return nil
    end

    local member = clan.Members[tostring(userId)]

    return member and member.Role
end

function Core.GetMemberCount(clan)

    local count = 0

    for _ in pairs(clan.Members) do
        count += 1
    end

    return count
end

function Core.HasPermission(userId,permission)

    return C.HasPermission(
        Core.GetRole(userId),
        permission
    )
end

-- CREATE CLAN

local function createInternal(player,d,options)

    local uid = player.UserId

    if player.Parent~=Players then
        return false,"Player unavailable"
    end

    if not validData(d) then
        return false,"Data unavailable"
    end

    if memberships[uid] then
        return false,"Already in a clan"
    end

    if d.cash<C.CreatePrice then
        return false,"Not enough cash"
    end

    if type(options)~="table" then
        return false,"Invalid options"
    end

    local now = os.time()

    if lastCreation[uid]
        and now-lastCreation[uid]<C.CreateCooldown then

        return false,"Creation cooldown"
    end

    if type(options.Name)~="string"
        or type(options.Tag)~="string" then

        return false,"Invalid name or tag"
    end

    if #options.Name>64 or #options.Tag>16 then
        return false,"Invalid text length"
    end

    local name = trim(options.Name)
    local tag = trim(options.Tag):upper()

    local emblem = options.Emblem or "Shield"
    local color = options.Color or 1

    if not validName(name) then
        return false,"Invalid clan name"
    end

    if not validTag(tag) then
        return false,"Invalid clan tag"
    end

    if type(emblem)~="string"
        or not C.Emblems[emblem] then

        return false,"Invalid emblem"
    end

    if not validColor(color) then
        return false,"Invalid color"
    end

    local nameKey = name:lower()

    if names[nameKey] then
        return false,"Name already taken"
    end

    if tags[tag] then
        return false,"Tag already taken"
    end

    -- FILTER USER-GENERATED TEXT

    local filteredName = filterText(player,name)
    local filteredTag = filterText(player,tag)

    if filteredName~=name
        or filteredTag~=tag then

        return false,"Name or tag rejected"
    end

    -- RECHECK AFTER FILTERING YIELDS

    if player.Parent~=Players
        or not validData(d) then

        return false,"Data unavailable"
    end

    if memberships[uid] then
        return false,"Already in a clan"
    end

    if names[nameKey] or tags[tag] then
        return false,"Name or tag already taken"
    end

    if d.cash<C.CreatePrice then
        return false,"Not enough cash"
    end

    local id = Http:GenerateGUID(false)

    local clan = {

        Id = id,

        Name = filteredName,
        Tag = filteredTag,

        Description = "",

        Emblem = emblem,
        Color = color,

        OwnerUserId = uid,

        CreatedAt = os.time(),

        Level = C.StartLevel,
        XP = C.StartXP,
        LifetimeXP = 0,

        Members = {

            [tostring(uid)] = {

                UserId = uid,
                Name = player.Name,
                Role = "Leader",

                JoinedAt = os.time(),

                Contribution = 0,
                DailyXP = 0,
                DailyPeriod = C.GetDailyPeriod()
            }
        },

        Stats = {
            Catches = 0,
            Crafts = 0,
            Chests = 0,
            Enchants = 0,
            BossKills = 0,
            Rebirths = 0
        },

        Quests = {
            Daily = {},
            Weekly = {}
        }
    }

    -- SERVER TRANSACTION: NO YIELD

    d.cash -= C.CreatePrice

    clans[id] = clan
    names[nameKey] = id
    tags[tag] = id

    memberships[uid] = id

    d.clanId = id

    lastCreation[uid] = os.time()

    return true,id
end

function Core.Create(player,d,options)

    if typeof(player)~="Instance"
        or not player:IsA("Player") then

        return false,"Invalid player"
    end

    local uid = player.UserId

    if creating[uid] then
        return false,"Creation in progress"
    end

    creating[uid] = true

    local ok,success,result = pcall(
        createInternal,
        player,d,options
    )

    creating[uid] = nil

    if not ok then

        warn("Clan creation:",success)

        return false,"Clan creation failed"
    end

    return success,result
end

-- UPDATE CLAN DESCRIPTION

function Core.SetDescription(player,description)

    local uid = player.UserId
    local clan = Core.GetPlayerClan(uid)

    if not clan
        or not Core.HasPermission(uid,"Edit") then

        return false,"Permission denied"
    end

    if type(description)~="string"
        or #description>C.MaxDescriptionLength then

        return false,"Invalid description"
    end

    local filtered = ""

    if description~="" then

        filtered = filterText(
            player,description
        )

        if not filtered then
            return false,"Filtering failed"
        end
    end

    if Core.GetPlayerClan(uid)~=clan
        or not Core.HasPermission(uid,"Edit") then

        return false,"Permission changed"
    end

    clan.Description = filtered

    return true
end

-- UPDATE EMBLEM

function Core.SetEmblem(userId,emblem,color)

    local clan = Core.GetPlayerClan(userId)

    if not clan
        or not Core.HasPermission(userId,"Edit") then

        return false,"Permission denied"
    end

    if type(emblem)~="string"
        or not C.Emblems[emblem]
        or not validColor(color) then

        return false,"Invalid emblem"
    end

    clan.Emblem = emblem
    clan.Color = color

    return true
end

-- TRANSFER LEADERSHIP

function Core.Transfer(userId,targetId)

    local clan = Core.GetPlayerClan(userId)

    if not clan
        or clan.OwnerUserId~=userId then

        return false,"Leader only"
    end

    if not finite(targetId)
        or targetId%1~=0
        or targetId==userId then

        return false,"Invalid target"
    end

    local target = clan.Members[tostring(targetId)]

    if not target then
        return false,"Member not found"
    end

    local owner = clan.Members[tostring(userId)]

    if not owner then
        return false,"Invalid clan data"
    end

    owner.Role = "CoLeader"
    target.Role = "Leader"

    clan.OwnerUserId = targetId

    return true
end

-- DISBAND CLAN

function Core.Disband(userId)

    local clan = Core.GetPlayerClan(userId)

    if not clan
        or clan.OwnerUserId~=userId then

        return false,"Leader only"
    end

    for _,member in pairs(clan.Members) do

        memberships[member.UserId] = nil
    end

    names[clan.Name:lower()] = nil
    tags[clan.Tag] = nil

    clans[clan.Id] = nil

    return true,clan.Id
end

-- SAFE CLIENT SNAPSHOT

function Core.Snapshot(userId)

    local clan = Core.GetPlayerClan(userId)

    if not clan then

        return {
            InClan = false,
            CreatePrice = C.CreatePrice
        }
    end

    local rank = C.GetRank(clan.Level)

    local members = {}

    for _,member in pairs(clan.Members) do

        table.insert(members,{

            UserId = member.UserId,
            Name = member.Name,
            Role = member.Role,

            Contribution =
                member.Contribution or 0,

            JoinedAt = member.JoinedAt,

            Online = Players:GetPlayerByUserId(
                member.UserId
            )~=nil
        })
    end

    table.sort(members,function(a,b)

        local ap = C.Roles[a.Role].Power
        local bp = C.Roles[b.Role].Power

        if ap~=bp then
            return ap>bp
        end

        if a.Contribution~=b.Contribution then
            return a.Contribution>b.Contribution
        end

        return a.UserId<b.UserId
    end)

    return {

        InClan = true,

        Id = clan.Id,
        Name = clan.Name,
        Tag = clan.Tag,

        Description = clan.Description,

        Emblem = clan.Emblem,
        Color = clan.Color,

        OwnerUserId = clan.OwnerUserId,

        Role = Core.GetRole(userId),

        Level = clan.Level,
        XP = clan.XP,

        RequiredXP =
            C.GetRequiredXP(clan.Level),

        Rank = rank.Name,
        RankColor = rank.Color,

        MemberCount = #members,

        MemberLimit =
            C.GetMemberLimit(clan.Level),

        Members = members,

        CreatedAt = clan.CreatedAt
    }
end


-- CLANMEMBERS320C

local invitations = {}
local joinCooldowns = {}
local inviteCooldowns = {}

local Network = RS.CYFR.Clans.Network

local function validUserId(id)

    return type(id)=="number"
        and id==id
        and id>0
        and id%1==0
        and id<9e15
end

local function getInvitations(userId)

    local list = invitations[userId] or {}

    invitations[userId] = list

    local now = os.time()

    for id,invite in pairs(list) do

        if invite.ExpiresAt<=now
            or not clans[id] then

            list[id] = nil
        end
    end

    return list
end

local function canJoin(userId)

    if memberships[userId] then
        return false,"Already in a clan"
    end

    local remaining =
        (joinCooldowns[userId] or 0)-os.time()

    if remaining>0 then

        return false,
            "Join cooldown: "..remaining.."s"
    end

    return true
end

-- SEND INVITATION

function Core.Invite(userId,targetId)

    if not validUserId(targetId)
        or userId==targetId then

        return false,"Invalid target"
    end

    local clan = Core.GetPlayerClan(userId)

    if not clan
        or not Core.HasPermission(userId,"Invite") then

        return false,"Permission denied"
    end

    local target = Players:GetPlayerByUserId(
        targetId
    )

    if not target then
        return false,"Player is offline"
    end

    local allowed,reason = canJoin(targetId)

    if not allowed then
        return false,reason
    end

    if Core.GetMemberCount(clan)>=
        C.GetMemberLimit(clan.Level) then

        return false,"Clan is full"
    end

    local now = os.clock()

    if now-(inviteCooldowns[userId] or -10)<2 then

        return false,"Please wait"
    end

    local list = getInvitations(targetId)

    if list[clan.Id] then
        return false,"Invitation already sent"
    end

    local count = 0

    for _ in pairs(list) do
        count += 1
    end

    if count>=C.MaxPendingInvites then
        return false,"Too many invitations"
    end

    inviteCooldowns[userId] = now

    local invite = {

        ClanId = clan.Id,
        ClanName = clan.Name,
        ClanTag = clan.Tag,

        InvitedBy = userId,

        Level = clan.Level,

        ExpiresAt =
            os.time()+C.InviteDuration
    }

    list[clan.Id] = invite

    Network.Invitation:FireClient(
        target,table.clone(invite)
    )

    return true
end

-- GET ACTIVE INVITATIONS

function Core.GetInvitations(userId)

    local result = {}

    for _,invite in pairs(
        getInvitations(userId)
    ) do

        table.insert(
            result,table.clone(invite)
        )
    end

    table.sort(result,function(a,b)

        return a.ExpiresAt<b.ExpiresAt
    end)

    return result
end

-- ACCEPT INVITATION

function Core.AcceptInvite(player,d,clanId)

    if player.Parent~=Players
        or type(d)~="table"
        or d.saveOK~=true then

        return false,"Data unavailable"
    end

    if type(clanId)~="string"
        or #clanId>64 then

        return false,"Invalid clan"
    end

    local uid = player.UserId

    local allowed,reason = canJoin(uid)

    if not allowed then
        return false,reason
    end

    local list = getInvitations(uid)
    local invite = list[clanId]

    if not invite then
        return false,"Invitation expired"
    end

    local clan = clans[clanId]

    if not clan then
        return false,"Clan no longer exists"
    end

    if memberships[invite.InvitedBy]~=clanId
        or not Core.HasPermission(
            invite.InvitedBy,"Invite"
        ) then

        list[clanId] = nil

        return false,"Invitation no longer valid"
    end

    if Core.GetMemberCount(clan)>=
        C.GetMemberLimit(clan.Level) then

        return false,"Clan is full"
    end

    clan.Members[tostring(uid)] = {

        UserId = uid,
        Name = player.Name,
        Role = "Member",

        JoinedAt = os.time(),

        Contribution = 0,
        DailyXP = 0,

        DailyPeriod = C.GetDailyPeriod()
    }

    memberships[uid] = clanId

    d.clanId = clanId

    invitations[uid] = nil

    return true,clanId
end

-- DECLINE INVITATION

function Core.DeclineInvite(userId,clanId)

    if type(clanId)~="string"
        or #clanId>64 then

        return false,"Invalid clan"
    end

    local list = getInvitations(userId)

    if not list[clanId] then
        return false,"Invitation not found"
    end

    list[clanId] = nil

    return true
end

-- REMOVE MEMBER

local function removeMember(clan,userId,d)

    clan.Members[tostring(userId)] = nil

    memberships[userId] = nil

    joinCooldowns[userId] =
        os.time()+C.JoinCooldown

    if type(d)=="table" then
        d.clanId = ""
    end
end

-- LEAVE CLAN

function Core.Leave(userId,d)

    local clan = Core.GetPlayerClan(userId)

    if not clan then
        return false,"Not in a clan"
    end

    if clan.OwnerUserId==userId then

        return false,
            "Transfer leadership or disband first"
    end

    removeMember(clan,userId,d)

    return true
end

-- KICK MEMBER

function Core.Kick(userId,targetId,targetData)

    if not validUserId(targetId)
        or targetId==userId then

        return false,"Invalid target"
    end

    local clan = Core.GetPlayerClan(userId)

    if not clan then
        return false,"Not in a clan"
    end

    local target =
        clan.Members[tostring(targetId)]

    if not target then
        return false,"Member not found"
    end

    if not C.CanManage(
        Core.GetRole(userId),
        target.Role,
        "Kick"
    ) then

        return false,"Permission denied"
    end

    removeMember(clan,targetId,targetData)

    return true
end

-- CHANGE MEMBER ROLE

function Core.SetRole(userId,targetId,newRole)

    if not validUserId(targetId)
        or targetId==userId then

        return false,"Invalid target"
    end

    if type(newRole)~="string"
        or not C.Roles[newRole]
        or newRole=="Leader" then

        return false,"Invalid role"
    end

    local clan = Core.GetPlayerClan(userId)

    if not clan then
        return false,"Not in a clan"
    end

    local target =
        clan.Members[tostring(targetId)]

    if not target then
        return false,"Member not found"
    end

    local actorRole = Core.GetRole(userId)

    local actor = C.Roles[actorRole]
    local current = C.Roles[target.Role]
    local requested = C.Roles[newRole]

    if not actor or not current then
        return false,"Invalid role data"
    end

    if actor.Power<=current.Power
        or actor.Power<=requested.Power then

        return false,"Permission denied"
    end

    if requested.Power==current.Power then
        return false,"Role unchanged"
    end

    local permission =
        requested.Power>current.Power
        and "Promote" or "Demote"

    if not C.HasPermission(
        actorRole,permission
    ) then

        return false,"Permission denied"
    end

    target.Role = newRole

    return true
end

-- SYNCHRONIZE PLAYER MEMBERSHIP

function Core.SyncMembership(userId,d)

    if type(d)~="table" then
        return false
    end

    d.clanId = memberships[userId] or ""

    return true
end

-- IMPROVED CLAN SNAPSHOT

local originalSnapshot = Core.Snapshot

function Core.Snapshot(userId)

    local result = originalSnapshot(userId)

    result.Invitations =
        Core.GetInvitations(userId)

    result.JoinCooldown = math.max(
        0,
        (joinCooldowns[userId] or 0)-os.time()
    )

    result.Permissions = {}

    local role = Core.GetRole(userId)

    for _,permission in ipairs({

        "Invite",
        "Kick",
        "Promote",
        "Demote",
        "Edit",
        "Transfer",
        "Disband"

    }) do

        result.Permissions[permission] =
            C.HasPermission(role,permission)
    end

    return result
end

-- DISBAND CLEANUP

local originalDisband = Core.Disband

function Core.Disband(userId)

    local clan = Core.GetPlayerClan(userId)

    local members = {}

    if clan then

        for _,member in pairs(clan.Members) do

            table.insert(
                members,member.UserId
            )
        end
    end

    local ok,result = originalDisband(userId)

    if ok then

        for _,id in ipairs(members) do

            joinCooldowns[id] =
                os.time()+C.JoinCooldown
        end

        for _,list in pairs(invitations) do
            list[result] = nil
        end
    end

    return ok,result
end

-- SESSION CLEANUP

Players.PlayerRemoving:Connect(function(player)

    invitations[player.UserId] = nil

    inviteCooldowns[player.UserId] = nil
end)


-- CLANXP320D

local MAX_STAT = 9e15

local statMap = {

    Catch = "Catches",
    RareCatch = "Catches",
    LegendaryCatch = "Catches",

    Craft = "Crafts",
    Chest = "Chests",
    Enchant = "Enchants",
    BossKill = "BossKills",
    Rebirth = "Rebirths"
}

local function cleanXP(value)

    if type(value)~="number"
        or value~=value
        or math.abs(value)==math.huge then

        return 0
    end

    return math.floor(
        math.clamp(value,0,MAX_STAT)
    )
end

-- INITIALIZE PROGRESSION

function Core.InitProgress(clan)

    if type(clan)~="table" then
        return false
    end

    clan.Level = math.clamp(
        cleanXP(clan.Level),
        1,C.MaxLevel
    )

    clan.XP = cleanXP(clan.XP)

    clan.LifetimeXP = cleanXP(
        clan.LifetimeXP
    )

    if type(clan.Stats)~="table" then
        clan.Stats = {}
    end

    for _,stat in pairs(statMap) do

        clan.Stats[stat] =
            cleanXP(clan.Stats[stat])
    end

    if type(clan.Members)~="table" then
        return false
    end

    return true
end

-- RESET DAILY MEMBER XP

local function refreshMember(member)

    local period = C.GetDailyPeriod()

    member.Contribution = cleanXP(
        member.Contribution
    )

    member.DailyXP = cleanXP(
        member.DailyXP
    )

    if member.DailyPeriod~=period then

        member.DailyPeriod = period
        member.DailyXP = 0
    end
end

-- AUTOMATIC CLAN LEVEL UPS

local function applyLevels(clan)

    local previous = clan.Level

    while clan.Level<C.MaxLevel do

        local required = C.GetRequiredXP(
            clan.Level
        )

        if required<=0
            or clan.XP<required then

            break
        end

        clan.XP -= required
        clan.Level += 1
    end

    if clan.Level>=C.MaxLevel then
        clan.XP = 0
    end

    return previous,clan.Level
end

-- NOTIFY ONLINE CLAN MEMBERS

local function broadcast(clan,payload)

    for _,member in pairs(clan.Members) do

        local player = Players:GetPlayerByUserId(
            member.UserId
        )

        if player then

            Network.ClanNotification:FireClient(
                player,payload
            )
        end
    end
end

-- SERVER ONLY XP AWARD

function Core.AwardXP(userId,action,amount)

    local clan = Core.GetPlayerClan(userId)

    if not clan then
        return false,"Not in a clan"
    end

    if type(action)~="string" then
        return false,"Invalid action"
    end

    local baseXP = C.XPRewards[action]

    if not baseXP then
        return false,"Invalid action"
    end

    amount = amount or 1

    if type(amount)~="number"
        or amount~=amount
        or amount%1~=0
        or amount<1
        or amount>1000 then

        return false,"Invalid amount"
    end

    if not Core.InitProgress(clan) then
        return false,"Invalid clan data"
    end

    local member = clan.Members[
        tostring(userId)
    ]

    if not member then
        return false,"Member missing"
    end

    refreshMember(member)

    -- DAILY XP LIMIT

    local remaining = math.max(
        0,
        C.DailyMemberXPLimit-member.DailyXP
    )

    local earned = math.min(
        remaining,
        math.floor(
    baseXP*amount
    * C.GetMultiplier("ClanXP",clan.Level)
)

    )

    -- RECORD ACTIVITY EVEN AT DAILY XP CAP

    local stat = statMap[action]

    if stat then

        clan.Stats[stat] = math.min(
            MAX_STAT,
            clan.Stats[stat]+amount
        )
    end

    -- ADD CONTRIBUTION

    member.DailyXP += earned

    member.Contribution = math.min(
        MAX_STAT,
        member.Contribution+earned
    )

    clan.LifetimeXP = math.min(
        MAX_STAT,
        clan.LifetimeXP+earned
    )

    if clan.Level<C.MaxLevel then

        clan.XP = math.min(
            MAX_STAT,
            clan.XP+earned
        )
    end

    local oldLevel,newLevel =
        applyLevels(clan)

    -- LEVEL UP NOTIFICATION

    if newLevel>oldLevel then

        local oldRank = C.GetRank(oldLevel)
        local newRank = C.GetRank(newLevel)

        broadcast(clan,{

            Type = "LevelUp",

            ClanId = clan.Id,
            ClanName = clan.Name,

            OldLevel = oldLevel,
            Level = newLevel,

            Rank = newRank.Name,

            RankUp =
                oldRank.Name~=newRank.Name,

            MemberLimit =
                C.GetMemberLimit(newLevel)
        })
    end

    return true,{

        Earned = earned,

        Level = clan.Level,
        XP = clan.XP,

        RequiredXP =
            C.GetRequiredXP(clan.Level),

        DailyXP = member.DailyXP,

        DailyLimit =
            C.DailyMemberXPLimit,

        Contribution =
            member.Contribution,

        LevelUp = newLevel>oldLevel
    }
end

-- MEMBER CONTRIBUTION LEADERBOARD

function Core.GetContributionRanking(userId)

    local clan = Core.GetPlayerClan(userId)

    if not clan then
        return {}
    end

    local ranking = {}

    for _,member in pairs(clan.Members) do

        refreshMember(member)

        table.insert(ranking,{

            UserId = member.UserId,
            Name = member.Name,
            Role = member.Role,

            Contribution =
                member.Contribution,

            DailyXP = member.DailyXP
        })
    end

    table.sort(ranking,function(a,b)

        if a.Contribution~=b.Contribution then

            return a.Contribution>
                b.Contribution
        end

        return a.UserId<b.UserId
    end)

    for position,member in ipairs(ranking) do

        member.Position = position
    end

    return ranking
end

-- CLAN PROGRESSION SNAPSHOT

function Core.GetProgress(userId)

    local clan = Core.GetPlayerClan(userId)

    if not clan then
        return nil
    end

    if not Core.InitProgress(clan) then
        return nil
    end

    local member = clan.Members[
        tostring(userId)
    ]

    if not member then
        return nil
    end

    refreshMember(member)

    local required = C.GetRequiredXP(
        clan.Level
    )

    local progress = required>0
        and math.clamp(
            clan.XP/required,0,1
        )
        or 1

    local nextRank

    for _,rank in ipairs(C.Ranks) do

        if rank.Level>clan.Level then

            nextRank = {

                Name = rank.Name,
                Level = rank.Level,
                Members = rank.Members,
                Color = rank.Color
            }

            break
        end
    end

    return {

        Level = clan.Level,
        MaxLevel = C.MaxLevel,

        XP = clan.XP,
        RequiredXP = required,

        LifetimeXP = clan.LifetimeXP,

        Progress = progress,

        Percent = math.floor(
            progress*100
        ),

        Contribution =
            member.Contribution,

        DailyXP = member.DailyXP,

        DailyLimit =
            C.DailyMemberXPLimit,

        DailyResetAt =
            (C.GetDailyPeriod()+1)*86400,

        NextRank = nextRank,

        Stats = table.clone(clan.Stats),

        Ranking =
            Core.GetContributionRanking(userId)
    }
end

-- EXTEND MAIN SNAPSHOT

local previousSnapshot = Core.Snapshot

function Core.Snapshot(userId)

    local result = previousSnapshot(userId)

    if result.InClan then

        result.Progression =
            Core.GetProgress(userId)
    end

    return result
end


-- CLANPERKS320E

local function getPerkLevel(userId)

    local clan = Core.GetPlayerClan(userId)

    if not clan then
        return nil
    end

    if not clan.Members[tostring(userId)] then
        return nil
    end

    return clan.Level
end

-- GET INDIVIDUAL BONUS

function Core.GetPerkBonus(userId,perkId)

    if type(perkId)~="string"
        or not C.Perks[perkId] then

        return 0
    end

    local level = getPerkLevel(userId)

    if not level then
        return 0
    end

    return C.GetPerkBonus(perkId,level)
end

-- GET MULTIPLIER

function Core.GetMultiplier(userId,perkId)

    return 1+Core.GetPerkBonus(
        userId,perkId
    )
end

-- ALL ACTIVE MULTIPLIERS

function Core.GetBoosts(userId)

    local result = {}

    for _,id in ipairs(C.PerkOrder) do

        result[id] = Core.GetMultiplier(
            userId,id
        )
    end

    return result
end

-- SAFE ECONOMY CALCULATION

function Core.ApplyPerk(
    userId,perkId,value,maxValue
)

    if type(value)~="number"
        or value~=value
        or value<0
        or value>9e15 then

        return 0
    end

    if type(maxValue)~="number"
        or maxValue~=maxValue
        or maxValue<0
        or maxValue>9e15 then

        maxValue = 9e15
    end

    local multiplier = Core.GetMultiplier(
        userId,perkId
    )

    return math.clamp(
        value*multiplier,
        0,maxValue
    )
end

-- PASSIVE INCOME

function Core.ApplyIncome(userId,income)

    return math.floor(
        Core.ApplyPerk(
            userId,
            "Income",
            income,
            C.MaxCash
        )
    )
end

-- FISHING LUCK

function Core.ApplyLuck(userId,luck,cap)

    return Core.ApplyPerk(
        userId,"Luck",luck,cap
    )
end

-- MAGNET STRENGTH

function Core.ApplyStrength(
    userId,strength,cap
)

    return Core.ApplyPerk(
        userId,"Strength",strength,cap
    )
end

-- FISHING SPEED

function Core.ApplySpeed(userId,speed,cap)

    return Core.ApplyPerk(
        userId,"Speed",speed,cap
    )
end

-- FISHING DURATION

function Core.ApplyDuration(
    userId,duration,minDuration
)

    if type(duration)~="number"
        or duration~=duration
        or duration<=0
        or duration==math.huge then

        return 0
    end

    if type(minDuration)~="number"
        or minDuration~=minDuration
        or minDuration<=0
        or minDuration>duration then

        minDuration = math.min(
            duration,.1
        )
    end

    return math.max(
        minDuration,

        duration/Core.GetMultiplier(
            userId,"Speed"
        )
    )
end

-- PERK SNAPSHOT

function Core.GetPerks(userId)

    local level = getPerkLevel(userId)

    local result = {}

    for _,id in ipairs(C.PerkOrder) do

        local cfg = C.Perks[id]

        local bonus = Core.GetPerkBonus(
            userId,id
        )

        local nextBonus = bonus

        if level and level<C.MaxLevel then

            nextBonus = C.GetPerkBonus(
                id,level+1
            )
        end

        local maxAtLevel = C.GetPerkBonus(
            id,C.MaxLevel
        )

        table.insert(result,{

            Id = id,

            Name = cfg.Name,
            Description = cfg.Description,

            UnlockLevel = cfg.UnlockLevel,

            Unlocked = level~=nil
                and level>=cfg.UnlockLevel,

            Bonus = bonus,

            Percent = math.floor(
                bonus*1000+.5
            )/10,

            MaxBonus = maxAtLevel,

            MaxPercent = math.floor(
                maxAtLevel*1000+.5
            )/10,

            Multiplier = 1+bonus,

            NextBonus = nextBonus,

            Maxed = level~=nil
                and bonus>=maxAtLevel
        })
    end

    return result
end

-- EXTEND CLAN SNAPSHOT

local previousPerkSnapshot = Core.Snapshot

function Core.Snapshot(userId)

    local result = previousPerkSnapshot(
        userId
    )

    result.Perks = Core.GetPerks(userId)

    result.Boosts = Core.GetBoosts(userId)

    return result
end

-- PERK UNLOCK NOTIFICATIONS

local previousAwardXP = Core.AwardXP

function Core.AwardXP(userId,action,amount)

    local clan = Core.GetPlayerClan(userId)

    local oldLevel = clan and clan.Level

    local ok,result = previousAwardXP(
        userId,action,amount
    )

    if not ok then
        return ok,result
    end

    if not clan or not oldLevel then
        return ok,result
    end

    local unlocked = {}

    for _,id in ipairs(C.PerkOrder) do

        local perk = C.Perks[id]

        if oldLevel<perk.UnlockLevel
            and clan.Level>=perk.UnlockLevel then

            table.insert(unlocked,{

                Id = id,
                Name = perk.Name,

                Description = perk.Description,

                Bonus = C.GetPerkBonus(
                    id,clan.Level
                )
            })
        end
    end

    if #unlocked>0 then

        for _,member in pairs(clan.Members) do

            local player =
                Players:GetPlayerByUserId(
                    member.UserId
                )

            if player then

                Network.ClanNotification
                    :FireClient(player,{

                        Type = "PerkUnlocked",

                        ClanId = clan.Id,
                        ClanName = clan.Name,

                        Level = clan.Level,

                        Perks = unlocked
                    })
            end
        end
    end

    return ok,result
end


-- CLANQUESTS320F

local questActionMap = {

    Catch = "Catch",
    RareCatch = "Catch",
    LegendaryCatch = "Catch",

    Craft = "Craft",
    Chest = "Chest",
    Enchant = "Enchant",
    BossKill = "BossKill"
}

local function getPeriod(kind)

    if kind=="Daily" then
        return C.GetDailyPeriod()
    end

    return C.GetWeeklyPeriod()
end

local function getResetAt(kind)

    if kind=="Daily" then

        return (
            C.GetDailyPeriod()+1
        )*86400
    end

    return (
        C.GetWeeklyPeriod()+1
    )*604800-3*86400
end

-- GENERATE QUEST ROTATION

local function generateQuests(kind,period)

    local pool = table.clone(
        C.QuestTypes
    )

    local seed = period*31
        + (kind=="Daily" and 17 or 53)

    local rng = Random.new(seed)

    for i = #pool,2,-1 do

        local j = rng:NextInteger(1,i)

        pool[i],pool[j] =
            pool[j],pool[i]
    end

    local count = kind=="Daily"
        and C.DailyQuestCount
        or C.WeeklyQuestCount

    local result = {

        Period = period,
        Order = {},
        Items = {}
    }

    for i = 1,math.min(count,#pool) do

        local questType = pool[i]

        local template =
            C.QuestTemplates[questType]

        local id = kind.."_"..
            period.."_"..questType

        result.Items[id] = {

            Id = id,
            Type = questType,

            Name = template.Name,

            Target = kind=="Daily"
                and template.DailyTarget
                or template.WeeklyTarget,

            RewardXP = kind=="Daily"
                and template.DailyXP
                or template.WeeklyXP,

            Progress = 0,
            Claimed = false
        }

        table.insert(result.Order,id)
    end

    return result
end

-- INITIALIZE AND RESET QUESTS

function Core.InitQuests(clan)

    if type(clan)~="table" then
        return false
    end

    if type(clan.Quests)~="table" then
        clan.Quests = {}
    end

    for _,kind in ipairs({
        "Daily","Weekly"
    }) do

        local period = getPeriod(kind)

        local group = clan.Quests[kind]

        if type(group)~="table"
            or group.Period~=period
            or type(group.Items)~="table"
            or type(group.Order)~="table" then

            clan.Quests[kind] =
                generateQuests(kind,period)
        end
    end

    return true
end

-- NOTIFICATION

local function notifyQuest(clan,payload)

    for _,member in pairs(clan.Members) do

        local player =
            Players:GetPlayerByUserId(
                member.UserId
            )

        if player then

            Network.ClanNotification
                :FireClient(player,payload)
        end
    end
end

-- SHARED QUEST PROGRESS

function Core.RecordQuest(
    userId,action,amount
)

    local clan = Core.GetPlayerClan(userId)

    if not clan then
        return false,"Not in a clan"
    end

    local questType = questActionMap[action]

    if not questType then
        return false,"Invalid action"
    end

    amount = amount or 1

    if type(amount)~="number"
        or amount~=amount
        or amount%1~=0
        or amount<1
        or amount>1000 then

        return false,"Invalid amount"
    end

    Core.InitQuests(clan)

    local completed = {}

    for _,kind in ipairs({
        "Daily","Weekly"
    }) do

        local group = clan.Quests[kind]

        for _,id in ipairs(group.Order) do

            local quest = group.Items[id]

            if quest.Type==questType
                and not quest.Claimed
                and quest.Progress<quest.Target then

                local before = quest.Progress

                quest.Progress = math.min(
                    quest.Target,
                    before+amount
                )

                if before<quest.Target
                    and quest.Progress>=quest.Target then

                    table.insert(completed,{

                        Id = id,
                        Name = quest.Name,

                        Kind = kind,

                        RewardXP =
                            quest.RewardXP
                    })
                end
            end
        end
    end

    if #completed>0 then

        notifyQuest(clan,{

            Type = "QuestCompleted",

            ClanId = clan.Id,
            ClanName = clan.Name,

            Quests = completed
        })
    end

    return true,completed
end

-- CLAN QUEST REWARD XP

local function grantQuestXP(clan,amount)

    Core.InitProgress(clan)

    clan.LifetimeXP = math.min(
        MAX_STAT,
        clan.LifetimeXP+amount
    )

    if clan.Level<C.MaxLevel then

        clan.XP = math.min(
            MAX_STAT,
            clan.XP+amount
        )
    end

    local oldLevel,newLevel =
        applyLevels(clan)

    if newLevel>oldLevel then

        local oldRank = C.GetRank(oldLevel)
        local newRank = C.GetRank(newLevel)

        notifyQuest(clan,{

            Type = "LevelUp",

            ClanId = clan.Id,
            ClanName = clan.Name,

            OldLevel = oldLevel,
            Level = newLevel,

            Rank = newRank.Name,

            RankUp =
                oldRank.Name~=newRank.Name,

            MemberLimit =
                C.GetMemberLimit(newLevel)
        })

        local unlocked = {}

        for _,id in ipairs(C.PerkOrder) do

            local perk = C.Perks[id]

            if oldLevel<perk.UnlockLevel
                and newLevel>=perk.UnlockLevel then

                table.insert(unlocked,{

                    Id = id,
                    Name = perk.Name,

                    Description =
                        perk.Description,

                    Bonus = C.GetPerkBonus(
                        id,newLevel
                    )
                })
            end
        end

        if #unlocked>0 then

            notifyQuest(clan,{

                Type = "PerkUnlocked",

                ClanId = clan.Id,
                ClanName = clan.Name,

                Level = newLevel,

                Perks = unlocked
            })
        end
    end
end

-- CLAIM QUEST REWARD

function Core.ClaimQuest(userId,questId)

    local clan = Core.GetPlayerClan(userId)

    if not clan then
        return false,"Not in a clan"
    end

    if type(questId)~="string"
        or #questId>100 then

        return false,"Invalid quest"
    end

    Core.InitQuests(clan)

    local quest

    for _,kind in ipairs({
        "Daily","Weekly"
    }) do

        local candidate =
            clan.Quests[kind].Items[questId]

        if candidate then

            quest = candidate
            break
        end
    end

    if not quest then
        return false,"Quest expired"
    end

    if quest.Claimed then
        return false,"Already claimed"
    end

    if quest.Progress<quest.Target then
        return false,"Quest incomplete"
    end

    -- NO YIELD DURING REWARD TRANSACTION

    quest.Claimed = true

    grantQuestXP(
        clan,quest.RewardXP
    )

    notifyQuest(clan,{

        Type = "QuestClaimed",

        ClanId = clan.Id,

        QuestId = quest.Id,
        Name = quest.Name,

        RewardXP = quest.RewardXP,

        ClaimedBy = userId
    })

    return true,{

        Id = quest.Id,
        Name = quest.Name,

        RewardXP = quest.RewardXP,

        Level = clan.Level,
        XP = clan.XP
    }
end

-- QUEST SNAPSHOT

function Core.GetQuests(userId)

    local clan = Core.GetPlayerClan(userId)

    if not clan then
        return nil
    end

    Core.InitQuests(clan)

    local result = {

        Daily = {},
        Weekly = {},

        Available = 0,
        AvailableXP = 0,

        DailyResetAt =
            getResetAt("Daily"),

        WeeklyResetAt =
            getResetAt("Weekly")
    }

    for _,kind in ipairs({
        "Daily","Weekly"
    }) do

        local group = clan.Quests[kind]

        for _,id in ipairs(group.Order) do

            local quest = group.Items[id]

            local completed =
                quest.Progress>=quest.Target

            local canClaim =
                completed and not quest.Claimed

            table.insert(result[kind],{

                Id = quest.Id,
                Type = quest.Type,
                Name = quest.Name,

                Current = quest.Progress,
                Target = quest.Target,

                RewardXP = quest.RewardXP,

                Progress = math.clamp(
                    quest.Progress/quest.Target,
                    0,1
                ),

                Completed = completed,
                Claimed = quest.Claimed,
                CanClaim = canClaim
            })

            if canClaim then

                result.Available += 1

                result.AvailableXP +=
                    quest.RewardXP
            end
        end
    end

    return result
end

-- CONNECT QUESTS TO CLAN ACTIVITY

local previousQuestAward = Core.AwardXP

function Core.AwardXP(userId,action,amount)

    local ok,result = previousQuestAward(
        userId,action,amount
    )

    if ok and questActionMap[action] then

        Core.RecordQuest(
            userId,action,amount or 1
        )
    end

    return ok,result
end

-- EXTEND CLAN SNAPSHOT

local previousQuestSnapshot = Core.Snapshot

function Core.Snapshot(userId)

    local result = previousQuestSnapshot(
        userId
    )

    if result.InClan then

        result.Quests =
            Core.GetQuests(userId)
    end

    return result
end

return Core
