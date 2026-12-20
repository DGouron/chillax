# Contribuer à Chillax

Merci d'aider à faire évoluer **Chillax** ! Le moteur de l'addon est volontairement séparé des données afin que chacun puisse proposer de nouvelles routes (Alliance, Horde, classes, métiers, livres) ou ajuster les poids d'équipement sans toucher au cœur Lua.

## 1. Architecture des données

| Fichier / Dossier | Rôle |
|---|---|
| `feuille-de-route/plan.json` | Source unique du plan intégré (régénère `Chillax/Plan.lua` via `python3 -I feuille-de-route/sync.py --no-sv`). |
| `data/specs/weights.json` | Source unique des poids d'équipement, alias et libellés de spécialisations pour les 9 classes (régénère `Chillax/Domain/SpecWeights.lua` et `web/src/data/specWeights.ts` via `python3 -I tools/sync_specs.py`). |
| `data/schemas/pack.schema.json` | Schéma JSON canonique d'un pack de route communautaire. |
| `data/packs/*.json` | Exemples / packs JSON validés automatiquement en CI. |
| `packs/Chillax_Data_Horde/` | Exemple complet d'addon externe `LoadOnDemand` branché sur `_G.ChillaxAPI`. |

## 2. Créer un pack communautaire (`LoadOnDemand`)

1. Créez un pack JSON conforme à `data/schemas/pack.schema.json` (voir [horde-durotar.example.json](data/packs/horde-durotar.example.json)).
2. Validez-le localement :
   ```bash
   python3 -I tools/validate_pack.py data/packs/mon-pack.json
   ```
3. Pour tester directement en jeu comme addon optionnel `LoadOnDemand`, créez un dossier frère (ex. `packs/Chillax_Data_Horde/`) avec :
   - un `.toc` contenant `## Dependencies: Chillax` et `## LoadOnDemand: 1` ;
   - un fichier Lua appelant `_G.ChillaxAPI.RegisterPack(manifest, data)`.

> **Important** : `Chillax` charge automatiquement `Chillax_Data_Alliance`, `Chillax_Data_Horde`, `Chillax_Data_Professions` et `Chillax_Data_Books` au `PLAYER_LOGIN` lorsqu'ils sont installés.

### Exemple minimal

```lua
if not (_G.ChillaxAPI and _G.ChillaxAPI.RegisterPack) then return end

_G.ChillaxAPI.RegisterPack({
    id = "mon-pack-communautaire",
    name = "Mon Pack — Zone",
    version = "1.0.0",
    faction = "Horde", -- "Alliance", "Horde" ou "Neutral"
    classes = { "SHAMAN", "WARRIOR" },
    locales = { "frFR", "enUS" },
}, {
    phases = {
        {
            id = "horde-ma-zone",
            title = "Ma zone",
            range = { 10, 20 },
            zone = "Les Tarides",
            faction = "Horde",
            maps = { 1413 },
            steps = {
                { id = "tarides-etape-1", label = "Première étape", quests = { 844 } },
            },
        },
    },
})
```

## 3. Modifier les poids d'équipement (9 classes)

Ne modifiez jamais `Chillax/Domain/SpecWeights.lua` ni `web/src/data/specWeights.ts` à la main :

1. Éditez `data/specs/weights.json`.
2. Régénérez les cibles Lua & TypeScript :
   ```bash
   python3 -I tools/sync_specs.py
   ```
3. Vérifiez la synchronisation avec `python3 -I tools/sync_specs.py --check`.

## 4. Règles techniques & validation

- **Lua 5.1 strict** (`Interface: 16001`) : pas de `goto`, pas d'opérateurs bit à bit Lua 5.3.
- **API WoW Forever** : `C_SkillInfo`, `C_QuestLog.GetQuestTimers`, `C_QuestLog.IsFailed`.
- **Ne jamais manipuler `Questie_BaseFrame` en combat**.
- **IDs d'objets et de quêtes vérifiés** (ex. dans QuestieDB / `feuille-de-route/rapide/qdb3.pickle`), jamais inventés.
- Avant d'ouvrir une PR, lancez :
  ```bash
  python3 -I tools/validate_pack.py feuille-de-route/plan.json data/packs/*.json
  python3 -I tools/sync_specs.py --check
  tests/run-all.sh
  (cd web && npm run build)
  ```
- Conventions de commit : messages courts en anglais avec préfixe conventionnel (`feat:`, `fix:`, `docs:`, `test:`, `chore:`).
