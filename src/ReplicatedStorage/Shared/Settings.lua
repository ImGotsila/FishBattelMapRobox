-- Settings.lua – centralised game constants

local Settings = {}

-- Gameplay constants
Settings.MAX_BETTA_LEVEL = 100
Settings.XP_PER_LEVEL = 1000
Settings.COMBAT_TIMEOUT = 30 -- seconds
Settings.GACHA_COST = 50 -- in‑game currency

-- Remote names (kept in sync with ReplicatedStorage/Remotes)
Settings.REMOTES = {
    FeedBetta = "FeedBetta",
    RequestDuel = "RequestDuel",
    UseSkill = "UseSkill",
    UpdatePlayerData = "UpdatePlayerData",
    CombatEvent = "CombatEvent",
    EquipBetta = "EquipBetta",
    BuyBetta = "BuyBetta",
    Notify = "Notify",
    RequestSync = "RequestSync",
    UseItem = "UseItem",
    BuyItem = "BuyItem",
    GrantTestResources = "GrantTestResources",
    OpenShopUI = "OpenShopUI",
    EquipJar = "EquipJar",
    EnterStadiumCorner = "EnterStadiumCorner",
    StartExhibition = "StartExhibition",
    TeleportZone = "TeleportZone",
    CleanTank = "CleanTank",
    RollGacha = "RollGacha",
    BreedBettas = "BreedBettas",
    ScoopBetta = "ScoopBetta",
    ReturnBetta = "ReturnBetta",
    CollectBreeding = "CollectBreeding",
    CancelBreeding = "CancelBreeding",
    TrainBetta = "TrainBetta",
    BuyFarmUpgrade = "BuyFarmUpgrade",
    ClaimQuest = "ClaimQuest",
    SellOrTradeBetta = "SellOrTradeBetta",
    SpinLuckyWheel = "SpinLuckyWheel",
    UpdateLeaderboard = "UpdateLeaderboard",
    EquipTrail = "EquipTrail",
    UnlockSkillNode = "UnlockSkillNode",
    SpawnVehicle = "SpawnVehicle",
    ClaimDailyReward = "ClaimDailyReward",
    ClaimIndexReward = "ClaimIndexReward",
    RedeemCode = "RedeemCode",
    SaveSettings = "SaveSettings",
}

return Settings
