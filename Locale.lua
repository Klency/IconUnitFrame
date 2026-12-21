-- Icon Unit Frame - Languages
-- The texts are written in French in the code; this file has their English version.
-- Language: the one chosen in the options, else French on a French client and English elsewhere.
-- It is read once at login: changing it reloads the interface.

local _, ns = ...

ns.LANGUAGES = {
    { key = "auto", label = "Automatique" },
    { key = "fr",   label = "Français" },
    { key = "en",   label = "English" },
}

local EN = {
    [" : "] = ": ",
    [" m"] = " yd",

    -- kinds, looks, rows, bubbles, dungeons
    ["Joueurs alliés"] = "Friendly players",
    ["PNJ alliés"] = "Friendly NPCs",
    ["Joueurs ennemis"] = "Enemy players",
    ["PNJ ennemis"] = "Enemy NPCs",
    ["Icône seule"] = "Icon only",
    ["Nom seul"] = "Name only",
    ["Barre complète"] = "Full bar",
    ["Icône + barre"] = "Icon + bar",
    ["Rien"] = "Nothing",
    ["Groupe"] = "Party",
    ["Raid"] = "Raid",
    ["Cible alliée"] = "Friendly target",
    ["Niveau"] = "Level",
    ["Vie %"] = "HP %",
    ["Debuffs"] = "Debuffs",
    ["Buffs"] = "Buffs",
    ["en haut à droite"] = "top right",
    ["en bas à gauche"] = "bottom left",
    ["en bas à droite"] = "bottom right",
    ["en haut à gauche"] = "top left",
    ["Noms en couleur de classe"] = "Class-colored names",
    ["Barres de Blizzard"] = "Blizzard's bars",
    ["Ne rien changer (réglages du jeu)"] = "Change nothing (game settings)",

    -- NPC services
    ["Réparateur"] = "Repairs",
    ["Vendeur"] = "Vendor",
    ["Vendeur de réactifs"] = "Reagent vendor",
    ["Vendeur de poisons"] = "Poison vendor",
    ["Maître de classe"] = "Class trainer",
    ["Maître de métier"] = "Profession trainer",
    ["Commissaire-priseur"] = "Auctioneer",
    ["Banquier"] = "Banker",
    ["Aubergiste"] = "Innkeeper",
    ["Maître de vol"] = "Flight master",
    ["Maître des écuries"] = "Stable master",
    ["Maître de guerre"] = "Battlemaster",

    -- profiles
    ["Profil"] = "Profile",
    ["Profils"] = "Profiles",
    ["Profil (propre à chaque personnage)"] = "Profile (each character has its own)",
    ["Nouveau"] = "New",
    ["Copier"] = "Copy",
    ["Renommer"] = "Rename",
    ["Supprimer"] = "Delete",
    ["Par défaut"] = "Defaults",
    ["Nouveau profil..."] = "New profile...",
    ["Renommer ce profil..."] = "Rename this profile...",
    ["Par défaut (ce profil)"] = "Reset this profile",
    ["Nom du nouveau profil :"] = "Name of the new profile:",
    ["Nom de la copie de « %s » :"] = "Name of the copy of \"%s\":",
    ["Nouveau nom du profil « %s » :"] = "New name for the profile \"%s\":",
    ["Supprimer le profil « %s » ?"] = "Delete the profile \"%s\"?",
    ["Remettre tous les réglages du profil « %s » par défaut ?"] = "Reset every setting of the profile \"%s\"?",
    ["profil « %s »."] = "profile \"%s\".",
    ["profil « %s » renommé en « %s »."] = "profile \"%s\" renamed to \"%s\".",
    ["nom vide ou déjà utilisé."] = "empty name, or already used.",
    ["impossible de supprimer le seul profil."] = "the only profile can't be deleted.",
    ["Raccourci vers ce profil"] = "Key for this profile",
    ["Raccourci profil suivant"] = "Key for the next profile",
    ["Aucun"] = "None",
    ["Appuie sur une touche..."] = "Press a key...",
    ["Clic puis une touche (avec Ctrl / Alt / Maj si tu veux). Clic droit : effacer.\nLe raccourci passe avant l'action déjà liée à cette touche."] =
        "Click, then press a key (with Ctrl / Alt / Shift if you want). Right-click: clear.\nThe key takes priority over the action already bound to it.",

    -- options
    ["Icônes de classe et de service, niveau, vie, buffs et debuffs au-dessus des personnages.\nClic droit sur le bouton de la minimap pour les mêmes réglages en menu."] =
        "Class and service icons, level, health, buffs and debuffs above characters.\nRight-click the minimap button for the same settings in a menu.",
    ["Taille de l'icône de classe"] = "Class icon size",
    ["Épaisseur du cercle de classe"] = "Class ring thickness",
    ["Taille des icônes de PNJ"] = "NPC icon size",
    ["Décalage horizontal"] = "Horizontal offset",
    ["Décalage vertical"] = "Vertical offset",
    ["Distance générale (mètres)"] = "General distance (yards)",
    ["Distance des joueurs (mètres)"] = "Player distance (yards)",
    ["Distance des barres ennemies"] = "Enemy bar distance",
    ["comme la générale"] = "same as general",
    ["(jeu : %s)"] = "(game: %s)",
    ["(défaut du jeu)"] = "(game default)",
    ["Distances : défaut du jeu"] = "Distances: game default",
    ["Remet la distance générale et celle des joueurs à la valeur par défaut du jeu."] =
        "Puts the general and player distances back to the game's default.",
    ["Distance générale : celle des barres d'info du jeu (le jeu peut la plafonner).\nEnnemis en « Barre complète » : au-delà, la barre s'efface et le nom rouge reste."] =
        "General distance: the game's nameplate distance (the game may cap it).\nEnemies on \"Full bar\": beyond their distance, the bar fades and the red name stays.",
    ["Bouton sur la minimap"] = "Minimap button",
    ["Icônes des PNJ alliés"] = "Friendly NPC icons",
    ["Apparence des barres d'info"] = "Nameplate look",
    ["Nom"] = "Name",
    ["(rien)"] = "(none)",
    ["En donjon / raid"] = "In dungeons / raids",
    ["En donjon et en raid, le jeu verrouille les barres alliées : aucune icône n'y est possible, seuls ses propres réglages s'appliquent (changés en entrant, remis en sortant)."] =
        "In dungeons and raids, the game locks friendly nameplates: no icon is possible there, only the game's own settings apply (changed on the way in, put back on the way out).",
    ["Icône de classe et bulles"] = "Class icon and bubbles",
    ["Icône de classe"] = "Class icon",
    ["Icône"] = "Icon",
    ["Niveau en haut à droite, vie en bas à gauche, debuffs en bas à droite, buffs en haut à gauche. La ligne Cible s'ajoute à celle du personnage que tu cibles.\nL'icône et ses bulles ne s'affichent qu'en « Icône seule » ou « Icône + barre » (sauf bulles des PNJ ennemis)."] =
        "Level top right, health bottom left, debuffs bottom right, buffs top left. The target row is added to the row of the character you target.\nThe icon and its bubbles only show with \"Icon only\" or \"Icon + bar\" (except enemy NPC bubbles).",
    ["panneau d'options indisponible."] = "options panel unavailable.",
    ["Langue"] = "Language",
    ["Automatique"] = "Automatic",
    ["Recharger l'interface maintenant pour changer de langue ?"] = "Reload the interface now to change the language?",

    -- minimap menu and button
    ["Le jeu y verrouille les barres alliées :"] = "The game locks friendly nameplates there:",
    ["seuls ses propres réglages s'appliquent."] = "only its own settings apply.",
    ["Tout cocher"] = "Check all",
    ["Tout décocher"] = "Uncheck all",
    ["Options..."] = "Options...",
    ["Clic gauche : options"] = "Left-click: options",
    ["Clic droit : menu des réglages"] = "Right-click: settings menu",
    ["Glisser : déplacer ce bouton"] = "Drag: move this button",

    -- /iuf
    ["PNJ appris effacés."] = "learned NPCs cleared.",
    ["donjon :"] = "dungeon:",
    ["PNJ"] = "NPC",
    ["titre :"] = "title:",
    ["services :"] = "services:",
    ["aucune barre"] = "no nameplate",
    ["verrouillée par le jeu"] = "locked by the game",
    ["barre : %s | type : %s | ligne : %s | apparence : %s | icône : %s"] = "plate: %s | kind: %s | row: %s | look: %s | icon: %s",
}

ns.lang = "fr"

-- Language used for a choice ("auto", "fr", "en" or nil).
function ns.LanguageFor(choice)
    if choice == "fr" or choice == "en" then return choice end
    return GetLocale() == "frFR" and "fr" or "en"
end

function ns.T(text)
    return ns.lang == "en" and EN[text] or text
end

-- Texts of the shared tables, once the language is known.
function ns.TranslateTables()
    for _, list in ipairs({ ns.KINDS, ns.MODES, ns.ROWS, ns.BUBBLES, ns.INSTANCE_MODES, ns.NPC_CATEGORIES }) do
        for _, item in ipairs(list) do
            item.label = ns.T(item.label)
            if item.where then item.where = ns.T(item.where) end
        end
    end
    for _, m in ipairs(ns.MODES) do ns.MODE_LABEL[m.key] = m.label end
    for _, m in ipairs(ns.INSTANCE_MODES) do ns.INSTANCE_LABEL[m.key] = m.label end
    ns.LANGUAGES[1].label = ns.T(ns.LANGUAGES[1].label)
end

function ns.Language()
    return ns.global and ns.global.language or "auto"
end

function ns.LanguageLabel()
    for _, item in ipairs(ns.LANGUAGES) do
        if item.key == ns.Language() then return item.label end
    end
end

function ns.SetLanguage(choice)
    ns.global.language = choice
    if ns.RefreshOptions then ns.RefreshOptions() end
    local wanted = ns.LanguageFor(choice)
    if wanted == ns.lang then return end
    -- ask in the language being chosen
    local question = "Recharger l'interface maintenant pour changer de langue ?"
    ns.Confirm(wanted == "en" and EN[question] or question, ReloadUI)
end
