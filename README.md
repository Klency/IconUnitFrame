# Icon Unit Frame

Addon World of Warcraft pour **WoW Forever** (client 1.60.1).
Des icônes au-dessus des personnages à la place des barres d'info, et l'apparence de ces barres au choix.

*English summary below.*

## Fonctions

- **Icône de classe** dans un cercle couleur de classe : groupe, raid, autres joueurs alliés, joueurs ennemis, cible (au choix).
- **Icônes de service** au-dessus des PNJ alliés : réparateur, vendeur, réactifs, poisons, maîtres de classe et de métier, commissaire-priseur, banquier, aubergiste, maître de vol, maître des écuries, maître de guerre. L'addon lit le titre du PNJ et retient ce qu'il voit quand tu lui parles.
- **Bulles** autour de l'icône, au choix pour chaque ligne :
  - niveau (en haut à droite, couleur de difficulté) ;
  - vie en % (en bas à gauche : vert à 90 % et plus, jaune de 30 à 90 %, rouge en dessous) ;
  - debuffs (en bas à droite) et buffs (en haut à gauche) : icône du premier et nombre total.
- **Ligne « Cible alliée »** : ce qu'elle coche s'ajoute sur le joueur ou PNJ allié que tu cibles.
- **Apparence des barres d'info du jeu** pour joueurs / PNJ alliés et ennemis : icône seule, nom seul, barre complète, icône + barre ou rien. L'icône et ses bulles n'apparaissent qu'avec « Icône seule » et « Icône + barre » (les PNJ ennemis n'ont pas d'icône, seulement des bulles).
- **Donjons et raids** : le jeu y verrouille les barres alliées, aucune icône n'y est possible. Par défaut, l'addon y laisse les barres de Blizzard ; il peut aussi n'y montrer que les noms en couleur de classe, ou rien, et remet tes réglages en sortant.
- **Distance d'affichage** réglable (celle des barres d'info du jeu), et une distance plus courte pour la barre de vie des ennemis : au-delà, seul leur nom rouge reste.
- **Quatre profils prêts à l'emploi** : « Alliés : icône », « Alliés : barre », « Alliés : icône + barre » et « Alliés : rien ».
- **Profils** propres à chaque personnage (nouveau, copier, renommer, supprimer, « Par défaut »), avec un **raccourci clavier** par profil et un raccourci « profil suivant ».
- **Français et anglais** : la langue du jeu par défaut, ou celle choisie dans les options.
- Tailles, décalage, bouton sur la minimap, compatible avec le menu des addons.

## Installation

Copier le dossier `IconUnitFrame` dans `World of Warcraft\_forever_\Interface\AddOns`, puis `/reload`.
Ou l'installer depuis [CurseForge](https://www.curseforge.com/wow/addons/iconunitframe).

## Utilisation

- Bouton de la minimap : **clic gauche** = options, **clic droit** = menu des réglages, **glisser** = déplacer.
- `/iuf` : options · `/iuf menu` : menu · `/iuf debug` : état de la barre de ta cible · `/iuf oublier` : efface les PNJ appris.

## Limites

- Les addons ne peuvent rien dessiner dans le monde : tout est accroché aux barres d'info du jeu. L'addon garde donc les barres alliées activées.
- En combat, le jeu peut cacher aux addons certaines données des autres personnages (buffs et debuffs des ennemis notamment) : la bulle reste alors vide.

---

## English summary

Class and service icons above characters instead of nameplates, with level, health %, buff and debuff bubbles per kind of unit (group, raid, friendly / enemy players and NPCs, target), and a choice of look for the game's own nameplates (icon only, name only, full bar, nothing). Friendly nameplates are locked by the game in dungeons and raids: the addon applies the game's own settings there. Settings: minimap button (left click: options, right click: menu) or `/iuf`. The addon is in English or French: it follows the game's language, or the one chosen in the options.

## Licence

[MIT](LICENSE) © 2026 Mana
