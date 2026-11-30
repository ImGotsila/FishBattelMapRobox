# Betta Game – Architecture

## Layers
- **Client** – `src/StarterPlayer/StarterPlayerScripts` (UI, input, local FX, `BettaFinMotion` bone fin animation)
- **Server** – `src/ServerScriptService` (combat, tanks, NPCs, data, world, `BettaService`, `BettaAssetSetup`, `BettaShowcase`)
- **Shared** – `src/ReplicatedStorage/Shared` (Settings, BettaConfig, BettaGenes, BettaModelBuilder, BettaData, RemoteUtils, Validation, StatsCalculator, Types)
- **Persistence** – `DataManager.luau` (DataStoreService, including per-fish 5-locus DNA)
- **Analytics** – optional, not implemented

## Rojo tree (`default.project.json`)
Workspace: Tanks, CombatArena, WorldDecor, VillageNPCs, TestClients, BettaImports (`$ignoreUnknownInstances: true`).
ServerStorage: BettaAssets (`Templates`, `Looks`, `ImportSources` — all `$ignoreUnknownInstances: true`).
ReplicatedStorage: Remotes, UIAssets, CustomModels, BettaClientAssets (`$ignoreUnknownInstances: true`), Shared.

## Tooling
- `selene.toml` – lint config (`selene src`)
- `tests/*.spec.lua` – TestEZ specs
- `run_tests.ps1` – local validation, lint and tests

## Known issue
The legacy combat sample is preserved as `scripts/legacy/CombatManager.example.txt`; only `CombatManager.luau` is mapped into `ServerScriptService`, avoiding a duplicate Rojo instance.
