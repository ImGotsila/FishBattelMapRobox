-- ServerScriptService/DataManager (ModuleScript)
-- Manages player profiles, Betta inventory, starter items/currency, DataStore persistence (with safe local fallback), and client sync.

local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SharedFolder = ReplicatedStorage:WaitForChild("Shared")
local BettaConfig = require(SharedFolder:WaitForChild("BettaConfig"))
local BettaGenes = require(SharedFolder:WaitForChild("BettaGenes"))

local BettaStore = nil
do
	local ok, storeOrErr = pcall(function()
		return DataStoreService:GetDataStore("BettaGame_MVP_v2")
	end)
	if ok then
		BettaStore = storeOrErr
	else
		warn("[DataManager] DataStore unavailable (local Studio mode) - using in-memory session storage:", storeOrErr)
	end
end

local DataManager = {}
local SessionData = {}
local CanSaveToStore = {}
local LoadingProfiles = {}
local SavingProfiles = {}

local function GetUpdateRemote()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	return remotes:WaitForChild("UpdatePlayerData")
end

local function GenerateVibrantColorRGB()
	local hue = math.random()
	local sat = 0.76 + math.random() * 0.22
	local val = 0.82 + math.random() * 0.16
	local c = Color3.fromHSV(hue, sat, val)
	return {
		R = math.clamp(math.round(c.R * 255), 0, 255),
		G = math.clamp(math.round(c.G * 255), 0, 255),
		B = math.clamp(math.round(c.B * 255), 0, 255),
	}
end

function DataManager.GetMaxBettas(profile): number
	local lvl = (profile and profile.FarmUpgrades and profile.FarmUpgrades.TankLevel) or 1
	if lvl >= 3 then
		return 35
	elseif lvl == 2 then
		return 25
	end
	return BettaConfig.Constants.MaxBettasPerPlayer or 20
end

function DataManager.GetFarmSlots(profile): number
	local lvl = (profile and profile.FarmUpgrades and profile.FarmUpgrades.TankLevel) or 1
	if lvl >= 3 then
		return 10
	elseif lvl == 2 then
		return 8
	end
	return 6
end

function DataManager.GetBettaLocation(profile, bettaId: string): string
	if not profile or not bettaId then
		return "Tank"
	end
	if profile.ArenaBettaId == bettaId then
		return "Arena"
	end
	local b = profile.Breeding
	if b and (b.Status == "Breeding" or b.Status == "Ready") then
		if b.Parent1Id == bettaId or b.Parent2Id == bettaId then
			return "Breeding"
		end
	end
	if profile.CarriedBettaId == bettaId then
		return "Jar"
	end
	return "Tank"
end

function DataManager.CreateNewBetta(
	speciesKey: string,
	customName: string?,
	customColor: { R: number, G: number, B: number }?,
	startLevel: number?,
	customRarity: string?,
	customPassive: string?,
	customDNA: any?,
	customPreset: string?
)
	local resolvedKey = BettaConfig.Species[speciesKey] and speciesKey or "Plakat"
	local spec = BettaConfig.Species[resolvedKey]
	local rarityKey = (customRarity and BettaConfig.Rarities[customRarity]) and customRarity or (spec.DefaultRarity or "Common")
	local rarityInfo = BettaConfig.Rarities[rarityKey]
	local mult = (rarityInfo and rarityInfo.StatMult) or 1.0
	local lvl = math.max(1, math.floor(startLevel or 1))
	local passiveKey = (customPassive and BettaConfig.Passives and BettaConfig.Passives[customPassive]) and customPassive or (spec.DefaultPassive or "IronScales")

	local dna = customDNA and BettaGenes.Deserialize(customDNA) or nil
	if not dna then
		local breed = spec.ModelBreed or BettaGenes.MapGameSpeciesToBreed(resolvedKey)
		local preset = (customPreset and BettaGenes.Presets[customPreset])
			and customPreset
			or spec.DefaultPreset
			or BettaGenes.DefaultPresetForSpecies(resolvedKey)
		dna = BettaGenes.Founder(breed, preset)
	end
	local expressed = BettaGenes.Express(dna)

	local stats = {
		HP = math.round(spec.BaseStats.HP * mult),
		ATK = math.round(spec.BaseStats.ATK * mult),
		DEF = math.round(spec.BaseStats.DEF * mult),
		SPD = math.round(spec.BaseStats.SPD * (1 + (mult - 1) * 0.5)),
		CRIT = math.min(0.65, spec.BaseStats.CRIT + (mult - 1) * 0.08),
	}
	if lvl > 1 then
		local bonusLevels = lvl - 1
		stats.HP += bonusLevels * 12
		stats.ATK += bonusLevels * 3
		stats.DEF += bonusLevels * 2
		stats.SPD += bonusLevels * 1
	end

	return {
		Id = HttpService:GenerateGUID(false),
		Name = (customName and customName ~= "") and customName or spec.Name,
		Species = resolvedKey,
		Rarity = rarityKey,
		Passive = passiveKey,
		Level = lvl,
		Exp = 0,
		Stats = stats,
		Skills = table.clone(spec.DefaultSkills),
		Care = {
			Hunger = 90,
			Mood = 90,
			Cleanliness = 95,
			Age = math.clamp(lvl, 1, 10),
			LastUpdated = os.time(),
		},
		Color = customColor or BettaGenes.Color3ToRGBTable(expressed.Body),
		DNA = BettaGenes.Serialize(dna),
		Pattern = expressed.Pattern,
	}
end

local function GetDefaultQuests()
	local quests = {}
	for _, qKey in ipairs(BettaConfig.QuestOrder) do
		quests[qKey] = { Progress = 0, Claimed = false }
	end
	return quests
end

local function GetDefaultDailyQuests()
	return { Day = 0, Active = {}, BonusClaimed = false, Streak = 0, LastBonusDay = 0 }
end

local function IsValidDailyQuestSet(active): boolean
	if typeof(active) ~= "table" or #active ~= BettaConfig.DailyQuest.Count then
		return false
	end
	local usedKeys = {}
	local usedEvents = {}
	for index = 1, BettaConfig.DailyQuest.Count do
		local qKey = active[index]
		local qCfg = BettaConfig.Quests[qKey]
		if not qCfg or usedKeys[qKey] or usedEvents[qCfg.Event] then
			return false
		end
		usedKeys[qKey] = true
		usedEvents[qCfg.Event] = true
	end
	return true
end

-- Rolls the daily quest set over when the (UTC+7) day changes. Returns true when it reset.
function DataManager.RefreshDailyQuests(profile): boolean
	if typeof(profile) ~= "table" then
		return false
	end
	if typeof(profile.DailyQuests) ~= "table" then
		profile.DailyQuests = GetDefaultDailyQuests()
	end
	local dq = profile.DailyQuests
	local today = BettaConfig.GetDayIndex()
	if dq.Day == today and IsValidDailyQuestSet(dq.Active) and typeof(profile.Quests) == "table" then
		return false
	end
	if (tonumber(dq.LastBonusDay) or 0) < today - 1 then
		dq.Streak = 0
	end
	dq.Day = today
	dq.BonusClaimed = false
	dq.Active = BettaConfig.GetDailyQuestSet(today)
	profile.Quests = GetDefaultQuests()
	return true
end

local function GetDefaultProfile()
	local plakat = DataManager.CreateNewBetta("Plakat", "เจ้าแดงเพลิง", { R = 235, G = 48, B = 68 }, 3, "Common", "IronScales")
	local halfmoon = DataManager.CreateNewBetta("Halfmoon", "เจ้าฟ้าฮาล์ฟมูน", { R = 48, G = 165, B = 248 }, 3, "Uncommon", "SwiftCurrent")
	local koi = DataManager.CreateNewBetta("Koi", "เจ้าคาร์พสามสี", { R = 245, G = 112, B = 42 }, 3, "Rare", "LuckyScales")
	local giant = DataManager.CreateNewBetta("Giant", "เจ้ายักษ์ดำ", { R = 72, G = 88, B = 156 }, 4, "Epic", "TitanBlood")
	local galaxy = DataManager.CreateNewBetta("KoiGalaxy", "เจ้ามรกตกาแล็กซี่", { R = 175, G = 68, B = 245 }, 5, "Legendary", "CosmicAura")

	return {
		Coins = BettaConfig.Constants.StarterCoins,
		Points = BettaConfig.Constants.StarterPoints,
		EquippedBettaId = plakat.Id,
		CarriedBettaId = nil,
		ArenaBettaId = nil,
		Breeding = {
			Status = "Idle",
			Parent1Id = nil,
			Parent2Id = nil,
			StartedAt = 0,
			HatchAt = 0,
		},
		FarmUpgrades = {
			TankLevel = 1,
			HasFilter = false,
			HasPlants = false,
			HasAutoFeeder = false,
			HasHeater = false,
			Theme = "Teak",
		},
		Stats = {
			Wins = 0,
			Losses = 0,
			RankPoints = 1000,
			Streak = 0,
		},
		Quests = GetDefaultQuests(),
		DailyQuests = GetDefaultDailyQuests(),
		OwnedTrails = {},
		EquippedTrail = "",
		SkillTree = {},
		DailyLogin = {
			CurrentDay = 1,
			NextClaimAt = 0,
			TotalClaimed = 0,
		},
		DiscoveredSpecies = {
			Plakat = true,
			Halfmoon = true,
			Koi = true,
			Giant = true,
			KoiGalaxy = true,
		},
		ClaimedIndexRewards = {},
		RedeemedCodes = {},
		Settings = {
			SoundVolume = 80,
			LowFX = false,
			ShowHelper = true,
		},
		LastMayorGiftAt = 0,
		Items = table.clone(BettaConfig.StarterItems),
		Bettas = {
			[plakat.Id] = plakat,
			[halfmoon.Id] = halfmoon,
			[koi.Id] = koi,
			[giant.Id] = giant,
			[galaxy.Id] = galaxy,
		},
	}
end

local function ValidateAndMigrateProfile(profile)
	if typeof(profile) ~= "table" then
		return GetDefaultProfile()
	end

	profile.Coins = (typeof(profile.Coins) == "number") and math.max(0, math.floor(profile.Coins)) or BettaConfig.Constants.StarterCoins
	profile.Points = (typeof(profile.Points) == "number") and math.max(0, math.floor(profile.Points)) or BettaConfig.Constants.StarterPoints

	if typeof(profile.Items) ~= "table" then
		profile.Items = table.clone(BettaConfig.StarterItems)
	else
		for key, defaultQty in pairs(BettaConfig.StarterItems) do
			if typeof(profile.Items[key]) ~= "number" then
				profile.Items[key] = defaultQty
			else
				profile.Items[key] = math.max(0, math.floor(profile.Items[key]))
			end
		end
	end

	if typeof(profile.Bettas) ~= "table" or next(profile.Bettas) == nil then
		local fallback = GetDefaultProfile()
		profile.Bettas = fallback.Bettas
		profile.EquippedBettaId = fallback.EquippedBettaId
	end

	local now = os.time()
	local capSeconds = BettaConfig.Constants.OfflineDecayCapMinutes * 60
	local firstBettaId = nil

	for id, betta in pairs(profile.Bettas) do
		if not firstBettaId then
			firstBettaId = id
		end
		local specKey = BettaConfig.Species[betta.Species] and betta.Species or "Plakat"
		local spec = BettaConfig.Species[specKey]
		betta.Id = betta.Id or id
		betta.Species = specKey
		betta.Rarity = (betta.Rarity and BettaConfig.Rarities[betta.Rarity]) and betta.Rarity or (spec.DefaultRarity or "Common")
		betta.Passive = (betta.Passive and BettaConfig.Passives and BettaConfig.Passives[betta.Passive]) and betta.Passive or (spec.DefaultPassive or "IronScales")
		betta.Name = betta.Name or spec.Name
		betta.Level = (typeof(betta.Level) == "number") and math.max(1, math.floor(betta.Level)) or 1
		betta.Exp = (typeof(betta.Exp) == "number") and math.max(0, math.floor(betta.Exp)) or 0
		betta.Stats = (typeof(betta.Stats) == "table") and betta.Stats or table.clone(spec.BaseStats)
		betta.Skills = (typeof(betta.Skills) == "table" and #betta.Skills > 0) and betta.Skills or table.clone(spec.DefaultSkills)
		betta.Color = (typeof(betta.Color) == "table") and betta.Color or GenerateVibrantColorRGB()

		local validDNA = BettaGenes.Deserialize(betta.DNA)
		if not validDNA then
			local breed = spec.ModelBreed or BettaGenes.MapGameSpeciesToBreed(specKey)
			local preset = spec.DefaultPreset or BettaGenes.DefaultPresetForSpecies(specKey)
			validDNA = BettaGenes.Founder(breed, preset)
		end
		betta.DNA = BettaGenes.Serialize(validDNA)
		betta.Pattern = BettaGenes.Express(validDNA).Pattern

		if typeof(betta.Care) ~= "table" then
			betta.Care = { Hunger = 90, Mood = 90, Cleanliness = 95, Age = math.clamp(betta.Level, 1, 10), LastUpdated = now }
		else
			local lastUpdated = (typeof(betta.Care.LastUpdated) == "number") and betta.Care.LastUpdated or now
			local elapsed = math.clamp(now - lastUpdated, 0, capSeconds)
			local hungerDecay = math.floor(elapsed / 180)
			local cleanDecay = math.floor(elapsed / 240)
			local baseHunger = (typeof(betta.Care.Hunger) == "number") and betta.Care.Hunger or 90
			local baseMood = (typeof(betta.Care.Mood) == "number") and betta.Care.Mood or 90
			local baseClean = (typeof(betta.Care.Cleanliness) == "number") and betta.Care.Cleanliness or 95
			betta.Care.Hunger = math.clamp(baseHunger - hungerDecay, 0, 100)
			betta.Care.Cleanliness = math.clamp(baseClean - cleanDecay, 0, 100)
			betta.Care.Age = math.clamp((typeof(betta.Care.Age) == "number") and betta.Care.Age or betta.Level, 1, 10)
			if betta.Care.Hunger < 30 and hungerDecay > 0 then
				betta.Care.Mood = math.clamp(baseMood - math.floor(hungerDecay * 0.5), 0, 100)
			elseif betta.Care.Cleanliness < 35 and cleanDecay > 0 then
				betta.Care.Mood = math.clamp(baseMood - math.floor(cleanDecay * 0.4), 0, 100)
			else
				betta.Care.Mood = math.clamp(baseMood, 0, 100)
			end
			betta.Care.LastUpdated = now
		end
	end

	if not profile.EquippedBettaId or not profile.Bettas[profile.EquippedBettaId] then
		profile.EquippedBettaId = firstBettaId
	end

	profile.ArenaBettaId = nil
	if profile.CarriedBettaId and not profile.Bettas[profile.CarriedBettaId] then
		profile.CarriedBettaId = nil
	end

	if typeof(profile.Breeding) ~= "table" then
		profile.Breeding = { Status = "Idle", Parent1Id = nil, Parent2Id = nil, StartedAt = 0, HatchAt = 0 }
	else
		local p1 = profile.Breeding.Parent1Id
		local p2 = profile.Breeding.Parent2Id
		if (profile.Breeding.Status == "Breeding" or profile.Breeding.Status == "Ready") and p1 and p2 and profile.Bettas[p1] and profile.Bettas[p2] then
			if now >= (profile.Breeding.HatchAt or 0) then
				profile.Breeding.Status = "Ready"
			end
			if profile.CarriedBettaId == p1 or profile.CarriedBettaId == p2 then
				profile.CarriedBettaId = nil
			end
		else
			profile.Breeding = { Status = "Idle", Parent1Id = nil, Parent2Id = nil, StartedAt = 0, HatchAt = 0 }
		end
	end

	if typeof(profile.FarmUpgrades) ~= "table" then
		profile.FarmUpgrades = { TankLevel = 1, HasFilter = false, HasPlants = false, HasAutoFeeder = false, HasHeater = false, Theme = "Teak" }
	else
		profile.FarmUpgrades.TankLevel = math.clamp(tonumber(profile.FarmUpgrades.TankLevel) or 1, 1, 3)
		profile.FarmUpgrades.HasFilter = (profile.FarmUpgrades.HasFilter == true)
		profile.FarmUpgrades.HasPlants = (profile.FarmUpgrades.HasPlants == true)
		profile.FarmUpgrades.HasAutoFeeder = (profile.FarmUpgrades.HasAutoFeeder == true)
		profile.FarmUpgrades.HasHeater = (profile.FarmUpgrades.HasHeater == true)
		if not BettaConfig.FarmThemes or not BettaConfig.FarmThemes[profile.FarmUpgrades.Theme] then
			profile.FarmUpgrades.Theme = "Teak"
		end
	end

	if typeof(profile.Stats) ~= "table" then
		profile.Stats = { Wins = 0, Losses = 0, RankPoints = 1000, Streak = 0 }
	else
		profile.Stats.Wins = math.max(0, tonumber(profile.Stats.Wins) or 0)
		profile.Stats.Losses = math.max(0, tonumber(profile.Stats.Losses) or 0)
		profile.Stats.RankPoints = math.max(0, tonumber(profile.Stats.RankPoints) or 1000)
		profile.Stats.Streak = math.max(0, tonumber(profile.Stats.Streak) or 0)
	end

	if typeof(profile.Quests) ~= "table" then
		profile.Quests = GetDefaultQuests()
	else
		for qKey, def in pairs(GetDefaultQuests()) do
			if typeof(profile.Quests[qKey]) ~= "table" then
				profile.Quests[qKey] = def
			else
				profile.Quests[qKey].Progress = math.max(0, tonumber(profile.Quests[qKey].Progress) or 0)
				profile.Quests[qKey].Claimed = (profile.Quests[qKey].Claimed == true)
			end
		end
	end

	if typeof(profile.DailyQuests) ~= "table" then
		profile.DailyQuests = GetDefaultDailyQuests()
	else
		local dq = profile.DailyQuests
		dq.Day = math.max(0, tonumber(dq.Day) or 0)
		dq.Streak = math.max(0, tonumber(dq.Streak) or 0)
		dq.LastBonusDay = math.max(0, tonumber(dq.LastBonusDay) or 0)
		dq.BonusClaimed = (dq.BonusClaimed == true)
		if typeof(dq.Active) ~= "table" then
			dq.Active = {}
			dq.Day = 0
		else
			for _, qKey in ipairs(dq.Active) do
				if not BettaConfig.Quests[qKey] then
					dq.Active = {}
					dq.Day = 0
					break
				end
			end
		end
	end
	DataManager.RefreshDailyQuests(profile)

	if typeof(profile.OwnedTrails) ~= "table" then
		profile.OwnedTrails = {}
	end
	if typeof(profile.EquippedTrail) ~= "string" or (profile.EquippedTrail ~= "" and not profile.OwnedTrails[profile.EquippedTrail]) then
		profile.EquippedTrail = ""
	end
	if typeof(profile.SkillTree) ~= "table" then
		profile.SkillTree = {}
	else
		for nKey, val in pairs(profile.SkillTree) do
			if val == true then
				profile.SkillTree[nKey] = 1
			elseif typeof(val) == "number" then
				local cfg = BettaConfig.SkillTree and BettaConfig.SkillTree[nKey]
				local maxLv = (cfg and cfg.MaxLevel) or 3
				profile.SkillTree[nKey] = math.clamp(math.floor(val), 0, maxLv)
			else
				profile.SkillTree[nKey] = nil
			end
		end
	end

	if typeof(profile.DailyLogin) ~= "table" then
		profile.DailyLogin = { CurrentDay = 1, NextClaimAt = 0, TotalClaimed = 0 }
	else
		profile.DailyLogin.CurrentDay = math.clamp(math.floor(tonumber(profile.DailyLogin.CurrentDay) or 1), 1, 7)
		profile.DailyLogin.NextClaimAt = math.max(0, math.floor(tonumber(profile.DailyLogin.NextClaimAt) or 0))
		profile.DailyLogin.TotalClaimed = math.max(0, math.floor(tonumber(profile.DailyLogin.TotalClaimed) or 0))
	end

	if typeof(profile.DiscoveredSpecies) ~= "table" then
		profile.DiscoveredSpecies = {}
	end
	for _, betta in pairs(profile.Bettas) do
		if betta and betta.Species and BettaConfig.Species[betta.Species] then
			profile.DiscoveredSpecies[betta.Species] = true
		end
	end

	if typeof(profile.ClaimedIndexRewards) ~= "table" then
		profile.ClaimedIndexRewards = {}
	end
	if typeof(profile.RedeemedCodes) ~= "table" then
		profile.RedeemedCodes = {}
	end
	if typeof(profile.Settings) ~= "table" then
		profile.Settings = { SoundVolume = 80, LowFX = false, ShowHelper = true }
	else
		profile.Settings.SoundVolume = math.clamp(math.floor(tonumber(profile.Settings.SoundVolume) or 80), 0, 100)
		profile.Settings.LowFX = (profile.Settings.LowFX == true)
		profile.Settings.ShowHelper = (profile.Settings.ShowHelper ~= false)
	end

	profile.LastMayorGiftAt = tonumber(profile.LastMayorGiftAt) or 0

	return profile
end

function DataManager.LoadProfile(player: Player)
	local userId = player.UserId
	if SessionData[userId] then
		DataManager.SyncClient(player)
		return SessionData[userId]
	end

	-- PlayerAdded and the client's initial RequestSync can arrive while GetAsync yields.
	-- Serialize the first load so those paths cannot replace a profile loaded in parallel.
	local inFlight = LoadingProfiles[userId]
	if inFlight then
		inFlight.Event:Wait()
		local loaded = SessionData[userId]
		if loaded then
			DataManager.SyncClient(player)
		end
		return loaded
	end

	local completed = Instance.new("BindableEvent")
	LoadingProfiles[userId] = completed

	local ok, loadedProfile = pcall(function()
		if not BettaStore then
			CanSaveToStore[userId] = false
			return GetDefaultProfile()
		end

		local key = "Player_" .. tostring(userId)
		local success, result = pcall(function()
			return BettaStore:GetAsync(key)
		end)
		if success then
			CanSaveToStore[userId] = true
			return result and ValidateAndMigrateProfile(result) or GetDefaultProfile()
		end

		CanSaveToStore[userId] = false
		warn("[DataManager] DataStore GetAsync failed for", player.Name, "- using session-only starter profile:", result)
		return GetDefaultProfile()
	end)

	if not ok then
		CanSaveToStore[userId] = false
		warn("[DataManager] Profile initialization failed for", player.Name, "- using session-only starter profile:", loadedProfile)
		loadedProfile = GetDefaultProfile()
	end
	SessionData[userId] = loadedProfile
	LoadingProfiles[userId] = nil
	completed:Fire()
	completed:Destroy()

	DataManager.SyncClient(player)
	return SessionData[userId]
end

function DataManager.SaveProfile(player: Player)
	local userId = player.UserId
	local profile = SessionData[userId]
	if not profile then
		return false
	end

	-- Autosave, PlayerRemoving, and BindToClose may request a save at the same time.
	-- Queue those writes per user so an older snapshot cannot finish after a newer one.
	while SavingProfiles[userId] do
		local inFlight = SavingProfiles[userId]
		inFlight.Event:Wait()
		profile = SessionData[userId]
		if not profile then
			return false
		end
	end
	local completed = Instance.new("BindableEvent")
	SavingProfiles[userId] = completed

	local now = os.time()
	for _, betta in pairs(profile.Bettas) do
		if betta.Care then
			betta.Care.LastUpdated = now
		end
	end

	if not BettaStore or not CanSaveToStore[userId] then
		SavingProfiles[userId] = nil
		completed:Fire()
		completed:Destroy()
		return false
	end

	local key = "Player_" .. tostring(userId)
	local success, err = pcall(function()
		BettaStore:SetAsync(key, profile)
	end)
	if not success then
		warn("[DataManager] DataStore SetAsync failed for", player.Name, err)
	end
	SavingProfiles[userId] = nil
	completed:Fire()
	completed:Destroy()
	return success
end

function DataManager.GetProfile(player: Player)
	return SessionData[player.UserId]
end

local function SyncLeaderstats(player: Player, profile)
	if not player or not player.Parent or not profile then
		return
	end
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		ls = Instance.new("Folder")
		ls.Name = "leaderstats"
		ls.Parent = player
	end
	local function setInt(name: string, val: number)
		local v = ls:FindFirstChild(name)
		if not v or not v:IsA("IntValue") then
			if v then v:Destroy() end
			v = Instance.new("IntValue")
			v.Name = name
			v.Parent = ls
		end
		v.Value = math.floor(val or 0)
	end
	setInt("เหรียญ", profile.Coins or 0)
	setInt("ชนะ", (profile.Stats and profile.Stats.Wins) or 0)
	setInt("RP", (profile.Stats and profile.Stats.RankPoints) or 1000)
end

function DataManager.SyncClient(player: Player)
	local profile = SessionData[player.UserId]
	if profile and player.Parent then
		DataManager.RefreshDailyQuests(profile)
		SyncLeaderstats(player, profile)
		GetUpdateRemote():FireClient(player, profile)
	end
end

function DataManager.RemoveProfile(player: Player)
	DataManager.SaveProfile(player)
	SessionData[player.UserId] = nil
	CanSaveToStore[player.UserId] = nil
end

function DataManager.SaveAll(PlayersService: Players)
	for _, player in ipairs(PlayersService:GetPlayers()) do
		DataManager.SaveProfile(player)
	end
end

function DataManager.StartAutoSaveLoop(PlayersService: Players)
	task.spawn(function()
		while true do
			task.wait(120)
			DataManager.SaveAll(PlayersService)
		end
	end)
end

return DataManager
