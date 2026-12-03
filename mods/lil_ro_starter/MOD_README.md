# Lil Ro Starter (mod d'exemple)

Petit mod complet, données uniquement (aucune ressource à fournir). Il démontre toutes
les tables fusionnables du patcher :

| Fichier | Fusionné dans | Effet |
|---|---|---|
| `data/db/items.merge.json` | `data/db/items.json` | 2 items custom : **Lil Ro Blade** (épée 1H, 60 atk) et **Lil Ro Tonic** (soin 200-300 HP) |
| `data/db/item_info.merge.json` | `data/db/item_info.json` | Leurs descriptions dans la fenêtre d'info |
| `data/db/monsters.merge.json` | `data/db/monsters.json` | Les Porings dropent la Tonic (8 %) et la Blade (1 %) — le reste de Poring est intact |
| `data/mod_npcs.merge.json` | `data/mod_npcs.json` | Marchand **Lil Ro Dealer** à Prontera (155, 230) qui vend les deux items |
| `data/extra_spawns.merge.json` | `data/extra_spawns.json` | 3 Porings bonus à Prontera |

## Installer

Copier le dossier `lil_ro_starter/` dans `user://mods/` (ou via *Settings > Mods > Add*),
puis redémarrer le jeu. Vérifier `user://patch_log.txt`.

Pour tester sans l'installer : `-- --patch-dir=<chemin vers lil_ro_starter>`.

## À savoir

- Les nums d'items 910001+ sont réservés aux mods : ne pas réutiliser ceux du jeu.
- Les fusions JSON remplacent les **tableaux** entiers (pas d'ajout) : c'est pourquoi
  `monsters.merge.json` re-déclare toutes les drops de Poring, et `mod_npcs.merge.json`
  re-déclare tous les NPCs du jeu + le nôtre. Si le jeu ajoute des NPCs, mettre à jour
  la liste ici, sinon ils disparaîtraient.
- `icon` pointe vers un item existant pour réutiliser son icône (pas d'image à ajouter).
- Le champ `enabled: false` dans `patch.json` (ou `disabled.txt` dans `user://mods/`)
  désactive le mod.
