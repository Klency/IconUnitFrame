-- Icon Unit Frame - Core
-- Shared tables, saved settings and small helpers used by every other file.

local ADDON, ns = ...
ns.ADDON = ADDON
ns.TITLE = "Icon Unit Frame"
local T = ns.T

---------------------------------------------------------------------------
-- Secret values
-- The game can hide unit data from addons during a fight ("secret" values). A secret may be handed
-- to some UI setters but can't be compared, printed or used as a table key.
---------------------------------------------------------------------------
function ns.Public(value)
    if issecretvalue and issecretvalue(value) then return nil end
    return value
end

function ns.Print(...)
    print("|cff66ccffIcon Unit Frame|r" .. T(" : "):gsub("%s+$", ""), ...)
end

---------------------------------------------------------------------------
-- What can be chosen
---------------------------------------------------------------------------

-- The four kinds of nameplates the game draws.
ns.KINDS = {
    { key = "friendlyPlayer", label = "Joueurs alliés" },
    { key = "friendlyNpc",    label = "PNJ alliés" },
    { key = "enemyPlayer",    label = "Joueurs ennemis" },
    { key = "enemyNpc",       label = "PNJ ennemis" },
}

-- What a kind of unit shows. Our icon (and the bubbles around it) only shows in the looks with
-- "icon" in them: "bar" and "name" are the game's plate alone.
ns.MODES = {
    { key = "icon", label = "Icône seule" },
    { key = "name", label = "Nom seul" },
    { key = "bar",  label = "Barre complète" },
    { key = "iconbar", label = "Icône + barre" },
    { key = "none", label = "Rien" },
}
ns.MODE_LABEL = {}
for _, m in ipairs(ns.MODES) do ns.MODE_LABEL[m.key] = m.label end
ns.ICON_MODES = { icon = true, iconbar = true }
ns.BAR_MODES = { bar = true, iconbar = true }

-- Rows of the icon / bubble grid. "target" (friendly targets only) is added on top of the unit's own row.
ns.ROWS = {
    { key = "group",          label = "Groupe",          player = true },
    { key = "raid",           label = "Raid",            player = true },
    { key = "friendlyPlayer", label = "Joueurs alliés",  player = true },
    { key = "friendlyNpc",    label = "PNJ alliés" },
    { key = "enemyPlayer",    label = "Joueurs ennemis", player = true },
    { key = "enemyNpc",       label = "PNJ ennemis" },
    { key = "target",         label = "Cible alliée",    player = true },
}

-- Small circles on the icon's edge.
ns.BUBBLES = {
    { key = "level",  label = "Niveau",  where = "en haut à droite", x = 1,  y = 1 },
    { key = "health", label = "Vie %",   where = "en bas à gauche",  x = -1, y = -1 },
    { key = "debuff", label = "Debuffs", where = "en bas à droite",  x = 1,  y = -1 },
    { key = "buff",   label = "Buffs",   where = "en haut à gauche", x = -1, y = 1 },
}

-- Friendly plates are locked by the game in dungeons and raids: only its own settings work there.
ns.INSTANCE_MODES = {
    { key = "names", label = "Noms en couleur de classe" },
    { key = "bars",  label = "Barres de Blizzard" },
    { key = "off",   label = "Rien" },
    { key = "game",  label = "Ne rien changer (réglages du jeu)" },
}
ns.INSTANCE_LABEL = {}
for _, m in ipairs(ns.INSTANCE_MODES) do ns.INSTANCE_LABEL[m.key] = m.label end

ns.LIMITS = {
    classIconSize = { 16, 96 },
    classRing     = { 0, 16 },
    npcIconSize   = { 16, 96 },
    offsetX       = { -100, 100 },
    offsetY       = { -100, 100 },
    distance      = { 10, 60 },
}

-- Distances the game can measure to an enemy (with items of known reach), in metres.
-- In the options, the value after the last one means "as far as the game shows plates".
ns.ENEMY_RANGES = { 10, 15, 20, 25, 30, 35, 40, 45 }
ns.ENEMY_RANGE_MAX = 50

---------------------------------------------------------------------------
-- Saved settings (IconUnitFrameDB)
--   profiles[name] = settings (ns.db is the active one), chars["Name-Realm"] = profile name,
--   keys[name] = shortcut that switches to that profile, nextKey = shortcut for the next profile.
--   language = "auto", "fr" or "en".
--   Shared by all profiles: NPCs learned, minimap button, values saved in dungeons.
---------------------------------------------------------------------------
ns.DEFAULT_PROFILE = "Alliés : icône" -- in the language used: see NamePresets

-- "Par défaut" puts a profile back to these.
ns.DEFAULTS = {
    classIconSize = 30,
    classRing = 1,
    npcIconSize = 30,
    offsetX = 0,
    offsetY = 0,
    plateMode = { friendlyPlayer = "icon", friendlyNpc = "icon", enemyPlayer = "bar", enemyNpc = "bar" },
    classIcon = { group = true, raid = true, friendlyPlayer = true },
    bubbles = {
        group = { level = true, health = true },
        raid  = { level = true, health = true },
    },
    npcIcons = {},        -- [category] = false to switch one off
    instanceMode = "game", -- dungeons and raids: Blizzard's plates as they are
    enemyDistance = 0,    -- 0 = as far as the game shows plates
    distance = ns.LIMITS.distance[2],       -- the furthest; "game" = the game's own default
    playerDistance = ns.LIMITS.distance[2],
}

-- Profiles that come with the addon: what differs from DEFAULTS. Added once, so a deleted one
-- stays deleted; "Par défaut" puts them back to these.
ns.PRESETS = {
    { fr = "Alliés : barre", en = "Friendly: bar", settings = { instanceMode = "names", plateMode = { friendlyPlayer = "bar" } } },
    { fr = "Alliés : icône", en = "Friendly: icon", default = true, settings = {} },
    { fr = "Alliés : icône + barre", en = "Friendly: icon + bar",
      settings = { instanceMode = "bars", plateMode = { friendlyPlayer = "iconbar" } } },
    { fr = "Alliés : rien", en = "Friendly: nothing", settings = { instanceMode = "off", plateMode = { friendlyPlayer = "none" } } },
}

local GLOBAL_DEFAULTS = {
    profiles = {},
    chars = {},
    keys = {},
    npcRoles = {},        -- [npcID] = services learned by talking to the NPC
    minimap = { hide = false, angle = 200 },
}

-- settings that lived at the top of IconUnitFrameDB before profiles
local PROFILE_KEYS = { "classIconSize", "classRing", "npcIconSize", "offsetX", "offsetY", "plateMode",
    "classIcon", "bubbles", "npcIcons", "instanceMode", "enemyDistance", "distance", "playerDistance" }

local function FillDefaults(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            FillDefaults(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

local function CopyTable(src)
    local copy = {}
    for k, v in pairs(src) do copy[k] = (type(v) == "table") and CopyTable(v) or v end
    return copy
end

-- Fills a profile: with the settings of the preset of that name, if any, then with the defaults.
local function FillProfile(profile, name)
    for _, preset in ipairs(ns.PRESETS) do
        if preset.name == name then FillDefaults(profile, preset.settings) end
    end
    FillDefaults(profile, ns.DEFAULTS)
end

-- Moves a profile to a free name, with its shortcut and the characters that use it.
local function MoveProfile(g, old, new)
    g.profiles[new], g.profiles[old] = g.profiles[old], nil
    g.keys[new], g.keys[old] = g.keys[old], nil
    for char, used in pairs(g.chars) do
        if used == old then g.chars[char] = new end
    end
end

-- Names the presets in the language used; the ones saved in the other language follow.
local function NamePresets(g)
    for _, preset in ipairs(ns.PRESETS) do
        preset.name = preset[ns.lang]
        if preset.default then ns.DEFAULT_PROFILE = preset.name end
        local other = preset[ns.lang == "en" and "fr" or "en"]
        if g.profiles[other] and not g.profiles[preset.name] then MoveProfile(g, other, preset.name) end
    end
end

-- Adds the presets. A profile that already has the same looks takes the preset's name and keeps its
-- own settings, rather than leaving two profiles that do the same thing.
local function AddPresets(g)
    local isPreset, names = {}, {}
    for _, preset in ipairs(ns.PRESETS) do isPreset[preset.name] = true end
    for name in pairs(g.profiles) do
        if not isPreset[name] then names[#names + 1] = name end
    end
    table.sort(names)
    for _, preset in ipairs(ns.PRESETS) do
        if not g.profiles[preset.name] then
            local wanted = {}
            FillProfile(wanted, preset.name)
            local same
            for _, name in ipairs(names) do
                local modes = g.profiles[name] and g.profiles[name].plateMode
                local equal = type(modes) == "table"
                for kind, mode in pairs(wanted.plateMode) do
                    equal = equal and (modes[kind] or ns.DEFAULTS.plateMode[kind]) == mode
                end
                same = same or (equal and name) or nil
            end
            if same then MoveProfile(g, same, preset.name) else g.profiles[preset.name] = wanted end
        end
    end
end

function ns.CharKey()
    return (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")
end

function ns.LoadSettings()
    local root = type(IconUnitFrameDB) == "table" and IconUnitFrameDB or {}
    IconUnitFrameDB = root
    -- first version without profiles: its settings become a profile
    if type(root.profiles) ~= "table" and root.classIconSize ~= nil then
        local old = {}
        for _, key in ipairs(PROFILE_KEYS) do
            old[key] = root[key]
            root[key] = nil
        end
        root.profiles = { ["Défaut"] = old }
    end
    FillDefaults(root, GLOBAL_DEFAULTS)
    ns.lang = ns.LanguageFor(root.language)
    ns.TranslateTables()
    NamePresets(root)
    -- 1.0.0 saved "names" as the default for dungeons, but it never hid the bars on Forever:
    -- now that it does, keep what was on screen (Blizzard's bars)
    if (root.version or 1) < 2 then
        for _, profile in pairs(root.profiles) do
            if profile.instanceMode == "names" then profile.instanceMode = ns.DEFAULTS.instanceMode end
        end
        root.version = 2
    end
    if root.version < 3 then
        AddPresets(root)
        root.version = 3
    end
    if next(root.profiles) == nil then root.profiles[ns.DEFAULT_PROFILE] = {} end
    for name, profile in pairs(root.profiles) do FillProfile(profile, name) end
    ns.global = root
    local name = root.chars[ns.CharKey()]
    if not root.profiles[name] then
        name = root.profiles[ns.DEFAULT_PROFILE] and ns.DEFAULT_PROFILE or ns.ProfileNames()[1]
        root.chars[ns.CharKey()] = name
    end
    ns.profileName = name
    ns.db = root.profiles[name]
end

---------------------------------------------------------------------------
-- Profiles
---------------------------------------------------------------------------
function ns.ProfileNames()
    local names = {}
    for name in pairs(ns.global.profiles) do names[#names + 1] = name end
    table.sort(names)
    return names
end

-- Everything that depends on the settings, after a profile change.
local function ApplyProfile()
    ns.ApplyDistance()
    ns.ApplyInstanceSettings()
    ns.KeepFriendlyPlatesOn()
    ns.ResizeAll()
    if ns.RefreshOptions then ns.RefreshOptions() end
end

function ns.SetProfile(name)
    if not (ns.global and ns.global.profiles[name]) then return end
    ns.profileName = name
    ns.db = ns.global.profiles[name]
    ns.global.chars[ns.CharKey()] = name
    ApplyProfile()
    ns.Print(T("profil « %s »."):format(name))
end

function ns.NextProfile()
    local names = ns.ProfileNames()
    for i, name in ipairs(names) do
        if name == ns.profileName then return ns.SetProfile(names[i % #names + 1]) end
    end
end

-- New profile: a copy of copyFrom, or the defaults. Returns false when the name is taken or empty.
function ns.NewProfile(name, copyFrom)
    name = name and strtrim(name) or ""
    if name == "" or ns.global.profiles[name] then return false end
    local source = copyFrom and ns.global.profiles[copyFrom]
    local profile = source and CopyTable(source) or {}
    FillDefaults(profile, ns.DEFAULTS)
    ns.global.profiles[name] = profile
    ns.SetProfile(name)
    return true
end

-- Returns false when the new name is taken or empty.
function ns.RenameProfile(old, new)
    local g = ns.global
    new = new and strtrim(new) or ""
    if new == old then return true end
    if new == "" or g.profiles[new] or not g.profiles[old] then return false end
    MoveProfile(g, old, new)
    if ns.profileName == old then ns.profileName = new end
    ns.ApplyKeys()
    if ns.RefreshOptions then ns.RefreshOptions() end
    ns.Print(T("profil « %s » renommé en « %s »."):format(old, new))
    return true
end

function ns.DeleteProfile(name)
    local names = ns.ProfileNames()
    if #names < 2 or not ns.global.profiles[name] then return false end
    ns.global.profiles[name] = nil
    ns.global.keys[name] = nil
    local fallback = ns.global.profiles[ns.DEFAULT_PROFILE] and ns.DEFAULT_PROFILE or ns.ProfileNames()[1]
    for char, used in pairs(ns.global.chars) do
        if used == name then ns.global.chars[char] = fallback end
    end
    if ns.profileName == name then ns.SetProfile(fallback) end
    ns.ApplyKeys()
    return true
end

-- "Par défaut": the active profile goes back to the default settings (its own, for a preset).
function ns.ResetProfile()
    wipe(ns.db)
    FillProfile(ns.db, ns.profileName)
    ApplyProfile()
end

-- Look for a kind. Enemy NPCs never get an icon: "icon only" is "nothing" there.
function ns.ModeAllowed(kind, mode)
    return not (kind == "enemyNpc" and ns.ICON_MODES[mode])
end

function ns.Mode(kind)
    local mode = ns.db and ns.db.plateMode[kind]
    if not ns.MODE_LABEL[mode] then mode = ns.DEFAULTS.plateMode[kind] or "bar" end
    if not ns.ModeAllowed(kind, mode) then mode = "none" end
    return mode
end

function ns.ClassIconOn(row)
    return ns.db and ns.db.classIcon[row] == true
end

function ns.BubbleOn(row, key)
    local t = ns.db and ns.db.bubbles[row]
    return t ~= nil and t[key] == true
end

function ns.NPCCategoryOn(key)
    return not ns.db or ns.db.npcIcons[key] ~= false
end

function ns.InstanceMode()
    local mode = ns.db and ns.db.instanceMode
    return ns.INSTANCE_LABEL[mode] and mode or ns.DEFAULTS.instanceMode
end

---------------------------------------------------------------------------
-- Changing settings: every change goes through here so the screen follows at once.
---------------------------------------------------------------------------
-- Rows of the icon grid that belong to a kind of player.
local ICON_ROWS = { friendlyPlayer = { "group", "raid", "friendlyPlayer" }, enemyPlayer = { "enemyPlayer" } }

function ns.SetMode(kind, mode)
    if not ns.ModeAllowed(kind, mode) then mode = "none" end
    ns.db.plateMode[kind] = mode
    -- a look with an icon while every class icon of that kind is off would show none: switch them on
    local rows = ns.ICON_MODES[mode] and ICON_ROWS[kind]
    if rows then
        local any = false
        for _, row in ipairs(rows) do any = any or ns.ClassIconOn(row) end
        if not any then
            for _, row in ipairs(rows) do ns.db.classIcon[row] = true end
        end
    end
    ns.KeepFriendlyPlatesOn()
    ns.RefreshAll()
    if ns.RefreshOptions then ns.RefreshOptions() end
end

function ns.SetClassIcon(row, on)
    ns.db.classIcon[row] = on and true or false
    ns.RefreshAll()
end

function ns.SetBubble(row, key, on)
    ns.db.bubbles[row] = ns.db.bubbles[row] or {}
    ns.db.bubbles[row][key] = on and true or false
    ns.RefreshAll()
end

function ns.SetNPCCategory(key, on)
    ns.db.npcIcons[key] = on and true or false
    ns.KeepFriendlyPlatesOn()
    ns.RefreshAll()
end

function ns.SetInstanceMode(mode)
    ns.db.instanceMode = mode
    ns.ApplyInstanceSettings()
end

-- Next value in a list of { key = ... } (for buttons that step through choices).
function ns.NextKey(list, current, allowed)
    local index = 1
    for i, item in ipairs(list) do
        if item.key == current then index = i end
    end
    for step = 1, #list do
        local item = list[(index - 1 + step) % #list + 1]
        if not allowed or allowed(item.key) then return item.key end
    end
    return current
end
