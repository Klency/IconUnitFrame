-- Icon Unit Frame - Minimap button, right-click menu and slash commands
-- Left click: options. Right click: menu. Drag: move the button around the minimap.

local _, ns = ...
local T = ns.T

local button

---------------------------------------------------------------------------
-- Right-click menu
---------------------------------------------------------------------------
local function WithIcon(path, text)
    return "|T" .. path .. ":16:16|t " .. text
end

function ns.LanguageRadios(menu)
    for _, item in ipairs(ns.LANGUAGES) do
        menu:CreateRadio(item.label, function() return ns.Language() == item.key end,
            function() ns.SetLanguage(item.key) end)
    end
end

local function BuildMenu(_, root)
    local keepOpen = MenuResponse and MenuResponse.Refresh
    root:CreateTitle(ns.TITLE)

    local profiles = root:CreateButton(T("Profil") .. T(" : ") .. "|cffffd100" .. ns.profileName .. "|r")
    for _, name in ipairs(ns.ProfileNames()) do
        local key = ns.global.keys[name]
        local label = name .. ((key and key ~= "") and (" |cff999999(" .. key .. ")|r") or "")
        profiles:CreateRadio(label, function() return ns.profileName == name end,
            function() ns.SetProfile(name) end)
    end
    profiles:CreateDivider()
    profiles:CreateButton(T("Nouveau profil..."), function() ns.AskProfileName(T("Nom du nouveau profil :")) end)
    profiles:CreateButton(T("Renommer ce profil..."), ns.AskRename)
    profiles:CreateButton(T("Par défaut (ce profil)"), function()
        ns.Confirm(T("Remettre tous les réglages du profil « %s » par défaut ?"):format(ns.profileName), ns.ResetProfile)
    end)
    root:CreateDivider()

    root:CreateTitle(T("Apparence des barres d'info"))
    for _, kind in ipairs(ns.KINDS) do
        local sub = root:CreateButton(kind.label .. T(" : ") .. "|cffffd100" .. ns.MODE_LABEL[ns.Mode(kind.key)] .. "|r")
        for _, mode in ipairs(ns.MODES) do
            if ns.ModeAllowed(kind.key, mode.key) then
                sub:CreateRadio(mode.label,
                    function() return ns.Mode(kind.key) == mode.key end,
                    function() ns.SetMode(kind.key, mode.key); return keepOpen end)
            end
        end
    end
    local inst = root:CreateButton(T("En donjon / raid") .. T(" : ") .. "|cffffd100" .. ns.INSTANCE_LABEL[ns.InstanceMode()] .. "|r")
    inst:CreateTitle("|cff999999" .. T("Le jeu y verrouille les barres alliées :") .. "|r")
    inst:CreateTitle("|cff999999" .. T("seuls ses propres réglages s'appliquent.") .. "|r")
    for _, mode in ipairs(ns.INSTANCE_MODES) do
        inst:CreateRadio(mode.label,
            function() return ns.InstanceMode() == mode.key end,
            function() ns.SetInstanceMode(mode.key); return keepOpen end)
    end

    root:CreateDivider()
    local grid = root:CreateButton(T("Icône de classe et bulles"))
    for _, row in ipairs(ns.ROWS) do
        local sub = grid:CreateButton(row.label)
        if row.player then
            sub:CreateCheckbox(T("Icône de classe"),
                function() return ns.ClassIconOn(row.key) end,
                function() ns.SetClassIcon(row.key, not ns.ClassIconOn(row.key)) end)
        end
        for _, def in ipairs(ns.BUBBLES) do
            sub:CreateCheckbox(def.label .. " |cff999999(" .. def.where .. ")|r",
                function() return ns.BubbleOn(row.key, def.key) end,
                function() ns.SetBubble(row.key, def.key, not ns.BubbleOn(row.key, def.key)) end)
        end
    end

    local npcs = root:CreateButton(WithIcon(ns.NPC_CATEGORY.repair.icon, T("Icônes des PNJ alliés")))
    for _, cat in ipairs(ns.NPC_CATEGORIES) do
        npcs:CreateCheckbox(WithIcon(cat.icon, cat.label),
            function() return ns.NPCCategoryOn(cat.key) end,
            function() ns.SetNPCCategory(cat.key, not ns.NPCCategoryOn(cat.key)) end)
    end
    npcs:CreateDivider()
    npcs:CreateButton(T("Tout cocher"), function()
        for _, cat in ipairs(ns.NPC_CATEGORIES) do ns.SetNPCCategory(cat.key, true) end
        return keepOpen
    end)
    npcs:CreateButton(T("Tout décocher"), function()
        for _, cat in ipairs(ns.NPC_CATEGORIES) do ns.SetNPCCategory(cat.key, false) end
        return keepOpen
    end)

    root:CreateDivider()
    local language = root:CreateButton(T("Langue") .. T(" : ") .. "|cffffd100" .. ns.LanguageLabel() .. "|r")
    ns.LanguageRadios(language)
    root:CreateButton(T("Options..."), ns.OpenOptions)
end

function ns.ShowMenu(owner)
    if not ns.db then return end
    if MenuUtil and MenuUtil.CreateContextMenu then
        MenuUtil.CreateContextMenu(owner or UIParent, BuildMenu)
    else
        ns.OpenOptions() -- clients without the modern menu: the options panel has everything
    end
end

---------------------------------------------------------------------------
-- Button
---------------------------------------------------------------------------
local function Place()
    local angle = math.rad(ns.global.minimap.angle or 200)
    local radius = (Minimap:GetWidth() or 140) / 2 + 10
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function FollowCursor()
    local mx, my = Minimap:GetCenter()
    local cx, cy = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    ns.global.minimap.angle = math.deg(math.atan2(cy / scale - my, cx / scale - mx)) % 360
    Place()
end

function ns.UpdateMinimapButton()
    if button then button:SetShown(not ns.global.minimap.hide) end
end

function ns.CreateMinimapButton()
    if button or not Minimap then return end
    button = CreateFrame("Button", "IconUnitFrameMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local back = button:CreateTexture(nil, "BACKGROUND")
    back:SetSize(20, 20)
    back:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    back:SetPoint("TOPLEFT", 7, -5)

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("TOPLEFT", 6, -5)
    icon:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles") -- round class icons: the warrior
    icon:SetTexCoord(0, 0.25, 0, 0.25)

    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    border:SetPoint("TOPLEFT")

    button:SetScript("OnClick", function(self, mouse)
        if mouse == "RightButton" then ns.ShowMenu(self) else ns.OpenOptions() end
    end)
    button:SetScript("OnDragStart", function(self) self:SetScript("OnUpdate", FollowCursor) end)
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine(ns.TITLE)
        GameTooltip:AddLine(T("Clic gauche : options"), 1, 1, 1)
        GameTooltip:AddLine(T("Clic droit : menu des réglages"), 1, 1, 1)
        GameTooltip:AddLine(T("Glisser : déplacer ce bouton"), 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    Place()
    ns.UpdateMinimapButton()

    -- also in the AddOns compartment menu, on clients that have it
    if AddonCompartmentFrame and AddonCompartmentFrame.RegisterAddon then
        pcall(AddonCompartmentFrame.RegisterAddon, AddonCompartmentFrame, {
            text = ns.TITLE,
            icon = "Interface\\Icons\\ClassIcon_Warrior",
            notCheckable = true,
            func = function(_, _, _, _, mouse)
                if mouse == "RightButton" then ns.ShowMenu(button) else ns.OpenOptions() end
            end,
        })
    end
end

---------------------------------------------------------------------------
-- /iuf
---------------------------------------------------------------------------
SLASH_ICONUNITFRAME1 = "/iuf"
SLASH_ICONUNITFRAME2 = "/iconunit"
SlashCmdList.ICONUNITFRAME = function(msg)
    msg = (msg or ""):lower():match("^%s*(%S*)") or ""
    if msg == "menu" then
        ns.ShowMenu(button)
    elseif msg == "debug" then
        local function V(v) return (issecretvalue and issecretvalue(v)) and "<secret>" or tostring(v) end
        ns.Print(V(UnitName("target")), "|", ns.DescribeTarget(), "| " .. T("donjon :"), tostring(ns.IsInside()))
        if UnitExists("target") and not ns.Public(UnitIsPlayer("target")) then
            local services, list = ns.NPCServices("target"), {}
            for key in pairs(services) do list[#list + 1] = key end
            ns.Print(T("PNJ"), tostring(ns.NPCID("target")), T("titre :"), tostring(ns.NPCTitle("target")),
                T("services :"), table.concat(list, ", "))
        end
    elseif msg == "oublier" or msg == "forget" then
        ns.ForgetNPCs()
        ns.Print(T("PNJ appris effacés."))
    else
        ns.OpenOptions()
    end
end
