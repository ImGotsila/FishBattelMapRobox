-- ServerScriptService/TankManager (ModuleScript)
-- Private Betta Farm Manager: 4 dedicated player farm pavilions, up to 10 individual rearing tanks per farm,
-- separate physical Breeding Tank (ketapang leaf, bubble nest, both parents swimming), Mirror/Current Training Station,
-- farm theme/filter/plant upgrades, and strict physical location conservation.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SharedFolder = ReplicatedStorage:WaitForChild("Shared")
local BettaConfig = require(SharedFolder:WaitForChild("BettaConfig"))
local BettaModelBuilder = require(SharedFolder:WaitForChild("BettaModelBuilder"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))

local TankManager = {}
local FarmsList = {}
local PlayerFarmMap = {}
local PlayerProfiles = {}
local HeartbeatConn = nil
local Callbacks = {}

local FARM_PLOT_SPECS = {
	{ Index = 1, Center = Vector3.new(0, 0, -25) },
	{ Index = 2, Center = Vector3.new(-52, 0, -60) },
	{ Index = 3, Center = Vector3.new(0, 0, -60) },
	{ Index = 4, Center = Vector3.new(52, 0, -60) },
}

local MAX_TANKS_PER_FARM = 10

local function GetNotifyRemote()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	return remotes:FindFirstChild("Notify")
end

local function NotifyPlayer(player: Player?, message: string, isError: boolean?)
	local notify = GetNotifyRemote()
	if notify and player and player.Parent then
		notify:FireClient(player, message, isError == true)
	end
end

local function CreatePart(parent: Instance, props)
	local part = Instance.new("Part")
	part.Name = props.Name or "Part"
	part.Shape = props.Shape or Enum.PartType.Block
	part.Size = props.Size
	part.CFrame = props.CFrame
	part.Color = props.Color or Color3.fromRGB(200, 225, 245)
	part.Material = props.Material or Enum.Material.SmoothPlastic
	part.Transparency = props.Transparency or 0
	part.Reflectance = props.Reflectance or 0
	part.Anchored = true
	part.CanCollide = (props.CanCollide ~= false)
	part.CanQuery = (props.CanQuery ~= false)
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function AddBillboardLabel(parent: Instance, name: string, offset: Vector3, titleText: string, subtitleText: string, borderColor: Color3)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = name
	billboard.Size = UDim2.fromScale(4.4, 1.35)
	billboard.StudsOffset = offset
	billboard.AlwaysOnTop = false
	billboard.MaxDistance = 22
	billboard.Parent = parent

	local bg = Instance.new("Frame")
	bg.Name = "Container"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(14, 20, 32)
	bg.BackgroundTransparency = 0.14
	bg.BorderSizePixel = 0
	bg.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.14, 0)
	corner.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Name = "BorderStroke"
	stroke.Color = borderColor
	stroke.Thickness = 2
	stroke.Parent = bg

	local title = Instance.new("TextLabel")
	title.Name = "TitleLabel"
	title.Size = UDim2.fromScale(0.94, 0.34)
	title.Position = UDim2.fromScale(0.03, 0.06)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(255, 232, 145)
	title.Text = titleText
	title.Parent = bg

	local sub = Instance.new("TextLabel")
	sub.Name = "StatsLabel"
	sub.Size = UDim2.fromScale(0.94, 0.28)
	sub.Position = UDim2.fromScale(0.03, 0.40)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.Gotham
	sub.TextScaled = true
	sub.TextColor3 = Color3.fromRGB(175, 222, 255)
	sub.Text = subtitleText
	sub.Parent = bg

	local care = Instance.new("TextLabel")
	care.Name = "CareLabel"
	care.Size = UDim2.fromScale(0.94, 0.26)
	care.Position = UDim2.fromScale(0.03, 0.69)
	care.BackgroundTransparency = 1
	care.Font = Enum.Font.GothamMedium
	care.TextScaled = true
	care.TextColor3 = Color3.fromRGB(145, 240, 175)
	care.Text = ""
	care.Parent = bg

	return billboard
end

local function CreateSurfaceHeader(parent: Instance, originCF: CFrame, sizeVec: Vector3, titleText: string, subText: string, borderColor: Color3)
	local board = CreatePart(parent, {
		Name = "FarmSignBoard",
		Size = sizeVec,
		CFrame = originCF,
		Color = Color3.fromRGB(48, 30, 18),
		Material = Enum.Material.Wood,
		CanCollide = false,
	})

	local refs = { TitleLabels = {}, SubLabels = {} }
	for _, faceId in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local sg = Instance.new("SurfaceGui")
		sg.Face = faceId
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 36
		sg.Parent = board

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.fromRGB(16, 22, 34)
		bg.BorderSizePixel = 0
		bg.Parent = sg
		local s = Instance.new("UIStroke")
		s.Color = borderColor
		s.Thickness = 4
		s.Parent = bg

		local t = Instance.new("TextLabel")
		t.Size = UDim2.new(1, -16, 0.48, 0)
		t.Position = UDim2.fromScale(0, 0.06) + UDim2.fromOffset(8, 0)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.GothamBold
		t.TextScaled = true
		t.TextColor3 = Color3.fromRGB(255, 228, 138)
		t.Text = titleText
		t.Parent = bg

		local sub = Instance.new("TextLabel")
		sub.Size = UDim2.new(1, -16, 0.40, 0)
		sub.Position = UDim2.fromScale(0, 0.54) + UDim2.fromOffset(8, 0)
		sub.BackgroundTransparency = 1
		sub.Font = Enum.Font.GothamMedium
		sub.TextScaled = true
		sub.TextColor3 = Color3.fromRGB(178, 226, 255)
		sub.Text = subText
		sub.Parent = bg

		table.insert(refs.TitleLabels, t)
		table.insert(refs.SubLabels, sub)
	end
	return refs
end

local function BuildRearingTankSlot(parent: Instance, slotIndex: number, origin: CFrame)
	local model = Instance.new("Model")
	model.Name = "FarmTank_" .. tostring(slotIndex)

	local stand = CreatePart(model, {
		Name = "Stand",
		Size = Vector3.new(3.0, 2.5, 4.4),
		CFrame = origin * CFrame.new(0, 1.25, 0),
		Color = Color3.fromRGB(96, 60, 36),
		Material = Enum.Material.Wood,
	})
	CreatePart(model, {
		Name = "Trim",
		Size = Vector3.new(3.15, 0.16, 4.55),
		CFrame = origin * CFrame.new(0, 2.52, 0),
		Color = Color3.fromRGB(212, 175, 78),
		Material = Enum.Material.Metal,
	})
	CreatePart(model, {
		Name = "Gravel",
		Size = Vector3.new(2.5, 0.18, 3.8),
		CFrame = origin * CFrame.new(0, 2.7, 0),
		Color = Color3.fromRGB(194, 178, 138),
		Material = Enum.Material.Sand,
		CanCollide = false,
	})

	local filterUnit = CreatePart(model, {
		Name = "FilterUnit",
		Size = Vector3.new(0.42, 1.4, 0.42),
		CFrame = origin * CFrame.new(-0.95, 3.6, -1.55),
		Color = Color3.fromRGB(48, 56, 72),
		Material = Enum.Material.Metal,
		Transparency = 1,
		CanCollide = false,
	})

	local extraPlant = CreatePart(model, {
		Name = "ExtraPlant",
		Size = Vector3.new(0.45, 1.45, 0.45),
		CFrame = origin * CFrame.new(0.85, 3.5, 1.35) * CFrame.Angles(0, 0, math.rad(-8)),
		Color = Color3.fromRGB(52, 168, 88),
		Material = Enum.Material.Grass,
		Transparency = 1,
		CanCollide = false,
	})

	local water = CreatePart(model, {
		Name = "Water",
		Size = Vector3.new(2.5, 2.5, 3.8),
		CFrame = origin * CFrame.new(0, 4.05, 0),
		Color = Color3.fromRGB(85, 185, 240),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.90,
		CanCollide = false,
	})

	local bubbles = Instance.new("ParticleEmitter")
	bubbles.Name = "Bubbles"
	bubbles.Color = ColorSequence.new(Color3.fromRGB(220, 245, 255))
	bubbles.Size = NumberSequence.new(0.09)
	bubbles.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	bubbles.Lifetime = NumberRange.new(0.8, 1.6)
	bubbles.Rate = 4
	bubbles.Speed = NumberRange.new(0.6, 1.4)
	bubbles.EmissionDirection = Enum.NormalId.Top
	bubbles.Parent = water

	local wallH = 2.8
	local wallY = 2.65 + wallH / 2
	for _, spec in ipairs({
		{ Name = "GlassFront", Size = Vector3.new(0.12, wallH, 4.0), Offset = Vector3.new(1.32, wallY, 0) },
		{ Name = "GlassBack", Size = Vector3.new(0.12, wallH, 4.0), Offset = Vector3.new(-1.32, wallY, 0) },
		{ Name = "GlassNorth", Size = Vector3.new(2.52, wallH, 0.12), Offset = Vector3.new(0, wallY, -1.94) },
		{ Name = "GlassSouth", Size = Vector3.new(2.52, wallH, 0.12), Offset = Vector3.new(0, wallY, 1.94) },
	}) do
		CreatePart(model, {
			Name = spec.Name,
			Size = spec.Size,
			CFrame = origin * CFrame.new(spec.Offset),
			Color = Color3.fromRGB(190, 232, 255),
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.84,
			Reflectance = 0.12,
		})
	end

	local ledStrip = CreatePart(model, {
		Name = "LEDStrip",
		Size = Vector3.new(0.55, 0.12, 3.6),
		CFrame = origin * CFrame.new(0, 5.52, 0),
		Color = Color3.fromRGB(215, 240, 255),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
	})
	local ledLight = Instance.new("PointLight")
	ledLight.Color = Color3.fromRGB(215, 242, 255)
	ledLight.Range = 7
	ledLight.Brightness = 0.22
	ledLight.Parent = ledStrip

	local bb = AddBillboardLabel(
		water,
		"TankStatus",
		Vector3.new(0, 2.75, 0),
		"โหล #" .. tostring(slotIndex) .. " (ว่าง)",
		"พร้อมเลี้ยงปลากัด",
		Color3.fromRGB(80, 170, 240)
	)

	local feedPrompt = Instance.new("ProximityPrompt")
	feedPrompt.Name = "FeedPrompt"
	feedPrompt.ActionText = "ให้อาหารปลากัด"
	feedPrompt.ObjectText = "โหลฟาร์ม #" .. tostring(slotIndex)
	feedPrompt.KeyboardKeyCode = Enum.KeyCode.E
	feedPrompt.HoldDuration = 0
	feedPrompt.MaxActivationDistance = 10
	feedPrompt.Enabled = false
	feedPrompt.Parent = stand

	local scoopPrompt = Instance.new("ProximityPrompt")
	scoopPrompt.Name = "ScoopPrompt"
	scoopPrompt.ActionText = "ตักใส่โหลพกพา"
	scoopPrompt.ObjectText = "โหลฟาร์ม #" .. tostring(slotIndex)
	scoopPrompt.KeyboardKeyCode = Enum.KeyCode.R
	scoopPrompt.UIOffset = Vector2.new(0, 68)
	scoopPrompt.HoldDuration = 0
	scoopPrompt.MaxActivationDistance = 10
	scoopPrompt.Enabled = false
	scoopPrompt.Parent = stand

	model.PrimaryPart = stand
	model.Parent = parent

	return {
		Index = slotIndex,
		Model = model,
		Water = water,
		FilterUnit = filterUnit,
		ExtraPlant = extraPlant,
		FeedPrompt = feedPrompt,
		ScoopPrompt = scoopPrompt,
		BorderStroke = bb:FindFirstChild("BorderStroke", true),
		TitleLabel = bb:FindFirstChild("TitleLabel", true),
		StatsLabel = bb:FindFirstChild("StatsLabel", true),
		CareLabel = bb:FindFirstChild("CareLabel", true),
		BettaId = nil,
		FishModel = nil,
		SpeciesKey = nil,
		ColorSig = nil,
		AgeVal = 1,
		SwimPhase = slotIndex * 0.9,
	}
end

local function BuildBreedingTank(parent: Instance, origin: CFrame)
	local model = Instance.new("Model")
	model.Name = "BreedingTank"

	local stand = CreatePart(model, {
		Name = "BreedStand",
		Size = Vector3.new(7.4, 2.4, 4.4),
		CFrame = origin * CFrame.new(0, 1.2, 0),
		Color = Color3.fromRGB(88, 48, 56),
		Material = Enum.Material.Wood,
	})
	CreatePart(model, {
		Name = "BreedTrim",
		Size = Vector3.new(7.6, 0.2, 4.6),
		CFrame = origin * CFrame.new(0, 2.45, 0),
		Color = Color3.fromRGB(242, 138, 168),
		Material = Enum.Material.Metal,
	})
	CreatePart(model, {
		Name = "KetapangLeaf",
		Size = Vector3.new(1.6, 0.08, 1.1),
		CFrame = origin * CFrame.new(-1.2, 4.85, 0.2) * CFrame.Angles(0, math.rad(18), 0),
		Color = Color3.fromRGB(132, 86, 44),
		Material = Enum.Material.Fabric,
		CanCollide = false,
	})

	local water = CreatePart(model, {
		Name = "BreedWater",
		Size = Vector3.new(6.8, 2.5, 3.8),
		CFrame = origin * CFrame.new(0, 3.85, 0),
		Color = Color3.fromRGB(122, 198, 232),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.88,
		CanCollide = false,
	})

	local nestEmitter = Instance.new("ParticleEmitter")
	nestEmitter.Name = "BubbleNest"
	nestEmitter.Color = ColorSequence.new(Color3.fromRGB(245, 250, 255))
	nestEmitter.Size = NumberSequence.new(0.14)
	nestEmitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
	nestEmitter.Lifetime = NumberRange.new(1.0, 2.0)
	nestEmitter.Rate = 12
	nestEmitter.Speed = NumberRange.new(0.4, 1.2)
	nestEmitter.EmissionDirection = Enum.NormalId.Top
	nestEmitter.Enabled = false
	nestEmitter.Parent = water

	local wallH = 2.8
	local wallY = 2.55 + wallH / 2
	for _, spec in ipairs({
		{ Name = "GlassFront", Size = Vector3.new(7.0, wallH, 0.14), Offset = Vector3.new(0, wallY, 1.97) },
		{ Name = "GlassBack", Size = Vector3.new(7.0, wallH, 0.14), Offset = Vector3.new(0, wallY, -1.97) },
		{ Name = "GlassLeft", Size = Vector3.new(0.14, wallH, 3.8), Offset = Vector3.new(-3.43, wallY, 0) },
		{ Name = "GlassRight", Size = Vector3.new(0.14, wallH, 3.8), Offset = Vector3.new(3.43, wallY, 0) },
	}) do
		CreatePart(model, {
			Name = spec.Name,
			Size = spec.Size,
			CFrame = origin * CFrame.new(spec.Offset),
			Color = Color3.fromRGB(218, 236, 255),
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.84,
		})
	end

	local signRefs = CreateSurfaceHeader(
		model,
		origin * CFrame.new(0, 6.4, 0),
		Vector3.new(6.8, 1.8, 0.3),
		"ตู้เพาะพันธุ์ปลากัด (Breeding Tank)",
		"กด [E] เพื่อเลือกพ่อพันธุ์-แม่พันธุ์",
		Color3.fromRGB(242, 138, 178)
	)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BreedPrompt"
	prompt.ActionText = "เปิดตู้เพาะพันธุ์ปลากัด"
	prompt.ObjectText = "ตู้เพาะพันธุ์แยกต่างหาก"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.Parent = stand

	model.PrimaryPart = stand
	model.Parent = parent

	return {
		Model = model,
		Water = water,
		BubbleNest = nestEmitter,
		SignRefs = signRefs,
		Prompt = prompt,
		Parent1Model = nil,
		Parent2Model = nil,
		PairSig = nil,
	}
end

local function BuildTrainingStation(parent: Instance, origin: CFrame)
	local model = Instance.new("Model")
	model.Name = "TrainingStation"

	local base = CreatePart(model, {
		Name = "TrainStand",
		Size = Vector3.new(4.6, 2.2, 2.8),
		CFrame = origin * CFrame.new(0, 1.1, 0),
		Color = Color3.fromRGB(48, 62, 84),
		Material = Enum.Material.Slate,
	})
	CreatePart(model, {
		Name = "MirrorPlate",
		Size = Vector3.new(3.8, 1.8, 0.16),
		CFrame = origin * CFrame.new(0, 3.2, -1.1),
		Color = Color3.fromRGB(215, 232, 248),
		Material = Enum.Material.Metal,
		Reflectance = 0.75,
	})
	CreatePart(model, {
		Name = "TrainWater",
		Size = Vector3.new(3.8, 1.8, 2.0),
		CFrame = origin * CFrame.new(0, 3.2, 0.1),
		Color = Color3.fromRGB(78, 178, 235),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.88,
		CanCollide = false,
	})

	AddBillboardLabel(
		base,
		"TrainLabel",
		Vector3.new(0, 3.8, 0),
		"แท่นฝึกซ้อมปลากัด",
		"กด [E] ซ้อมกระจก (+ATK) | [R] ว่ายทวนน้ำ (+SPD)",
		Color3.fromRGB(92, 198, 255)
	)

	local mirrorPrompt = Instance.new("ProximityPrompt")
	mirrorPrompt.Name = "MirrorTrainPrompt"
	mirrorPrompt.ActionText = "ซ้อมพองครีบกับกระจก (+ATK/+EXP)"
	mirrorPrompt.ObjectText = "แท่นฝึกซ้อมปลากัด"
	mirrorPrompt.KeyboardKeyCode = Enum.KeyCode.E
	mirrorPrompt.HoldDuration = 0
	mirrorPrompt.MaxActivationDistance = 10
	mirrorPrompt.Parent = base

	local currentPrompt = Instance.new("ProximityPrompt")
	currentPrompt.Name = "CurrentTrainPrompt"
	currentPrompt.ActionText = "ซ้อมว่ายทวนน้ำ (+SPD/+HP/+EXP)"
	currentPrompt.ObjectText = "แท่นฝึกซ้อมปลากัด"
	currentPrompt.KeyboardKeyCode = Enum.KeyCode.R
	currentPrompt.UIOffset = Vector2.new(0, 68)
	currentPrompt.HoldDuration = 0
	currentPrompt.MaxActivationDistance = 10
	currentPrompt.Parent = base

	model.PrimaryPart = base
	model.Parent = parent
	return {
		Model = model,
		MirrorPrompt = mirrorPrompt,
		CurrentPrompt = currentPrompt,
	}
end

local function BuildPrivateFarmPavilion(parent: Instance, index: number, center: Vector3)
	local farm = Instance.new("Model")
	farm.Name = "PrivateFarm_" .. tostring(index)
	local origin = CFrame.new(center)

	local deck = CreatePart(farm, {
		Name = "FarmDeck",
		Size = Vector3.new(32, 0.45, 22),
		CFrame = origin * CFrame.new(0, 0.225, 0),
		Color = Color3.fromRGB(118, 76, 46),
		Material = Enum.Material.WoodPlanks,
	})
	local trim = CreatePart(farm, {
		Name = "FarmTrim",
		Size = Vector3.new(32.6, 0.35, 22.6),
		CFrame = origin * CFrame.new(0, 0.175, 0),
		Color = Color3.fromRGB(212, 175, 78),
		Material = Enum.Material.Metal,
	})

	-- Low perimeter fence leaving a wide South entrance arch at Z = +11
	for _, seg in ipairs({
		{ Size = Vector3.new(0.45, 1.4, 22), Pos = Vector3.new(-15.7, 1.1, 0) },
		{ Size = Vector3.new(0.45, 1.4, 22), Pos = Vector3.new(15.7, 1.1, 0) },
		{ Size = Vector3.new(32, 1.4, 0.45), Pos = Vector3.new(0, 1.1, -10.7) },
		{ Size = Vector3.new(11, 1.4, 0.45), Pos = Vector3.new(-10.5, 1.1, 10.7) },
		{ Size = Vector3.new(11, 1.4, 0.45), Pos = Vector3.new(10.5, 1.1, 10.7) },
	}) do
		CreatePart(farm, {
			Name = "FarmFence",
			Size = seg.Size,
			CFrame = origin * CFrame.new(seg.Pos),
			Color = Color3.fromRGB(94, 58, 34),
			Material = Enum.Material.Wood,
		})
	end

	-- Entrance arch posts & farm owner banner at Z = +10.7
	for _, xPost in ipairs({ -4.8, 4.8 }) do
		CreatePart(farm, {
			Name = "ArchPost",
			Size = Vector3.new(0.75, 7.6, 0.75),
			CFrame = origin * CFrame.new(xPost, 3.8, 10.7),
			Color = Color3.fromRGB(94, 58, 34),
			Material = Enum.Material.Wood,
		})
	end
	local ownerSign = CreateSurfaceHeader(
		farm,
		origin * CFrame.new(0, 7.2, 10.7),
		Vector3.new(10.6, 2.2, 0.35),
		"ฟาร์มปลากัดส่วนตัว #" .. tostring(index) .. " (ว่าง)",
		"เปิดให้ผู้เล่นเข้าครอบครองอัตโนมัติ",
		Color3.fromRGB(248, 198, 72)
	)

	-- 10 individual rearing tanks (5 West wing facing East, 5 East wing facing West)
	local tanks = {}
	for row = 1, 5 do
		local zOff = -6.8 + (row - 1) * 3.4
		local westTank = BuildRearingTankSlot(farm, (row - 1) * 2 + 1, origin * CFrame.new(-10.6, 0.45, zOff))
		local eastTank = BuildRearingTankSlot(farm, (row - 1) * 2 + 2, origin * CFrame.new(10.6, 0.45, zOff) * CFrame.Angles(0, math.pi, 0))
		table.insert(tanks, westTank)
		table.insert(tanks, eastTank)
	end

	local breedingTank = BuildBreedingTank(farm, origin * CFrame.new(0, 0.45, -6.0))
	local trainingStation = BuildTrainingStation(farm, origin * CFrame.new(0, 0.45, 5.4))

	farm.PrimaryPart = deck
	farm.Parent = parent

	return {
		Index = index,
		Center = center,
		Model = farm,
		Deck = deck,
		Trim = trim,
		OwnerSign = ownerSign,
		Tanks = tanks,
		BreedingTank = breedingTank,
		TrainingStation = trainingStation,
		Owner = nil,
		SwimPhase = index * 0.7,
	}
end

local function GetColorSignature(betta): string
	if not betta or not betta.Color then
		return ""
	end
	return string.format("%d_%d_%d", betta.Color.R or 0, betta.Color.G or 0, betta.Color.B or 0)
end

local function SetTankVisualEmpty(slot, statusTitle: string, statusSub: string, careText: string?, borderColor: Color3?, bettaId: string?, canFeed: boolean?, canScoop: boolean?, scoopText: string?)
	slot.BettaId = bettaId
	slot.SpeciesKey = nil
	slot.ColorSig = nil
	if slot.FishModel then
		slot.FishModel:Destroy()
		slot.FishModel = nil
	end
	if slot.Water then
		slot.Water.Color = Color3.fromRGB(85, 185, 240)
	end
	if slot.TitleLabel then
		slot.TitleLabel.Text = statusTitle
	end
	if slot.StatsLabel then
		slot.StatsLabel.Text = statusSub
	end
	if slot.CareLabel then
		slot.CareLabel.Text = careText or ""
	end
	if slot.BorderStroke then
		slot.BorderStroke.Color = borderColor or Color3.fromRGB(80, 170, 240)
	end
	if slot.FeedPrompt then
		slot.FeedPrompt.Enabled = (canFeed == true)
	end
	if slot.ScoopPrompt then
		slot.ScoopPrompt.Enabled = (canScoop == true)
		if scoopText then
			slot.ScoopPrompt.ActionText = scoopText
		end
	end
end

local function ClearBreedingVisuals(farm)
	local bt = farm.BreedingTank
	if not bt then
		return
	end
	bt.PairSig = nil
	if bt.Parent1Model then
		bt.Parent1Model:Destroy()
		bt.Parent1Model = nil
	end
	if bt.Parent2Model then
		bt.Parent2Model:Destroy()
		bt.Parent2Model = nil
	end
	if bt.BubbleNest then
		bt.BubbleNest.Enabled = false
	end
	for _, t in ipairs(bt.SignRefs.TitleLabels) do
		t.Text = "ตู้เพาะพันธุ์ปลากัด (ว่าง)"
	end
	for _, s in ipairs(bt.SignRefs.SubLabels) do
		s.Text = "กด [E] เพื่อเลือกพ่อพันธุ์-แม่พันธุ์"
	end
	if bt.Prompt then
		bt.Prompt.ActionText = "เปิดตู้เพาะพันธุ์ปลากัด"
	end
end

local function RefreshFarmDisplay(farm, owner: Player?, profile)
	if not owner or not profile or not profile.Bettas then
		farm.Owner = nil
		for _, t in ipairs(farm.OwnerSign.TitleLabels) do
			t.Text = "ฟาร์มปลากัดส่วนตัว #" .. tostring(farm.Index) .. " (ว่าง)"
		end
		for _, s in ipairs(farm.OwnerSign.SubLabels) do
			s.Text = "รอผู้เล่นเข้าครอบครอง"
		end
		for _, slot in ipairs(farm.Tanks) do
			SetTankVisualEmpty(slot, "โหล #" .. tostring(slot.Index) .. " (ว่าง)", "รอเจ้าของฟาร์ม", "", Color3.fromRGB(80, 140, 200), nil, false, false, nil)
			if slot.FilterUnit then slot.FilterUnit.Transparency = 1 end
			if slot.ExtraPlant then slot.ExtraPlant.Transparency = 1 end
		end
		ClearBreedingVisuals(farm)
		return
	end

	farm.Owner = owner
	local upg = profile.FarmUpgrades or { TankLevel = 1, HasFilter = false, HasPlants = false, Theme = "Teak" }
	local themeCfg = (BettaConfig.FarmThemes and BettaConfig.FarmThemes[upg.Theme]) or (BettaConfig.FarmThemes and BettaConfig.FarmThemes.Teak)
	if themeCfg then
		if farm.Deck then
			farm.Deck.Color = Color3.fromRGB(themeCfg.DeckRGB[1], themeCfg.DeckRGB[2], themeCfg.DeckRGB[3])
		end
		if farm.Trim then
			farm.Trim.Color = Color3.fromRGB(themeCfg.TrimRGB[1], themeCfg.TrimRGB[2], themeCfg.TrimRGB[3])
		end
	end

	local tags = {}
	if upg.HasFilter then table.insert(tags, "กรองน้ำ") end
	if upg.HasPlants then table.insert(tags, "ไม้น้ำ") end
	if upg.HasAutoFeeder then table.insert(tags, "ออโต้ฟีด") end
	if upg.HasHeater then table.insert(tags, "โคมอุ่นน้ำ") end
	local extraStr = (#tags > 0) and table.concat(tags, " · ") or "ฟาร์มมาตรฐาน"
	for _, t in ipairs(farm.OwnerSign.TitleLabels) do
		t.Text = string.format("ฟาร์มปลากัดของ %s", owner.DisplayName)
	end
	for _, s in ipairs(farm.OwnerSign.SubLabels) do
		s.Text = string.format("ระดับ %d (%d โหล)  |  %s", upg.TankLevel or 1, DataManager.GetFarmSlots(profile), extraStr)
	end

	local activeSlots = DataManager.GetFarmSlots(profile)
	local sortedBettas = {}
	for _, b in pairs(profile.Bettas) do
		table.insert(sortedBettas, b)
	end
	table.sort(sortedBettas, function(a, b)
		if a.Id == profile.EquippedBettaId then return true end
		if b.Id == profile.EquippedBettaId then return false end
		if a.Level ~= b.Level then return a.Level > b.Level end
		return a.Name < b.Name
	end)

	for i, slot in ipairs(farm.Tanks) do
		if slot.FilterUnit then
			slot.FilterUnit.Transparency = upg.HasFilter and 0 or 1
		end
		if slot.ExtraPlant then
			slot.ExtraPlant.Transparency = upg.HasPlants and 0 or 1
		end

		if i > activeSlots then
			SetTankVisualEmpty(slot, "โหล #" .. tostring(i) .. " (ล็อก)", "อัปเกรดฟาร์มเพื่อปลดล็อก", "เปิดในเมนูอัปเกรดฟาร์ม", Color3.fromRGB(92, 98, 114), nil, false, false, nil)
		else
			local betta = sortedBettas[i]
			if not betta then
				SetTankVisualEmpty(slot, "โหล #" .. tostring(i) .. " (ว่าง)", "ยังไม่มีปลากัดในช่องนี้", "ซื้อหรือเพาะพันธุ์เพิ่มได้", Color3.fromRGB(72, 136, 198), nil, false, false, nil)
			else
				local loc = DataManager.GetBettaLocation(profile, betta.Id)
				if loc == "Jar" then
					SetTankVisualEmpty(
						slot,
						"[อยู่ในโหลพกพา] " .. betta.Name,
						"Lv." .. tostring(betta.Level) .. "  |  กำลังถืออยู่ในมือ",
						"กด [R] หรือ [J] เพื่อใส่กลับลงโหล",
						Color3.fromRGB(248, 198, 72),
						betta.Id,
						false,
						true,
						"ใส่ " .. betta.Name .. " กลับลงโหล"
					)
				elseif loc == "Breeding" then
					SetTankVisualEmpty(
						slot,
						"[อยู่ในตู้เพาะพันธุ์] " .. betta.Name,
						"Lv." .. tostring(betta.Level) .. "  |  กำลังผสมพันธุ์",
						"ดูได้ที่ตู้เพาะพันธุ์ด้านหลัง",
						Color3.fromRGB(242, 138, 178),
						betta.Id,
						false,
						false,
						nil
					)
				elseif loc == "Arena" then
					SetTankVisualEmpty(
						slot,
						"[กำลังประลอง] " .. betta.Name,
						"Lv." .. tostring(betta.Level) .. "  |  อยู่ในสนามแข่ง",
						"โหลจะว่างจนกว่าแข่งจบ",
						Color3.fromRGB(238, 86, 94),
						betta.Id,
						false,
						false,
						nil
					)
				else
					-- Physically inside Farm Tank!
					slot.BettaId = betta.Id
					local isPrimary = (betta.Id == profile.EquippedBettaId)
					local clean = math.clamp(math.floor((betta.Care and betta.Care.Cleanliness) or 95), 0, 100)
					if slot.Water then
						slot.Water.Color = (clean < 40) and Color3.fromRGB(108, 168, 128) or Color3.fromRGB(85, 185, 240)
					end
					if slot.TitleLabel then
						slot.TitleLabel.Text = (isPrimary and "[ตัวหลัก] " or "") .. betta.Name
					end
					if slot.StatsLabel then
						slot.StatsLabel.Text = string.format("Lv.%d  HP:%d  ATK:%d  DEF:%d  SPD:%d", betta.Level, betta.Stats.HP, betta.Stats.ATK, betta.Stats.DEF, betta.Stats.SPD)
					end
					if slot.CareLabel then
						slot.CareLabel.Text = string.format("อิ่ม %d%% | คึก %d%% | น้ำใส %d%%", math.floor(betta.Care.Hunger or 90), math.floor(betta.Care.Mood or 90), clean)
					end
					if slot.BorderStroke then
						slot.BorderStroke.Color = isPrimary and Color3.fromRGB(248, 198, 72) or Color3.fromRGB(78, 188, 248)
					end
					if slot.FeedPrompt then
						slot.FeedPrompt.Enabled = true
						slot.FeedPrompt.ObjectText = betta.Name
						slot.FeedPrompt.ActionText = "ให้อาหาร " .. betta.Name
					end
					if slot.ScoopPrompt then
						slot.ScoopPrompt.Enabled = true
						slot.ScoopPrompt.ObjectText = betta.Name
						slot.ScoopPrompt.ActionText = "ตัก " .. betta.Name .. " ใส่โหลพกพา"
					end

					local colorSig = GetColorSignature(betta)
					local ageVal = (betta.Care and betta.Care.Age) or 1
					local needsRebuild = (not slot.FishModel)
						or (not slot.FishModel.Parent)
						or (slot.SpeciesKey ~= betta.Species)
						or (slot.ColorSig ~= colorSig)
						or (slot.AgeVal ~= ageVal)

					if needsRebuild then
						if slot.FishModel then
							slot.FishModel:Destroy()
						end
						local fishModel = BettaModelBuilder.CreateFishModel(betta, 1.15)
						fishModel.Parent = slot.Model
						slot.FishModel = fishModel
						slot.SpeciesKey = betta.Species
						slot.ColorSig = colorSig
						slot.AgeVal = ageVal
					end
				end
			end
		end
	end

	-- Update separate Physical Breeding Tank
	local bt = farm.BreedingTank
	if bt and bt.Water and bt.Model then
		local heaterPart = bt.Model:FindFirstChild("HeaterLampPart")
		if upg.HasHeater then
			if not heaterPart then
				heaterPart = CreatePart(bt.Model, {
					Name = "HeaterLampPart",
					Shape = Enum.PartType.Ball,
					Size = Vector3.new(0.6, 0.6, 0.6),
					CFrame = bt.Water.CFrame * CFrame.new(2.2, 1.8, 0),
					Color = Color3.fromRGB(255, 165, 92),
					Material = Enum.Material.SmoothPlastic,
					CanCollide = false,
				})
				local hLight = Instance.new("PointLight")
				hLight.Color = Color3.fromRGB(255, 165, 92)
				hLight.Range = 9
				hLight.Brightness = 0.35
				hLight.Parent = heaterPart
			end
		elseif heaterPart then
			heaterPart:Destroy()
		end
	end
	local bState = profile.Breeding
	if bt and bState and (bState.Status == "Breeding" or bState.Status == "Ready") then
		local p1 = bState.Parent1Id and profile.Bettas[bState.Parent1Id]
		local p2 = bState.Parent2Id and profile.Bettas[bState.Parent2Id]
		if p1 and p2 then
			local sig = p1.Id .. "_" .. p2.Id
			if bt.PairSig ~= sig then
				ClearBreedingVisuals(farm)
				bt.PairSig = sig
				bt.Parent1Model = BettaModelBuilder.CreateFishModel(p1, 1.1)
				bt.Parent1Model.Parent = bt.Model
				bt.Parent2Model = BettaModelBuilder.CreateFishModel(p2, 1.1)
				bt.Parent2Model.Parent = bt.Model
			end
			if bt.BubbleNest then
				bt.BubbleNest.Enabled = true
			end
			local rem = math.max(0, (bState.HatchAt or 0) - os.time())
			for _, t in ipairs(bt.SignRefs.TitleLabels) do
				t.Text = string.format("เพาะพันธุ์: %s x %s", p1.Name, p2.Name)
			end
			for _, s in ipairs(bt.SignRefs.SubLabels) do
				s.Text = (rem <= 0 or bState.Status == "Ready") and "ฟักไข่แล้ว! กด [E] รับลูกปลา" or string.format("กำลังผสมพันธุ์... เหลือ %d วินาที", rem)
			end
			if bt.Prompt then
				bt.Prompt.ActionText = (rem <= 0 or bState.Status == "Ready") and "รับลูกปลากัด!" or "ดูตู้เพาะพันธุ์"
			end
		else
			ClearBreedingVisuals(farm)
		end
	else
		ClearBreedingVisuals(farm)
	end
end

function TankManager.Initialize(callbacksOrFn)
	if typeof(callbacksOrFn) == "function" then
		Callbacks = { OnFeed = callbacksOrFn }
	elseif typeof(callbacksOrFn) == "table" then
		Callbacks = callbacksOrFn
	else
		Callbacks = {}
	end

	local tanksFolder = Workspace:FindFirstChild("Tanks")
	if not tanksFolder then
		tanksFolder = Instance.new("Folder")
		tanksFolder.Name = "Tanks"
		tanksFolder.Parent = Workspace
	end

	tanksFolder:ClearAllChildren()
	table.clear(FarmsList)

	for _, spec in ipairs(FARM_PLOT_SPECS) do
		local farm = BuildPrivateFarmPavilion(tanksFolder, spec.Index, spec.Center)

		for _, slot in ipairs(farm.Tanks) do
			if slot.FeedPrompt then
				slot.FeedPrompt.Triggered:Connect(function(triggerPlayer)
					if farm.Owner ~= triggerPlayer then
						NotifyPlayer(triggerPlayer, "ฟาร์มนี้เป็นของ " .. (farm.Owner and farm.Owner.DisplayName or "ผู้เล่นอื่น"), true)
						return
					end
					if Callbacks.OnFeed and slot.BettaId then
						Callbacks.OnFeed(triggerPlayer, slot.BettaId)
					end
				end)
			end
			if slot.ScoopPrompt then
				slot.ScoopPrompt.Triggered:Connect(function(triggerPlayer)
					if farm.Owner ~= triggerPlayer then
						NotifyPlayer(triggerPlayer, "คุณไม่สามารถตักปลาของผู้อื่นได้", true)
						return
					end
					if Callbacks.OnScoopOrReturn and slot.BettaId then
						Callbacks.OnScoopOrReturn(triggerPlayer, slot.BettaId)
					end
				end)
			end
		end

		if farm.BreedingTank and farm.BreedingTank.Prompt then
			farm.BreedingTank.Prompt.Triggered:Connect(function(triggerPlayer)
				if farm.Owner ~= triggerPlayer then
					NotifyPlayer(triggerPlayer, "ตู้เพาะพันธุ์นี้เป็นของ " .. (farm.Owner and farm.Owner.DisplayName or "ผู้เล่นอื่น"), true)
					return
				end
				if Callbacks.OnBreedingInteract then
					Callbacks.OnBreedingInteract(triggerPlayer)
				end
			end)
		end

		if farm.TrainingStation then
			if farm.TrainingStation.MirrorPrompt then
				farm.TrainingStation.MirrorPrompt.Triggered:Connect(function(triggerPlayer)
					if farm.Owner ~= triggerPlayer then
						NotifyPlayer(triggerPlayer, "แท่นฝึกนี้เป็นของผู้อื่น", true)
						return
					end
					if Callbacks.OnTrain then
						Callbacks.OnTrain(triggerPlayer, "Mirror")
					end
				end)
			end
			if farm.TrainingStation.CurrentPrompt then
				farm.TrainingStation.CurrentPrompt.Triggered:Connect(function(triggerPlayer)
					if farm.Owner ~= triggerPlayer then
						NotifyPlayer(triggerPlayer, "แท่นฝึกนี้เป็นของผู้อื่น", true)
						return
					end
					if Callbacks.OnTrain then
						Callbacks.OnTrain(triggerPlayer, "Current")
					end
				end)
			end
		end

		RefreshFarmDisplay(farm, nil, nil)
		table.insert(FarmsList, farm)
	end

	if HeartbeatConn then
		HeartbeatConn:Disconnect()
	end
	local lastTextSync = 0
	HeartbeatConn = RunService.Heartbeat:Connect(function(dt)
		local nowClock = os.clock()
		local updateBreedCountdown = (nowClock - lastTextSync) >= 1.0
		if updateBreedCountdown then
			lastTextSync = nowClock
		end

		for _, farm in ipairs(FarmsList) do
			-- Animate fishes inside Private Farm Tanks
			for _, slot in ipairs(farm.Tanks) do
				if slot.FishModel and slot.FishModel.PrimaryPart and slot.Water then
					slot.SwimPhase += dt * 1.2
					local p = slot.SwimPhase
					local wCF = slot.Water.CFrame
					local localPos = Vector3.new(math.sin(p * 1.4) * 0.55, math.sin(p * 1.7) * 0.35, math.sin(p) * 1.15)
					local pN = p + 0.08
					local nextPos = Vector3.new(math.sin(pN * 1.4) * 0.55, math.sin(pN * 1.7) * 0.35, math.sin(pN) * 1.15)
					slot.FishModel:PivotTo(CFrame.lookAt(wCF:PointToWorldSpace(localPos), wCF:PointToWorldSpace(nextPos)))
				end
			end

			-- Animate parents inside Physical Breeding Tank
			local bt = farm.BreedingTank
			if bt and bt.Water then
				farm.SwimPhase += dt * 1.05
				local p = farm.SwimPhase
				local wCF = bt.Water.CFrame
				if bt.Parent1Model and bt.Parent1Model.PrimaryPart then
					local pos = wCF:PointToWorldSpace(Vector3.new(-1.2 + math.sin(p) * 0.9, math.sin(p * 1.5) * 0.35, math.cos(p) * 0.7))
					local nxt = wCF:PointToWorldSpace(Vector3.new(-1.2 + math.sin(p + 0.1) * 0.9, math.sin((p + 0.1) * 1.5) * 0.35, math.cos(p + 0.1) * 0.7))
					bt.Parent1Model:PivotTo(CFrame.lookAt(pos, nxt))
				end
				if bt.Parent2Model and bt.Parent2Model.PrimaryPart then
					local pos = wCF:PointToWorldSpace(Vector3.new(1.2 - math.sin(p) * 0.9, math.cos(p * 1.4) * 0.35, -math.cos(p) * 0.7))
					local nxt = wCF:PointToWorldSpace(Vector3.new(1.2 - math.sin(p + 0.1) * 0.9, math.cos((p + 0.1) * 1.4) * 0.35, -math.cos(p + 0.1) * 0.7))
					bt.Parent2Model:PivotTo(CFrame.lookAt(pos, nxt))
				end
			end

			-- Live countdown text tick on Breeding Tank signboard
			if updateBreedCountdown and farm.Owner then
				local profile = PlayerProfiles[farm.Owner.UserId]
				if profile and profile.Breeding and profile.Breeding.Status == "Breeding" then
					local rem = math.max(0, (profile.Breeding.HatchAt or 0) - os.time())
					for _, s in ipairs(bt.SignRefs.SubLabels) do
						s.Text = (rem <= 0) and "ฟักไข่แล้ว! กด [E] รับลูกปลา" or string.format("กำลังผสมพันธุ์... เหลือ %d วินาที", rem)
					end
				end
			end
		end
	end)
end

function TankManager.AssignTank(player: Player, profile)
	PlayerProfiles[player.UserId] = profile
	if PlayerFarmMap[player.UserId] then
		TankManager.UpdatePlayerTank(player, profile)
		return PlayerFarmMap[player.UserId]
	end

	local chosen = nil
	for _, farm in ipairs(FarmsList) do
		if farm.Owner == nil then
			chosen = farm
			break
		end
	end

	if chosen then
		chosen.Owner = player
		PlayerFarmMap[player.UserId] = chosen
		RefreshFarmDisplay(chosen, player, profile)
		return chosen
	end
	return nil
end

function TankManager.UpdatePlayerTank(player: Player, profile)
	PlayerProfiles[player.UserId] = profile
	local farm = PlayerFarmMap[player.UserId]
	if farm and profile then
		RefreshFarmDisplay(farm, player, profile)
	end
end

function TankManager.GetPlayerFarmWarpCFrame(player: Player): CFrame
	local farm = PlayerFarmMap[player.UserId]
	if farm then
		return CFrame.new(farm.Center + Vector3.new(0, 3.5, 11.5))
	end
	return CFrame.new(0, 3.5, -13.5)
end

function TankManager.SpawnFoodEffect(player: Player, foodKey: string, targetBettaId: string?)
	local farm = PlayerFarmMap[player.UserId]
	if not farm then
		return
	end
	local targetSlot = nil
	for _, slot in ipairs(farm.Tanks) do
		if slot.BettaId == targetBettaId then
			targetSlot = slot
			break
		end
	end
	targetSlot = targetSlot or farm.Tanks[1]
	if not targetSlot or not targetSlot.Water then
		return
	end

	local food = BettaConfig.Foods[foodKey]
	local rgb = (food and food.ColorRGB) or { 170, 110, 60 }
	local foodColor = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	local waterCF = targetSlot.Water.CFrame
	local topY = targetSlot.Water.Size.Y * 0.42

	for i = 1, 5 do
		local pellet = Instance.new("Part")
		pellet.Name = "FoodDrop_" .. i
		pellet.Shape = Enum.PartType.Ball
		pellet.Size = Vector3.new(0.20, 0.20, 0.20)
		pellet.Color = foodColor
		pellet.Material = Enum.Material.SmoothPlastic
		pellet.Anchored = true
		pellet.CanCollide = false
		pellet.CanQuery = false
		local offsetX = (math.random() - 0.5) * 1.4
		local offsetZ = (math.random() - 0.5) * 2.0
		pellet.CFrame = waterCF * CFrame.new(offsetX, topY, offsetZ)
		pellet.Parent = targetSlot.Model

		task.spawn(function()
			for s = 1, 18 do
				if not pellet.Parent then
					break
				end
				pellet.CFrame = pellet.CFrame * CFrame.new(0, -0.08, 0)
				pellet.Transparency = math.max(0, (s - 9) / 9)
				task.wait(0.08)
			end
			if pellet.Parent then
				pellet:Destroy()
			end
		end)
	end
end

function TankManager.ReleaseTank(player: Player)
	PlayerProfiles[player.UserId] = nil
	local farm = PlayerFarmMap[player.UserId]
	if farm then
		PlayerFarmMap[player.UserId] = nil
		RefreshFarmDisplay(farm, nil, nil)
	end
end

return TankManager
