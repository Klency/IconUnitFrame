-- Icon Unit Frame - Plates
-- Draws the class / service icon and the bubbles above each character, and shows the game's own
-- nameplate as chosen (icon only, name only, full bar, icon and bar, or nothing).
-- Everything is attached to the nameplate itself, never to the game's UnitFrame, which the
-- "look" setting (or another addon) may hide.

local _, ns = ...
local Public = ns.Public
local T = ns.T

ns.plates = {}     -- [plate] = { unit, kind, row, target, mode, frame }
ns.unitPlates = {} -- [unit token] = plate, from NAME_PLATE_UNIT_ADDED to _REMOVED
local badges = {}  -- [plate] = our frames on that plate (kept for reuse)
local hiddenLook = setmetatable({}, { __mode = "k" }) -- [game UnitFrame] = "icon" | "name"

local WHITE = "Interface\\Buttons\\WHITE8X8"
local CLASS_ICONS = "Interface\\TargetingFrame\\UI-Classes-Circles"
local BASE_Y = 3     -- bottom of the icon above the plate's centre
local NAME_LIFT = 16 -- extra height when a name or a bar is shown under the icon

---------------------------------------------------------------------------
-- Who is this?
---------------------------------------------------------------------------

-- friendlyPlayer | friendlyNpc | enemyPlayer | enemyNpc; nil while unknown (secret).
function ns.UnitKind(unit)
    local canAttack = UnitCanAttack("player", unit)
    if issecretvalue and issecretvalue(canAttack) then return nil end
    local player = Public(UnitIsPlayer(unit)) and true or false
    if not canAttack then
        local friend = Public(UnitIsFriend("player", unit))
        if friend == nil then return nil end
        if friend then return player and "friendlyPlayer" or "friendlyNpc" end
    end
    return player and "enemyPlayer" or "enemyNpc"
end

local function InMyGroup(unit)
    return (Public(UnitInParty(unit)) or Public(UnitInRaid(unit))) and true or false
end

-- Row of the icon / bubble grid for this unit (group and raid members have their own rows).
function ns.UnitRow(unit, kind)
    if kind == "friendlyPlayer" and InMyGroup(unit) then
        return (IsInRaid and IsInRaid()) and "raid" or "group"
    end
    return kind
end

local function IsMyTarget(unit)
    return Public(UnitIsUnit(unit, "target")) and true or false
end

---------------------------------------------------------------------------
-- The game's own plate
---------------------------------------------------------------------------
-- Bars, levels, auras: made transparent (never hidden), so the game's own logic that shows or hides
-- them (a red name far away, the bar up close...) keeps working and comes back as it was.
local PARTS = { "HealthBarsContainer", "healthBar", "CastBarsContainer", "castBar", "LevelFrame",
    "PlayerLevelDiffFrame", "ClassificationFrame", "BuffFrame", "AurasFrame", "aurasFrame" }

local function Parts(frame, out)
    local n = 0
    for _, key in ipairs(PARTS) do
        local region = frame[key]
        if region and region.SetAlpha then
            n = n + 1
            out[n] = region
        end
    end
    for i = n + 1, #out do out[i] = nil end
    return out
end
local partsBuf = {}

-- While its frame has a look of ours, a region the game makes visible again goes back to transparent.
-- nameOnly: the region (name, raid marker) is transparent in the "icon" look only.
local function Guard(frame, region, nameOnly)
    if region.iufGuarded then return end
    region.iufGuarded = true
    pcall(hooksecurefunc, region, "SetAlpha", function(self)
        local look = hiddenLook[frame]
        if not look or (nameOnly and look ~= "icon") then return end
        local ok, alpha = pcall(self.GetAlpha, self)
        if ok and Public(alpha) and alpha > 0 then self:SetAlpha(0) end
    end)
end

local function HideGameParts(frame, look)
    hiddenLook[frame] = look
    for _, region in ipairs(Parts(frame, partsBuf)) do
        Guard(frame, region, false)
        region:SetAlpha(0)
    end
    local function NameLike(region)
        if region and region.SetAlpha then
            Guard(frame, region, true)
            region:SetAlpha(look == "icon" and 0 or 1)
        end
    end
    NameLike(frame.name)
    NameLike(frame.RaidTargetFrame)
end

local function RestoreGameParts(frame)
    if not (frame and hiddenLook[frame]) then return end
    hiddenLook[frame] = nil -- first, so the guards let the alpha come back
    for _, region in ipairs(Parts(frame, partsBuf)) do region:SetAlpha(1) end
    if frame.name and frame.name.SetAlpha then frame.name:SetAlpha(1) end
    if frame.RaidTargetFrame and frame.RaidTargetFrame.SetAlpha then frame.RaidTargetFrame:SetAlpha(1) end
end

---------------------------------------------------------------------------
-- Our frames on a plate
---------------------------------------------------------------------------
function ns.ApplySizes(badge)
    local db = ns.db
    local ring = db.classIconSize + db.classRing * 2
    badge.class:SetSize(db.classIconSize, db.classIconSize)
    badge.ring:SetSize(ring, ring)
    badge.npc:SetSize(db.npcIconSize, db.npcIconSize)
    badge.bubbleSize = nil -- bubbles placed again on the next update
end

local function NewBadge(plate)
    local holder = CreateFrame("Frame", nil, plate)
    -- a frame made on a nameplate during a fight can come out locked: try again later
    if holder:IsForbidden() then return nil end
    holder:SetAllPoints(plate)
    holder:SetIgnoreParentAlpha(true) -- not faded with the plate when it isn't the target

    local badge = { holder = holder }
    -- invisible spot where the icon sits; the bubbles go around it even without an icon
    badge.spot = holder:CreateTexture(nil, "BACKGROUND")
    badge.spot:SetSize(1, 1)

    badge.class = holder:CreateTexture(nil, "ARTWORK")
    badge.class:SetTexture(CLASS_ICONS)
    badge.class:SetPoint("CENTER", badge.spot, "CENTER")
    ns.RoundMask(holder, badge.class)

    badge.ring = holder:CreateTexture(nil, "ARTWORK", nil, -1)
    badge.ring:SetTexture(WHITE)
    badge.ring:SetPoint("CENTER", badge.class, "CENTER")
    ns.RoundMask(holder, badge.ring)

    badge.npc = holder:CreateTexture(nil, "ARTWORK")
    badge.npc:SetPoint("CENTER", badge.spot, "CENTER")

    ns.CreateBubbles(badge)
    badge.class:Hide()
    badge.ring:Hide()
    badge.npc:Hide()
    ns.ApplySizes(badge)
    return badge
end

local function HideBadge(badge)
    if not badge then return end
    badge.class:Hide()
    badge.ring:Hide()
    badge.npc:Hide()
    ns.HideBubbles(badge)
end

local wanted = {}
local FRIENDLY = { friendlyPlayer = true, friendlyNpc = true }

-- The icon and its bubbles show in the looks with an icon. Enemy NPCs can't have an icon: their
-- bubbles only follow the grid.
local function ShowsBadge(rec)
    return ns.ICON_MODES[rec.mode] or rec.kind == "enemyNpc"
end

-- Bubbles for this unit: its own row, plus the "target" row while it is your friendly target.
local function WantedBubbles(rec)
    local any = false
    if not ShowsBadge(rec) then return wanted, false end
    local asTarget = rec.target and FRIENDLY[rec.kind]
    for _, def in ipairs(ns.BUBBLES) do
        local on = ns.BubbleOn(rec.row, def.key) or (asTarget and ns.BubbleOn("target", def.key)) or false
        wanted[def.key] = on
        any = any or on
    end
    return wanted, any
end

local function WantsClassIcon(rec, unit)
    if not ns.ICON_MODES[rec.mode] or not Public(UnitIsPlayer(unit)) then return false end
    return ns.ClassIconOn(rec.row) or (rec.target and FRIENDLY[rec.kind] and ns.ClassIconOn("target")) or false
end

---------------------------------------------------------------------------
-- Updating a plate
---------------------------------------------------------------------------
function ns.UpdatePlate(plate, unit)
    local frame = plate.UnitFrame
    if frame and frame:IsForbidden() then return end -- locked by the game (dungeons, raids)
    local kind = ns.UnitKind(unit)
    if not kind then return end -- unknown for now: leave it as it is

    local rec = ns.plates[plate]
    if not rec then
        rec = {}
        ns.plates[plate] = rec
    end
    if rec.frame and rec.frame ~= frame then RestoreGameParts(rec.frame) end
    rec.unit, rec.kind, rec.frame = unit, kind, frame
    rec.row = ns.UnitRow(unit, kind)
    rec.target = IsMyTarget(unit)
    rec.mode = ns.Mode(kind)

    if frame then
        if ns.BAR_MODES[rec.mode] then
            RestoreGameParts(frame)
        else
            HideGameParts(frame, rec.mode == "name" and "name" or "icon")
        end
    end
    if rec.mode == "none" then
        HideBadge(badges[plate])
        return
    end

    local coords
    if WantsClassIcon(rec, unit) then
        local _, class = UnitClass(unit)
        class = Public(class)
        coords = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
        rec.class = class
    end
    local service = kind == "friendlyNpc" and ns.ICON_MODES[rec.mode] and Public(UnitName(unit)) and ns.NPCIcon(unit)
    local bubbles, anyBubble = WantedBubbles(rec)

    if not (coords or service or anyBubble) then
        HideBadge(badges[plate]) -- nothing to draw: build nothing
        return
    end
    local badge = badges[plate]
    if not badge then
        badge = NewBadge(plate)
        if not badge then return end
        badges[plate] = badge
    end

    local db = ns.db
    local size = (service and not coords) and db.npcIconSize or db.classIconSize
    local lift = (rec.mode == "icon") and 0 or NAME_LIFT
    badge.spot:ClearAllPoints()
    badge.spot:SetSize(size, size)
    badge.spot:SetPoint("BOTTOM", plate, "CENTER", db.offsetX, BASE_Y + db.offsetY + lift)
    if badge.bubbleSize ~= size then ns.LayoutBubbles(badge, size) end

    if coords then
        local c = (CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS)[rec.class]
        badge.class:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
        badge.ring:SetVertexColor(c and c.r or 1, c and c.g or 1, c and c.b or 1)
        badge.class:Show()
        badge.ring:Show()
    else
        badge.class:Hide()
        badge.ring:Hide()
    end
    if service and not coords then
        badge.npc:SetTexture(service)
        badge.npc:Show()
    else
        badge.npc:Hide()
    end
    if anyBubble then
        ns.UpdateBubbles(badge, unit, bubbles)
    else
        ns.HideBubbles(badge)
    end
end

local SetRangeAlpha -- below

function ns.RemovePlate(plate)
    local rec = ns.plates[plate]
    ns.plates[plate] = nil
    if rec then
        RestoreGameParts(rec.frame)
        if rec.rangeTouched then SetRangeAlpha(plate, rec, 1) end -- the plate is reused for another unit
    end
    RestoreGameParts(plate.UnitFrame)
    HideBadge(badges[plate])
end

function ns.RefreshAll()
    if not ns.db then return end
    for unit, plate in pairs(ns.unitPlates) do
        pcall(ns.UpdatePlate, plate, unit)
    end
end

function ns.ResizeAll()
    for _, badge in pairs(badges) do ns.ApplySizes(badge) end
    ns.RefreshAll()
end

-- Live bubble contents (health, level, auras) for one unit.
function ns.RefreshBubbles(unit, part)
    local plate = ns.unitPlates[unit]
    local rec = plate and ns.plates[plate]
    local badge = plate and badges[plate]
    if not (rec and badge) or rec.mode == "none" then return end
    local bubbles, any = WantedBubbles(rec)
    if any then ns.UpdateBubbles(badge, unit, bubbles, part) end
end

-- Duels, PvP flags, joining a group or changing target change a unit's row without a new plate.
function ns.RecheckPlates()
    for unit, plate in pairs(ns.unitPlates) do
        local rec = ns.plates[plate]
        local kind = ns.UnitKind(unit)
        if kind and (not rec or rec.kind ~= kind or rec.frame ~= plate.UnitFrame
                or rec.target ~= IsMyTarget(unit) or rec.row ~= ns.UnitRow(unit, kind)) then
            pcall(ns.UpdatePlate, plate, unit)
        end
    end
end

---------------------------------------------------------------------------
-- Enemy distance
-- The game shows every plate up to its own distance. For enemies the addon can measure shorter
-- distances with items of known reach (the game answers for enemies even in a fight) and fade the
-- plates that are further. Item list from LibRangeCheck-3.0 (MIT), Forever / Classic Era entries.
---------------------------------------------------------------------------
local RANGE_ITEMS = {
    [10] = { 17626, 10699, 9606, 17689 },
    [15] = { 4559 },
    [20] = { 10645, 1191, 4388, 13892, 17757 },
    [25] = { 13289 },
    [30] = { 835, 2091, 3434, 1404, 1434 },
    [35] = { 1399, 1402 },
    [40] = { 4945, 8348 },
    [45] = { 221316 },
}

function ns.LoadRangeItems()
    if not (C_Item and C_Item.RequestLoadItemDataByID) then return end
    for _, list in pairs(RANGE_ITEMS) do
        for _, id in ipairs(list) do pcall(C_Item.RequestLoadItemDataByID, id) end
    end
end

-- Chosen enemy distance, or nil when plates show as far as the game draws them.
function ns.EnemyDistance()
    local yards = ns.db and ns.db.enemyDistance
    if type(yards) ~= "number" or not RANGE_ITEMS[yards] then return nil end
    if yards >= ns.Distance("distance") then return nil end
    return yards
end

-- true / false, or nil plus the game's secret answer (it can't be read, only handed to SetAlphaFromBoolean).
local function EnemyInRange(unit, yards)
    if not (C_Item and C_Item.IsItemInRange) then return true end
    local out, hasSecret, secret = false, false, nil
    for _, id in ipairs(RANGE_ITEMS[yards]) do
        local ok, answer = pcall(C_Item.IsItemInRange, id, unit)
        if ok then
            if issecretvalue and issecretvalue(answer) then
                if not hasSecret then hasSecret, secret = true, answer end
            elseif answer == true then
                return true
            elseif answer == false then
                out = true
            end
        end
    end
    if hasSecret then return nil, secret end
    return not out -- no answer at all: keep it shown
end

-- Enemies in "full bar" look beyond the chosen distance: the bar goes transparent and the name stays,
-- as the game does further away. alpha nil: the answer is secret, handed to SetAlphaFromBoolean.
function SetRangeAlpha(plate, rec, alpha, secret)
    local frame = plate.UnitFrame
    if not frame or frame:IsForbidden() then return end
    if alpha == 1 and not rec.rangeTouched then return end -- never changed: leave the game's values
    if alpha ~= nil and rec.rangeAlpha == alpha then return end
    rec.rangeAlpha = alpha
    rec.rangeTouched = alpha ~= 1
    for _, region in ipairs(Parts(frame, partsBuf)) do
        if alpha == nil then
            if not (region.SetAlphaFromBoolean and pcall(region.SetAlphaFromBoolean, region, secret, 1, 0)) then
                region:SetAlpha(1)
            end
        else
            region:SetAlpha(alpha)
        end
    end
end

function ns.UpdateEnemyRanges()
    local yards = ns.EnemyDistance()
    for unit, plate in pairs(ns.unitPlates) do
        local rec = ns.plates[plate]
        if rec then
            if yards and not FRIENDLY[rec.kind] and ns.BAR_MODES[rec.mode] then
                local inRange, secret = EnemyInRange(unit, yards)
                if inRange == nil then
                    SetRangeAlpha(plate, rec, nil, secret)
                else
                    SetRangeAlpha(plate, rec, inRange and 1 or 0)
                end
            elseif rec.rangeTouched then
                SetRangeAlpha(plate, rec, 1)
            end
        end
    end
end

-- For /iuf debug.
function ns.DescribeTarget()
    local plate = C_NamePlate.GetNamePlateForUnit("target")
    local rec = plate and ns.plates[plate]
    local badge = plate and badges[plate]
    local frame = plate and plate.UnitFrame
    local state = not plate and T("aucune barre")
        or (frame and frame:IsForbidden() and T("verrouillée par le jeu"))
        or "ok"
    return T("barre : %s | type : %s | ligne : %s | apparence : %s | icône : %s"):format(state,
        tostring(rec and rec.kind), tostring(rec and rec.row), tostring(rec and rec.mode),
        tostring(badge and (badge.class:IsShown() or badge.npc:IsShown()) or false))
end
