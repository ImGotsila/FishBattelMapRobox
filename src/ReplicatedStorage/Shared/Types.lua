-- Types.lua – Luau type definitions for shared modules

export type Betta = {
    id: string,
    name: string,
    level: number,
    xp: number,
    rarity: "Common" | "Rare" | "Epic" | "Legendary",
    traits: { [number]: string },
    skin: string,
    ownerUserId: number,
}

export type RemoteName =
    "FeedBetta" | "RequestDuel" | "UseSkill" | "UpdatePlayerData" | "CombatEvent" | "EquipBetta"
    | "BuyBetta" | "Notify" | "RequestSync" | "UseItem" | "BuyItem" | "GrantTestResources"
    | "OpenShopUI" | "EquipJar" | "EnterStadiumCorner" | "StartExhibition" | "TeleportZone" | "CleanTank"
    | "RollGacha" | "BreedBettas" | "ScoopBetta" | "ReturnBetta" | "CollectBreeding" | "CancelBreeding"
    | "TrainBetta" | "BuyFarmUpgrade" | "ClaimQuest" | "SellOrTradeBetta" | "SpinLuckyWheel"
    | "UpdateLeaderboard" | "EquipTrail" | "UnlockSkillNode" | "SpawnVehicle" | "ClaimDailyReward"
    | "ClaimIndexReward" | "RedeemCode" | "SaveSettings" | "ClaimDailyQuestBonus"

return {}
