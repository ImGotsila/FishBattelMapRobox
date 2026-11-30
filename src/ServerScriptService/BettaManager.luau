-- ServerScriptService/BettaManager (ModuleScript)
-- Handles Betta care, feeding, training, conservation (scoop/return), timed breeding tank, quests, farm upgrades, gacha, and market/trading.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SharedFolder = ReplicatedStorage:WaitForChild("Shared")
local BettaConfig = require(SharedFolder:WaitForChild("BettaConfig"))
local BettaGenes = require(SharedFolder:WaitForChild("BettaGenes"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))
local BettaService = require(script.Parent:WaitForChild("BettaService"))

local BettaManager = {}
local CleanCooldowns = {}
local TrainCooldowns = {}
local ArcadeCooldowns = {}
local WheelSpinTimes = {}
local WheelFreeAt = {}

local function SafeUtf8Sub(str: string, maxChars: number): string
	local trimmed = string.match(str or "", "^%s*(.-)%s*$") or ""
	if trimmed == "" then
		return ""
	end
	local ok, byteOffset = pcall(utf8.offset, trimmed, maxChars + 1)
	if ok and byteOffset then
		return string.sub(trimmed, 1, byteOffset - 1)
	end
	return trimmed
end

local function CountBettas(bettasTable): number
	local count = 0
	for _ in pairs(bettasTable) do
		count += 1
	end
	return count
end

-- Counts a gameplay event (Feed, Clean, Train, Win, Breed, Gacha, Wheel, BuyItem) toward today's active quests.
function BettaManager.TrackQuestEvent(profile, eventName: string, amount: number?)
	if not profile or not profile.Quests then
		return
	end
	DataManager.RefreshDailyQuests(profile)
	for _, qKey in ipairs(profile.DailyQuests.Active) do
		local qCfg = BettaConfig.Quests[qKey]
		local qState = profile.Quests[qKey]
		if qCfg and qState and qCfg.Event == eventName and not qState.Claimed then
			qState.Progress = math.min(qCfg.Target, (qState.Progress or 0) + (amount or 1))
		end
	end
end

-- Legacy by-key increment (only affects quests that are active today and not yet claimed).
function BettaManager.IncrementQuest(profile, questKey: string, amount: number?)
	if not profile or not profile.Quests then
		return
	end
	DataManager.RefreshDailyQuests(profile)
	local qCfg = BettaConfig.Quests and BettaConfig.Quests[questKey]
	local qState = profile.Quests[questKey]
	if qCfg and qState and not qState.Claimed and table.find(profile.DailyQuests.Active, questKey) then
		qState.Progress = math.min(qCfg.Target, (qState.Progress or 0) + (amount or 1))
	end
end

function BettaManager.AddExp(betta, amount: number, profile): (boolean, number)
	if not betta or amount <= 0 then
		return false, betta and betta.Level or 1
	end

	local mult = 1.0
	if profile and profile.FarmUpgrades and profile.FarmUpgrades.HasPlants then
		mult += 0.15
	end
	if betta.Passive == "LuckyScales" then
		mult += 0.25
	end

	betta.Exp += math.max(1, math.floor(amount * mult))
	local leveledUp = false
	local expNeeded = BettaConfig.GetExpNeeded(betta.Level)

	while betta.Exp >= expNeeded do
		betta.Exp -= expNeeded
		betta.Level += 1
		betta.Stats.HP += 12
		betta.Stats.ATK += 3
		betta.Stats.DEF += 2
		betta.Stats.SPD += 1
		if betta.Care then
			betta.Care.Age = math.clamp(math.max(betta.Care.Age or 1, betta.Level), 1, 10)
		end
		leveledUp = true
		expNeeded = BettaConfig.GetExpNeeded(betta.Level)
	end

	return leveledUp, betta.Level
end

function BettaManager.FeedBetta(player: Player, bettaId: string?, foodKey: string?)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return false, "ไม่พบข้อมูลผู้เล่น"
	end

	local targetId = (typeof(bettaId) == "string" and bettaId ~= "") and bettaId or profile.EquippedBettaId
	local betta = profile.Bettas[targetId]
	local food = BettaConfig.Foods[foodKey or "Pellet"]
	if not betta or not food then
		return false, "ข้อมูลปลากัดหรืออาหารไม่ถูกต้อง"
	end

	local loc = DataManager.GetBettaLocation(profile, targetId)
	if loc == "Arena" then
		return false, "ไม่สามารถให้อาหารระหว่างปลากำลังประลองในสนามได้"
	end

	profile.Items = profile.Items or {}
	local resolvedKey = BettaConfig.Foods[foodKey] and foodKey or "Pellet"
	local stock = profile.Items[resolvedKey] or 0
	local usedStock = false

	if stock > 0 then
		profile.Items[resolvedKey] = stock - 1
		usedStock = true
	else
		if profile.Coins < food.Price then
			return false, "เหรียญไม่พอ! ต้องการ " .. tostring(food.Price) .. " เหรียญ"
		end
		profile.Coins -= food.Price
	end

	betta.Care.Hunger = math.clamp((betta.Care.Hunger or 50) + food.HungerRestore, 0, 100)
	betta.Care.Mood = math.clamp((betta.Care.Mood or 50) + food.MoodRestore, 0, 100)
	if food.StatBonus then
		for statName, bonus in pairs(food.StatBonus) do
			betta.Stats[statName] = (betta.Stats[statName] or 0) + bonus
		end
	end
	betta.Care.LastUpdated = os.time()

	BettaManager.TrackQuestEvent(profile, "Feed", 1)
	local feedExp = food.ExpGain
	local fmLv = BettaConfig.GetSkillLevel(profile.SkillTree, "FeedMaster")
	local fmCfg = BettaConfig.SkillTree and BettaConfig.SkillTree.FeedMaster
	if fmLv > 0 and fmCfg and fmCfg.BonusValues and fmCfg.BonusValues[fmLv] then
		feedExp = math.round(feedExp * (1 + fmCfg.BonusValues[fmLv]))
	end
	local leveledUp, newLevel = BettaManager.AddExp(betta, feedExp, profile)
	DataManager.SyncClient(player)

	local sourceTxt = usedStock and string.format("(จากกระเป๋า เหลือ %d)", profile.Items[resolvedKey]) or string.format("(-%d เหรียญ)", food.Price)
	local msg = string.format("ให้ %s กับ %s %s ความอิ่ม %d%%", food.Name, betta.Name, sourceTxt, betta.Care.Hunger)
	if leveledUp then
		msg = msg .. string.format(" | อัปเลเวล %d!", newLevel)
	end

	return true, msg, {
		LeveledUp = leveledUp,
		FoodKey = resolvedKey,
		BettaId = targetId,
	}
end

function BettaManager.UseItem(player: Player, bettaId: string?, itemKey: string)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return false, "ไม่พบข้อมูลผู้เล่น"
	end

	local targetId = (typeof(bettaId) == "string" and bettaId ~= "") and bettaId or profile.EquippedBettaId
	local betta = profile.Bettas[targetId]
	local item = BettaConfig.Items[itemKey]
	if not betta or not item then
		return false, "ไม่พบปลากัดหรือไอเทมที่เลือก"
	end

	if DataManager.GetBettaLocation(profile, targetId) == "Arena" then
		return false, "ไม่สามารถใช้ไอเทมระหว่างปลากำลังประลองในสนามได้"
	end

	profile.Items = profile.Items or {}
	local stock = profile.Items[itemKey] or 0
	local usedStock = false

	if stock > 0 then
		profile.Items[itemKey] = stock - 1
		usedStock = true
	else
		if profile.Coins < item.Price then
			return false, "เหรียญไม่พอ! ต้องการ " .. tostring(item.Price) .. " เหรียญ"
		end
		profile.Coins -= item.Price
	end

	if item.MoodRestore then
		betta.Care.Mood = math.clamp((betta.Care.Mood or 60) + item.MoodRestore, 0, 100)
	end
	if item.HungerRestore then
		betta.Care.Hunger = math.clamp((betta.Care.Hunger or 60) + item.HungerRestore, 0, 100)
	end
	if itemKey == "WaterConditioner" then
		betta.Care.Cleanliness = 100
	end
	if item.StatBonus then
		for statName, bonus in pairs(item.StatBonus) do
			betta.Stats[statName] = (betta.Stats[statName] or 0) + bonus
		end
	end
	if item.CritBonus then
		betta.Stats.CRIT = math.min(0.65, (betta.Stats.CRIT or 0.1) + item.CritBonus)
	end
	local learnedSkillName = nil
	if item.RandomSkill then
		local pool = { "DragonDash", "TailWhip", "BubbleShield", "Flare", "Bite" }
		local s1 = betta.Skills and betta.Skills[1] or "Bite"
		local candidates = {}
		for _, k in ipairs(pool) do
			if k ~= s1 and k ~= (betta.Skills and betta.Skills[2]) then
				table.insert(candidates, k)
			end
		end
		local chosen = (#candidates > 0) and candidates[math.random(1, #candidates)] or "DragonDash"
		betta.Skills = { s1, chosen }
		local skInfo = BettaConfig.Skills[chosen]
		learnedSkillName = skInfo and skInfo.Name or chosen
	end
	betta.Care.LastUpdated = os.time()

	local leveledUp, newLevel = BettaManager.AddExp(betta, item.ExpGain or 0, profile)
	DataManager.SyncClient(player)

	local sourceTxt = usedStock and string.format("(เหลือ %d)", profile.Items[itemKey]) or string.format("(-%d เหรียญ)", item.Price)
	local msg = learnedSkillName
		and string.format("%s เรียนรู้สกิลใหม่ [%s]! %s", betta.Name, learnedSkillName, sourceTxt)
		or string.format("ใช้ %s กับ %s สำเร็จ! %s", item.Name, betta.Name, sourceTxt)
	if leveledUp then
		msg = msg .. string.format(" | อัปเลเวล %d!", newLevel)
	end
	return true, msg
end

function BettaManager.BuyItem(player: Player, itemKey: string, quantity: number?)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return false, "ไม่พบข้อมูลผู้เล่น"
	end

	if quantity ~= nil and (typeof(quantity) ~= "number" or quantity ~= quantity or quantity == math.huge or quantity == -math.huge) then
		return false, "Invalid quantity"
	end

	local catalogItem = BettaConfig.Foods[itemKey] or BettaConfig.Items[itemKey]
	if not catalogItem then
		return false, "ไม่พบสินค้าที่เลือก"
	end

	local qty = math.clamp(math.floor(quantity or 10), 1, 50)
	local totalCost = catalogItem.Price * qty
	if profile.Coins < totalCost then
		return false, string.format("เหรียญไม่พอ! ต้องการ %d เหรียญ", totalCost)
	end

	profile.Coins -= totalCost
	profile.Items = profile.Items or {}
	profile.Items[itemKey] = (profile.Items[itemKey] or 0) + qty
	BettaManager.TrackQuestEvent(profile, "BuyItem", 1)
	DataManager.SyncClient(player)

	return true, string.format("ซื้อ %s x%d สำเร็จ! (มีในกระเป๋า %d ชิ้น)", catalogItem.Name, qty, profile.Items[itemKey])
end

function BettaManager.EquipBetta(player: Player, bettaId: string)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return false, "ไม่พบข้อมูลผู้เล่น"
	end

	local betta = profile.Bettas[bettaId]
	if not betta then
		return false, "ไม่พบปลากัดตัวนี้ในคลังของคุณ"
	end

	profile.EquippedBettaId = bettaId
	DataManager.SyncClient(player)
	return true, "ตั้ง " .. betta.Name .. " เป็นตัวหลักแล้ว!"
end

function BettaManager.ScoopBetta(player: Player, bettaId: string?)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return false, "ไม่พบข้อมูลผู้เล่น"
	end

	local targetId = (typeof(bettaId) == "string" and bettaId ~= "") and bettaId or profile.EquippedBettaId
	local betta = profile.Bettas[targetId]
	if not betta then
		return false, "ไม่พบปลากัดที่ต้องการตัก"
	end

	local loc = DataManager.GetBettaLocation(profile, targetId)
	if loc == "Arena" then
		return false, betta.Name .. " กำลังต่อสู้อยู่ในสนามประลอง!"
	elseif loc == "Breeding" then
		return false, betta.Name .. " อยู่ในตู้เพาะพันธุ์ ไม่สามารถตักได้ในขณะนี้"
	elseif loc == "Jar" then
		return true, "คุณถือ " .. betta.Name .. " อยู่ในโหลพกพาแล้ว"
	end

	profile.CarriedBettaId = targetId
	profile.EquippedBettaId = targetId
	DataManager.SyncClient(player)
	return true, "ตัก " .. betta.Name .. " ออกจากโหลฟาร์มใส่โหลพกพาแล้ว!"
end

function BettaManager.ReturnBettaToTank(player: Player)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return false, "ไม่พบข้อมูลผู้เล่น"
	end

	if not profile.CarriedBettaId or not profile.Bettas[profile.CarriedBettaId] then
		profile.CarriedBettaId = nil
		DataManager.SyncClient(player)
		return false, "โหลพกพาของคุณว่างอยู่แล้ว"
	end

	local betta = profile.Bettas[profile.CarriedBettaId]
	profile.CarriedBettaId = nil
	DataManager.SyncClient(player)
	return true, "ปล่อย " .. betta.Name .. " กลับลงโหลเลี้ยงในฟาร์มแล้ว (โหลพกพาว่าง)"
end

function BettaManager.BuyBetta(player: Player, speciesKey: string, customName: string?)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return false, "ไม่พบข้อมูลผู้เล่น"
	end

	local spec = BettaConfig.Species[speciesKey]
	if not spec then
		return false, "ไม่พบสายพันธุ์ที่เลือก"
	end

	local maxCap = DataManager.GetMaxBettas(profile)
	if CountBettas(profile.Bettas) >= maxCap then
		return false, "คลังปลาเต็มแล้ว (สูงสุด " .. tostring(maxCap) .. " ตัว)"
	end

	if profile.Coins < spec.Price then
		return false, "เหรียญไม่พอ! ต้องการ " .. tostring(spec.Price) .. " เหรียญ"
	end

	profile.Coins -= spec.Price
	local sanitizedName = nil
	if typeof(customName) == "string" and customName ~= "" then
		local clipped = SafeUtf8Sub(customName, 18)
		if clipped ~= "" then
			sanitizedName = clipped
		end
	end

	local newBetta = DataManager.CreateNewBetta(speciesKey, sanitizedName)
	profile.Bettas[newBetta.Id] = newBetta
	profile.EquippedBettaId = newBetta.Id
	profile.DiscoveredSpecies = profile.DiscoveredSpecies or {}
	profile.DiscoveredSpecies[speciesKey] = true
	DataManager.SyncClient(player)

	return true, "ซื้อ " .. newBetta.Name .. " สำเร็จและนำลงฟาร์มแล้ว!", newBetta
end

local function PickWeightedRarity(): string
	local totalWeight = 0
	for _, key in ipairs(BettaConfig.RarityOrder) do
		local info = BettaConfig.Rarities[key]
		totalWeight += (info and info.DropWeight) or 1
	end
	local roll = math.random() * totalWeight
	local acc = 0
	for _, key in ipairs(BettaConfig.RarityOrder) do
		local info = BettaConfig.Rarities[key]
		acc += (info and info.DropWeight) or 1
		if roll <= acc then
			return key
		end
	end
	return "Common"
end

local function EnsureBettaDNA(betta)
	local existing = betta and BettaGenes.Deserialize(betta.DNA)
	if existing then
		return existing
	end
	local speciesKey = (betta and betta.Species) or "Plakat"
	local spec = BettaConfig.Species[speciesKey]
	local breed = (spec and spec.ModelBreed) or BettaGenes.MapGameSpeciesToBreed(speciesKey)
	local preset = (spec and spec.DefaultPreset) or BettaGenes.DefaultPresetForSpecies(speciesKey)
	return BettaGenes.Founder(breed, preset)
end

function BettaManager.CleanTank(player: Player, bettaId: string?)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return false, "ไม่พบข้อมูลผู้เล่น"
	end

	local nowClk = os.clock()
	local lastClean = CleanCooldowns[player.UserId] or 0
	local cd = BettaConfig.Constants.CleanTankCooldown or 5
	if (nowClk - lastClean) < cd then
		return false, string.format("รออีก %d วินาที ก่อนเปลี่ยนน้ำอีกครั้ง", math.max(1, math.ceil(cd - (nowClk - lastClean))))
	end

	local targetId = (typeof(bettaId) == "string" and bettaId ~= "") and bettaId or profile.EquippedBettaId
	local betta = profile.Bettas[targetId]

	-- Smart kid-friendly fallback: if primary fish is already clean, find the dirtiest fish in the farm!
	if not betta or ((betta.Care and betta.Care.Cleanliness or 100) >= 95) then
		local dirtiest = betta
		local minClean = (betta and betta.Care and betta.Care.Cleanliness) or 101
		for _, candidate in pairs(profile.Bettas) do
			local cVal = (candidate.Care and candidate.Care.Cleanliness) or 95
			if cVal < minClean then
				minClean = cVal
				dirtiest = candidate
			end
		end
		betta = dirtiest
	end

	if not betta then
		return false, "ไม่พบปลากัดที่เลือก"
	end

	local now = os.time()
	CleanCooldowns[player.UserId] = nowClk
	betta.Care.Cleanliness = 100
	betta.Care.Mood = math.clamp((betta.Care.Mood or 80) + 12, 0, 100)
	betta.Care.LastUpdated = now

	-- Also lightly refresh other farm tanks so murky tanks clear up nicely
	for _, other in pairs(profile.Bettas) do
		if other ~= betta and other.Care then
			other.Care.Cleanliness = math.clamp((other.Care.Cleanliness or 90) + 25, 0, 100)
		end
	end

	BettaManager.TrackQuestEvent(profile, "Clean", 1)
	local leveledUp, newLevel = BettaManager.AddExp(betta, BettaConfig.Constants.CleanTankRewardExp or 15, profile)
	DataManager.SyncClient(player)

	local msg = string.format("เปลี่ยนน้ำให้ %s สะอาดใส 100%%! (+%d EXP)", betta.Name, BettaConfig.Constants.CleanTankRewardExp or 15)
	if leveledUp then
		msg = msg .. string.format(" | อัปเลเวล %d!", newLevel)
	end
	return true, msg
end

function BettaManager.TrainBetta(player: Player, bettaId: string?, mode: string?, scoreTier: string?)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return false, "ไม่พบข้อมูลผู้เล่น"
	end

	local validModes = { Mirror = true, Current = true, Shield = true, NetCatch = true, MemoryPearl = true }
	if typeof(mode) ~= "string" or not validModes[mode] then
		return false, "Invalid training mode"
	end
	local now = os.time()
	local nowClk = os.clock()
	local tier = (scoreTier == "Perfect" or scoreTier == "Great") and scoreTier or "Good"
	local targetId = (typeof(bettaId) == "string" and bettaId ~= "") and bettaId or profile.EquippedBettaId
	local betta = profile.Bettas[targetId]

	-- If selected fish is busy in Arena or Breeding, pick an available fish so completed minigame rewards are never lost
	if not betta or DataManager.GetBettaLocation(profile, betta.Id) == "Arena" or DataManager.GetBettaLocation(profile, betta.Id) == "Breeding" then
		for _, candidate in pairs(profile.Bettas) do
			local cLoc = DataManager.GetBettaLocation(profile, candidate.Id)
			if cLoc ~= "Arena" and cLoc ~= "Breeding" then
				if not betta or DataManager.GetBettaLocation(profile, betta.Id) == "Arena" or DataManager.GetBettaLocation(profile, betta.Id) == "Breeding" or (candidate.Level > betta.Level) then
					betta = candidate
				end
			end
		end
	end

	if mode == "NetCatch" or mode == "MemoryPearl" then
		local lastArcade = ArcadeCooldowns[player.UserId] or 0
		local acd = BettaConfig.Constants.ArcadeMinigameCooldown or 3
		if (nowClk - lastArcade) < acd then
			return false, string.format("รออีก %d วินาที ก่อนรับรางวัลมินิเกมถัดไป", math.max(1, math.ceil(acd - (nowClk - lastArcade))))
		end
		ArcadeCooldowns[player.UserId] = nowClk

		local pmLv = BettaConfig.GetSkillLevel(profile.SkillTree, "PondMaster")
		local pmCfg = BettaConfig.SkillTree and BettaConfig.SkillTree.PondMaster
		local pondMult = 1.0 + ((pmLv > 0 and pmCfg and pmCfg.BonusValues and pmCfg.BonusValues[pmLv]) or 0)
		if mode == "NetCatch" then
			local coinGain = math.round(((tier == "Perfect") and 240 or ((tier == "Great") and 150 or 90)) * pondMult)
			local pointGain = math.round(((tier == "Perfect") and 50 or ((tier == "Great") and 30 or 15)) * pondMult)
			local expGain = (tier == "Perfect") and 60 or ((tier == "Great") and 40 or 25)
			profile.Coins += coinGain
			profile.Points += pointGain
			profile.Items = profile.Items or {}
			local bonusTxt = ""
			if tier == "Perfect" then
				profile.Items.Bloodworm = (profile.Items.Bloodworm or 0) + 2
				bonusTxt = ", ไรแดง +2"
			end
			BettaManager.TrackQuestEvent(profile, "Train", 1)
			local leveledUp, newLevel = false, 1
			if betta then
				leveledUp, newLevel = BettaManager.AddExp(betta, expGain, profile)
			end
			DataManager.SyncClient(player)
			local tierThai = (tier == "Perfect") and "ยอดเยี่ยม!" or ((tier == "Great") and "เก่งมาก!" or "สำเร็จ!")
			local msg = string.format("ช้อนปลากัดทุ่งนา [%s] +%d เหรียญ, +%d แต้ม, +%d EXP%s", tierThai, coinGain, pointGain, expGain, bonusTxt)
			if leveledUp and betta then
				msg = msg .. string.format(" | %s เลเวลอัป Lv.%d!", betta.Name, newLevel)
			end
			return true, msg
		else
			local coinGain = math.round(((tier == "Perfect") and 260 or ((tier == "Great") and 170 or 100)) * pondMult)
			local pointGain = math.round(((tier == "Perfect") and 60 or ((tier == "Great") and 35 or 20)) * pondMult)
			local expGain = (tier == "Perfect") and 65 or ((tier == "Great") and 45 or 30)
			profile.Coins += coinGain
			profile.Points += pointGain
			local statMsg = ""
			local leveledUp, newLevel = false, 1
			if betta then
				if tier == "Perfect" then
					betta.Stats.HP += 12
					betta.Stats.ATK += 2
					betta.Stats.DEF += 2
					betta.Stats.SPD += 1
					statMsg = "HP+12 ATK+2 DEF+2 SPD+1"
				elseif tier == "Great" then
					betta.Stats.HP += 8
					betta.Stats.ATK += 1
					betta.Stats.DEF += 1
					statMsg = "HP+8 ATK+1 DEF+1"
				else
					betta.Stats.HP += 6
					statMsg = "HP+6"
				end
				leveledUp, newLevel = BettaManager.AddExp(betta, expGain, profile)
			end
			BettaManager.TrackQuestEvent(profile, "Train", 1)
			DataManager.SyncClient(player)
			local tierThai = (tier == "Perfect") and "ยอดเยี่ยม!" or ((tier == "Great") and "เก่งมาก!" or "สำเร็จ!")
			local msg = string.format("จับคู่ปลากัดสายพันธุ์ [%s] +%d เหรียญ, +%d แต้ม, +%d EXP (%s)", tierThai, coinGain, pointGain, expGain, statMsg)
			if leveledUp and betta then
				msg = msg .. string.format(" | %s เลเวลอัป Lv.%d!", betta.Name, newLevel)
			end
			return true, msg
		end
	end

	local lastTrain = TrainCooldowns[player.UserId] or 0
	local cd = BettaConfig.Constants.TrainCooldown or 6
	if (nowClk - lastTrain) < cd then
		return false, string.format("ปลากัดกำลังพักเหนื่อย รออีก %d วินาที", math.max(1, math.ceil(cd - (nowClk - lastTrain))))
	end

	if not betta then
		return false, "ไม่พบปลากัดที่เลือก"
	end

	local loc = DataManager.GetBettaLocation(profile, betta.Id)
	if loc == "Arena" or loc == "Breeding" then
		return false, "ปลากัดทุกตัวกำลังแข่งหรือผสมพันธุ์อยู่ กรุณารอสักครู่"
	end

	local resolvedMode = (mode == "Current" or mode == "Shield") and mode or "Mirror"
	local expGain = (tier == "Perfect") and 55 or ((tier == "Great") and 35 or 20)
	local moodGain = (tier == "Perfect") and 12 or ((tier == "Great") and 9 or 6)

	TrainCooldowns[player.UserId] = nowClk
	local wasHungry = (betta.Care.Hunger or 80) < 20
	betta.Care.Hunger = math.max(0, (betta.Care.Hunger or 80) - 7)
	betta.Care.Mood = math.clamp((betta.Care.Mood or 80) + moodGain, 0, 100)
	betta.Care.LastUpdated = now

	local tpLv = BettaConfig.GetSkillLevel(profile.SkillTree, "TrainerPro")
	local tpCfg = BettaConfig.SkillTree and BettaConfig.SkillTree.TrainerPro
	local proExtra = (tpLv > 0 and tpCfg and tpCfg.BonusValues and tpCfg.BonusValues[tpLv]) or 0
	local bonusLabel
	local modeName
	if resolvedMode == "Current" then
		modeName = "ว่ายทวนกระแสน้ำ"
		local spdAdd = ((tier == "Perfect") and 3 or ((tier == "Great") and 2 or 1)) + proExtra
		local hpAdd = (tier == "Perfect") and 12 or ((tier == "Great") and 8 or 4)
		betta.Stats.SPD = (betta.Stats.SPD or 10) + spdAdd
		betta.Stats.HP = (betta.Stats.HP or 100) + hpAdd
		bonusLabel = string.format("เร็ว +%d, เลือด +%d", spdAdd, hpAdd)
	elseif resolvedMode == "Shield" then
		modeName = "พ่นฟองเกราะ"
		local defAdd = ((tier == "Perfect") and 3 or ((tier == "Great") and 2 or 1)) + proExtra
		local hpAdd = (tier == "Perfect") and 14 or ((tier == "Great") and 8 or 4)
		betta.Stats.DEF = (betta.Stats.DEF or 10) + defAdd
		betta.Stats.HP = (betta.Stats.HP or 100) + hpAdd
		bonusLabel = string.format("เกราะ +%d, เลือด +%d", defAdd, hpAdd)
	else
		modeName = "พองครีบพุ่งกัด"
		local atkAdd = ((tier == "Perfect") and 3 or ((tier == "Great") and 2 or 1)) + proExtra
		betta.Stats.ATK = (betta.Stats.ATK or 15) + atkAdd
		if tier == "Perfect" then
			betta.Stats.CRIT = math.min(0.65, (betta.Stats.CRIT or 0.1) + 0.01)
			bonusLabel = string.format("พลังกัด +%d, คริ +1%%", atkAdd)
		else
			bonusLabel = string.format("พลังกัด +%d", atkAdd)
		end
	end

	BettaManager.TrackQuestEvent(profile, "Train", 1)
	local leveledUp, newLevel = BettaManager.AddExp(betta, expGain, profile)
	DataManager.SyncClient(player)

	local tierThai = (tier == "Perfect") and "ยอดเยี่ยม!" or ((tier == "Great") and "เก่งมาก!" or "ผ่าน!")
	local msg = string.format("ฝึก%s [%s] %s (%s, +%d EXP)", modeName, tierThai, betta.Name, bonusLabel, expGain)
	if leveledUp then
		msg = msg .. string.format(" | เลเวลอัป Lv.%d!", newLevel)
	elseif wasHungry then
		msg = msg .. " (ปลาเริ่มหิวแล้ว อย่าลืมป้อนอาหารนะ!)"
	end
	return true, msg
end

function BettaManager.RollGacha(player: Player, currencyType: string?)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return false, "ไม่พบข้อมูลผู้เล่น"
	end

	local maxCap = DataManager.GetMaxBettas(profile)
	if CountBettas(profile.Bettas) >= maxCap then
		return false, "คลังปลาเต็มแล้ว (สูงสุด " .. tostring(maxCap) .. " ตัว)"
	end

	local useCoins = (currencyType == "Coins")
	if useCoins then
		local cost = BettaConfig.Constants.GachaCostCoins or 300
		if profile.Coins < cost then
			return false, string.format("เหรียญไม่พอ! ต้องการ %d เหรียญ", cost)
		end
		profile.Coins -= cost
	else
		local cost = BettaConfig.Constants.GachaCostPoints or 100
		if profile.Points < cost then
			return false, string.format("แต้มสุ่มไม่พอ! ต้องการ %d แต้ม", cost)
		end
		profile.Points -= cost
	end

	local rarityKey = PickWeightedRarity()
	local speciesKey = BettaConfig.SpeciesOrder[math.random(1, #BettaConfig.SpeciesOrder)]
	if rarityKey == "Mythic" then
		speciesKey = "DragonScale"
	elseif rarityKey == "Legendary" and math.random() < 0.60 then
		speciesKey = (math.random() < 0.55) and "KoiGalaxy" or "DoubleTail"
	end

	local spec = BettaConfig.Species[speciesKey]
	local rarityInfo = BettaConfig.Rarities[rarityKey]
	local prefixList = { "มังกร", "ประกาย", "เพชร", "ดารา", "สยาม", "เจ้าสมุทร", "สายฟ้า" }
	local customName = prefixList[math.random(1, #prefixList)] .. " " .. (spec and spec.Name or speciesKey)
	local randomPreset = BettaGenes.PresetOrder[math.random(1, #BettaGenes.PresetOrder)]
	local newBetta = DataManager.CreateNewBetta(speciesKey, customName, nil, 1, rarityKey, nil, nil, randomPreset)

	profile.Bettas[newBetta.Id] = newBetta
	profile.EquippedBettaId = newBetta.Id
	profile.DiscoveredSpecies = profile.DiscoveredSpecies or {}
	profile.DiscoveredSpecies[speciesKey] = true
	BettaManager.TrackQuestEvent(profile, "Gacha", 1)
	DataManager.SyncClient(player)

	local msg = string.format("สุ่มได้ [%s] %s!", rarityInfo and rarityInfo.ThaiName or rarityKey, newBetta.Name)
	return true, msg, newBetta
end

function BettaManager.StartBreeding(player: Player, parent1Id: string, parent2Id: string)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return false, "ไม่พบข้อมูลผู้เล่น"
	end

	if profile.Breeding and profile.Breeding.Status ~= "Idle" then
		return false, "ตู้เพาะพันธุ์กำลังใช้งานอยู่ กรุณารับลูกปลาหรือยกเลิกก่อน"
	end

	if typeof(parent1Id) ~= "string" or typeof(parent2Id) ~= "string" or parent1Id == parent2Id then
		return false, "กรุณาเลือกพ่อพันธุ์และแม่พันธุ์ 2 ตัวที่ต่างกัน"
	end

	local p1 = profile.Bettas[parent1Id]
	local p2 = profile.Bettas[parent2Id]
	if not p1 or not p2 then
		return false, "ไม่พบปลากัดพ่อ-แม่พันธุ์ที่เลือก"
	end

	if DataManager.GetBettaLocation(profile, parent1Id) == "Arena" or DataManager.GetBettaLocation(profile, parent2Id) == "Arena" then
		return false, "ไม่สามารถนำปลาที่กำลังต่อสู้ในสนามมาผสมพันธุ์ได้"
	end

	local maxCap = DataManager.GetMaxBettas(profile)
	if CountBettas(profile.Bettas) >= maxCap then
		return false, "คลังปลาเต็มแล้ว (สูงสุด " .. tostring(maxCap) .. " ตัว)"
	end

	local breedCost = BettaConfig.Constants.BreedingCostCoins or 150
	if profile.Coins < breedCost then
		return false, string.format("เหรียญไม่พอค่าเพาะพันธุ์! ต้องการ %d เหรียญ", breedCost)
	end
	profile.Coins -= breedCost

	if profile.CarriedBettaId == parent1Id or profile.CarriedBettaId == parent2Id then
		profile.CarriedBettaId = nil
	end

	local now = os.time()
	local baseDur = BettaConfig.Constants.BreedingDurationSeconds or 15
	local dur = (profile.FarmUpgrades and profile.FarmUpgrades.HasHeater) and 8 or baseDur
	profile.Breeding = {
		Status = "Breeding",
		Parent1Id = parent1Id,
		Parent2Id = parent2Id,
		StartedAt = now,
		HatchAt = now + dur,
	}
	DataManager.SyncClient(player)

	return true, string.format("นำ %s และ %s เข้าตู้เพาะพันธุ์แล้ว! รอฟักไข่ %d วินาที", p1.Name, p2.Name, dur)
end

function BettaManager.CollectBreeding(player: Player)
	local profile = DataManager.GetProfile(player)
	if not profile or not profile.Breeding or profile.Breeding.Status == "Idle" then
		return false, "ไม่มีคู่ปลาอยู่ในตู้เพาะพันธุ์"
	end

	local now = os.time()
	if now < (profile.Breeding.HatchAt or 0) then
		return false, string.format("ไข่กำลังฟัก! รออีก %d วินาที", (profile.Breeding.HatchAt or now) - now)
	end

	local p1 = profile.Bettas[profile.Breeding.Parent1Id]
	local p2 = profile.Bettas[profile.Breeding.Parent2Id]
	if not p1 or not p2 then
		profile.Breeding = { Status = "Idle", Parent1Id = nil, Parent2Id = nil, StartedAt = 0, HatchAt = 0 }
		DataManager.SyncClient(player)
		return false, "ไม่พบข้อมูลพ่อ-แม่พันธุ์ รีเซ็ตตู้เพาะพันธุ์แล้ว"
	end

	local maxCap = DataManager.GetMaxBettas(profile)
	if CountBettas(profile.Bettas) >= maxCap then
		return false, "คลังปลาเต็มแล้ว กรุณาขายปลาบางตัวหรืออัปเกรดฟาร์มก่อนรับลูกปลา"
	end

	-- Server-authoritative two-allele genetic inheritance (Morph, Body, Fin, Accent, Pattern)
	local parent1DNA = EnsureBettaDNA(p1)
	local parent2DNA = EnsureBettaDNA(p2)
	local childDNA = BettaService.BreedDNA(parent1DNA, parent2DNA)
	local childExpressed = BettaGenes.Express(childDNA)
	local childColor = BettaGenes.Color3ToRGBTable(childExpressed.Body)

	local gbLv = BettaConfig.GetSkillLevel(profile.SkillTree, "GrandBreeder")
	local gbCfg = BettaConfig.SkillTree and BettaConfig.SkillTree.GrandBreeder
	local hasGrandBreeder = (gbLv > 0)

	local childSpecies = BettaGenes.MapBreedToGameSpecies(childExpressed.Breed)
	if not BettaConfig.Species[childSpecies] then
		childSpecies = (math.random() < 0.5) and p1.Species or p2.Species
	end
	if p1.Species ~= p2.Species and math.random() < (0.15 + gbLv * 0.08) then
		local rarePool = { "DoubleTail", "DumboEar", "KoiGalaxy", "DragonScale" }
		childSpecies = rarePool[math.random(1, #rarePool)]
		childDNA.Morph[1] = BettaGenes.MapGameSpeciesToBreed(childSpecies)
	end

	local rIndex1 = table.find(BettaConfig.RarityOrder, p1.Rarity or "Common") or 1
	local rIndex2 = table.find(BettaConfig.RarityOrder, p2.Rarity or "Common") or 1
	local maxIdx = math.max(rIndex1, rIndex2)
	local childRarityIdx = math.max(1, math.floor((rIndex1 + rIndex2) / 2))
	if math.random() < (hasGrandBreeder and (0.55 + gbLv * 0.10) or 0.45) then
		childRarityIdx = maxIdx
	end
	if math.random() < (hasGrandBreeder and (0.24 + gbLv * 0.08) or 0.18) then
		childRarityIdx = math.min(#BettaConfig.RarityOrder, maxIdx + 1)
	end
	local childRarity = BettaConfig.RarityOrder[childRarityIdx] or "Common"
	local rarityInfo = BettaConfig.Rarities[childRarity]
	local childPassive = (math.random() < 0.5) and (p1.Passive or "IronScales") or (p2.Passive or "IronScales")

	local childName = "ลูกผสม-" .. SafeUtf8Sub(p1.Name, 5) .. "x" .. SafeUtf8Sub(p2.Name, 5)
	local child = DataManager.CreateNewBetta(childSpecies, childName, childColor, 1, childRarity, childPassive, childDNA)

	local breedStatMult = 1.0 + ((gbLv > 0 and gbCfg and gbCfg.BonusValues and gbCfg.BonusValues[gbLv]) or 0)
	local heaterHp = (profile.FarmUpgrades and profile.FarmUpgrades.HasHeater) and 8 or 0
	local heaterAtk = (profile.FarmUpgrades and profile.FarmUpgrades.HasHeater) and 2 or 0
	child.Stats.HP = math.round((math.max(child.Stats.HP, math.round((p1.Stats.HP + p2.Stats.HP) * 0.42 + child.Stats.HP * 0.25)) + heaterHp) * breedStatMult)
	child.Stats.ATK = math.round((math.max(child.Stats.ATK, math.round((p1.Stats.ATK + p2.Stats.ATK) * 0.42 + child.Stats.ATK * 0.25)) + heaterAtk) * breedStatMult)
	child.Stats.DEF = math.round(math.max(child.Stats.DEF, math.round((p1.Stats.DEF + p2.Stats.DEF) * 0.42 + child.Stats.DEF * 0.25)) * breedStatMult)
	child.Stats.SPD = math.round(math.max(child.Stats.SPD, math.round((p1.Stats.SPD + p2.Stats.SPD) * 0.45 + child.Stats.SPD * 0.15)) * breedStatMult)

	local s1 = (p1.Skills and p1.Skills[math.random(1, #p1.Skills)]) or child.Skills[1]
	local s2 = (p2.Skills and p2.Skills[math.random(1, #p2.Skills)]) or child.Skills[2]
	if s1 == s2 then
		for _, k in ipairs({ "TailWhip", "Flare", "BubbleShield", "Bite" }) do
			if k ~= s1 then
				s2 = k
				break
			end
		end
	end
	child.Skills = { s1, s2 }

	profile.Breeding = { Status = "Idle", Parent1Id = nil, Parent2Id = nil, StartedAt = 0, HatchAt = 0 }
	profile.Bettas[child.Id] = child
	profile.EquippedBettaId = child.Id
	profile.DiscoveredSpecies = profile.DiscoveredSpecies or {}
	profile.DiscoveredSpecies[child.Species] = true
	BettaManager.TrackQuestEvent(profile, "Breed", 1)
	DataManager.SyncClient(player)

	local msg = string.format("ฟักไข่สำเร็จ! ได้ลูกปลา [%s] %s และส่งพ่อ-แม่กลับลงโหลฟาร์มแล้ว", rarityInfo and rarityInfo.Name or childRarity, child.Name)
	return true, msg, child
end

function BettaManager.CancelBreeding(player: Player)
	local profile = DataManager.GetProfile(player)
	if not profile or not profile.Breeding or profile.Breeding.Status == "Idle" then
		return false, "ตู้เพาะพันธุ์ว่างอยู่แล้ว"
	end
	profile.Breeding = { Status = "Idle", Parent1Id = nil, Parent2Id = nil, StartedAt = 0, HatchAt = 0 }
	DataManager.SyncClient(player)
	return true, "นำพ่อพันธุ์-แม่พันธุ์กลับเข้าโหลฟาร์มแล้ว"
end

function BettaManager.BuyFarmUpgrade(player: Player, upgradeKey: string)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return false, "ไม่พบข้อมูลผู้เล่น"
	end

	profile.FarmUpgrades = profile.FarmUpgrades or { TankLevel = 1, HasFilter = false, HasPlants = false, HasAutoFeeder = false, HasHeater = false, Theme = "Teak" }
	local u = profile.FarmUpgrades

	if string.sub(upgradeKey, 1, 6) == "Theme_" then
		local themeKey = string.sub(upgradeKey, 7)
		local themeCfg = BettaConfig.FarmThemes and BettaConfig.FarmThemes[themeKey]
		if not themeCfg then
			return false, "ไม่พบธีมฟาร์มที่เลือก"
		end
		if u.Theme == themeKey then
			return false, "คุณกำลังใช้ธีมนี้อยู่แล้ว"
		end
		if profile.Coins < themeCfg.Price then
			return false, string.format("เหรียญไม่พอ! ต้องการ %d เหรียญ", themeCfg.Price)
		end
		profile.Coins -= themeCfg.Price
		u.Theme = themeKey
		DataManager.SyncClient(player)
		return true, "เปลี่ยนธีมฟาร์มเป็น " .. themeCfg.Name .. " สำเร็จ!"
	end

	local upg = BettaConfig.FarmUpgrades and BettaConfig.FarmUpgrades[upgradeKey]
	if not upg then
		return false, "ไม่พบรายการอัปเกรดฟาร์ม"
	end

	if upgradeKey == "TankLevel2" then
		if u.TankLevel >= 2 then
			return false, "คุณอัปเกรดฟาร์มระดับ 2 แล้ว"
		end
		if profile.Coins < upg.Price then
			return false, string.format("เหรียญไม่พอ! ต้องการ %d เหรียญ", upg.Price)
		end
		profile.Coins -= upg.Price
		u.TankLevel = 2
	elseif upgradeKey == "TankLevel3" then
		if u.TankLevel < 2 then
			return false, "กรุณาอัปเกรดฟาร์มระดับ 2 ก่อน"
		end
		if u.TankLevel >= 3 then
			return false, "ฟาร์มของคุณอยู่ระดับสูงสุดแล้ว (Lv.3)"
		end
		if profile.Coins < upg.Price then
			return false, string.format("เหรียญไม่พอ! ต้องการ %d เหรียญ", upg.Price)
		end
		profile.Coins -= upg.Price
		u.TankLevel = 3
	elseif upgradeKey == "WaterFilter" then
		if u.HasFilter then
			return false, "ฟาร์มมีเครื่องกรองน้ำอยู่แล้ว"
		end
		if profile.Coins < upg.Price then
			return false, string.format("เหรียญไม่พอ! ต้องการ %d เหรียญ", upg.Price)
		end
		profile.Coins -= upg.Price
		u.HasFilter = true
	elseif upgradeKey == "AquaticPlants" then
		if u.HasPlants then
			return false, "ฟาร์มมีชุดไม้น้ำอยู่แล้ว"
		end
		if profile.Coins < upg.Price then
			return false, string.format("เหรียญไม่พอ! ต้องการ %d เหรียญ", upg.Price)
		end
		profile.Coins -= upg.Price
		u.HasPlants = true
	elseif upgradeKey == "AutoFeeder" then
		if u.HasAutoFeeder then
			return false, "ฟาร์มมีเครื่องให้อาหารอัตโนมัติอยู่แล้ว"
		end
		if profile.Coins < upg.Price then
			return false, string.format("เหรียญไม่พอ! ต้องการ %d เหรียญ", upg.Price)
		end
		profile.Coins -= upg.Price
		u.HasAutoFeeder = true
	elseif upgradeKey == "HeaterLamp" then
		if u.HasHeater then
			return false, "ฟาร์มมีโคมไฟอุ่นน้ำอยู่แล้ว"
		end
		if profile.Coins < upg.Price then
			return false, string.format("เหรียญไม่พอ! ต้องการ %d เหรียญ", upg.Price)
		end
		profile.Coins -= upg.Price
		u.HasHeater = true
	end

	DataManager.SyncClient(player)
	return true, "อัปเกรดฟาร์ม: " .. upg.Name .. " สำเร็จ!"
end

function BettaManager.ClaimQuest(player: Player, questKey: string)
	local profile = DataManager.GetProfile(player)
	if not profile or not profile.Quests then
		return false, "ไม่พบข้อมูลผู้เล่น"
	end
	DataManager.RefreshDailyQuests(profile)
	local qCfg = BettaConfig.Quests and BettaConfig.Quests[questKey]
	local qState = profile.Quests[questKey]
	if not qCfg or not qState or not table.find(profile.DailyQuests.Active, questKey) then
		return false, "ไม่พบภารกิจที่เลือก (ภารกิจนี้ไม่ได้อยู่ในรายการของวันนี้)"
	end
	if qState.Claimed then
		return false, "รับรางวัลภารกิจนี้ไปแล้ว พรุ่งนี้มีภารกิจใหม่!"
	end
	if (qState.Progress or 0) < qCfg.Target then
		return false, string.format("ภารกิจยังไม่ครบ (%d/%d)", qState.Progress or 0, qCfg.Target)
	end

	qState.Claimed = true
	profile.Coins += qCfg.RewardCoins
	profile.Points += qCfg.RewardPoints
	DataManager.SyncClient(player)
	return true, string.format("รับรางวัลภารกิจ '%s' สำเร็จ! (+%d เหรียญ, +%d แต้ม)", qCfg.Title, qCfg.RewardCoins, qCfg.RewardPoints)
end

function BettaManager.ClaimDailyQuestBonus(player: Player)
	local profile = DataManager.GetProfile(player)
	if not profile or not profile.Quests then
		return false, "ไม่พบข้อมูลผู้เล่น"
	end
	DataManager.RefreshDailyQuests(profile)
	local dq = profile.DailyQuests
	if #dq.Active ~= BettaConfig.DailyQuest.Count then
		return false, "ไม่สามารถตรวจสอบรายการภารกิจวันนี้ได้ กรุณาลองใหม่อีกครั้ง"
	end
	if dq.BonusClaimed then
		return false, "รับโบนัสภารกิจประจำวันไปแล้ว กลับมาใหม่พรุ่งนี้!"
	end
	local claimed = 0
	for _, qKey in ipairs(dq.Active) do
		local qState = profile.Quests[qKey]
		if qState and qState.Claimed then
			claimed += 1
		end
	end
	if claimed ~= BettaConfig.DailyQuest.Count then
		return false, string.format("ต้องรับรางวัลภารกิจให้ครบก่อน (%d/%d)", claimed, #dq.Active)
	end

	local cfg = BettaConfig.DailyQuest
	local newStreak = (dq.Streak or 0) + 1
	local streakDays = math.min(newStreak, cfg.MaxStreakBonusDays)
	local coins = cfg.BonusCoins + (streakDays - 1) * cfg.StreakBonusCoins
	local points = cfg.BonusPoints
	dq.BonusClaimed = true
	dq.Streak = newStreak
	dq.LastBonusDay = BettaConfig.GetDayIndex()
	profile.Coins += coins
	profile.Points += points
	DataManager.SyncClient(player)
	return true, string.format("รับโบนัสภารกิจประจำวัน! ทำครบต่อเนื่อง %d วัน (+%d เหรียญ, +%d แต้ม)", newStreak, coins, points)
end

function BettaManager.SellBetta(player: Player, bettaId: string)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return false, "ไม่พบข้อมูลผู้เล่น"
	end
	if CountBettas(profile.Bettas) <= 1 then
		return false, "ไม่สามารถขายปลากัดตัวสุดท้ายได้ (ต้องมีปลาอย่างน้อย 1 ตัว)"
	end
	local betta = profile.Bettas[bettaId]
	if not betta then
		return false, "ไม่พบปลากัดที่เลือก"
	end
	local loc = DataManager.GetBettaLocation(profile, bettaId)
	if loc == "Arena" or loc == "Breeding" then
		return false, "ไม่สามารถขายปลาระหว่างประลองหรือผสมพันธุ์ได้"
	end

	local rarityInfo = BettaConfig.Rarities[betta.Rarity or "Common"]
	local mult = (rarityInfo and rarityInfo.StatMult) or 1.0
	local sellPrice = math.round((80 + (betta.Level or 1) * 35) * mult)

	profile.Bettas[bettaId] = nil
	if profile.CarriedBettaId == bettaId then
		profile.CarriedBettaId = nil
	end
	if profile.EquippedBettaId == bettaId then
		local firstId = next(profile.Bettas)
		profile.EquippedBettaId = firstId
	end
	profile.Coins += sellPrice
	DataManager.SyncClient(player)
	return true, string.format("ขาย %s สำเร็จ! ได้รับ +%d เหรียญ", betta.Name, sellPrice)
end

function BettaManager.GiftBetta(sender: Player, targetUserId: number, bettaId: string)
	local senderProfile = DataManager.GetProfile(sender)
	if not senderProfile then
		return false, "ไม่พบข้อมูลผู้ส่ง"
	end
	if targetUserId == sender.UserId then
		return false, "ไม่สามารถส่งปลาให้ตัวเองได้"
	end
	local targetPlayer = Players:GetPlayerByUserId(targetUserId)
	if not targetPlayer then
		return false, "ไม่พบผู้เล่นปลายทางในเซิร์ฟเวอร์"
	end
	local targetProfile = DataManager.GetProfile(targetPlayer)
	if not targetProfile then
		return false, "ผู้รับยังโหลดข้อมูลไม่เสร็จ"
	end
	if CountBettas(senderProfile.Bettas) <= 1 then
		return false, "ไม่สามารถส่งปลากัดตัวสุดท้ายได้"
	end
	local betta = senderProfile.Bettas[bettaId]
	if not betta then
		return false, "ไม่พบปลากัดที่ต้องการส่ง"
	end
	local loc = DataManager.GetBettaLocation(senderProfile, bettaId)
	if loc == "Arena" or loc == "Breeding" then
		return false, "ไม่สามารถส่งปลาระหว่างประลองหรือผสมพันธุ์ได้"
	end
	local targetCap = DataManager.GetMaxBettas(targetProfile)
	if CountBettas(targetProfile.Bettas) >= targetCap then
		return false, "คลังปลาของ " .. targetPlayer.DisplayName .. " เต็มแล้ว"
	end

	senderProfile.Bettas[bettaId] = nil
	if senderProfile.CarriedBettaId == bettaId then
		senderProfile.CarriedBettaId = nil
	end
	if senderProfile.EquippedBettaId == bettaId then
		senderProfile.EquippedBettaId = next(senderProfile.Bettas)
	end

	targetProfile.Bettas[bettaId] = betta
	targetProfile.DiscoveredSpecies = targetProfile.DiscoveredSpecies or {}
	if betta.Species then
		targetProfile.DiscoveredSpecies[betta.Species] = true
	end
	DataManager.SyncClient(sender)
	DataManager.SyncClient(targetPlayer)
	return true, string.format("ส่งปลากัด %s ให้ %s สำเร็จ!", betta.Name, targetPlayer.DisplayName), targetPlayer
end

function BettaManager.GrantTestResources(player: Player)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return false, "ไม่พบข้อมูลผู้เล่น"
	end

	profile.Coins += 10000
	profile.Points += 500
	profile.Items = profile.Items or {}
	for key, minQty in pairs(BettaConfig.StarterItems) do
		profile.Items[key] = math.max(profile.Items[key] or 0, minQty)
	end

	DataManager.SyncClient(player)
	return true, "รับเงินทดสอบ +10,000 เหรียญ, +500 แต้ม และเติมอาหาร/อุปกรณ์ครบชุดแล้ว!"
end

function BettaManager.StartCareLoop(PlayersService: Players, onCareUpdated)
	task.spawn(function()
		while true do
			task.wait(BettaConfig.Constants.CareTickSeconds)
			local now = os.time()
			for _, player in ipairs(PlayersService:GetPlayers()) do
				local profile = DataManager.GetProfile(player)
				if profile then
					local hasFilter = profile.FarmUpgrades and profile.FarmUpgrades.HasFilter
					local hasAutoFeeder = profile.FarmUpgrades and profile.FarmUpgrades.HasAutoFeeder
					local cleanStep = hasFilter and 0 or 1
					local hungerStep = hasAutoFeeder and 1 or 2
					for _, betta in pairs(profile.Bettas) do
						betta.Care.Hunger = math.max(0, (betta.Care.Hunger or 90) - hungerStep)
						if hasAutoFeeder then
							betta.Care.Mood = math.clamp((betta.Care.Mood or 90) + 5, 0, 100)
						end
						if cleanStep > 0 then
							betta.Care.Cleanliness = math.max(0, (betta.Care.Cleanliness or 95) - cleanStep)
						end
						if betta.Care.Hunger < 30 then
							betta.Care.Mood = math.max(0, (betta.Care.Mood or 90) - 3)
						elseif (betta.Care.Cleanliness or 95) < 35 then
							betta.Care.Mood = math.max(0, (betta.Care.Mood or 90) - 2)
						end
						betta.Care.LastUpdated = now
					end
					DataManager.SyncClient(player)
					if onCareUpdated then
						onCareUpdated(player, profile)
					end
				end
			end
		end
	end)
end

function BettaManager.StartBreedingTickLoop(PlayersService: Players, onReadyFn)
	task.spawn(function()
		while true do
			task.wait(1)
			local now = os.time()
			for _, player in ipairs(PlayersService:GetPlayers()) do
				local profile = DataManager.GetProfile(player)
				if profile and profile.Breeding and profile.Breeding.Status == "Breeding" then
					if now >= (profile.Breeding.HatchAt or 0) then
						profile.Breeding.Status = "Ready"
						DataManager.SyncClient(player)
						if onReadyFn then
							onReadyFn(player, profile)
						end
					end
				end
			end
		end
	end)
end

function BettaManager.SpinLuckyWheel(player: Player)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return false, "ไม่พบข้อมูลผู้เล่น"
	end

	local uid = player.UserId
	local nowClock = os.clock()
	if (nowClock - (WheelSpinTimes[uid] or 0)) < 2.5 then
		return false, "วงล้อกำลังหมุนอยู่ กรุณารอสักครู่"
	end

	local nowSec = os.time()
	local freeAt = WheelFreeAt[uid] or 0
	local wasFree = (nowSec >= freeAt)
	local cost = BettaConfig.Constants.LuckyWheelCostCoins or 100
	if not wasFree then
		if profile.Coins < cost then
			return false, string.format("เหรียญไม่พอหมุนวงล้อ! ต้องการ %d เหรียญ (หรือรอหมุนฟรีอีก %d วิ)", cost, freeAt - nowSec)
		end
		profile.Coins -= cost
	else
		WheelFreeAt[uid] = nowSec + (BettaConfig.Constants.LuckyWheelFreeCooldown or 20)
	end
	WheelSpinTimes[uid] = nowClock

	local prizes = BettaConfig.LuckyWheelPrizes or {}
	local totalW = 0
	for _, p in ipairs(prizes) do
		totalW += (p.Weight or 1)
	end
	local roll = math.random() * math.max(1, totalW)
	local acc = 0
	local chosenIdx = 1
	for i, p in ipairs(prizes) do
		acc += (p.Weight or 1)
		if roll <= acc then
			chosenIdx = i
			break
		end
	end

	local prize = prizes[chosenIdx] or { Label = "+500 เหรียญ", Coins = 500 }
	if prize.Coins then
		profile.Coins += prize.Coins
	end
	if prize.Points then
		profile.Points += prize.Points
	end
	if prize.ItemKey and prize.ItemQty then
		profile.Items = profile.Items or {}
		profile.Items[prize.ItemKey] = (profile.Items[prize.ItemKey] or 0) + prize.ItemQty
	end
	if prize.Exp then
		local equipped = profile.Bettas and profile.Bettas[profile.EquippedBettaId]
		if equipped then
			BettaManager.AddExp(equipped, prize.Exp, profile)
		end
	end

	BettaManager.TrackQuestEvent(profile, "Wheel", 1)
	DataManager.SyncClient(player)
	local prefix = wasFree and "[หมุนฟรี] " or string.format("(-%d เหรียญ) ", cost)
	local msg = prefix .. "วงล้อนำโชคออก: " .. prize.Label .. "!"
	return true, msg, {
		PrizeIndex = chosenIdx,
		Label = prize.Label,
		RewardMsg = msg,
		WasFree = wasFree,
		NextFreeAt = WheelFreeAt[uid] or 0,
	}
end

function BettaManager.BuyOrEquipTrail(player: Player, trailKey: string)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return false, "ไม่พบข้อมูลผู้เล่น"
	end
	profile.OwnedTrails = profile.OwnedTrails or {}

	if trailKey == "" or trailKey == "None" then
		profile.EquippedTrail = ""
		DataManager.SyncClient(player)
		return true, "ถอดเส้นแสงออร่าเรียบร้อยแล้ว"
	end

	local trCfg = BettaConfig.Trails and BettaConfig.Trails[trailKey]
	if not trCfg then
		return false, "ไม่พบเส้นแสงที่เลือก"
	end

	if profile.OwnedTrails[trailKey] then
		if profile.EquippedTrail == trailKey then
			profile.EquippedTrail = ""
			DataManager.SyncClient(player)
			return true, "ถอด " .. trCfg.Name .. " แล้ว"
		else
			profile.EquippedTrail = trailKey
			DataManager.SyncClient(player)
			return true, string.format("สวมใส่ %s แล้ว! (วิ่งไวขึ้น +%d)", trCfg.Name, trCfg.SpeedBonus or 4)
		end
	end

	if profile.Coins < trCfg.Price then
		return false, string.format("เหรียญไม่พอ! ต้องการ %d เหรียญ", trCfg.Price)
	end

	profile.Coins -= trCfg.Price
	profile.OwnedTrails[trailKey] = true
	profile.EquippedTrail = trailKey
	DataManager.SyncClient(player)
	return true, string.format("ปลดล็อกและสวมใส่ %s สำเร็จ! (วิ่งไวขึ้น +%d)", trCfg.Name, trCfg.SpeedBonus or 4)
end

function BettaManager.UnlockSkillNode(player: Player, nodeKey: string)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return false, "ไม่พบข้อมูลผู้เล่น"
	end

	local nodeCfg = BettaConfig.SkillTree and BettaConfig.SkillTree[nodeKey]
	if not nodeCfg then
		return false, "ไม่พบสกิลที่ต้องการอัปเกรด"
	end

	profile.SkillTree = profile.SkillTree or {}
	local curLv = BettaConfig.GetSkillLevel(profile.SkillTree, nodeKey)
	local maxLv = nodeCfg.MaxLevel or 3
	if curLv >= maxLv then
		return false, string.format("สกิล '%s' อัปเกรดถึงระดับสูงสุดแล้ว (Lv.%d/%d)!", nodeCfg.Name, curLv, maxLv)
	end

	if nodeCfg.Requires and BettaConfig.GetSkillLevel(profile.SkillTree, nodeCfg.Requires) < 1 then
		local reqCfg = BettaConfig.SkillTree[nodeCfg.Requires]
		return false, string.format("ต้องปลดล็อก '%s' อย่างน้อย Lv.1 ก่อนนะ!", reqCfg and reqCfg.Name or nodeCfg.Requires)
	end

	if nodeCfg.RequiresAny then
		local hasAny = false
		for _, reqKey in ipairs(nodeCfg.RequiresAny) do
			if BettaConfig.GetSkillLevel(profile.SkillTree, reqKey) >= 1 then
				hasAny = true
				break
			end
		end
		if not hasAny then
			return false, "ต้องปลดล็อกสกิลขั้นก่อนหน้าอย่างน้อย 1 สายก่อนนะ!"
		end
	end

	local nextLv = curLv + 1
	local cost = (nodeCfg.Costs and nodeCfg.Costs[nextLv]) or nodeCfg.CostPoints or 100
	if (profile.Points or 0) < cost then
		return false, string.format("แต้มดาวไม่พอ! ต้องการ %d แต้มดาว (ขาดอีก %d แต้ม)", cost, cost - (profile.Points or 0))
	end

	profile.Points -= cost
	profile.SkillTree[nodeKey] = nextLv
	DataManager.SyncClient(player)
	local bonusTxt = (nodeCfg.BonusLabels and nodeCfg.BonusLabels[nextLv]) or nodeCfg.ShortDesc
	return true, string.format("อัปเกรด [%s] เป็น Lv.%d/%d สำเร็จ! (%s)", nodeCfg.Name, nextLv, maxLv, bonusTxt)
end

function BettaManager.ClaimDailyReward(player: Player)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return false, "ไม่พบข้อมูลผู้เล่น"
	end

	profile.DailyLogin = profile.DailyLogin or { CurrentDay = 1, NextClaimAt = 0, TotalClaimed = 0 }
	local dl = profile.DailyLogin
	local now = os.time()
	if now < (dl.NextClaimAt or 0) then
		local rem = (dl.NextClaimAt or now) - now
		local hrs = math.floor(rem / 3600)
		local mins = math.floor((rem % 3600) / 60)
		return false, string.format("รับรางวัลวันนี้ไปแล้ว! รับวันถัดไปได้ในอีก %d ชม. %d นาที", hrs, mins)
	end

	local dayIdx = math.clamp(dl.CurrentDay or 1, 1, 7)
	local rewardCfg = BettaConfig.DailyRewards and BettaConfig.DailyRewards[dayIdx]
	if not rewardCfg then
		return false, "ไม่พบตารางรางวัลรายวัน"
	end

	if rewardCfg.Coins then
		profile.Coins += rewardCfg.Coins
	end
	if rewardCfg.Points then
		profile.Points += rewardCfg.Points
	end
	if rewardCfg.ItemKey and rewardCfg.ItemQty then
		profile.Items = profile.Items or {}
		profile.Items[rewardCfg.ItemKey] = (profile.Items[rewardCfg.ItemKey] or 0) + rewardCfg.ItemQty
	end

	local hatchedRareBetta = nil
	if rewardCfg.RareEgg then
		local maxCap = DataManager.GetMaxBettas(profile)
		if CountBettas(profile.Bettas) < maxCap then
			local rarePool = { "Rare", "Epic", "Legendary", "Mythic" }
			local rRoll = math.random(1, 100)
			local chosenRarity = (rRoll <= 45) and rarePool[1] or ((rRoll <= 78) and rarePool[2] or ((rRoll <= 94) and rarePool[3] or rarePool[4]))
			local specPool = { "Crowntail", "DoubleTail", "KoiGalaxy", "DragonScale" }
			local chosenSpecies = specPool[math.random(1, #specPool)]
			local spec = BettaConfig.Species[chosenSpecies]
			hatchedRareBetta = DataManager.CreateNewBetta(chosenSpecies, "ของขวัญวันที่7 " .. (spec and spec.Name or chosenSpecies), nil, 1, chosenRarity)
			profile.Bettas[hatchedRareBetta.Id] = hatchedRareBetta
			profile.EquippedBettaId = hatchedRareBetta.Id
			profile.DiscoveredSpecies = profile.DiscoveredSpecies or {}
			profile.DiscoveredSpecies[chosenSpecies] = true
		else
			profile.Points += 350
		end
	end

	dl.TotalClaimed = (dl.TotalClaimed or 0) + 1
	dl.CurrentDay = (dayIdx % 7) + 1
	dl.NextClaimAt = now + 72000 -- 20 hours cooldown

	DataManager.SyncClient(player)
	local msg = string.format("เช็กชื่อ %s สำเร็จ! รับ %s (%s)", rewardCfg.Title, rewardCfg.RewardName, rewardCfg.AmountText)
	return true, msg, hatchedRareBetta
end

function BettaManager.ClaimIndexReward(player: Player, speciesKey: string)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return false, "ไม่พบข้อมูลผู้เล่น"
	end
	local spec = BettaConfig.Species and BettaConfig.Species[speciesKey]
	if not spec then
		return false, "ไม่พบสายพันธุ์ที่เลือก"
	end
	profile.DiscoveredSpecies = profile.DiscoveredSpecies or {}
	profile.ClaimedIndexRewards = profile.ClaimedIndexRewards or {}
	if not profile.DiscoveredSpecies[speciesKey] then
		return false, "คุณยังไม่เคยค้นพบสายพันธุ์นี้! ลองสุ่มไข่หรือเพาะพันธุ์ดูนะ"
	end
	if profile.ClaimedIndexRewards[speciesKey] then
		return false, "รับโบนัสสะสมของสายพันธุ์นี้ไปแล้ว"
	end

	local rewardPts = spec.IndexReward or 50
	profile.ClaimedIndexRewards[speciesKey] = true
	profile.Points += rewardPts
	DataManager.SyncClient(player)
	return true, string.format("รับโบนัสสมุดสายพันธุ์ [%s] สำเร็จ! +%d แต้มดาว", spec.Name, rewardPts)
end

function BettaManager.RedeemPromoCode(player: Player, rawCode: string)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return false, "ไม่พบข้อมูลผู้เล่น", "Error"
	end

	local cleaned = string.upper(string.gsub(rawCode or "", "%s+", ""))
	if cleaned == "" then
		return false, "กรุณาพิมพ์รหัสโค้ดของขวัญก่อนกดแลก", "Empty"
	end

	local cfg = BettaConfig.PromoCodes and BettaConfig.PromoCodes[cleaned]
	if not cfg then
		return false, string.format("โค้ด '%s' ไม่ถูกต้อง กรุณาตรวจสอบตัวสะกดแล้วลองใหม่", cleaned), "Invalid"
	end
	if cfg.Expired then
		return false, string.format("โค้ด '%s' หมดอายุแล้ว", cleaned), "Expired"
	end

	profile.RedeemedCodes = profile.RedeemedCodes or {}
	if profile.RedeemedCodes[cleaned] then
		return false, string.format("คุณเคยใช้โค้ด '%s' ไปแล้ว", cleaned), "Used"
	end

	profile.RedeemedCodes[cleaned] = true
	if cfg.Coins then
		profile.Coins += cfg.Coins
	end
	if cfg.Points then
		profile.Points += cfg.Points
	end
	if cfg.ItemKey and cfg.ItemQty then
		profile.Items = profile.Items or {}
		profile.Items[cfg.ItemKey] = (profile.Items[cfg.ItemKey] or 0) + cfg.ItemQty
	end

	DataManager.SyncClient(player)
	return true, string.format("แลกโค้ด '%s' สำเร็จ! ได้รับ %s", cleaned, cfg.RewardText or "ของขวัญพิเศษ"), "Success"
end

function BettaManager.SavePlayerSettings(player: Player, newSettings)
	local profile = DataManager.GetProfile(player)
	if not profile or typeof(newSettings) ~= "table" then
		return false
	end
	profile.Settings = profile.Settings or { SoundVolume = 80, LowFX = false, ShowHelper = true }
	if typeof(newSettings.SoundVolume) == "number" then
		profile.Settings.SoundVolume = math.clamp(math.floor(newSettings.SoundVolume), 0, 100)
	end
	if typeof(newSettings.LowFX) == "boolean" then
		profile.Settings.LowFX = newSettings.LowFX
	end
	if typeof(newSettings.ShowHelper) == "boolean" then
		profile.Settings.ShowHelper = newSettings.ShowHelper
	end
	DataManager.SyncClient(player)
	return true
end

function BettaManager.ClaimMayorGift(player: Player)
	local profile = DataManager.GetProfile(player)
	if not profile then
		return false, "ไม่พบข้อมูลผู้เล่น"
	end
	local now = os.time()
	local rem = 60 - (now - (profile.LastMayorGiftAt or 0))
	if rem > 0 then
		return false, string.format("ผู้ใหญ่บ้านกำลังจัดของขวัญชุดใหม่ รออีก %d วินาทีนะหลาน!", rem)
	end
	profile.LastMayorGiftAt = now
	profile.Coins += 350
	profile.Points += 30
	profile.Items = profile.Items or {}
	profile.Items.Bloodworm = (profile.Items.Bloodworm or 0) + 2
	DataManager.SyncClient(player)
	return true, "รับขวัญถุงจากผู้ใหญ่บ้าน! +350 เหรียญ, +30 แต้มดาว และไรแดงสด x2!"
end

function BettaManager.CleanupPlayer(player: Player)
	if player then
		CleanCooldowns[player.UserId] = nil
		TrainCooldowns[player.UserId] = nil
		ArcadeCooldowns[player.UserId] = nil
		WheelSpinTimes[player.UserId] = nil
		WheelFreeAt[player.UserId] = nil
	end
end

return BettaManager
