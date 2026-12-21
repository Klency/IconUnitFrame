-- Icon Unit Frame - Events
-- Loaded last: wires the game's events to the other files.

local ADDON, ns = ...

local events = CreateFrame("Frame")

-- live bubble contents for units that have a nameplate
local BUBBLE_EVENTS = {
    UNIT_HEALTH = "health", UNIT_HEALTH_FREQUENT = "health", UNIT_MAXHEALTH = "health",
    UNIT_LEVEL = "level", UNIT_AURA = "auras",
}

local handlers = {}

function handlers.ADDON_LOADED(name)
    if name ~= ADDON then return end
    events:UnregisterEvent("ADDON_LOADED")
    ns.LoadSettings()
end

function handlers.PLAYER_LOGIN()
    ns.ApplyInstanceSettings()
    ns.ApplyDistance()
    ns.LoadRangeItems()
    ns.ApplyKeys()
    pcall(ns.SetupOptions)
    pcall(ns.CreateMinimapButton)
end

function handlers.PLAYER_ENTERING_WORLD()
    ns.ApplyInstanceSettings()
    -- IsInInstance() can lag right at this event
    C_Timer.After(1.5, ns.ApplyInstanceSettings)
end

function handlers.PLAYER_REGEN_ENABLED()
    ns.RunPending()
end

function handlers.NAME_PLATE_UNIT_ADDED(unit)
    local plate = C_NamePlate.GetNamePlateForUnit(unit)
    ns.unitPlates[unit] = plate
    if plate then pcall(ns.UpdatePlate, plate, unit) end
end

function handlers.NAME_PLATE_UNIT_REMOVED(unit)
    local plate = ns.unitPlates[unit] or C_NamePlate.GetNamePlateForUnit(unit)
    ns.unitPlates[unit] = nil
    if plate then ns.RemovePlate(plate) end
end

function handlers.UNIT_NAME_UPDATE(unit)
    -- the unit's data just arrived: its class icon can show now
    local plate = unit and ns.unitPlates[unit]
    if plate then pcall(ns.UpdatePlate, plate, unit) end
end

handlers.GROUP_ROSTER_UPDATE = ns.RecheckPlates
handlers.PLAYER_TARGET_CHANGED = ns.RecheckPlates
handlers.UNIT_FACTION = ns.RecheckPlates

events:SetScript("OnEvent", function(_, event, arg1)
    local part = BUBBLE_EVENTS[event]
    if part then
        if arg1 and ns.unitPlates[arg1] then pcall(ns.RefreshBubbles, arg1, part) end
        return
    end
    local learn = ns.LEARN_EVENTS[event]
    if learn then
        pcall(learn)
        return
    end
    local handler = handlers[event]
    if handler then handler(arg1) end
end)

for event in pairs(handlers) do events:RegisterEvent(event) end
-- some events don't exist on every client
for event in pairs(BUBBLE_EVENTS) do pcall(events.RegisterEvent, events, event) end
for event in pairs(ns.LEARN_EVENTS) do pcall(events.RegisterEvent, events, event) end

-- light check for duels / PvP flags (a unit's side changes without a new nameplate) and enemy distance
C_Timer.NewTicker(0.25, function()
    if not ns.db then return end
    ns.RecheckPlates()
    pcall(ns.UpdateEnemyRanges)
end)
