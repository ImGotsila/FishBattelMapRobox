-- ServerScriptService/MainServer (Script)
-- Entry point: ensures all gameplay remotes exist and wires player data, farm, breeding, and stadium combat.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")

pcall(function()
	StarterPlayer.EnableMouseLockOption = false
	StarterPlayer.CameraMode = Enum.CameraMode.Classic
end)

local REMOTE_NAMES = {
	"FeedBetta",
	"RequestDuel",
	"UseSkill",
	"UpdatePlayerData",
	"CombatEvent",
	"EquipBetta",
	"BuyBetta",
	"Notify",
	"RequestSync",
	"UseItem",
	"BuyItem",
	"GrantTestResources",
	"OpenShopUI",
	"EquipJar",
	"EnterStadiumCorner",
	"StartExhibition",
	"TeleportZone",
	"CleanTank",
	"RollGacha",
	"BreedBettas",
	"ScoopBetta",
	"ReturnBetta",
	"CollectBreeding",
	"CancelBreeding",
	"TrainBetta",
	"BuyFarmUpgrade",
	"ClaimQuest",
	"SellOrTradeBetta",
	"SpinLuckyWheel",
	"UpdateLeaderboard",
	"EquipTrail",
	"UnlockSkillNode",
	"SpawnVehicle",
	"ClaimDailyReward",
	"ClaimIndexReward",
	"RedeemCode",
	"SaveSettings",
	"ClaimDailyQuestBonus",
}

local ZONE_TELEPORTS = {
	Stadium = CFrame.lookAt(Vector3.new(0, 3.5, 26), Vector3.new(0, 3.5, 2)),
	Houses = CFrame.lookAt(Vector3.new(-114, 3.5, 26), Vector3.new(-136, 3.5, 34)),
	Market = CFrame.lookAt(Vector3.new(112, 3.5, 26), Vector3.new(134, 3.5, 34)),
	Minigames = CFrame.lookAt(Vector3.new(-62, 3.5, 58), Vector3.new(-76, 3.5, 78)),
	Ponds = CFrame.lookAt(Vector3.new(0, 3.5, 126), Vector3.new(-56, 3.5, 154)),
}

local function EnsureRemotes(): Folder
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	if not remotes then
		remotes = Instance.new("Folder")
		remotes.Name = "Remotes"
		remotes.Parent = ReplicatedStorage
	end
	for _, remoteName in ipairs(REMOTE_NAMES) do
		if not remotes:FindFirstChild(remoteName) then
			local re = Instance.new("RemoteEvent")
			re.Name = remoteName
			re.Parent = remotes
		end
	end
	return remotes
end

local Remotes = EnsureRemotes()
local NotifyRemote = Remotes:WaitForChild("Notify")

local DataManager = require(script.Parent:WaitForChild("DataManager"))
local BettaManager = require(script.Parent:WaitForChild("BettaManager"))
local WorldBuilder = require(script.Parent:WaitForChild("WorldBuilder"))
local TankManager = require(script.Parent:WaitForChild("TankManager"))
local JarToolManager = require(script.Parent:WaitForChild("JarToolManager"))
local TestClientManager = require(script.Parent:WaitForChild("TestClientManager"))
local CombatManager = require(script.Parent:WaitForChild("CombatManager"))
local VillageNPCManager = require(script.Parent:WaitForChild("VillageNPCManager"))

local WaitingDuelPlayer: Player? = nil

local function SendNotify(player: Player, msg: string, isError: boolean?)
	if player and player.Parent then
		NotifyRemote:FireClient(player, msg, isError == true)
	end
end

local function SyncPlayerWorld(player: Player)
	local updated = DataManager.GetProfile(player)
	if updated then
		TankManager.UpdatePlayerTank(player, updated)
		JarToolManager.GiveOrUpdateJar(player, updated)
	end
	return updated
end

local function BroadcastLeaderboard()
	local entries = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local prof = DataManager.GetProfile(p)
		if prof and prof.Stats then
			table.insert(entries, {
				UserId = p.UserId,
				DisplayName = p.DisplayName,
				RankPoints = prof.Stats.RankPoints or 1000,
				Wins = prof.Stats.Wins or 0,
				Losses = prof.Stats.Losses or 0,
				Streak = prof.Stats.Streak or 0,
			})
		end
	end
	table.sort(entries, function(a, b)
		if a.RankPoints ~= b.RankPoints then
			return a.RankPoints > b.RankPoints
		end
		return a.Wins > b.Wins
	end)
	while #entries > 8 do
		table.remove(entries)
	end
	WorldBuilder.UpdateLeaderboardBoard(entries)
	Remotes.UpdateLeaderboard:FireAllClients(entries)
end

local function HandleFeedRequest(player: Player, bettaId: string?, foodKey: string?)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return
	end
	local targetId = (typeof(bettaId) == "string" and bettaId ~= "") and bettaId or profile.EquippedBettaId
	local targetFood = (typeof(foodKey) == "string" and foodKey ~= "") and foodKey or "Pellet"

	local ok, msg = BettaManager.FeedBetta(player, targetId, targetFood)
	SendNotify(player, msg, not ok)
	if ok then
		TankManager.SpawnFoodEffect(player, targetFood, targetId)
		SyncPlayerWorld(player)
	end
end

local function HandleEquipRequest(player: Player, bettaId: string)
	local ok, msg = BettaManager.EquipBetta(player, bettaId)
	SendNotify(player, msg, not ok)
	if ok then
		SyncPlayerWorld(player)
	end
end

local function HandleScoopOrReturn(player: Player, bettaId: string?)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return
	end
	if profile.ArenaBettaId and not CombatManager.IsInMatch(player) then
		local withdrew, wMsg = CombatManager.WithdrawPlayerFromStaging(player)
		if withdrew then
			SyncPlayerWorld(player)
			JarToolManager.EquipJarInHand(player)
			if wMsg then
				SendNotify(player, wMsg, false)
			end
			return
		end
	end
	local targetId = (typeof(bettaId) == "string" and bettaId ~= "") and bettaId or profile.EquippedBettaId
	if profile.CarriedBettaId == targetId then
		local ok, msg = BettaManager.ReturnBettaToTank(player)
		SendNotify(player, msg, not ok)
		if ok then
			SyncPlayerWorld(player)
			JarToolManager.UnequipJar(player)
		end
	else
		local ok, msg = BettaManager.ScoopBetta(player, targetId)
		SendNotify(player, msg, not ok)
		if ok then
			SyncPlayerWorld(player)
			JarToolManager.EquipJarInHand(player)
		end
	end
end

local function HandleGrantTest(player: Player)
	if not RunService:IsStudio() then
		return
	end

	local ok, msg = BettaManager.GrantTestResources(player)
	SendNotify(player, msg, not ok)
	if ok then
		SyncPlayerWorld(player)
	end
end

local function HandleRestAtHome(player: Player)
	local profile = DataManager.GetProfile(player)
	if not profile or not profile.Bettas then
		return
	end
	local now = os.time()
	for _, betta in pairs(profile.Bettas) do
		betta.Care.Hunger = 100
		betta.Care.Mood = 100
		betta.Care.Cleanliness = 100
		betta.Care.LastUpdated = now
	end
	DataManager.SyncClient(player)
	SyncPlayerWorld(player)
	SendNotify(player, "พักผ่อนที่บ้านสำเร็จ! ฟื้นฟูความอิ่ม อารมณ์ และน้ำสะอาด 100% แล้ว", false)
end

local function HandleDuelRequest(player: Player, mode: string?, matchConfig)
	if CombatManager.IsInMatch(player) then
		SendNotify(player, "คุณกำลังอยู่ในการแข่งขันอยู่แล้ว", true)
		return
	end

	if mode == "Bot" then
		if WaitingDuelPlayer == player then
			WaitingDuelPlayer = nil
		end
		local ok, err = CombatManager.StartBotDuel(player, matchConfig)
		if not ok and err then
			SendNotify(player, err, true)
		end
		return
	end

	if WaitingDuelPlayer == player then
		WaitingDuelPlayer = nil
		SendNotify(player, "ยกเลิกการรอคิว PvP แล้ว", false)
		return
	end

	if WaitingDuelPlayer and WaitingDuelPlayer.Parent then
		local opponent = WaitingDuelPlayer
		WaitingDuelPlayer = nil
		local ok, err = CombatManager.StartDuel(opponent, player, matchConfig)
		if not ok and err then
			SendNotify(player, err, true)
			SendNotify(opponent, err, true)
		end
	else
		WaitingDuelPlayer = player
		SendNotify(player, "กำลังรอผู้เล่นอื่นกดดวล PvP... (กดอีกครั้งเพื่อยกเลิก หรือลองดวล AI Client)", false)
	end
end

TestClientManager.Initialize()

local NPCCallbacks = nil

WorldBuilder.Initialize({
	OnInventoryLoaded = function()
		if NPCCallbacks then
			VillageNPCManager.Initialize(NPCCallbacks)
		end
	end,
	OnOpenShop = function(triggerPlayer: Player, tabName: string?)
		Remotes.OpenShopUI:FireClient(triggerPlayer, tabName or "Shop")
	end,
	OnQuickVendingBuy = function(triggerPlayer: Player)
		local ok, msg = BettaManager.BuyItem(triggerPlayer, "Bloodworm", 3)
		SendNotify(triggerPlayer, msg, not ok)
		return ok
	end,
	OnGrantTest = function(triggerPlayer: Player)
		HandleGrantTest(triggerPlayer)
	end,
	OnRestAtHome = function(triggerPlayer: Player)
		HandleRestAtHome(triggerPlayer)
	end,
})

NPCCallbacks = {
	OnNotify = function(triggerPlayer: Player, msg: string, isError: boolean?)
		SendNotify(triggerPlayer, msg, isError)
	end,
	OnInteract = function(triggerPlayer: Player, actionType: string, speechLbl)
		if actionType == "MayorGift" then
			local ok, msg = BettaManager.ClaimMayorGift(triggerPlayer)
			SendNotify(triggerPlayer, msg, not ok)
			if ok and speechLbl then
				speechLbl.Text = "ขอให้เลี้ยงปลากัดให้ได้แชมป์หมู่บ้านนะหลาน!"
			end
		elseif actionType == "OpenPond" then
			Remotes.OpenShopUI:FireClient(triggerPlayer, "Minigame_NetCatch")
		elseif actionType == "OpenWheel" then
			Remotes.OpenShopUI:FireClient(triggerPlayer, "Minigame_LuckyWheel")
		elseif actionType == "OpenMemory" then
			Remotes.OpenShopUI:FireClient(triggerPlayer, "Minigame_MemoryPearl")
		elseif actionType == "SpawnCar" then
			local ok, msg = WorldBuilder.SpawnPlayerCruiser(triggerPlayer)
			SendNotify(triggerPlayer, msg, not ok)
		end
	end,
}
VillageNPCManager.Initialize(NPCCallbacks)

TankManager.Initialize({
	OnFeed = function(triggerPlayer: Player, bettaId: string?)
		HandleFeedRequest(triggerPlayer, bettaId, "Pellet")
	end,
	OnScoopOrReturn = function(triggerPlayer: Player, bettaId: string?)
		HandleScoopOrReturn(triggerPlayer, bettaId)
	end,
	OnBreedingInteract = function(triggerPlayer: Player)
		local profile = DataManager.GetProfile(triggerPlayer)
		if profile and profile.Breeding and profile.Breeding.Status == "Ready" then
			local ok, msg = BettaManager.CollectBreeding(triggerPlayer)
			SendNotify(triggerPlayer, msg, not ok)
			if ok then
				SyncPlayerWorld(triggerPlayer)
			end
		else
			Remotes.OpenShopUI:FireClient(triggerPlayer, "Breeding")
		end
	end,
	OnTrain = function(triggerPlayer: Player, mode: string)
		local valid = { Mirror = true, Current = true, Shield = true, NetCatch = true, MemoryPearl = true }
		local resolved = valid[mode] and mode or "Mirror"
		Remotes.OpenShopUI:FireClient(triggerPlayer, "Minigame_" .. resolved)
	end,
})

CombatManager.Initialize({
	OnProfileUpdated = function(updatedPlayer: Player, updatedProfile)
		TankManager.UpdatePlayerTank(updatedPlayer, updatedProfile)
		JarToolManager.GiveOrUpdateJar(updatedPlayer, updatedProfile)
		BroadcastLeaderboard()
	end,
	OnCornerPrompt = function(triggerPlayer: Player, side: string)
		local ok, msg = CombatManager.EnterCorner(triggerPlayer, side, false)
		if msg then
			SendNotify(triggerPlayer, msg, not ok)
		end
	end,
	OnVictoryCelebration = function(_winner, isExhibition: boolean?)
		WorldBuilder.LaunchCelebrationFireworks(Vector3.new(0, 0, 2), isExhibition and 2 or 5, true)
	end,
})

local function OnPlayerAdded(player: Player)
	pcall(function()
		player.DevEnableMouseLock = false
		player.CameraMode = Enum.CameraMode.Classic
		player.CameraMinZoomDistance = 5
		player.CameraMaxZoomDistance = 52
	end)
	local profile = DataManager.LoadProfile(player)
	TankManager.AssignTank(player, profile)
	JarToolManager.GiveOrUpdateJar(player, profile)
	JarToolManager.BindCharacterRespawn(player, DataManager.GetProfile)
	BroadcastLeaderboard()
	SendNotify(player, "ยินดีต้อนรับสู่หมู่บ้านปลากัดไทย! กดปุ่มแผนที่เพื่อไปฟาร์มส่วนตัว หรือเดินตามทางโค้งชมหมู่บ้านได้เลย!", false)
end

Players.PlayerAdded:Connect(OnPlayerAdded)
for _, existingPlayer in ipairs(Players:GetPlayers()) do
	task.spawn(OnPlayerAdded, existingPlayer)
end

Players.PlayerRemoving:Connect(function(player: Player)
	if WaitingDuelPlayer == player then
		WaitingDuelPlayer = nil
	end
	CombatManager.HandlePlayerRemoving(player)
	TankManager.ReleaseTank(player)
	JarToolManager.CleanupPlayer(player)
	WorldBuilder.CleanupPlayer(player)
	BettaManager.CleanupPlayer(player)
	DataManager.RemoveProfile(player)
	task.defer(BroadcastLeaderboard)
end)

game:BindToClose(function()
	DataManager.SaveAll(Players)
end)

BettaManager.StartCareLoop(Players, function(player: Player, profile)
	TankManager.UpdatePlayerTank(player, profile)
end)

BettaManager.StartBreedingTickLoop(Players, function(player: Player, profile)
	TankManager.UpdatePlayerTank(player, profile)
	SendNotify(player, "ลูกปลากัดในตู้เพาะพันธุ์ฟักแล้ว! กด [E] ที่ตู้เพาะพันธุ์หรือเปิดแท็บเพาะพันธุ์เพื่อรับลูกปลา", false)
end)

DataManager.StartAutoSaveLoop(Players)

-- Daily quest rollover for players who stay online across the (UTC+7) midnight reset.
task.spawn(function()
	while true do
		task.wait(30)
		for _, p in ipairs(Players:GetPlayers()) do
			local prof = DataManager.GetProfile(p)
			if prof and DataManager.RefreshDailyQuests(prof) then
				DataManager.SyncClient(p)
				SendNotify(p, "ภารกิจประจำวันใหม่มาแล้ว! เปิดแท็บภารกิจเพื่อดูรายการของวันนี้", false)
			end
		end
	end
end)

Remotes.RequestSync.OnServerEvent:Connect(function(player: Player)
	local profile = DataManager.GetProfile(player)
	if not profile then
		profile = DataManager.LoadProfile(player)
		TankManager.AssignTank(player, profile)
	else
		DataManager.SyncClient(player)
		TankManager.UpdatePlayerTank(player, profile)
	end
	JarToolManager.GiveOrUpdateJar(player, profile)
	BroadcastLeaderboard()
end)

Remotes.FeedBetta.OnServerEvent:Connect(function(player: Player, bettaId, foodKey)
	if bettaId ~= nil and typeof(bettaId) ~= "string" then
		return
	end
	if foodKey ~= nil and typeof(foodKey) ~= "string" then
		return
	end
	HandleFeedRequest(player, bettaId, foodKey)
end)

Remotes.UseItem.OnServerEvent:Connect(function(player: Player, bettaId, itemKey)
	if bettaId ~= nil and typeof(bettaId) ~= "string" then
		return
	end
	if typeof(itemKey) ~= "string" then
		return
	end
	local ok, msg = BettaManager.UseItem(player, bettaId, itemKey)
	SendNotify(player, msg, not ok)
	if ok then
		SyncPlayerWorld(player)
	end
end)

Remotes.BuyItem.OnServerEvent:Connect(function(player: Player, itemKey, quantity)
	if typeof(itemKey) ~= "string" then
		return
	end
	if quantity ~= nil and typeof(quantity) ~= "number" then
		return
	end
	local ok, msg = BettaManager.BuyItem(player, itemKey, quantity)
	SendNotify(player, msg, not ok)
end)

Remotes.EquipBetta.OnServerEvent:Connect(function(player: Player, bettaId)
	if typeof(bettaId) ~= "string" then
		return
	end
	HandleEquipRequest(player, bettaId)
end)

Remotes.ScoopBetta.OnServerEvent:Connect(function(player: Player, bettaId)
	if bettaId ~= nil and typeof(bettaId) ~= "string" then
		return
	end
	local profile = DataManager.GetProfile(player)
	if profile and profile.ArenaBettaId and not CombatManager.IsInMatch(player) then
		local withdrew, wMsg = CombatManager.WithdrawPlayerFromStaging(player)
		if withdrew then
			SyncPlayerWorld(player)
			JarToolManager.EquipJarInHand(player)
			if wMsg then
				SendNotify(player, wMsg, false)
			end
			return
		end
	end
	local ok, msg = BettaManager.ScoopBetta(player, bettaId)
	SendNotify(player, msg, not ok)
	if ok then
		SyncPlayerWorld(player)
		JarToolManager.EquipJarInHand(player)
	end
end)

Remotes.ReturnBetta.OnServerEvent:Connect(function(player: Player)
	local profile = DataManager.GetProfile(player)
	if profile and profile.ArenaBettaId and not CombatManager.IsInMatch(player) then
		CombatManager.WithdrawPlayerFromStaging(player)
	end
	local ok, msg = BettaManager.ReturnBettaToTank(player)
	SendNotify(player, msg, not ok)
	if ok then
		SyncPlayerWorld(player)
		JarToolManager.UnequipJar(player)
	end
end)

Remotes.BuyBetta.OnServerEvent:Connect(function(player: Player, speciesKey, customName)
	if typeof(speciesKey) ~= "string" then
		return
	end
	if customName ~= nil and typeof(customName) ~= "string" then
		return
	end
	local ok, msg = BettaManager.BuyBetta(player, speciesKey, customName)
	SendNotify(player, msg, not ok)
	if ok then
		SyncPlayerWorld(player)
	end
end)

Remotes.GrantTestResources.OnServerEvent:Connect(function(player: Player)
	HandleGrantTest(player)
end)

Remotes.EquipJar.OnServerEvent:Connect(function(player: Player)
	local profile = DataManager.GetProfile(player)
	if profile then
		JarToolManager.GiveOrUpdateJar(player, profile)
		JarToolManager.EquipJarInHand(player)
		local msg = profile.CarriedBettaId
			and "ถือโหลปลากัดพกพาแล้ว! เดินไปปล่อยมุมแดง/น้ำเงิน หรือกด [J] ใส่กลับฟาร์ม"
			or "ถือโหลพกพา (ว่าง) แล้ว! เดินไปที่ฟาร์มกด [R] หรือกด [J] เพื่อตักปลากัดใส่โหล"
		SendNotify(player, msg, false)
	end
end)

Remotes.EnterStadiumCorner.OnServerEvent:Connect(function(player: Player, side, summonAi, matchConfig)
	if typeof(side) ~= "string" then
		return
	end
	local ok, msg = CombatManager.EnterCorner(player, side, summonAi == true, matchConfig)
	if msg then
		SendNotify(player, msg, not ok)
	end
end)

Remotes.StartExhibition.OnServerEvent:Connect(function(player: Player, matchConfig)
	local ok, err = CombatManager.StartExhibitionMatch(player, matchConfig)
	if not ok and err then
		SendNotify(player, err, true)
	end
end)

Remotes.CleanTank.OnServerEvent:Connect(function(player: Player, bettaId)
	if bettaId ~= nil and typeof(bettaId) ~= "string" then
		return
	end
	local ok, msg = BettaManager.CleanTank(player, bettaId)
	SendNotify(player, msg, not ok)
	if ok then
		SyncPlayerWorld(player)
	end
end)

Remotes.RollGacha.OnServerEvent:Connect(function(player: Player, currencyType)
	if currencyType ~= nil and typeof(currencyType) ~= "string" then
		return
	end
	local ok, msg, rolledFish = BettaManager.RollGacha(player, currencyType)
	if ok and rolledFish then
		SyncPlayerWorld(player)
		Remotes.RollGacha:FireClient(player, {
			RollId = tostring(os.clock()),
			Fish = rolledFish,
			Message = msg,
		})
		if rolledFish.Rarity == "Rare" or rolledFish.Rarity == "Epic" or rolledFish.Rarity == "Legendary" or rolledFish.Rarity == "Mythic" then
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local fxPos = (root and root:IsA("BasePart")) and root.Position or Vector3.new(0, 0, 58)
			WorldBuilder.LaunchCelebrationFireworks(fxPos, 3, false)
		end
	else
		SendNotify(player, msg, true)
	end
end)

Remotes.BreedBettas.OnServerEvent:Connect(function(player: Player, parent1Id, parent2Id)
	if typeof(parent1Id) ~= "string" or typeof(parent2Id) ~= "string" then
		return
	end
	local ok, msg = BettaManager.StartBreeding(player, parent1Id, parent2Id)
	SendNotify(player, msg, not ok)
	if ok then
		SyncPlayerWorld(player)
	end
end)

Remotes.CollectBreeding.OnServerEvent:Connect(function(player: Player)
	local ok, msg = BettaManager.CollectBreeding(player)
	SendNotify(player, msg, not ok)
	if ok then
		SyncPlayerWorld(player)
	end
end)

Remotes.CancelBreeding.OnServerEvent:Connect(function(player: Player)
	local ok, msg = BettaManager.CancelBreeding(player)
	SendNotify(player, msg, not ok)
	if ok then
		SyncPlayerWorld(player)
	end
end)

Remotes.TrainBetta.OnServerEvent:Connect(function(player: Player, bettaId, mode, scoreTier)
	if bettaId ~= nil and typeof(bettaId) ~= "string" then
		return
	end
	if mode ~= nil and typeof(mode) ~= "string" then
		return
	end
	if scoreTier ~= nil and typeof(scoreTier) ~= "string" then
		return
	end
	local ok, msg = BettaManager.TrainBetta(player, bettaId, mode, scoreTier)
	SendNotify(player, msg, not ok)
	if ok then
		SyncPlayerWorld(player)
		if scoreTier == "Perfect" then
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			local fxPos = (root and root:IsA("BasePart")) and root.Position or Vector3.new(-74, 0, 76)
			WorldBuilder.LaunchCelebrationFireworks(fxPos, 2, false)
		end
	end
end)

Remotes.BuyFarmUpgrade.OnServerEvent:Connect(function(player: Player, upgradeKey)
	if typeof(upgradeKey) ~= "string" then
		return
	end
	local ok, msg = BettaManager.BuyFarmUpgrade(player, upgradeKey)
	SendNotify(player, msg, not ok)
	if ok then
		SyncPlayerWorld(player)
	end
end)

Remotes.ClaimQuest.OnServerEvent:Connect(function(player: Player, questKey)
	if typeof(questKey) ~= "string" then
		return
	end
	local ok, msg = BettaManager.ClaimQuest(player, questKey)
	SendNotify(player, msg, not ok)
end)

Remotes.ClaimDailyQuestBonus.OnServerEvent:Connect(function(player: Player)
	local ok, msg = BettaManager.ClaimDailyQuestBonus(player)
	SendNotify(player, msg, not ok)
	if ok then
		local char = player.Character
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			WorldBuilder.LaunchCelebrationFireworks(root.Position, 2, false)
		end
	end
end)

Remotes.SellOrTradeBetta.OnServerEvent:Connect(function(player: Player, action, bettaId, targetUserId)
	if typeof(action) ~= "string" or typeof(bettaId) ~= "string" then
		return
	end
	if action == "Sell" then
		local ok, msg = BettaManager.SellBetta(player, bettaId)
		SendNotify(player, msg, not ok)
		if ok then
			SyncPlayerWorld(player)
		end
	elseif action == "Gift" and typeof(targetUserId) == "number" then
		local ok, msg, receiver = BettaManager.GiftBetta(player, targetUserId, bettaId)
		SendNotify(player, msg, not ok)
		if ok then
			SyncPlayerWorld(player)
			if receiver then
				SyncPlayerWorld(receiver)
				SendNotify(receiver, string.format("คุณได้รับปลากัดจาก %s! ตรวจสอบในฟาร์มของคุณเลย", player.DisplayName), false)
			end
		end
	end
end)

Remotes.TeleportZone.OnServerEvent:Connect(function(player: Player, zoneName)
	if typeof(zoneName) ~= "string" then
		return
	end
	if CombatManager.IsInMatch(player) then
		SendNotify(player, "ไม่สามารถวาร์ประหว่างกำลังต่อสู้ได้", true)
		return
	end
	local targetCF = (zoneName == "Farm" or zoneName == "Tanks") and TankManager.GetPlayerFarmWarpCFrame(player) or ZONE_TELEPORTS[zoneName]
	if not targetCF then
		return
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		character:PivotTo(targetCF)
	end
end)

Remotes.RequestDuel.OnServerEvent:Connect(function(player: Player, mode, matchConfig)
	if mode ~= nil and typeof(mode) ~= "string" then
		return
	end
	HandleDuelRequest(player, mode, matchConfig)
end)

Remotes.UseSkill.OnServerEvent:Connect(function(player: Player, skillKey)
	if typeof(skillKey) ~= "string" then
		return
	end
	CombatManager.UseSkill(player, skillKey)
end)

Remotes.SpinLuckyWheel.OnServerEvent:Connect(function(player: Player)
	local ok, msg, result = BettaManager.SpinLuckyWheel(player)
	if ok and result then
		SyncPlayerWorld(player)
		Remotes.SpinLuckyWheel:FireClient(player, result)
		if result.PrizeIndex == 4 or result.PrizeIndex == 7 or result.PrizeIndex == 8 then
			WorldBuilder.LaunchCelebrationFireworks(Vector3.new(-74, 0, 78), 3, false)
		end
	else
		SendNotify(player, msg, true)
	end
end)

Remotes.EquipTrail.OnServerEvent:Connect(function(player: Player, trailKey)
	if typeof(trailKey) ~= "string" then
		return
	end
	local ok, msg = BettaManager.BuyOrEquipTrail(player, trailKey)
	SendNotify(player, msg, not ok)
	if ok then
		local profile = DataManager.GetProfile(player)
		if profile then
			JarToolManager.ApplyPlayerTrail(player, profile)
		end
	end
end)

Remotes.UnlockSkillNode.OnServerEvent:Connect(function(player: Player, nodeKey)
	if typeof(nodeKey) ~= "string" then
		return
	end
	local ok, msg = BettaManager.UnlockSkillNode(player, nodeKey)
	SendNotify(player, msg, not ok)
end)

Remotes.SpawnVehicle.OnServerEvent:Connect(function(player: Player)
	if CombatManager.IsInMatch(player) then
		SendNotify(player, "ไม่สามารถเรียกรถระหว่างประลองได้", true)
		return
	end
	local ok, msg = WorldBuilder.SpawnPlayerCruiser(player)
	SendNotify(player, msg, not ok)
end)

Remotes.ClaimDailyReward.OnServerEvent:Connect(function(player: Player)
	local ok, msg, hatchedRareBetta = BettaManager.ClaimDailyReward(player)
	SendNotify(player, msg, not ok)
	if ok then
		SyncPlayerWorld(player)
		if hatchedRareBetta then
			Remotes.RollGacha:FireClient(player, {
				RollId = "day7_" .. tostring(os.clock()),
				Fish = hatchedRareBetta,
				Message = msg,
			})
		end
	end
end)

Remotes.ClaimIndexReward.OnServerEvent:Connect(function(player: Player, speciesKey)
	if typeof(speciesKey) ~= "string" then
		return
	end
	local ok, msg = BettaManager.ClaimIndexReward(player, speciesKey)
	SendNotify(player, msg, not ok)
end)

Remotes.RedeemCode.OnServerEvent:Connect(function(player: Player, rawCode)
	if typeof(rawCode) ~= "string" then
		return
	end
	local ok, msg, status = BettaManager.RedeemPromoCode(player, rawCode)
	Remotes.RedeemCode:FireClient(player, {
		Ok = ok,
		Status = status,
		Message = msg,
		Code = rawCode,
	})
end)

Remotes.SaveSettings.OnServerEvent:Connect(function(player: Player, newSettings)
	if typeof(newSettings) ~= "table" then
		return
	end
	BettaManager.SavePlayerSettings(player, newSettings)
end)
