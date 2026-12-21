-- Icon Unit Frame - Game settings
-- The game's own nameplate switches the addon needs: friendly plates on (they are the only thing
-- an addon can attach to a character on screen), the dungeon / raid choice and the display distance.
-- These switches can't change during a fight: they wait for its end.

local _, ns = ...

-- Anniversary-style clients have one friendly switch; Forever has one for players, one for NPCs.
local FRIENDLY_PLAYERS = GetCVar("nameplateShowFriends") ~= nil and "nameplateShowFriends"
    or "nameplateShowFriendlyPlayers"
local FRIENDLY_NPCS = "nameplateShowFriendlyNpcs"
local NAMES_ONLY = GetCVar("nameplateShowOnlyNameForFriendlyPlayerUnits") ~= nil
    and "nameplateShowOnlyNameForFriendlyPlayerUnits" or "nameplateShowOnlyNames"
local CLASS_COLOURS = { "nameplateUseClassColorForFriendlyPlayerUnitNames",
    "ShowClassColorInFriendlyNameplate", "nameplateShowFriendlyClassColor" }
local DISTANCE = { distance = "nameplateMaxDistance", playerDistance = "nameplatePlayerMaxDistance" }

local pending = {}
local inside = false -- in a dungeon or raid, where friendly plates are locked

function ns.HasCVar(name)
    return GetCVar(name) ~= nil
end

local function Set(name, value)
    value = tostring(value)
    if ns.HasCVar(name) and GetCVar(name) ~= value then pcall(SetCVar, name, value) end
end

local function FriendlyNPCsWanted()
    local mode = ns.Mode("friendlyNpc")
    if mode == "none" then return false end
    if mode ~= "icon" then return true end
    for _, cat in ipairs(ns.NPC_CATEGORIES) do
        if ns.NPCCategoryOn(cat.key) then return true end
    end
    for _, def in ipairs(ns.BUBBLES) do
        if ns.BubbleOn("friendlyNpc", def.key) then return true end
    end
    return false
end

function ns.KeepFriendlyPlatesOn()
    if not ns.db or inside then return end
    if InCombatLockdown() then
        pending.friendly = true
        return
    end
    pending.friendly = nil
    Set(FRIENDLY_PLAYERS, 1)
    if FriendlyNPCsWanted() then Set(FRIENDLY_NPCS, 1) end
end

-- Values wanted inside a dungeon / raid for each choice ("game": none).
local function InstanceValues(mode)
    local values = {}
    if mode == "off" then
        values[FRIENDLY_PLAYERS], values[FRIENDLY_NPCS] = "0", "0"
    elseif mode == "names" then
        values[FRIENDLY_PLAYERS], values[FRIENDLY_NPCS] = "1", "0"
        if ns.HasCVar(NAMES_ONLY) then values[NAMES_ONLY] = "1" end
        for _, name in ipairs(CLASS_COLOURS) do
            if ns.HasCVar(name) then values[name] = "1" end
        end
    elseif mode == "bars" then
        values[FRIENDLY_PLAYERS] = "1"
        if ns.HasCVar(NAMES_ONLY) then values[NAMES_ONLY] = "0" end
    end
    return values
end

-- On the way in: remember the player's values and set ours. On the way out: put them back.
function ns.ApplyInstanceSettings()
    local db = ns.global -- the values saved on the way in are shared by all profiles
    if not (db and ns.db) then return end
    if InCombatLockdown() then
        pending.instance = true
        return
    end
    pending.instance = nil
    local isInstance, instanceType = IsInInstance()
    inside = isInstance and (instanceType == "party" or instanceType == "raid") or false
    db.instanceSaved = type(db.instanceSaved) == "table" and db.instanceSaved or {}
    local saved = db.instanceSaved
    if inside then
        local values = InstanceValues(ns.InstanceMode())
        for name, old in pairs(saved) do
            if values[name] == nil then -- no longer wanted (the choice changed)
                Set(name, old)
                saved[name] = nil
            end
        end
        for name, value in pairs(values) do
            if saved[name] == nil then saved[name] = GetCVar(name) end
            Set(name, value)
        end
    else
        for name, old in pairs(saved) do Set(name, old) end
        db.instanceSaved = nil
        ns.KeepFriendlyPlatesOn()
    end
end

function ns.IsInside()
    return inside
end

---------------------------------------------------------------------------
-- Display distance: the game's nameplate distance decides how far icons, names, bars and bubbles
-- show. The client caps it at its own maximum.
---------------------------------------------------------------------------
function ns.DistanceCVar(key)
    return DISTANCE[key]
end

function ns.Distance(key)
    local value = ns.db and ns.db[key]
    if type(value) ~= "number" then value = tonumber(GetCVar(DISTANCE[key]) or "") or 41 end
    local low, high = ns.LIMITS.distance[1], ns.LIMITS.distance[2]
    return math.max(low, math.min(high, math.floor(value + 0.5)))
end

function ns.ApplyDistance()
    if not ns.db then return end
    if InCombatLockdown() then
        pending.distance = true
        return
    end
    pending.distance = nil
    local default = (C_CVar and C_CVar.GetCVarDefault) or GetCVarDefault
    for key, name in pairs(DISTANCE) do
        local value = ns.db[key]
        if value == "game" then value = default and ns.HasCVar(name) and default(name) end
        if value then Set(name, value) end
    end
end

-- Back to the game's own default distances. Saved as "game": an empty value would be filled
-- with the addon's default (the furthest) at the next login.
function ns.ResetDistance()
    if not ns.db then return end
    ns.db.distance, ns.db.playerDistance = "game", "game"
    ns.ApplyDistance()
end

---------------------------------------------------------------------------
-- Profile shortcuts: keys bound (as override bindings) to hidden buttons that switch profile.
-- Bindings can't change during a fight: they wait for its end.
---------------------------------------------------------------------------
local keyOwner = CreateFrame("Frame")
local switchButtons = {}

local function SwitchButton(index)
    local button = switchButtons[index]
    if not button then
        button = CreateFrame("Button", "IconUnitFrameProfileKey" .. index, UIParent)
        button:Hide()
        button:SetScript("OnClick", function(self)
            if self.profile then ns.SetProfile(self.profile) else ns.NextProfile() end
        end)
        switchButtons[index] = button
    end
    return button
end

function ns.ApplyKeys()
    if not ns.global then return end
    if InCombatLockdown() then
        pending.keys = true
        return
    end
    pending.keys = nil
    ClearOverrideBindings(keyOwner)
    local index = 0
    for _, name in ipairs(ns.ProfileNames()) do
        local key = ns.global.keys[name]
        if key and key ~= "" then
            index = index + 1
            local button = SwitchButton(index)
            button.profile = name
            SetOverrideBindingClick(keyOwner, false, key, button:GetName())
        end
    end
    local nextKey = ns.global.nextKey
    if nextKey and nextKey ~= "" then
        index = index + 1
        local button = SwitchButton(index)
        button.profile = nil
        SetOverrideBindingClick(keyOwner, false, nextKey, button:GetName())
    end
end

function ns.RunPending()
    if pending.keys then ns.ApplyKeys() end
    if pending.instance then ns.ApplyInstanceSettings() end
    if pending.friendly then ns.KeepFriendlyPlatesOn() end
    if pending.distance then ns.ApplyDistance() end
end
