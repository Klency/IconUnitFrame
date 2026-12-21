-- Icon Unit Frame - Options panel (Esc > Options > AddOns > Icon Unit Frame)
-- Left: sizes, position, distance, minimap button, NPC icons.
-- Right: look of the game's plates (radio grid with previews), dungeon / raid choice,
-- class icon and bubbles per kind of unit (checkbox grid).

local _, ns = ...
local T = ns.T

local WHITE = "Interface\\Buttons\\WHITE8X8"
local CLASS_ICONS = "Interface\\TargetingFrame\\UI-Classes-Circles"
-- The game's options window shows about 645 units: everything has to fit in CONTENT_W.
local CONTENT_W, CONTENT_H = 644, 1070
local LEFT_W = 295                       -- text width in the left column
local RIGHT_X = 325                      -- right column: RIGHT_X + LABEL_W + 5 * COL_W = 640
local LABEL_W, COL_W, ROW_H = 85, 46, 20
local category
local refreshers = {} -- functions run when the panel is shown

local function OnRefresh(fn) refreshers[#refreshers + 1] = fn end

-- Shown again after a profile change.
function ns.RefreshOptions()
    for _, fn in ipairs(refreshers) do fn() end
end

---------------------------------------------------------------------------
-- Dialogs: profile name, confirmation
---------------------------------------------------------------------------
local function EditBoxOf(popup)
    return popup.editBox or popup.EditBox or (popup.GetEditBox and popup:GetEditBox())
end

StaticPopupDialogs.ICONUNITFRAME_PROFILE_NAME = {
    text = "%s",
    button1 = OKAY or "OK",
    button2 = CANCEL or "Annuler",
    hasEditBox = true,
    maxLetters = 32,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
    OnShow = function(self)
        local box = EditBoxOf(self)
        if box then
            box:SetText("")
            box:SetFocus()
        end
    end,
    OnAccept = function(self, data)
        local box = EditBoxOf(self)
        if box and data then data.done(box:GetText()) end
    end,
    EditBoxOnEnterPressed = function(self, data)
        local popup = self:GetParent()
        data = data or popup.data
        if data then data.done(self:GetText()) end
        popup:Hide()
    end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
}

StaticPopupDialogs.ICONUNITFRAME_CONFIRM = {
    text = "%s",
    button1 = YES or "Oui",
    button2 = NO or "Non",
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    preferredIndex = 3,
    OnAccept = function(_, data) if data then data.done() end end,
}

function ns.AskProfileName(title, copyFrom)
    StaticPopup_Show("ICONUNITFRAME_PROFILE_NAME", title, nil, {
        done = function(name)
            if not ns.NewProfile(name, copyFrom) then ns.Print(T("nom vide ou déjà utilisé.")) end
        end,
    })
end

function ns.AskRename()
    local old = ns.profileName
    local popup = StaticPopup_Show("ICONUNITFRAME_PROFILE_NAME", T("Nouveau nom du profil « %s » :"):format(old), nil, {
        done = function(name)
            if not ns.RenameProfile(old, name) then ns.Print(T("nom vide ou déjà utilisé.")) end
        end,
    })
    local box = popup and EditBoxOf(popup)
    if box then
        box:SetText(old)
        box:HighlightText()
    end
end

function ns.Confirm(text, done)
    StaticPopup_Show("ICONUNITFRAME_CONFIRM", text, nil, { done = done })
end

---------------------------------------------------------------------------
-- Shortcut field: click, then press a key (with Ctrl / Alt / Shift if wanted).
-- Right click clears it. Escape cancels.
---------------------------------------------------------------------------
local MODIFIER_ONLY = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true,
    SHIFT = true, CTRL = true, ALT = true, UNKNOWN = true }

local function KeyField(parent, get, set)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(140, 22)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:EnableKeyboard(false)
    local function Show()
        local key = get()
        if key and key ~= "" then
            b:SetText(GetBindingText and GetBindingText(key) or key)
        else
            b:SetText("|cff999999" .. T("Aucun") .. "|r")
        end
    end
    local function Stop()
        b.waiting = false
        b:EnableKeyboard(false)
        Show()
    end
    b:SetScript("OnClick", function(self, mouse)
        if mouse == "RightButton" then
            set(nil)
            Stop()
            return
        end
        self.waiting = true
        self:EnableKeyboard(true)
        self:SetText("|cffffd100" .. T("Appuie sur une touche...") .. "|r")
    end)
    b:SetScript("OnKeyDown", function(self, key)
        if not self.waiting then
            pcall(self.SetPropagateKeyboardInput, self, true)
            return
        end
        pcall(self.SetPropagateKeyboardInput, self, false)
        if MODIFIER_ONLY[key] then return end
        if key ~= "ESCAPE" then
            local combo = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "")
                .. (IsShiftKeyDown() and "SHIFT-" or "") .. key
            set(combo)
        end
        Stop()
    end)
    b:SetScript("OnHide", Stop)
    OnRefresh(Show)
    return b
end

-- A key used by one profile shortcut is taken off the others.
local function SetShortcut(owner, key)
    local g = ns.global
    if key then
        for name, used in pairs(g.keys) do
            if used == key then g.keys[name] = nil end
        end
        if g.nextKey == key then g.nextKey = nil end
    end
    if owner == nil then g.nextKey = key else g.keys[owner] = key end
    ns.ApplyKeys()
end

local function Text(parent, template, text)
    local fs = parent:CreateFontString(nil, "ARTWORK", template)
    fs:SetText(text)
    return fs
end

local function Check(parent, size)
    local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    if size then check:SetSize(size, size) end
    return check
end

local function Radio(parent)
    local ok, radio = pcall(CreateFrame, "CheckButton", nil, parent, "UIRadioButtonTemplate")
    if ok and radio then return radio end
    return Check(parent, 22)
end

local function Disable(button)
    button:Disable()
    button:SetAlpha(0.3)
end

---------------------------------------------------------------------------
-- Slider with arrows, saved in ns.db[key]
---------------------------------------------------------------------------
local sliderCount = 0
-- step: 1 by default; show(value): the text after the label (the value by default)
local function Slider(parent, label, low, high, get, set, step, show)
    step = step or 1
    show = show or tostring
    sliderCount = sliderCount + 1
    local name = "IconUnitFrameSlider" .. sliderCount
    local s = CreateFrame("Slider", name, parent, "OptionsSliderTemplate")
    s:SetWidth(210)
    s:SetMinMaxValues(low, high)
    s:SetValueStep(step)
    s:SetObeyStepOnDrag(true)
    _G[name .. "Low"]:SetText(low)
    _G[name .. "High"]:SetText(high)
    local title = _G[name .. "Text"]
    title:ClearAllPoints() -- left-aligned: a long value was cut on the left when centred
    title:SetPoint("BOTTOMLEFT", s, "TOPLEFT", -22, 2)
    title:SetJustifyH("LEFT")
    local quiet = false
    s:SetScript("OnValueChanged", function(_, value)
        value = math.floor(value / step + 0.5) * step
        if not quiet and ns.db then set(value) end
        title:SetText(label .. T(" : ") .. show(value)) -- after set: the text may show what the game kept
    end)
    local function Arrow(left)
        local b = CreateFrame("Button", nil, s)
        b:SetSize(18, 18)
        local base = "Interface\\Buttons\\UI-SpellbookIcon-" .. (left and "PrevPage" or "NextPage")
        b:SetNormalTexture(base .. "-Up")
        b:SetPushedTexture(base .. "-Down")
        b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
        b:SetScript("OnClick", function()
            s:SetValue(math.max(low, math.min(high, get() + (left and -step or step))))
        end)
        if left then b:SetPoint("RIGHT", s, "LEFT", -4, 0) else b:SetPoint("LEFT", s, "RIGHT", 4, 0) end
    end
    Arrow(true)
    Arrow(false)
    OnRefresh(function()
        quiet = true -- showing the current value must not save it
        s:SetValue(get())
        title:SetText(label .. T(" : ") .. show(get()))
        quiet = false
    end)
    return s
end

---------------------------------------------------------------------------
-- Building the panel
---------------------------------------------------------------------------
local function Build()
    local panel = CreateFrame("Frame")
    panel.name = ns.TITLE

    -- everything in a scroll frame, so nothing is cut on small screens
    local content = panel
    local okScroll, scroll = pcall(CreateFrame, "ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    if okScroll and scroll then
        scroll:SetPoint("TOPLEFT", 0, -6)
        scroll:SetPoint("BOTTOMRIGHT", -28, 6)
        content = CreateFrame("Frame", nil, scroll)
        content:SetSize(CONTENT_W, CONTENT_H)
        scroll:SetScrollChild(content)
        -- narrower window: shrink everything rather than cut the right side
        local function Fit()
            local width = scroll:GetWidth()
            if width and width > 0 then content:SetScale(math.min(1, width / CONTENT_W)) end
        end
        scroll:SetScript("OnSizeChanged", Fit)
        OnRefresh(Fit)
    end

    local title = Text(content, "GameFontNormalLarge", ns.TITLE)
    title:SetPoint("TOPLEFT", 16, -12)
    local intro = Text(content, "GameFontHighlightSmall",
        T("Icônes de classe et de service, niveau, vie, buffs et debuffs au-dessus des personnages.\n"
        .. "Clic droit sur le bouton de la minimap pour les mêmes réglages en menu."))
    intro:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -6)
    intro:SetJustifyH("LEFT")

    -------------------------------------------------------------- left column
    local db = function() return ns.db end
    local function Number(key) return function() return db()[key] end end

    -- Language
    local languageButton = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    languageButton:SetSize(180, 20)
    languageButton:SetPoint("TOPRIGHT", content, "TOPLEFT", RIGHT_X + LABEL_W + 5 * COL_W, -8)
    OnRefresh(function()
        languageButton:SetText(T("Langue") .. T(" : ") .. ns.LanguageLabel() .. "  |cffffd100v|r")
    end)
    languageButton:SetScript("OnClick", function(self)
        if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(self, function(_, root) ns.LanguageRadios(root) end)
        else
            ns.SetLanguage(ns.NextKey(ns.LANGUAGES, ns.Language()))
        end
    end)

    -- Profiles
    local profileTitle = Text(content, "GameFontNormal", T("Profil (propre à chaque personnage)"))
    profileTitle:SetPoint("TOPLEFT", intro, "BOTTOMLEFT", 0, -14)
    local profileButton = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    profileButton:SetSize(196, 22)
    profileButton:SetPoint("TOPLEFT", profileTitle, "BOTTOMLEFT", 0, -6)
    OnRefresh(function() profileButton:SetText(ns.profileName .. "  |cffffd100v|r") end)
    profileButton:SetScript("OnClick", function(self)
        if MenuUtil and MenuUtil.CreateContextMenu then
            MenuUtil.CreateContextMenu(self, function(_, root)
                root:CreateTitle(T("Profils"))
                for _, name in ipairs(ns.ProfileNames()) do
                    root:CreateRadio(name, function() return ns.profileName == name end,
                        function() ns.SetProfile(name) end)
                end
            end)
        else
            ns.NextProfile()
        end
    end)

    local function SmallButton(text, width, onClick)
        local b = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
        b:SetSize(width, 22)
        b:SetText(text)
        b:SetScript("OnClick", onClick)
        return b
    end
    local newButton = SmallButton(T("Nouveau"), 70, function() ns.AskProfileName(T("Nom du nouveau profil :")) end)
    newButton:SetPoint("TOPLEFT", profileButton, "BOTTOMLEFT", 0, -4)
    local copyButton = SmallButton(T("Copier"), 62, function()
        ns.AskProfileName(T("Nom de la copie de « %s » :"):format(ns.profileName), ns.profileName)
    end)
    copyButton:SetPoint("LEFT", newButton, "RIGHT", 4, 0)
    local renameButton = SmallButton(T("Renommer"), 78, ns.AskRename)
    renameButton:SetPoint("LEFT", copyButton, "RIGHT", 4, 0)
    local deleteButton = SmallButton(T("Supprimer"), 80, function()
        if #ns.ProfileNames() < 2 then
            ns.Print(T("impossible de supprimer le seul profil."))
            return
        end
        local name = ns.profileName
        ns.Confirm(T("Supprimer le profil « %s » ?"):format(name), function() ns.DeleteProfile(name) end)
    end)
    deleteButton:SetPoint("LEFT", renameButton, "RIGHT", 4, 0)
    local defaultButton = SmallButton(T("Par défaut"), 90, function()
        ns.Confirm(T("Remettre tous les réglages du profil « %s » par défaut ?"):format(ns.profileName),
            ns.ResetProfile)
    end)
    defaultButton:SetPoint("LEFT", profileButton, "RIGHT", 8, 0)

    local keyLabel = Text(content, "GameFontHighlightSmall", T("Raccourci vers ce profil"))
    keyLabel:SetPoint("TOPLEFT", newButton, "BOTTOMLEFT", 0, -12)
    local keyField = KeyField(content, function() return ns.global.keys[ns.profileName] end,
        function(key) SetShortcut(ns.profileName, key) end)
    keyField:SetPoint("LEFT", keyLabel, "LEFT", 150, 0)
    local nextLabel = Text(content, "GameFontHighlightSmall", T("Raccourci profil suivant"))
    nextLabel:SetPoint("TOPLEFT", keyLabel, "BOTTOMLEFT", 0, -14)
    local nextField = KeyField(content, function() return ns.global.nextKey end,
        function(key) SetShortcut(nil, key) end)
    nextField:SetPoint("LEFT", nextLabel, "LEFT", 150, 0)
    local keyNote = Text(content, "GameFontDisableSmall",
        T("Clic puis une touche (avec Ctrl / Alt / Maj si tu veux). Clic droit : effacer.\n"
        .. "Le raccourci passe avant l'action déjà liée à cette touche."))
    keyNote:SetPoint("TOPLEFT", nextLabel, "BOTTOMLEFT", 0, -12)
    keyNote:SetWidth(LEFT_W)
    keyNote:SetJustifyH("LEFT")
    local sliders = {
        { T("Taille de l'icône de classe"), "classIconSize", ns.ResizeAll },
        { T("Épaisseur du cercle de classe"), "classRing", ns.ResizeAll },
        { T("Taille des icônes de PNJ"), "npcIconSize", ns.ResizeAll },
        { T("Décalage horizontal"), "offsetX", ns.RefreshAll },
        { T("Décalage vertical"), "offsetY", ns.RefreshAll },
    }
    local last
    for i, def in ipairs(sliders) do
        local key, after = def[2], def[3]
        local limits = ns.LIMITS[key]
        local s = Slider(content, def[1], limits[1], limits[2], Number(key), function(v)
            db()[key] = v
            after()
        end)
        if i == 1 then
            s:SetPoint("TOPLEFT", keyNote, "BOTTOMLEFT", 24, -36)
        else
            s:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -36)
        end
        last = s
    end

    local distanceRows = { { T("Distance générale (mètres)"), "distance" } }
    if ns.HasCVar(ns.DistanceCVar("playerDistance")) then
        distanceRows[2] = { T("Distance des joueurs (mètres)"), "playerDistance" }
    end
    for _, def in ipairs(distanceRows) do
        local key = def[2]
        local limits = ns.LIMITS.distance
        local s = Slider(content, def[1], limits[1], limits[2], function() return ns.Distance(key) end,
            function(v)
                db()[key] = v
                ns.ApplyDistance()
            end, 1,
            function(v)
                -- the value the game really uses (it caps it, and waits for the end of a fight)
                local inGame = tonumber(GetCVar(ns.DistanceCVar(key)) or "")
                local text = tostring(v)
                if inGame and math.floor(inGame + 0.5) ~= v then text = text .. "  |cffff8040" .. T("(jeu : %s)"):format(inGame) .. "|r" end
                if db()[key] == "game" then text = text .. "  |cff999999" .. T("(défaut du jeu)") .. "|r" end
                return text
            end)
        s:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -36)
        last = s
    end
    local resetDistance = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    resetDistance:SetSize(190, 22)
    resetDistance:SetText(T("Distances : défaut du jeu"))
    resetDistance:SetScript("OnClick", function()
        ns.ResetDistance()
        for _, fn in ipairs(refreshers) do fn() end
    end)
    resetDistance:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(T("Remet la distance générale et celle des joueurs à la valeur par défaut du jeu."), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    resetDistance:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- enemies: shorter distances measured by the addon (the value after the last one = "max")
    local enemySlider = Slider(content, T("Distance des barres ennemies"), ns.ENEMY_RANGES[1], ns.ENEMY_RANGE_MAX,
        function()
            local v = db().enemyDistance
            return (type(v) == "number" and v > 0) and v or ns.ENEMY_RANGE_MAX
        end,
        function(v)
            db().enemyDistance = (v >= ns.ENEMY_RANGE_MAX) and 0 or v
            ns.UpdateEnemyRanges()
        end, 5,
        function(v) return (v >= ns.ENEMY_RANGE_MAX) and T("comme la générale") or (v .. T(" m")) end)
    enemySlider:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -36)
    last = enemySlider

    local distanceNote = Text(content, "GameFontDisableSmall",
        T("Distance générale : celle des barres d'info du jeu (le jeu peut la plafonner).\n"
        .. "Ennemis en « Barre complète » : au-delà, la barre s'efface et le nom rouge reste."))
    distanceNote:SetPoint("TOPLEFT", last, "BOTTOMLEFT", -24, -22)
    distanceNote:SetWidth(LEFT_W)
    distanceNote:SetJustifyH("LEFT")
    resetDistance:SetPoint("TOPLEFT", distanceNote, "BOTTOMLEFT", 0, -8)

    local minimapCheck = Check(content)
    minimapCheck:SetPoint("TOPLEFT", resetDistance, "BOTTOMLEFT", -4, -8)
    local minimapLabel = Text(content, "GameFontHighlightSmall", T("Bouton sur la minimap"))
    minimapLabel:SetPoint("LEFT", minimapCheck, "RIGHT", 2, 0)
    minimapCheck:SetScript("OnClick", function(self)
        ns.global.minimap.hide = not self:GetChecked()
        ns.UpdateMinimapButton()
    end)
    OnRefresh(function() minimapCheck:SetChecked(not ns.global.minimap.hide) end)

    local npcTitle = Text(content, "GameFontNormal", T("Icônes des PNJ alliés"))
    npcTitle:SetPoint("TOPLEFT", minimapCheck, "BOTTOMLEFT", 4, -10)
    for i, cat in ipairs(ns.NPC_CATEGORIES) do
        local check = Check(content, 22)
        local column, row = (i - 1) % 2, math.floor((i - 1) / 2)
        check:SetPoint("TOPLEFT", npcTitle, "BOTTOMLEFT", column * 150 - 4, -4 - row * 22)
        local label = Text(content, "GameFontHighlightSmall", "|T" .. cat.icon .. ":14:14|t " .. cat.label)
        label:SetPoint("LEFT", check, "RIGHT", 0, 0)
        check:SetScript("OnClick", function(self) ns.SetNPCCategory(cat.key, self:GetChecked()) end)
        OnRefresh(function() check:SetChecked(ns.NPCCategoryOn(cat.key)) end)
    end

    -------------------------------------------------------------- right column
    local right = CreateFrame("Frame", nil, content)
    right:SetSize(1, 1)
    right:SetPoint("TOPLEFT", content, "TOPLEFT", RIGHT_X, -70)
    local function ColX(c) return LABEL_W + (c - 0.5) * COL_W end

    -- Look of the game's plates
    local lookTitle = Text(content, "GameFontNormal", T("Apparence des barres d'info"))
    lookTitle:SetPoint("TOPLEFT", right, "TOPLEFT", 0, 0)
    local lookTop = CreateFrame("Frame", nil, content)
    lookTop:SetSize(1, 1)
    lookTop:SetPoint("TOPLEFT", lookTitle, "BOTTOMLEFT", 0, -6)

    local PREVIEW_H = 30
    local _, myClass = UnitClass("player")
    local myCoords = myClass and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[myClass]
    local myColour = myClass and (CUSTOM_CLASS_COLORS or RAID_CLASS_COLORS)[myClass]
    local function PreviewIcon(x, y, size)
        local ring = content:CreateTexture(nil, "ARTWORK", nil, -1)
        ring:SetTexture(WHITE)
        ring:SetSize(size + 4, size + 4)
        ring:SetPoint("CENTER", lookTop, "TOPLEFT", x, y)
        if myColour then ring:SetVertexColor(myColour.r, myColour.g, myColour.b) end
        ns.RoundMask(content, ring)
        local icon = content:CreateTexture(nil, "ARTWORK")
        icon:SetTexture(CLASS_ICONS)
        if myCoords then icon:SetTexCoord(myCoords[1], myCoords[2], myCoords[3], myCoords[4]) end
        icon:SetSize(size, size)
        icon:SetPoint("CENTER", ring, "CENTER")
        ns.RoundMask(content, icon)
    end
    local function PreviewBar(x, top)
        local back = content:CreateTexture(nil, "ARTWORK", nil, -1)
        back:SetTexture(WHITE)
        back:SetVertexColor(0, 0, 0, 0.9)
        back:SetSize(38, 9)
        back:SetPoint("TOP", lookTop, "TOPLEFT", x, top)
        local fill = content:CreateTexture(nil, "ARTWORK")
        fill:SetTexture("Interface\\TargetingFrame\\UI-StatusBar")
        fill:SetVertexColor(0.1, 0.85, 0.1)
        fill:SetSize(26, 7)
        fill:SetPoint("TOPLEFT", back, "TOPLEFT", 1, -1)
    end
    for c, mode in ipairs(ns.MODES) do
        local x, y = ColX(c), -PREVIEW_H / 2
        if mode.key == "icon" then
            PreviewIcon(x, y, 22)
        elseif mode.key == "name" then
            local name = Text(content, "GameFontNormal", T("Nom"))
            name:SetTextColor(1, 1, 1)
            name:SetPoint("CENTER", lookTop, "TOPLEFT", x, y)
        elseif mode.key == "bar" then
            local name = Text(content, "GameFontHighlightSmall", T("Nom"))
            name:SetPoint("BOTTOM", lookTop, "TOPLEFT", x, y + 1)
            PreviewBar(x, y - 2)
        elseif mode.key == "iconbar" then
            PreviewIcon(x, y + 6, 16)
            PreviewBar(x, y - 6)
        else
            local none = Text(content, "GameFontDisableSmall", T("(rien)"))
            none:SetPoint("CENTER", lookTop, "TOPLEFT", x, y)
        end
    end

    local radios = {}
    local function RefreshRadios()
        for _, r in ipairs(radios) do r:SetChecked(ns.Mode(r.kind) == r.mode) end
    end
    OnRefresh(RefreshRadios)
    for row, kind in ipairs(ns.KINDS) do
        local y = -PREVIEW_H - (row - 0.5) * ROW_H
        local label = Text(content, "GameFontHighlightSmall", kind.label)
        label:SetPoint("LEFT", lookTop, "TOPLEFT", 0, y)
        for c, mode in ipairs(ns.MODES) do
            local radio = Radio(content)
            radio:SetPoint("CENTER", lookTop, "TOPLEFT", ColX(c), y)
            radio.kind, radio.mode = kind.key, mode.key
            if ns.ModeAllowed(kind.key, mode.key) then
                radio:SetScript("OnClick", function()
                    ns.SetMode(kind.key, mode.key)
                    RefreshRadios()
                end)
            else
                Disable(radio) -- enemy NPCs never get an icon
            end
            radios[#radios + 1] = radio
        end
    end

    -- Dungeon / raid
    local instanceButton = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    instanceButton:SetSize(LABEL_W + #ns.MODES * COL_W, 22)
    instanceButton:SetPoint("TOPLEFT", lookTop, "TOPLEFT", 0, -PREVIEW_H - #ns.KINDS * ROW_H - 8)
    local function InstanceText() return T("En donjon / raid") .. T(" : ") .. ns.INSTANCE_LABEL[ns.InstanceMode()] end
    instanceButton:SetScript("OnClick", function(self)
        ns.SetInstanceMode(ns.NextKey(ns.INSTANCE_MODES, ns.InstanceMode()))
        self:SetText(InstanceText())
    end)
    OnRefresh(function() instanceButton:SetText(InstanceText()) end)
    local instanceNote = Text(content, "GameFontDisableSmall",
        T("En donjon et en raid, le jeu verrouille les barres alliées : aucune icône n'y est possible, "
        .. "seuls ses propres réglages s'appliquent (changés en entrant, remis en sortant)."))
    instanceNote:SetPoint("TOPLEFT", instanceButton, "BOTTOMLEFT", 0, -6)
    instanceNote:SetWidth(LABEL_W + #ns.MODES * COL_W)
    instanceNote:SetJustifyH("LEFT")

    -- Class icon and bubbles per row
    local gridTitle = Text(content, "GameFontNormal", T("Icône de classe et bulles"))
    gridTitle:SetPoint("TOPLEFT", instanceNote, "BOTTOMLEFT", 0, -16)
    local gridTop = CreateFrame("Frame", nil, content)
    gridTop:SetSize(1, 1)
    gridTop:SetPoint("TOPLEFT", gridTitle, "BOTTOMLEFT", 0, -4)

    local columns = { { key = "class", label = T("Icône") } }
    for _, def in ipairs(ns.BUBBLES) do columns[#columns + 1] = def end
    for c, col in ipairs(columns) do
        local head = Text(content, "GameFontHighlightSmall", col.label)
        head:SetPoint("TOP", gridTop, "TOPLEFT", ColX(c), 0)
    end
    local checks = {}
    for r, row in ipairs(ns.ROWS) do
        local y = -16 - (r - 0.5) * ROW_H
        local label = Text(content, "GameFontHighlightSmall", row.label)
        label:SetPoint("LEFT", gridTop, "TOPLEFT", 0, y)
        for c, col in ipairs(columns) do
            local check = Check(content, 24)
            check:SetPoint("CENTER", gridTop, "TOPLEFT", ColX(c), y)
            check.row, check.col = row.key, col.key
            if col.key == "class" and not row.player then
                Disable(check) -- NPCs have no class icon
            else
                check:SetScript("OnClick", function(self)
                    if col.key == "class" then
                        ns.SetClassIcon(row.key, self:GetChecked())
                    else
                        ns.SetBubble(row.key, col.key, self:GetChecked())
                    end
                end)
            end
            checks[#checks + 1] = check
        end
    end
    OnRefresh(function()
        for _, check in ipairs(checks) do
            if check.col == "class" then
                check:SetChecked(ns.ClassIconOn(check.row))
            else
                check:SetChecked(ns.BubbleOn(check.row, check.col))
            end
        end
    end)
    local gridNote = Text(content, "GameFontDisableSmall",
        T("Niveau en haut à droite, vie en bas à gauche, debuffs en bas à droite, buffs en haut à gauche. "
        .. "La ligne Cible s'ajoute à celle du personnage que tu cibles.\n"
        .. "L'icône et ses bulles ne s'affichent qu'en « Icône seule » ou « Icône + barre » (sauf bulles des PNJ ennemis)."))
    gridNote:SetPoint("TOPLEFT", gridTop, "TOPLEFT", 0, -16 - #ns.ROWS * ROW_H - 4)
    gridNote:SetWidth(LABEL_W + #columns * COL_W)
    gridNote:SetJustifyH("LEFT")

    panel:SetScript("OnShow", function()
        for _, fn in ipairs(refreshers) do fn() end
    end)
    return panel
end

function ns.SetupOptions()
    if category or not (Settings and Settings.RegisterCanvasLayoutCategory) then return end
    local panel = Build()
    category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
    Settings.RegisterAddOnCategory(category)
end

function ns.OpenOptions()
    if category and Settings and Settings.OpenToCategory then
        Settings.OpenToCategory(category:GetID())
    else
        ns.Print(T("panneau d'options indisponible."))
    end
end
