-- ReplicatedStorage/Shared/BettaConfig (ModuleScript)
-- Shared configuration for species, rarities, passives, active skills, foods, items, farm upgrades, themes, quests, and constants.

local BettaConfig = {}

BettaConfig.SpeciesOrder = { "Plakat", "Halfmoon", "Crowntail", "DumboEar", "Koi", "Giant", "DoubleTail", "KoiGalaxy", "DragonScale" }

BettaConfig.RarityOrder = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }

BettaConfig.Rarities = {
	Common = {
		Name = "Common",
		ThaiName = "ธรรมดา",
		ColorRGB = { 175, 185, 200 },
		StatMult = 1.00,
		DropWeight = 42,
	},
	Uncommon = {
		Name = "Uncommon",
		ThaiName = "ไม่ธรรมดา",
		ColorRGB = { 74, 214, 128 },
		StatMult = 1.08,
		DropWeight = 28,
	},
	Rare = {
		Name = "Rare",
		ThaiName = "หายาก",
		ColorRGB = { 64, 168, 255 },
		StatMult = 1.16,
		DropWeight = 16,
	},
	Epic = {
		Name = "Epic",
		ThaiName = "มหากาพย์",
		ColorRGB = { 176, 98, 255 },
		StatMult = 1.26,
		DropWeight = 9,
	},
	Legendary = {
		Name = "Legendary",
		ThaiName = "ตำนาน",
		ColorRGB = { 255, 196, 56 },
		StatMult = 1.38,
		DropWeight = 4,
	},
	Mythic = {
		Name = "Mythic",
		ThaiName = "เทพเจ้า",
		ColorRGB = { 255, 78, 128 },
		StatMult = 1.52,
		DropWeight = 1,
	},
}

BettaConfig.Passives = {
	IronScales = {
		Name = "เกล็ดเหล็ก",
		Description = "เพิ่ม DEF ในสนาม +12%",
		DefMult = 1.12,
	},
	SwiftCurrent = {
		Name = "สายน้ำเชี่ยว",
		Description = "ฟื้นพลังงานสกิลเร็วขึ้น +20%",
		EnMult = 1.20,
	},
	CrimsonFury = {
		Name = "เพลิงพิโรธ",
		Description = "เพิ่มโอกาสคริติคอล +8%",
		CritAdd = 0.08,
	},
	LuckyScales = {
		Name = "เกล็ดนำโชค",
		Description = "รับเหรียญและ EXP เพิ่ม +25%",
		RewardMult = 1.25,
	},
	TitanBlood = {
		Name = "สายเลือดยักษ์",
		Description = "เพิ่ม Max HP ในสนาม +15%",
		HpMult = 1.15,
	},
	CosmicAura = {
		Name = "ออร่าจักรวาล",
		Description = "เพิ่ม ATK +10% และ CRIT +5%",
		AtkMult = 1.10,
		CritAdd = 0.05,
	},
}

BettaConfig.Species = {
	Plakat = {
		Name = "ปลากัดหม้อ (Plakat)",
		Price = 100,
		IndexReward = 40,
		SignatureColor = { R = 228, G = 58, B = 72 },
		DefaultRarity = "Common",
		DefaultPassive = "IronScales",
		Description = "สายพันธุ์ดั้งเดิม อึดทน สมดุลดี เหมาะกับมือใหม่",
		TailStyle = "Short",
		ModelBreed = "Plakat",
		DefaultPreset = "Ruby",
		BaseStats = { HP = 120, ATK = 18, DEF = 12, SPD = 14, CRIT = 0.10 },
		DefaultSkills = { "Bite", "Flare" },
	},
	Halfmoon = {
		Name = "ฮาล์ฟมูน (Halfmoon)",
		Price = 180,
		IndexReward = 60,
		SignatureColor = { R = 52, G = 168, B = 248 },
		DefaultRarity = "Uncommon",
		DefaultPassive = "SwiftCurrent",
		Description = "หางพัดสวยงาม พลังฟื้นตัวและความเร็วสูง",
		TailStyle = "Fan",
		ModelBreed = "Halfmoon",
		DefaultPreset = "Sapphire",
		BaseStats = { HP = 105, ATK = 16, DEF = 11, SPD = 18, CRIT = 0.15 },
		DefaultSkills = { "TailWhip", "BubbleShield" },
	},
	Crowntail = {
		Name = "คราวน์เทล (Crowntail)",
		Price = 220,
		IndexReward = 90,
		SignatureColor = { R = 64, G = 218, B = 152 },
		DefaultRarity = "Rare",
		DefaultPassive = "CrimsonFury",
		Description = "ครีบหนามแหลมคม โจมตีรุนแรงและคริติคอลสูง",
		TailStyle = "Crown",
		ModelBreed = "Crowntail",
		DefaultPreset = "Jade",
		BaseStats = { HP = 110, ATK = 20, DEF = 9, SPD = 16, CRIT = 0.20 },
		DefaultSkills = { "Bite", "TailWhip" },
	},
	DumboEar = {
		Name = "ปลากัดหูช้าง (Dumbo Ear)",
		Price = 260,
		IndexReward = 110,
		SignatureColor = { R = 178, G = 124, B = 236 },
		DefaultRarity = "Rare",
		DefaultPassive = "SwiftCurrent",
		Description = "ครีบอกคู่ใหญ่โบกพริ้วสง่างาม สมดุลความเร็วและพลังป้องกัน",
		TailStyle = "Fan",
		ModelBreed = "DumboEar",
		DefaultPreset = "Orchid",
		BaseStats = { HP = 118, ATK = 18, DEF = 12, SPD = 19, CRIT = 0.16 },
		DefaultSkills = { "TailWhip", "BubbleShield" },
	},
	Koi = {
		Name = "ปลากัดลายคาร์พ (Koi)",
		Price = 240,
		IndexReward = 90,
		SignatureColor = { R = 246, G = 118, B = 48 },
		DefaultRarity = "Rare",
		DefaultPassive = "LuckyScales",
		Description = "ลวดลายแฟนซีสามสี คล่องตัวและสมดุลในการโจมตี",
		TailStyle = "Koi",
		ModelBreed = "Plakat",
		DefaultPreset = "Koi",
		BaseStats = { HP = 115, ATK = 19, DEF = 11, SPD = 17, CRIT = 0.18 },
		DefaultSkills = { "Bite", "BubbleShield" },
	},
	Giant = {
		Name = "ปลากัดยักษ์ (Giant)",
		Price = 280,
		IndexReward = 120,
		SignatureColor = { R = 98, G = 116, B = 238 },
		DefaultRarity = "Epic",
		DefaultPassive = "TitanBlood",
		Description = "ลำตัวใหญ่ทรงพลัง พลังชีวิตและพลังป้องกันสูง",
		TailStyle = "Short",
		ModelBreed = "GiantPlakat",
		DefaultPreset = "Midnight",
		BaseStats = { HP = 155, ATK = 21, DEF = 15, SPD = 12, CRIT = 0.12 },
		DefaultSkills = { "Bite", "Flare" },
	},
	DoubleTail = {
		Name = "ปลากัดสองหาง (Double Tail)",
		Price = 320,
		IndexReward = 150,
		SignatureColor = { R = 238, G = 88, B = 198 },
		DefaultRarity = "Epic",
		DefaultPassive = "SwiftCurrent",
		Description = "ครีบหางคู่พริ้วไหวดั่งแพรไหม ฟื้นพลังงานไวและหลบหลีกเก่ง",
		TailStyle = "Fan",
		ModelBreed = "DoubleTail",
		DefaultPreset = "Lotus",
		BaseStats = { HP = 128, ATK = 20, DEF = 13, SPD = 19, CRIT = 0.18 },
		DefaultSkills = { "TailWhip", "BubbleShield" },
	},
	KoiGalaxy = {
		Name = "ปลากัดกาแล็กซี่ (Koi Galaxy)",
		Price = 350,
		IndexReward = 180,
		SignatureColor = { R = 148, G = 78, B = 252 },
		DefaultRarity = "Legendary",
		DefaultPassive = "CosmicAura",
		Description = "ลายเกล็ดประกายมุกสุดหายาก พลังโจมตีและสปีดระดับแชมป์",
		TailStyle = "Galaxy",
		ModelBreed = "Halfmoon",
		DefaultPreset = "Midnight",
		BaseStats = { HP = 130, ATK = 22, DEF = 12, SPD = 17, CRIT = 0.22 },
		DefaultSkills = { "TailWhip", "Flare" },
	},
	DragonScale = {
		Name = "ปลากัดเกล็ดมังกรทอง (Golden Dragon)",
		Price = 480,
		IndexReward = 250,
		SignatureColor = { R = 255, G = 202, B = 52 },
		DefaultRarity = "Mythic",
		DefaultPassive = "CosmicAura",
		Description = "สุดยอดสายพันธุ์เกล็ดทองคำหุ้มเกราะ พลังโจมตีและคริติคอลสูงสุดในหมู่บ้าน",
		TailStyle = "Galaxy",
		ModelBreed = "Plakat",
		DefaultPreset = "Solar",
		BaseStats = { HP = 148, ATK = 24, DEF = 15, SPD = 20, CRIT = 0.24 },
		DefaultSkills = { "Bite", "TailWhip" },
	},
}

BettaConfig.Skills = {
	Bite = {
		Name = "พุ่งกัด (Power Bite)",
		Description = "พุ่งกัดสร้างความเสียหาย 1.4x",
		EnergyCost = 30,
		Cooldown = 3,
		PowerMultiplier = 1.4,
		Type = "Damage",
	},
	TailWhip = {
		Name = "สะบัดหางวายุ (Tail Whip)",
		Description = "สะบัดหางโจมตีรุนแรง 1.7x",
		EnergyCost = 40,
		Cooldown = 4,
		PowerMultiplier = 1.7,
		Type = "Damage",
	},
	Flare = {
		Name = "พองครีบข่มขวัญ (Flare)",
		Description = "เพิ่ม ATK 25% เป็นเวลา 4 วินาที",
		EnergyCost = 25,
		Cooldown = 5,
		BuffATK = 1.25,
		Duration = 4,
		Type = "Buff",
	},
	BubbleShield = {
		Name = "ฟองอากาศฟื้นฟู (Bubble Heal)",
		Description = "ฟื้นฟู HP ทันที 25 หน่วย",
		EnergyCost = 35,
		Cooldown = 6,
		HealAmount = 25,
		Type = "Heal",
	},
	DragonDash = {
		Name = "พุ่งทะยานมังกร (Dragon Dash)",
		Description = "พุ่งชนสุดกำลังสร้างความเสียหาย 1.95x",
		EnergyCost = 45,
		Cooldown = 5,
		PowerMultiplier = 1.95,
		Type = "Damage",
	},
}

BettaConfig.FoodOrder = { "Pellet", "MosquitoLarva", "Bloodworm", "Artemia", "PreMatchFormula", "GoldenPellet" }

BettaConfig.Foods = {
	Pellet = {
		Name = "อาหารเม็ดมาตรฐาน",
		Price = 10,
		HungerRestore = 25,
		MoodRestore = 5,
		ExpGain = 10,
		Description = "อาหารเม็ดประจำวัน ความอิ่ม +25, คึก +5, EXP +10",
		ColorRGB = { 165, 105, 55 },
	},
	MosquitoLarva = {
		Name = "ลูกน้ำสด (Mosquito Larva)",
		Price = 20,
		HungerRestore = 32,
		MoodRestore = 15,
		ExpGain = 18,
		Description = "โปรตีนธรรมชาติ ความอิ่ม +32, คึก +15, EXP +18",
		ColorRGB = { 145, 155, 110 },
	},
	Bloodworm = {
		Name = "ไรแดงสด",
		Price = 30,
		HungerRestore = 40,
		MoodRestore = 25,
		ExpGain = 25,
		Description = "ช่วยเร่งสีสดใส ความอิ่ม +40, คึก +25, EXP +25",
		ColorRGB = { 200, 45, 45 },
	},
	Artemia = {
		Name = "ไรทะเล (Artemia)",
		Price = 60,
		HungerRestore = 60,
		MoodRestore = 40,
		ExpGain = 55,
		Description = "บำรุงครีบและพละกำลัง ความอิ่ม +60, คึก +40, EXP +55",
		ColorRGB = { 245, 155, 65 },
	},
	PreMatchFormula = {
		Name = "อาหารสูตรพิเศษก่อนแข่ง",
		Price = 90,
		HungerRestore = 80,
		MoodRestore = 100,
		ExpGain = 75,
		StatBonus = { ATK = 1 },
		Description = "สูตรนักสู้ อิ่ม +80, คึก 100%, ATK +1 ถาวร และ EXP +75",
		ColorRGB = { 235, 92, 68 },
	},
	GoldenPellet = {
		Name = "อาหารทองคำ (Golden Pellet)",
		Price = 150,
		HungerRestore = 100,
		MoodRestore = 100,
		ExpGain = 140,
		Description = "สุดยอดอาหารพรีเมียม เต็ม 100% ทุกค่า และ EXP +140",
		ColorRGB = { 255, 210, 55 },
	},
}

BettaConfig.ItemOrder = { "KetapangLeaf", "WaterConditioner", "TrainingMirror", "VitaminDrop", "CritElixir", "SkillScroll" }

BettaConfig.Items = {
	KetapangLeaf = {
		Name = "ใบหูกวางหมักน้ำ",
		Price = 40,
		Description = "ลดความเครียด เพิ่มอารมณ์ +60, ความอิ่ม +20 และ EXP +30",
		MoodRestore = 60,
		HungerRestore = 20,
		ExpGain = 30,
	},
	WaterConditioner = {
		Name = "น้ำยาปรับสภาพน้ำ",
		Price = 50,
		Description = "ทำให้น้ำใสสะอาด 100%, อารมณ์ +100, อิ่ม +40 และ EXP +25",
		MoodRestore = 100,
		HungerRestore = 40,
		ExpGain = 25,
	},
	TrainingMirror = {
		Name = "กระจกฝึกพองครีบ",
		Price = 120,
		Description = "ฝึกสู้กับเงา เพิ่ม ATK +2, SPD +1 ถาวร และ EXP +40",
		StatBonus = { ATK = 2, SPD = 1 },
		ExpGain = 40,
	},
	VitaminDrop = {
		Name = "วิตามินเสริมเกราะ",
		Price = 120,
		Description = "เสริมความแข็งแกร่ง เพิ่ม HP +10, DEF +2 ถาวร และ EXP +40",
		StatBonus = { HP = 10, DEF = 2 },
		ExpGain = 40,
	},
	CritElixir = {
		Name = "หยดสกัดตาเหยี่ยว",
		Price = 180,
		Description = "เพิ่มอัตราคริติคอล CRIT +2% ถาวร (สูงสุด 65%) และ EXP +45",
		CritBonus = 0.02,
		ExpGain = 45,
	},
	SkillScroll = {
		Name = "คัมภีร์ฝึกสกิลหายาก",
		Price = 250,
		Description = "สุ่มเรียนรู้สกิลใหม่ใส่ช่องที่ 2 (DragonDash / TailWhip / BubbleShield / Flare)",
		RandomSkill = true,
		ExpGain = 35,
	},
}

BettaConfig.FarmUpgradeOrder = { "TankLevel2", "TankLevel3", "WaterFilter", "AquaticPlants", "AutoFeeder", "HeaterLamp" }

BettaConfig.FarmUpgrades = {
	TankLevel2 = {
		Name = "ขยายฟาร์มระดับ 2 (8 โหล)",
		Price = 600,
		Description = "เปิดใช้งานโหลเลี้ยงในฟาร์มเป็น 8 ช่อง และเก็บปลาได้ 25 ตัว",
	},
	TankLevel3 = {
		Name = "ขยายฟาร์มระดับ 3 (10 โหล)",
		Price = 1500,
		Description = "เปิดใช้งานครบ 10 โหลเลี้ยงในฟาร์ม และเก็บปลาได้ 35 ตัว",
	},
	WaterFilter = {
		Name = "ระบบเครื่องกรองน้ำชีวภาพ",
		Price = 450,
		Description = "ป้องกันน้ำสกปรกในฟาร์ม 100% พร้อมเครื่องกรอง 3 มิติในทุกโหล",
	},
	AquaticPlants = {
		Name = "ชุดไม้น้ำธรรมชาติตกแต่งโหล",
		Price = 400,
		Description = "เพิ่ม EXP จากการดูแลและฝึกซ้อม +15% พร้อมไม้น้ำ 3 มิติ",
	},
	AutoFeeder = {
		Name = "เครื่องให้อาหารอัตโนมัติ",
		Price = 750,
		Description = "ลดอัตราหิวช้าลง 50% และเพิ่มอารมณ์ +5% อัตโนมัติทุกนาที",
	},
	HeaterLamp = {
		Name = "โคมไฟอุ่นน้ำ & เร่งฟักไข่",
		Price = 900,
		Description = "ลดเวลาฟักไข่ตู้เพาะพันธุ์จาก 15 วิ เหลือ 8 วิ และเสริมพลังลูกปลา (+8 HP, +2 ATK)",
	},
}

BettaConfig.FarmThemes = {
	Teak = {
		Name = "ไม้สักไทยโบราณ",
		Price = 0,
		DeckRGB = { 118, 76, 46 },
		TrimRGB = { 212, 175, 78 },
		RoofRGB = { 154, 42, 42 },
	},
	Neon = {
		Name = "ฟาร์มสมาร์ทไซเบอร์",
		Price = 500,
		DeckRGB = { 34, 44, 66 },
		TrimRGB = { 68, 205, 255 },
		RoofRGB = { 46, 78, 148 },
	},
	Zen = {
		Name = "สวนเซนหินอ่อน",
		Price = 500,
		DeckRGB = { 138, 134, 126 },
		TrimRGB = { 82, 198, 128 },
		RoofRGB = { 52, 118, 86 },
	},
}

BettaConfig.ArenaThemeOrder = { "Standard", "Canal", "Neon", "Champion" }

BettaConfig.ArenaThemes = {
	Standard = {
		Name = "มาตรฐาน",
		PlatformRGB = { 38, 44, 58 },
		StandRGB = { 32, 38, 52 },
		WaterRGB = { 70, 168, 238 },
		SandRGB = { 190, 174, 138 },
		LampRGB = { 255, 244, 212 },
	},
	Canal = {
		Name = "บ่อดินคลอง",
		PlatformRGB = { 82, 68, 52 },
		StandRGB = { 98, 76, 52 },
		WaterRGB = { 68, 152, 132 },
		SandRGB = { 148, 126, 92 },
		LampRGB = { 255, 224, 168 },
	},
	Neon = {
		Name = "เวทีนีออน",
		PlatformRGB = { 22, 24, 44 },
		StandRGB = { 28, 32, 62 },
		WaterRGB = { 98, 122, 255 },
		SandRGB = { 54, 62, 92 },
		LampRGB = { 145, 232, 255 },
	},
	Champion = {
		Name = "แชมเปี้ยน",
		PlatformRGB = { 58, 28, 34 },
		StandRGB = { 74, 34, 40 },
		WaterRGB = { 235, 178, 78 },
		SandRGB = { 218, 188, 118 },
		LampRGB = { 255, 214, 108 },
	},
}

-- Daily quests: every day (Thailand time, UTC+7) the server picks DailyQuest.Count quests
-- (1 Hard, 1 Medium, 2 Easy; never two quests with the same Event) from this pool.
BettaConfig.DailyQuest = {
	Count = 4,
	ResetOffsetHours = 7,
	BonusCoins = 500,
	BonusPoints = 150,
	StreakBonusCoins = 100, -- extra coins per consecutive day (after the first)
	MaxStreakBonusDays = 7,
}

BettaConfig.QuestOrder = {
	"Feed3", "Clean2", "Buy2", "Wheel1",
	"Train2", "Gacha1", "Feed6",
	"Win1", "Breed1", "Win2",
}

BettaConfig.Quests = {
	Feed3 = { Title = "ดูแลให้อาหารปลากัด 3 ครั้ง", Event = "Feed", Tier = "Easy", Target = 3, RewardCoins = 150, RewardPoints = 40 },
	Clean2 = { Title = "เปลี่ยนน้ำให้ตู้ปลา 2 ครั้ง", Event = "Clean", Tier = "Easy", Target = 2, RewardCoins = 140, RewardPoints = 35 },
	Buy2 = { Title = "ซื้อของจากร้านค้า 2 ครั้ง", Event = "BuyItem", Tier = "Easy", Target = 2, RewardCoins = 120, RewardPoints = 30 },
	Wheel1 = { Title = "หมุนวงล้อนำโชค 1 ครั้ง", Event = "Wheel", Tier = "Easy", Target = 1, RewardCoins = 160, RewardPoints = 40 },
	Train2 = { Title = "ฝึกซ้อมปลากัดในฟาร์ม 2 ครั้ง", Event = "Train", Tier = "Medium", Target = 2, RewardCoins = 200, RewardPoints = 50 },
	Gacha1 = { Title = "สุ่มไข่ปลากัด 1 ครั้ง", Event = "Gacha", Tier = "Medium", Target = 1, RewardCoins = 250, RewardPoints = 60 },
	Feed6 = { Title = "ให้อาหารปลากัดครบ 6 ครั้ง", Event = "Feed", Tier = "Medium", Target = 6, RewardCoins = 260, RewardPoints = 65 },
	Win1 = { Title = "ชนะการประลองในสังเวียน 1 ครั้ง", Event = "Win", Tier = "Hard", Target = 1, RewardCoins = 300, RewardPoints = 80 },
	Breed1 = { Title = "เพาะพันธุ์ลูกปลากัดสำเร็จ 1 ครั้ง", Event = "Breed", Tier = "Hard", Target = 1, RewardCoins = 350, RewardPoints = 100 },
	Win2 = { Title = "ชนะการประลองในสังเวียน 2 ครั้ง", Event = "Win", Tier = "Hard", Target = 2, RewardCoins = 550, RewardPoints = 140 },
}

local QUEST_TIER_PLAN = { "Hard", "Medium", "Easy", "Easy" }

function BettaConfig.GetDayIndex(now: number?): number
	local offset = BettaConfig.DailyQuest.ResetOffsetHours * 3600
	return math.floor(((now or os.time()) + offset) / 86400)
end

function BettaConfig.GetSecondsUntilReset(now: number?): number
	local t = now or os.time()
	local nextDayStart = (BettaConfig.GetDayIndex(t) + 1) * 86400 - BettaConfig.DailyQuest.ResetOffsetHours * 3600
	return math.max(0, nextDayStart - t)
end

-- Deterministic: every server (and the client) gets the same set for the same day.
function BettaConfig.GetDailyQuestSet(dayIndex: number): { string }
	local rng = Random.new(dayIndex * 7919 + 13)
	local chosen: { string } = {}
	local usedEvents: { [string]: boolean } = {}
	local usedKeys: { [string]: boolean } = {}
	for slot = 1, BettaConfig.DailyQuest.Count do
		local tier = QUEST_TIER_PLAN[slot] or "Easy"
		local candidates: { string } = {}
		for _, key in ipairs(BettaConfig.QuestOrder) do
			local q = BettaConfig.Quests[key]
			if q.Tier == tier and not usedEvents[q.Event] then
				table.insert(candidates, key)
			end
		end
		if #candidates == 0 then
			for _, key in ipairs(BettaConfig.QuestOrder) do
				if not usedKeys[key] then
					table.insert(candidates, key)
				end
			end
		end
		if #candidates > 0 then
			local pick = candidates[rng:NextInteger(1, #candidates)]
			usedKeys[pick] = true
			usedEvents[BettaConfig.Quests[pick].Event] = true
			table.insert(chosen, pick)
		end
	end
	return chosen
end

BettaConfig.MinigameOrder = { "Mirror", "Current", "Shield", "NetCatch", "MemoryPearl", "LuckyWheel" }

BettaConfig.TrainingGames = {
	Mirror = {
		Title = "ซ้อมพองครีบ & พุ่งกัด (Power Bite / Flare)",
		SkillMatch = "Power Bite / Flare",
		Mechanic = "Timing",
		Badge = "ฝึก ATK",
		AccentRGB = { 224, 96, 52 },
		IconItem = "TrainingMirror",
		Description = "กดปุ่มหรือ SPACE ให้ตรงแถบสีทอง เพื่อเพิ่ม ATK และ CRIT ถาวร",
		RewardSummary = "ATK +1..3 · CRIT +1% · EXP +20..55",
	},
	Current = {
		Title = "ซ้อมว่ายทวนกระแสน้ำ (Tail Whip / Swift Current)",
		SkillMatch = "Tail Whip / Swift Current",
		Mechanic = "Lanes",
		Badge = "ฝึก SPD",
		AccentRGB = { 54, 138, 232 },
		IconItem = "AquaticPlants",
		Description = "หลบหินแดงและเก็บวงแหวนทองใน 3 เลน เพื่อเพิ่ม SPD และ HP ถาวร",
		RewardSummary = "SPD +1..3 · HP +4..12 · EXP +20..55",
	},
	Shield = {
		Title = "ซ้อมพ่นฟองเกราะ (Bubble Shield / Iron Scales)",
		SkillMatch = "Bubble Shield / Iron Scales",
		Mechanic = "Bubbles",
		Badge = "ฝึก DEF",
		AccentRGB = { 46, 178, 138 },
		IconItem = "VitaminDrop",
		Description = "คลิกฟองอากาศที่ลอยขึ้นให้ทันเวลาก่อนหาย เพื่อเพิ่ม DEF และ HP ถาวร",
		RewardSummary = "DEF +1..3 · HP +4..14 · EXP +20..55",
	},
	NetCatch = {
		Title = "ช้อนปลากัดทุ่งนา (Wild Pond Catch)",
		SkillMatch = "มินิเกมหาเหรียญ & ไรแดง",
		Mechanic = "Catch",
		Badge = "หาเหรียญ",
		AccentRGB = { 56, 204, 168 },
		IconItem = "Bloodworm",
		Description = "คลิกช้อนปลากัดป่าที่ว่ายข้ามบัวใน 12 วิ (ปลาทอง +3, หลบปูแดง -1)",
		RewardSummary = "เหรียญ +90..240 · แต้ม +15..50 · EXP +25..60",
	},
	MemoryPearl = {
		Title = "จับคู่ปลากัดสายพันธุ์ (Memory Match)",
		SkillMatch = "ฝึกความจำ + บัฟรอบด้าน",
		Mechanic = "Memory",
		Badge = "ฝึกสมอง",
		AccentRGB = { 152, 108, 255 },
		IconItem = "SkillScroll",
		Description = "เปิดการ์ดจับคู่ปลากัด 6 สายพันธุ์ให้ครบไวที่สุดภายใน 40 วิ",
		RewardSummary = "เหรียญ +100..260 · แต้ม +20..60 · สเตตัสรอบด้าน",
	},
	LuckyWheel = {
		Title = "วงล้อนำโชคหมู่บ้าน (Lucky Wheel)",
		SkillMatch = "ฟรีทุก 20 วิ หรือ 100 เหรียญ",
		Mechanic = "Wheel",
		Badge = "วัดดวง",
		AccentRGB = { 248, 198, 72 },
		IconItem = "GachaEgg",
		Description = "หมุนวงล้อลุ้นรับเหรียญก้อนโต แต้มกาชา อาหารทองคำ หรือคัมภีร์สกิล!",
		RewardSummary = "รางวัลสูงสุด แจ็คพอต +3,000 เหรียญ +300 แต้ม",
	},
}

BettaConfig.LuckyWheelPrizes = {
	{ Label = "+500 เหรียญ", ShortLabel = "+500 เหรียญ", Weight = 24, ColorRGB = { 46, 168, 112 }, Coins = 500 },
	{ Label = "+150 แต้มกาชา", ShortLabel = "+150 แต้ม", Weight = 18, ColorRGB = { 62, 146, 245 }, Points = 150 },
	{ Label = "อาหารทองคำ x3", ShortLabel = "อาหารทอง x3", Weight = 16, ColorRGB = { 235, 168, 42 }, ItemKey = "GoldenPellet", ItemQty = 3 },
	{ Label = "+1,500 เหรียญ", ShortLabel = "+1,500 เหรียญ", Weight = 12, ColorRGB = { 232, 112, 54 }, Coins = 1500 },
	{ Label = "โบนัส EXP +100", ShortLabel = "EXP +100", Weight = 12, ColorRGB = { 52, 188, 212 }, Exp = 100 },
	{ Label = "หยดตาเหยี่ยว x2", ShortLabel = "ตาเหยี่ยว x2", Weight = 8, ColorRGB = { 178, 86, 238 }, ItemKey = "CritElixir", ItemQty = 2 },
	{ Label = "คัมภีร์สกิล x1", ShortLabel = "คัมภีร์ x1", Weight = 6, ColorRGB = { 228, 72, 138 }, ItemKey = "SkillScroll", ItemQty = 1 },
	{ Label = "แจ็คพอต! +3,000 เหรียญ +300 แต้ม", ShortLabel = "JACKPOT!", Weight = 4, ColorRGB = { 250, 202, 58 }, Coins = 3000, Points = 300 },
}

BettaConfig.TrailOrder = { "AquaStream", "EmeraldLotus", "CrimsonFlare", "RainbowHalfmoon", "GoldenChampion", "CosmicGalaxy" }

BettaConfig.Trails = {
	AquaStream = {
		Name = "เส้นแสงสายน้ำใส",
		Price = 350,
		SpeedBonus = 3,
		Color1 = { 64, 198, 255 },
		Color2 = { 195, 246, 255 },
		Description = "ออร่าสายน้ำเย็นสดชื่น วิ่งไวขึ้น +3",
	},
	EmeraldLotus = {
		Name = "เส้นแสงใบบัวมรกต",
		Price = 500,
		SpeedBonus = 4,
		Color1 = { 58, 224, 142 },
		Color2 = { 204, 255, 168 },
		Description = "ประกายมรกตธรรมชาติ วิ่งไวขึ้น +4",
	},
	CrimsonFlare = {
		Name = "เส้นแสงเพลิงปลากัด",
		Price = 800,
		SpeedBonus = 5,
		Color1 = { 255, 78, 64 },
		Color2 = { 255, 198, 62 },
		Description = "เปลวไฟนักสู้สุดเท่ วิ่งไวขึ้น +5",
	},
	RainbowHalfmoon = {
		Name = "เส้นแสงรุ้งฮาล์ฟมูน",
		Price = 1200,
		SpeedBonus = 6,
		Color1 = { 255, 98, 214 },
		Color2 = { 78, 218, 255 },
		Description = "พัดสีรุ้งสดใสสะดุดตา วิ่งไวขึ้น +6",
	},
	GoldenChampion = {
		Name = "ออร่าทองเจ้าสังเวียน",
		Price = 2000,
		SpeedBonus = 7,
		Color1 = { 255, 212, 58 },
		Color2 = { 255, 248, 178 },
		Description = "แสงทองคำระดับแชมป์หมู่บ้าน วิ่งไวขึ้น +7",
	},
	CosmicGalaxy = {
		Name = "เส้นแสงดาราจักรกาแล็กซี่",
		Price = 3200,
		SpeedBonus = 8,
		Color1 = { 178, 72, 255 },
		Color2 = { 72, 238, 255 },
		Description = "ประกายดาวกาแล็กซี่สูงสุด วิ่งไวขึ้น +8",
	},
}

BettaConfig.SkillTreeOrder = { "FeedMaster", "PondMaster", "TrainerPro", "ArenaFury", "DragonScales", "GrandBreeder" }

BettaConfig.SkillTree = {
	FeedMaster = {
		Name = "มือทองนักป้อน",
		IconKey = "skill_feed_master",
		ShortDesc = "EXP อาหารเพิ่มตามระดับ",
		Description = "ป้อนอาหารทุกชนิดให้ปลากัดได้รับ EXP เพิ่มขึ้นถาวรตามระดับสกิล",
		MaxLevel = 3,
		CostPoints = 100,
		Costs = { 100, 180, 280 },
		BonusValues = { 0.20, 0.35, 0.50 },
		BonusLabels = { "EXP อาหาร +20%", "EXP อาหาร +35%", "EXP อาหาร +50%" },
		Col = 2,
		Row = 2,
		AccentRGB = { 72, 218, 138 },
	},
	PondMaster = {
		Name = "เซียนช้อนปลาริมบึง",
		IconKey = "skill_pond_master",
		ShortDesc = "เงินและแต้มมินิเกมเพิ่ม",
		Description = "รับเหรียญและแต้มดาวจากมินิเกมช้อนปลา & จับคู่เพิ่มขึ้นตามระดับสกิล",
		MaxLevel = 3,
		CostPoints = 150,
		Costs = { 150, 250, 380 },
		BonusValues = { 0.25, 0.45, 0.65 },
		BonusLabels = { "รางวัลมินิเกม +25%", "รางวัลมินิเกม +45%", "รางวัลมินิเกม +65%" },
		Requires = "FeedMaster",
		Col = 3,
		Row = 1,
		AccentRGB = { 58, 198, 245 },
	},
	TrainerPro = {
		Name = "ครูฝึกจอมอึด",
		IconKey = "skill_trainer_pro",
		ShortDesc = "ฝึกได้สเตตัสโบนัสเพิ่ม",
		Description = "เมื่อฝึกซ้อมปลากัดสำเร็จ รับโบนัสสเตตัสหลักเพิ่มพิเศษทุกครั้ง",
		MaxLevel = 3,
		CostPoints = 150,
		Costs = { 150, 250, 380 },
		BonusValues = { 1, 2, 3 },
		BonusLabels = { "สเตตัสฝึกซ้อม +1", "สเตตัสฝึกซ้อม +2", "สเตตัสฝึกซ้อม +3" },
		Requires = "FeedMaster",
		Col = 3,
		Row = 3,
		AccentRGB = { 242, 146, 58 },
	},
	ArenaFury = {
		Name = "จิตวิญญาณนักสู้",
		IconKey = "skill_arena_fury",
		ShortDesc = "เริ่มแข่งมีพลังสกิลเพิ่ม",
		Description = "ปลากัดเริ่มยกแรกในสังเวียนด้วยพลังสกิล (EN) เพิ่มขึ้นพร้อมเปิดฉากบุกไว",
		MaxLevel = 3,
		CostPoints = 250,
		Costs = { 250, 380, 520 },
		BonusValues = { 15, 25, 35 },
		BonusLabels = { "เริ่มไฟต์ +15 EN", "เริ่มไฟต์ +25 EN", "เริ่มไฟต์ +35 EN" },
		Requires = "PondMaster",
		Col = 4,
		Row = 1,
		AccentRGB = { 242, 78, 92 },
	},
	DragonScales = {
		Name = "เกล็ดมังกรคุ้มกาย",
		IconKey = "skill_dragon_scales",
		ShortDesc = "เพิ่ม Max HP ในสนาม",
		Description = "เสริมเกล็ดป้องกันเพิ่มพลังชีวิตสูงสุด (Max HP) ในสนามแข่งให้ปลากัดทุกตัว",
		MaxLevel = 3,
		CostPoints = 250,
		Costs = { 250, 380, 520 },
		BonusValues = { 0.12, 0.20, 0.30 },
		BonusLabels = { "เลือดสนาม +12%", "เลือดสนาม +20%", "เลือดสนาม +30%" },
		Requires = "TrainerPro",
		Col = 4,
		Row = 3,
		AccentRGB = { 72, 218, 132 },
	},
	GrandBreeder = {
		Name = "ปรมาจารย์เพาะพันธุ์ทอง",
		IconKey = "skill_grand_breeder",
		ShortDesc = "ลูกปลาเก่งและกลายพันธุ์สูง",
		Description = "เพิ่มสเตตัสลูกปลาเกิดใหม่ทุกค่าและเพิ่มโอกาสได้สายพันธุ์ระดับหายากขึ้น",
		MaxLevel = 3,
		CostPoints = 400,
		Costs = { 400, 600, 850 },
		BonusValues = { 0.10, 0.18, 0.25 },
		BonusLabels = { "ลูกปลาสเตตัส +10%", "ลูกปลาสเตตัส +18%", "ลูกปลาสเตตัส +25%" },
		RequiresAny = { "ArenaFury", "DragonScales" },
		Col = 5,
		Row = 2,
		AccentRGB = { 252, 204, 68 },
	},
}

function BettaConfig.GetSkillLevel(skillTreeTable, nodeKey: string): number
	if typeof(skillTreeTable) ~= "table" then
		return 0
	end
	local raw = skillTreeTable[nodeKey]
	if raw == true then
		return 1
	elseif typeof(raw) == "number" then
		local cfg = BettaConfig.SkillTree[nodeKey]
		local maxLv = (cfg and cfg.MaxLevel) or 3
		return math.clamp(math.floor(raw), 0, maxLv)
	end
	return 0
end

BettaConfig.Emotes = {
	{ Key = "Wave", AssetKey = "emote_wave", Name = "โบกมือ", R15 = "rbxassetid://507770239", R6 = "rbxassetid://128777973", Looped = false, ColorRGB = { 64, 182, 255 } },
	{ Key = "Dance", AssetKey = "emote_dance", Name = "เต้นแชมป์", R15 = "rbxassetid://507771019", R6 = "rbxassetid://182435998", Looped = true, ColorRGB = { 252, 198, 62 } },
	{ Key = "Cheer", AssetKey = "emote_cheer", Name = "ไชโย", R15 = "rbxassetid://507770677", R6 = "rbxassetid://129423131", Looped = false, ColorRGB = { 72, 218, 132 } },
	{ Key = "Laugh", AssetKey = "emote_laugh", Name = "หัวเราะ", R15 = "rbxassetid://507770818", R6 = "rbxassetid://129423030", Looped = false, ColorRGB = { 255, 142, 58 } },
	{ Key = "Point", AssetKey = "emote_point", Name = "ชี้ท้าดวล", R15 = "rbxassetid://507770453", R6 = "rbxassetid://128853357", Looped = false, ColorRGB = { 242, 108, 178 } },
	{ Key = "Twirl", AssetKey = "emote_twirl", Name = "หมุนตัว", R15 = "rbxassetid://507777268", R6 = "rbxassetid://182436935", Looped = false, Spin360 = true, ColorRGB = { 168, 96, 255 } },
}

BettaConfig.DailyRewards = {
	{ Day = 1, Title = "วันที่ 1", RewardName = "เหรียญขวัญถุง", AmountText = "+500 เหรียญ", Coins = 500, IconKey = "ui_daily_giftbox" },
	{ Day = 2, Title = "วันที่ 2", RewardName = "หนอนแดงอบแห้ง", AmountText = "x5 ชิ้น", ItemKey = "Bloodworm", ItemQty = 5, IconKey = "ui_daily_giftbox" },
	{ Day = 3, Title = "วันที่ 3", RewardName = "แต้มดาวคริสตัล", AmountText = "+100 แต้มดาว", Points = 100, IconKey = "ui_daily_giftbox" },
	{ Day = 4, Title = "วันที่ 4", RewardName = "ถุงเหรียญทอง", AmountText = "+1,200 เหรียญ", Coins = 1200, IconKey = "ui_daily_giftbox" },
	{ Day = 5, Title = "วันที่ 5", RewardName = "อาหารเม็ดทองคำ", AmountText = "x4 ชิ้น", ItemKey = "GoldenPellet", ItemQty = 4, IconKey = "ui_daily_giftbox" },
	{ Day = 6, Title = "วันที่ 6", RewardName = "แต้มดาวชุดใหญ่", AmountText = "+220 แต้มดาว", Points = 220, IconKey = "ui_daily_giftbox" },
	{ Day = 7, Title = "วันที่ 7 พิเศษ!", RewardName = "ไข่ปลากัดหายาก", AmountText = "สุ่มปลากัด Rare+ ฟรี!", RareEgg = true, Coins = 1500, IconKey = "ui_day7_chest" },
}

BettaConfig.PromoCodes = {
	BETTAVILLAGE = {
		RewardText = "+1,500 เหรียญ และ +80 แต้มดาว",
		Coins = 1500,
		Points = 80,
	},
	THAI2026 = {
		RewardText = "+1,200 เหรียญ และ หนอนแดงอบแห้ง x5",
		Coins = 1200,
		ItemKey = "Bloodworm",
		ItemQty = 5,
	},
	SUPERFISH = {
		RewardText = "+150 แต้มดาว และ อาหารเม็ดทองคำ x3",
		Points = 150,
		ItemKey = "GoldenPellet",
		ItemQty = 3,
	},
	GOLDENJAR = {
		RewardText = "+2,000 เหรียญ และ คัมภีร์สกิล x1",
		Coins = 2000,
		ItemKey = "SkillScroll",
		ItemQty = 1,
	},
	BETA2024 = {
		Expired = true,
	},
}

BettaConfig.StarterItems = {
	Pellet = 50,
	MosquitoLarva = 30,
	Bloodworm = 50,
	Artemia = 30,
	PreMatchFormula = 15,
	GoldenPellet = 20,
	KetapangLeaf = 20,
	WaterConditioner = 20,
	TrainingMirror = 20,
	VitaminDrop = 20,
	CritElixir = 10,
	SkillScroll = 5,
}

BettaConfig.Constants = {
	StarterCoins = 100000,
	StarterPoints = 5000,
	ExpPerLevelMultiplier = 50,
	CareTickSeconds = 60,
	OfflineDecayCapMinutes = 180,
	MaxBettasPerPlayer = 20,
	GachaCostPoints = 100,
	GachaCostCoins = 300,
	BreedingDurationSeconds = 15,
	BreedingCostCoins = 150,
	CountdownSeconds = 5,
	TrainCooldown = 6,
	ArcadeMinigameCooldown = 3,
	LuckyWheelCostCoins = 100,
	LuckyWheelFreeCooldown = 20,
	CleanTankRewardExp = 15,
	CleanTankCooldown = 5,
	DefaultRounds = 3,
	DefaultRoundSeconds = 30,
	IntermissionSeconds = 4,
	RoundChoices = { 1, 3, 5 },
	RoundTimeChoices = { 15, 30, 45, 60 },
	PvPWinCoins = 50,
	PvPWinPoints = 20,
	PvPWinExp = 35,
	PvPLossExp = 12,
	BotWinCoins = 25,
	BotWinPoints = 5,
	BotWinExp = 20,
	BotLossExp = 8,
}

function BettaConfig.GetExpNeeded(level: number): number
	return math.max(1, level) * BettaConfig.Constants.ExpPerLevelMultiplier
end

function BettaConfig.GetRankTitle(rp: number?): string
	local score = rp or 1000
	if score >= 1700 then
		return "ตำนานสยาม"
	elseif score >= 1400 then
		return "เจ้าสังเวียน"
	elseif score >= 1200 then
		return "เซียนปลากัด"
	elseif score >= 1050 then
		return "นักเลงคลอง"
	else
		return "มือใหม่"
	end
end

function BettaConfig.GetAgeStage(age: number?): string
	local a = age or 1
	if a >= 9 then
		return "ยอดนักสู้"
	elseif a >= 6 then
		return "ปลาเต็มวัย"
	elseif a >= 3 then
		return "ปลารุ่น"
	else
		return "ลูกปลา"
	end
end

return BettaConfig
