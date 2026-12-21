-- Icon Unit Frame - Bubbles
-- Small round badges on the icon's edge: level, health %, debuffs, buffs.
-- In a fight the game hides other units' health from addons; UnitHealthPercent fills the number
-- and its colour in directly, without the addon ever reading them.

local _, ns = ...
local Public = ns.Public

local WHITE = "Interface\\Buttons\\WHITE8X8"
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local GREEN, YELLOW, RED = { 0.25, 0.95, 0.25 }, { 1, 0.85, 0.1 }, { 0.95, 0.2, 0.2 }

function ns.RoundMask(owner, texture)
    if not owner.CreateMaskTexture then return end
    local mask = owner:CreateMaskTexture()
    mask:SetTexture("Interface\\Masks\\CircleMaskScalable", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(texture)
    texture:AddMaskTexture(mask)
end

local function NewBubble(parent, hasIcon)
    local b = CreateFrame("Frame", nil, parent)
    b:SetFrameLevel(parent:GetFrameLevel() + 5)

    local edge = b:CreateTexture(nil, "BACKGROUND")
    edge:SetTexture(WHITE)
    edge:SetVertexColor(0.85, 0.68, 0.25)
    edge:SetAllPoints()
    ns.RoundMask(b, edge)

    local fill = b:CreateTexture(nil, "BORDER")
    fill:SetTexture(WHITE)
    fill:SetVertexColor(0.05, 0.05, 0.05, 0.95)
    fill:SetPoint("TOPLEFT", 1.5, -1.5)
    fill:SetPoint("BOTTOMRIGHT", -1.5, 1.5)
    ns.RoundMask(b, fill)

    if hasIcon then
        b.icon = b:CreateTexture(nil, "ARTWORK")
        b.icon:SetPoint("TOPLEFT", 1.5, -1.5)
        b.icon:SetPoint("BOTTOMRIGHT", -1.5, 1.5)
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        ns.RoundMask(b, b.icon)
    end

    b.text = b:CreateFontString(nil, "OVERLAY")
    b.text:SetFont(FONT, 8, "OUTLINE")
    b:Hide()
    return b
end

-- One bubble per entry of ns.BUBBLES, kept in badge.bubbles[key].
function ns.CreateBubbles(badge)
    badge.bubbles = {}
    for _, def in ipairs(ns.BUBBLES) do
        badge.bubbles[def.key] = NewBubble(badge.holder, def.key == "debuff" or def.key == "buff")
    end
end

-- Place the bubbles around the icon spot (size = the icon's size), slightly over its edge.
function ns.LayoutBubbles(badge, size)
    badge.bubbleSize = size
    local s = math.max(12, math.floor(size * 0.42 + 0.5))
    local d = size * 0.40
    for _, def in ipairs(ns.BUBBLES) do
        local b = badge.bubbles[def.key]
        b:SetSize(s, s)
        b:ClearAllPoints()
        b:SetPoint("CENTER", badge.spot, "CENTER", def.x * d, def.y * d)
        b.text:ClearAllPoints()
        if b.icon then
            b.text:SetFont(FONT, math.max(7, math.floor(s * 0.42)), "OUTLINE")
            b.text:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 2, -2) -- number of auras
        else
            local scale = (def.key == "level") and 0.55 or 0.45
            b.text:SetFont(FONT, math.max(7, math.floor(s * scale)), "OUTLINE")
            b.text:SetPoint("CENTER", b, "CENTER", 0.5, 0)
        end
    end
end

function ns.HideBubbles(badge)
    if not (badge and badge.bubbles) then return end
    for _, b in pairs(badge.bubbles) do b:Hide() end
end

---------------------------------------------------------------------------
-- Contents
---------------------------------------------------------------------------

-- Step colours: red under 30 %, yellow from 30 %, green from 90 %.
local colorCurve
local function HealthCurve()
    if colorCurve ~= nil then return colorCurve or nil end
    colorCurve = false
    if not (C_CurveUtil and C_CurveUtil.CreateColorCurve and CreateColor) then return nil end
    local ok, curve = pcall(C_CurveUtil.CreateColorCurve)
    if not (ok and curve) then return nil end
    if Enum and Enum.LuaCurveType then pcall(curve.SetType, curve, Enum.LuaCurveType.Step) end
    local points = { { 0, RED }, { 0.3, YELLOW }, { 0.9, GREEN } }
    for _, p in ipairs(points) do
        if not pcall(curve.AddPoint, curve, p[1], CreateColor(p[2][1], p[2][2], p[2][3], 1)) then return nil end
    end
    colorCurve = curve
    return curve
end

local function ShowHealth(fs, unit)
    if UnitHealthPercent and CurveConstants and CurveConstants.ScaleTo100 then
        local shown = pcall(function()
            fs:SetFormattedText("%.0f", UnitHealthPercent(unit, true, CurveConstants.ScaleTo100))
        end)
        if shown then
            local curve = HealthCurve()
            local tinted = curve and pcall(function()
                fs:SetTextColor(UnitHealthPercent(unit, true, curve):GetRGB())
            end)
            if not tinted then fs:SetTextColor(1, 1, 1) end
            return
        end
    end
    -- clients without UnitHealthPercent: plain numbers, when readable
    local cur, max = Public(UnitHealth(unit)), Public(UnitHealthMax(unit))
    if not (cur and max and max > 0) then
        fs:SetText("?")
        fs:SetTextColor(1, 1, 1)
        return
    end
    local pct = cur / max * 100
    local c = (pct >= 90 and GREEN) or (pct >= 30 and YELLOW) or RED
    fs:SetFormattedText("%.0f", pct)
    fs:SetTextColor(c[1], c[2], c[3])
end

local function ShowLevel(fs, unit)
    local raw = UnitLevel(unit)
    local level = Public(raw)
    if level == nil then
        pcall(fs.SetFormattedText, fs, "%d", raw)
        fs:SetTextColor(1, 0.82, 0)
    elseif level <= 0 then
        fs:SetText("??")
        fs:SetTextColor(RED[1], RED[2], RED[3])
    else
        fs:SetText(level)
        -- the game's difficulty colour compared with your own level
        local c = GetCreatureDifficultyColor and GetCreatureDifficultyColor(level)
        if c then fs:SetTextColor(c.r, c.g, c.b) else fs:SetTextColor(1, 0.82, 0) end
    end
end

-- First aura's icon and the number of auras for "HARMFUL" or "HELPFUL".
local function Auras(unit, filter)
    local first, count = nil, 0
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        for i = 1, 40 do
            local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, filter)
            if not (ok and aura) then break end
            count = i
            if i == 1 then first = aura.icon end
        end
    else
        local read = (filter == "HARMFUL") and UnitDebuff or UnitBuff
        for i = 1, 40 do
            local name, icon = read(unit, i)
            if not name then break end
            count = i
            if i == 1 then first = icon end
        end
    end
    return first, count
end

local function ShowAuras(b, unit, filter)
    local icon, count = Auras(unit, filter)
    if count == 0 then
        b:Hide()
        return
    end
    if not pcall(b.icon.SetTexture, b.icon, icon) then
        b.icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    end
    b.text:SetText(count > 1 and count or "")
    b:Show()
end

-- wanted: { level = bool, ... }; part: nil (all), "level", "health" or "auras"
function ns.UpdateBubbles(badge, unit, wanted, part)
    local bubbles = badge.bubbles
    if not part or part == "level" then
        if wanted.level then
            ShowLevel(bubbles.level.text, unit)
            bubbles.level:Show()
        else
            bubbles.level:Hide()
        end
    end
    if not part or part == "health" then
        if wanted.health then
            ShowHealth(bubbles.health.text, unit)
            bubbles.health:Show()
        else
            bubbles.health:Hide()
        end
    end
    if not part or part == "auras" then
        if wanted.debuff then ShowAuras(bubbles.debuff, unit, "HARMFUL") else bubbles.debuff:Hide() end
        if wanted.buff then ShowAuras(bubbles.buff, unit, "HELPFUL") else bubbles.buff:Hide() end
    end
end
