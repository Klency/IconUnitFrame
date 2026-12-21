-- Icon Unit Frame - NPC services
-- Finds what an NPC offers (repairs, trainer, bank...) from the title under its name, and
-- remembers what is seen when talking to it.

local _, ns = ...
local Public = ns.Public

---------------------------------------------------------------------------
-- Categories, in menu order. The first icon file the client has is used.
---------------------------------------------------------------------------
ns.NPC_CATEGORIES = {
    { key = "repair",       label = "Réparateur",
      icons = { "Interface\\Minimap\\Tracking\\Repair" } },
    { key = "vendor",       label = "Vendeur",
      icons = { "Interface\\GossipFrame\\VendorGossipIcon", "Interface\\Minimap\\Tracking\\Food" } },
    { key = "reagents",     label = "Vendeur de réactifs",
      icons = { "Interface\\Minimap\\Tracking\\Reagents", "Interface\\GossipFrame\\VendorGossipIcon" } },
    { key = "poisons",      label = "Vendeur de poisons",
      icons = { "Interface\\Minimap\\Tracking\\Poisons", "Interface\\GossipFrame\\VendorGossipIcon" } },
    { key = "classTrainer", label = "Maître de classe",
      icons = { "Interface\\Minimap\\Tracking\\Class", "Interface\\GossipFrame\\TrainerGossipIcon" } },
    { key = "profTrainer",  label = "Maître de métier",
      icons = { "Interface\\Minimap\\Tracking\\Profession", "Interface\\GossipFrame\\TrainerGossipIcon" } },
    { key = "auctioneer",   label = "Commissaire-priseur",
      icons = { "Interface\\Minimap\\Tracking\\Auctioneer", "Interface\\GossipFrame\\BankerGossipIcon" } },
    { key = "banker",       label = "Banquier",
      icons = { "Interface\\Minimap\\Tracking\\Banker", "Interface\\GossipFrame\\BankerGossipIcon" } },
    { key = "innkeeper",    label = "Aubergiste",
      icons = { "Interface\\Minimap\\Tracking\\Innkeeper", "Interface\\GossipFrame\\BinderGossipIcon" } },
    { key = "flightmaster", label = "Maître de vol",
      icons = { "Interface\\Minimap\\Tracking\\FlightMaster", "Interface\\GossipFrame\\TaxiGossipIcon" } },
    { key = "stable",       label = "Maître des écuries",
      icons = { "Interface\\Minimap\\Tracking\\StableMaster", "Interface\\GossipFrame\\GossipGossipIcon" } },
    { key = "battlemaster", label = "Maître de guerre",
      icons = { "Interface\\Minimap\\Tracking\\BattleMaster", "Interface\\GossipFrame\\BattleMasterGossipIcon" } },
}

ns.NPC_CATEGORY = {}
for _, cat in ipairs(ns.NPC_CATEGORIES) do
    ns.NPC_CATEGORY[cat.key] = cat
    cat.icon = cat.icons[1]
    if GetFileIDFromPath then
        for _, path in ipairs(cat.icons) do
            local ok, id = pcall(GetFileIDFromPath, (path:gsub("\\", "/")))
            if ok and id then
                cat.icon = path
                break
            end
        end
    end
end

-- When an NPC has several services, the first one here gives the icon.
local ICON_ORDER = { "auctioneer", "banker", "flightmaster", "innkeeper", "stable", "battlemaster",
    "classTrainer", "profTrainer", "repair", "reagents", "poisons", "vendor" }

---------------------------------------------------------------------------
-- Title keywords (lowercase, French and English)
---------------------------------------------------------------------------
local SERVICE_WORDS = {
    auctioneer   = { "commissaire", "auctioneer" },
    banker       = { "banquier", "banquière", "banker" },
    innkeeper    = { "aubergiste", "innkeeper" },
    flightmaster = { "maître de vol", "maîtresse de vol", "griffon", "hippogriffe", "chauve-souris",
                     "coursier du vent", "coursiers du vent", "flight master", "gryphon master",
                     "wind rider", "bat handler", "hippogryph" },
    stable       = { "écurie", "stable master" },
    battlemaster = { "maître de guerre", "maîtresse de guerre", "battlemaster" },
    reagents     = { "réactif", "reagent" },
    poisons      = { "poison" },
    repair       = { "armurier", "armurière", "fabricant d'armes", "fabricant d'armures", "marchand d'armes",
                     "marchande d'armes", "forgeron", "réparation", "armorer", "weaponsmith", "armorsmith",
                     "blacksmith", "repair" },
    vendor       = { "marchand", "vendeu", "fourniture", "fournisseu", "négociant", "boulang", "boucher",
                     "épicier", "épicière", "tavern", "merchant", "vendor", "supplies", "trader", "goods",
                     "provision" },
}
local TEACHER_WORDS = { "entraîneu", "entraineu", "trainer", "maître", "maîtresse", "instructeur", "instructrice" }
local CLASS_WORDS = { "guerri", "mage", "prêtre", "démonist", "chasseu", "chasseresse", "voleu", "druid",
    "paladin", "chaman", "warrior", "priest", "warlock", "hunter", "rogue", "shaman" }
local CRAFT_WORDS = { "alchimi", "forge", "enchant", "ingénie", "herbor", "minage", "mineu", "couture",
    "tailleu", "cuir", "dépeç", "dépec", "cuisin", "secour", "pêche", "pêcheu", "alchem", "blacksmith",
    "engineer", "herbalis", "mining", "tailor", "leatherwork", "skinning", "cooking", "first aid", "fishing" }

local function Contains(text, words)
    for i = 1, #words do
        if text:find(words[i], 1, true) then return true end
    end
    return false
end

local function ServicesFromTitle(title)
    local found = {}
    if not title or title == "" then return found end
    local text = title:lower()
    local teacher = Contains(text, TEACHER_WORDS)
    local crafts, classes = Contains(text, CRAFT_WORDS), Contains(text, CLASS_WORDS)
    for key, words in pairs(SERVICE_WORDS) do
        if Contains(text, words) then found[key] = true end
    end
    if teacher and (crafts or classes) then
        -- "Maître forgeron", "Entraîneur de poisons": a teacher, not a shop
        found.repair, found.vendor, found.poisons = nil, nil, nil
        if crafts then found.profTrainer = true else found.classTrainer = true end
    end
    if found.repair or found.reagents or found.poisons then found.vendor = true end
    return found
end

---------------------------------------------------------------------------
-- Reading the NPC
---------------------------------------------------------------------------
function ns.NPCID(unit)
    local guid = Public(UnitGUID(unit))
    if not guid then return nil end
    local kind, _, _, _, _, id = strsplit("-", guid)
    if kind ~= "Creature" then return nil end
    return tonumber(id)
end

local tipLines = {}
local scanner

local function ReadTooltip(unit)
    wipe(tipLines)
    if C_TooltipInfo and C_TooltipInfo.GetUnit then
        local ok, data = pcall(C_TooltipInfo.GetUnit, unit)
        if not (ok and data and data.lines) then return nil end
        for i, line in ipairs(data.lines) do tipLines[i] = Public(line.leftText) end
        return tipLines
    end
    if not scanner then
        scanner = CreateFrame("GameTooltip", "IconUnitFrameScanner", nil, "GameTooltipTemplate")
        scanner:SetOwner(WorldFrame, "ANCHOR_NONE")
    end
    scanner:ClearLines()
    if not pcall(scanner.SetUnit, scanner, unit) then return nil end
    for i = 1, 5 do
        local fs = _G["IconUnitFrameScannerTextLeft" .. i]
        tipLines[i] = Public(fs and fs:GetText())
    end
    return tipLines
end

-- "Armurier" for an NPC shown as "<Armurier>"; "" when it has no title; nil while unreadable.
function ns.NPCTitle(unit)
    local lines = ReadTooltip(unit)
    if not (lines and lines[1]) then return nil end
    for i = 2, 4 do
        local inside = lines[i] and lines[i]:match("^%s*<(.+)>%s*$")
        if inside then return inside end
    end
    local second = lines[2]
    if second and not (second:match("^[Ll]evel") or second:match("^[Nn]iveau") or second:match("^%d")) then
        return second
    end
    return ""
end

local titleCache = {} -- [npcID] = services read from the title (this session)

function ns.NPCServices(unit)
    local id = ns.NPCID(unit)
    local services = {}
    local fromTitle = id and titleCache[id]
    if not fromTitle then
        local title = ns.NPCTitle(unit)
        if title then
            fromTitle = ServicesFromTitle(title)
            if id then titleCache[id] = fromTitle end
        end
    end
    if fromTitle then
        for key in pairs(fromTitle) do services[key] = true end
    end
    -- what was seen in the NPC's own windows wins (a merchant that can't repair...)
    local learned = id and ns.global and ns.global.npcRoles[id]
    if learned then
        for key, value in pairs(learned) do services[key] = value or nil end
    end
    return services
end

function ns.NPCIcon(unit)
    local services = ns.NPCServices(unit)
    for _, key in ipairs(ICON_ORDER) do
        if services[key] and ns.NPCCategoryOn(key) then return ns.NPC_CATEGORY[key].icon end
    end
    return nil
end

function ns.ForgetNPCs()
    wipe(ns.global.npcRoles)
    wipe(titleCache)
    ns.RefreshAll()
end

---------------------------------------------------------------------------
-- Learning from the NPC's windows (the "npc" unit is the one you talk to)
---------------------------------------------------------------------------
local function Learn(seen)
    local id = ns.NPCID("npc")
    if not (id and ns.global) then return end
    local entry = ns.global.npcRoles[id] or {}
    for key, value in pairs(seen) do entry[key] = value end
    ns.global.npcRoles[id] = entry
    ns.RefreshAll()
end

ns.LEARN_EVENTS = {
    MERCHANT_SHOW = function()
        Learn({ vendor = true, repair = (CanMerchantRepair and CanMerchantRepair()) and true or false })
    end,
    TRAINER_SHOW = function()
        local id = ns.NPCID("npc")
        local fromTitle = id and titleCache[id]
        if fromTitle and (fromTitle.classTrainer or fromTitle.profTrainer) then return end
        if IsTradeskillTrainer then
            local craft = IsTradeskillTrainer() and true or false
            Learn({ profTrainer = craft, classTrainer = not craft })
        end
    end,
    AUCTION_HOUSE_SHOW = function() Learn({ auctioneer = true }) end,
    BANKFRAME_OPENED   = function() Learn({ banker = true }) end,
    TAXIMAP_OPENED     = function() Learn({ flightmaster = true }) end,
    PET_STABLE_SHOW    = function() Learn({ stable = true }) end,
    BATTLEFIELDS_SHOW  = function() Learn({ battlemaster = true }) end,
}
