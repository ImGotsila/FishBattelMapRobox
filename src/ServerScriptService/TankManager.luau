-- ServerScriptService/TankManager (ModuleScript)
-- Private Betta Farm Manager:
-- 4 spacious village-style player farms positioned along the scenic Northern Crescent (~160 studs away from the Arena),
-- generous 4.6-stud tank spacing, non-overlapping physical SurfaceGui stand plaques on every tank,
-- single-focus kid-friendly visual bar BillboardGui ONLY for occupied tanks, plus separate Breeding Tank & Training Station.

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

-- Positioned along the sweeping Northern Village Crescent (~160 studs from Stadium (0,0,2), 25+ studs apart!)
local FARM_PLOT_SPECS = {
	{ Index = 1, Center = Vector3.new(-92, 0, -135), YawDeg = 16 },
	{ Index = 2, Center = Vector3.new(-32, 0, -156), YawDeg = 5 },
	{ Index = 3, Center = Vector3.new(32, 0, -156), YawDeg = -5 },
	{ Index = 4, Center = Vector3.new(92, 0, -135), YawDeg = -16 },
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

-- Compact, kid-friendly floating card (hidden on empty/locked tanks, and client-filtered so ONLY the single nearest tank displays!)
local function CreateTankFocusBillboard(parent: Instance, slotIndex: number)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "TankStatus"
	billboard.Size = UDim2.fromScale(3.1, 1.25)
	billboard.StudsOffset = Vector3.new(0, 2.35, 0)
	billboard.AlwaysOnTop = false
	billboard.MaxDistance = 9.5
	billboard.Enabled = false
	billboard:SetAttribute("SlotIndex", slotIndex)
	billboard:SetAttribute("HasFish", false)
	billboard.Parent = parent

	local bg = Instance.new("Frame")
	bg.Name = "Container"
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(16, 26, 44)
	bg.BackgroundTransparency = 0.08
	bg.BorderSizePixel = 0
	bg.Parent = billboard

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.16, 0)
	corner.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Name = "BorderStroke"
	stroke.Color = Color3.fromRGB(80, 185, 250)
	stroke.Thickness = 2.4
	stroke.Parent = bg

	local title = Instance.new("TextLabel")
	title.Name = "TitleLabel"
	title.Size = UDim2.fromScale(0.92, 0.32)
	title.Position = UDim2.fromScale(0.04, 0.05)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(255, 232, 132)
	title.Text = ""
	title.Parent = bg

	local sub = Instance.new("TextLabel")
	sub.Name = "StatsLabel"
	sub.Size = UDim2.fromScale(0.92, 0.24)
	sub.Position = UDim2.fromScale(0.04, 0.37)
	sub.BackgroundTransparency = 1
	title.TextTruncate = Enum.TextTruncate.AtEnd
	sub.Font = Enum.Font.GothamBold
	sub.TextScaled = true
	sub.TextColor3 = Color3.fromRGB(190, 234, 255)
	sub.Text = ""
	sub.Parent = bg

	-- 3 kid-friendly visual mini progress bars (อิ่ม / อารมณ์ / น้ำใส) so kids don't read dense overlapping text
	local barsRow = Instance.new("Frame")
	barsRow.Name = "BarsRow"
	barsRow.Size = UDim2.fromScale(0.92, 0.30)
	barsRow.Position = UDim2.fromScale(0.04, 0.65)
	barsRow.BackgroundTransparency = 1
	barsRow.Parent = bg

	local function makeMiniBar(name: string, xPos: number, labelTxt: string, fillCol: Color3)
		local holder = Instance.new("Frame")
		holder.Name = name .. "Holder"
		holder.Size = UDim2.fromScale(0.31, 1)
		holder.Position = UDim2.fromScale(xPos, 0)
		holder.BackgroundColor3 = Color3.fromRGB(10, 16, 28)
		holder.BorderSizePixel = 0
		holder.Parent = barsRow
		local hc = Instance.new("UICorner")
		hc.CornerRadius = UDim.new(0.3, 0)
		hc.Parent = holder

		local fill = Instance.new("Frame")
		fill.Name = name .. "Fill"
		fill.Size = UDim2.fromScale(0.9, 1)
		fill.BackgroundColor3 = fillCol
		fill.BorderSizePixel = 0
		fill.Parent = holder
		local fc = Instance.new("UICorner")
		fc.CornerRadius = UDim.new(0.3, 0)
		fc.Parent = fill

		local lbl = Instance.new("TextLabel")
		lbl.Name = name .. "Text"
		lbl.Size = UDim2.fromScale(0.92, 0.86)
		lbl.Position = UDim2.fromScale(0.04, 0.07)
		lbl.BackgroundTransparency = 1
		lbl.Font = Enum.Font.GothamBold
		lbl.TextScaled = true
		lbl.TextColor3 = Color3.fromRGB(255, 255, 255)
		lbl.TextStrokeTransparency = 0.45
		lbl.Text = labelTxt
		lbl.Parent = holder
		return fill, lbl
	end

	local hungerFill, hungerTxt = makeMiniBar("Hunger", 0.00, "อิ่ม", Color3.fromRGB(64, 214, 122))
	local moodFill, moodTxt = makeMiniBar("Mood", 0.345, "อารมณ์", Color3.fromRGB(248, 172, 58))
	local cleanFill, cleanTxt = makeMiniBar("Clean", 0.69, "น้ำใส", Color3.fromRGB(68, 188, 248))

	local care = Instance.new("TextLabel")
	care.Name = "CareLabel"
	care.Size = UDim2.fromScale(0.92, 0.28)
	care.Position = UDim2.fromScale(0.04, 0.66)
	care.BackgroundTransparency = 1
	care.Font = Enum.Font.GothamBold
	care.TextScaled = true
	care.TextColor3 = Color3.fromRGB(255, 224, 138)
	care.Visible = false
	care.Text = ""
	care.Parent = bg

	return {
		Billboard = billboard,
		BorderStroke = stroke,
		TitleLabel = title,
		StatsLabel = sub,
		BarsRow = barsRow,
		CareLabel = care,
		HungerFill = hungerFill,
		HungerTxt = hungerTxt,
		MoodFill = moodFill,
		MoodTxt = moodTxt,
		CleanFill = cleanFill,
		CleanTxt = cleanTxt,
	}
end

-- Physical SurfaceGui plaque mounted flat on the inward-facing wooden tank stand (NEVER overlaps any other tank!)
local function CreateStandPlaque(parent: Instance, origin: CFrame, slotIndex: number)
	local pos = (origin * CFrame.new(1.54, 1.48, 0)).Position
	local lookTarget = (origin * CFrame.new(4.5, 1.48, 0)).Position
	local plaque = CreatePart(parent, {
		Name = "StandPlaque",
		Size = Vector3.new(3.3, 1.25, 0.10),
		CFrame = CFrame.lookAt(pos, lookTarget),
		Color = Color3.fromRGB(48, 32, 20),
		Material = Enum.Material.Wood,
		CanCollide = false,
	})

	local sg = Instance.new("SurfaceGui")
	sg.Name = "PlaqueGui"
	sg.Face = Enum.NormalId.Front
	sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	sg.PixelsPerStud = 42
	sg.Parent = plaque

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(18, 28, 46)
	bg.BorderSizePixel = 0
	bg.Parent = sg

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.12, 0)
	corner.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(80, 170, 240)
	stroke.Thickness = 4
	stroke.Parent = bg

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -12, 0.48, 0)
	title.Position = UDim2.fromScale(0, 0.06) + UDim2.fromOffset(6, 0)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(255, 232, 138)
	title.Text = "โหล #" .. tostring(slotIndex)
	title.Parent = bg

	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.new(1, -12, 0.38, 0)
	sub.Position = UDim2.fromScale(0, 0.55) + UDim2.fromOffset(6, 0)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.GothamMedium
	sub.TextScaled = true
	sub.TextColor3 = Color3.fromRGB(188, 228, 255)
	sub.Text = "ว่าง"
	sub.Parent = bg

	return {
		Stroke = stroke,
		Title = title,
		Sub = sub,
	}
end

local function CreateSurfaceHeader(parent: Instance, originCF: CFrame, sizeVec: Vector3, titleText: string, subText: string, borderColor: Color3)
	local board = CreatePart(parent, {
		Name = "FarmSignBoard",
		Size = sizeVec,
		CFrame = originCF,
		Color = Color3.fromRGB(56, 36, 22),
		Material = Enum.Material.Wood,
		CanCollide = false,
	})

	local refs = { TitleLabels = {}, SubLabels = {} }
	for _, faceId in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local sg = Instance.new("SurfaceGui")
		sg.Face = faceId
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 38
		sg.Parent = board

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.fromRGB(18, 26, 42)
		bg.BorderSizePixel = 0
		bg.Parent = sg

		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.1, 0)
		c.Parent = bg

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
		sub.TextColor3 = Color3.fromRGB(190, 232, 255)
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
		Size = Vector3.new(3.0, 2.5, 3.8),
		CFrame = origin * CFrame.new(0, 1.25, 0),
		Color = Color3.fromRGB(102, 64, 38),
		Material = Enum.Material.Wood,
	})
	CreatePart(model, {
		Name = "Trim",
		Size = Vector3.new(3.15, 0.16, 3.95),
		CFrame = origin * CFrame.new(0, 2.52, 0),
		Color = Color3.fromRGB(218, 178, 78),
		Material = Enum.Material.Metal,
	})
	CreatePart(model, {
		Name = "Gravel",
		Size = Vector3.new(2.5, 0.18, 3.35),
		CFrame = origin * CFrame.new(0, 2.7, 0),
		Color = Color3.fromRGB(198, 182, 142),
		Material = Enum.Material.Sand,
		CanCollide = false,
	})

	local filterUnit = CreatePart(model, {
		Name = "FilterUnit",
		Size = Vector3.new(0.42, 1.4, 0.42),
		CFrame = origin * CFrame.new(-0.95, 3.6, -1.35),
		Color = Color3.fromRGB(48, 56, 72),
		Material = Enum.Material.Metal,
		Transparency = 1,
		CanCollide = false,
	})

	local extraPlant = CreatePart(model, {
		Name = "ExtraPlant",
		Size = Vector3.new(0.45, 1.45, 0.45),
		CFrame = origin * CFrame.new(0.85, 3.5, 1.18) * CFrame.Angles(0, 0, math.rad(-8)),
		Color = Color3.fromRGB(52, 174, 92),
		Material = Enum.Material.Grass,
		Transparency = 1,
		CanCollide = false,
	})

	local water = CreatePart(model, {
		Name = "Water",
		Size = Vector3.new(2.5, 2.45, 3.35),
		CFrame = origin * CFrame.new(0, 4.02, 0),
		Color = Color3.fromRGB(85, 188, 244),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.88,
		CanCollide = false,
	})

	local bubbles = Instance.new("ParticleEmitter")
	bubbles.Name = "Bubbles"
	bubbles.Color = ColorSequence.new(Color3.fromRGB(220, 245, 255))
	bubbles.Size = NumberSequence.new(0.08)
	bubbles.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 1) })
	bubbles.Lifetime = NumberRange.new(0.8, 1.5)
	bubbles.Rate = 3
	bubbles.Speed = NumberRange.new(0.6, 1.3)
	bubbles.EmissionDirection = Enum.NormalId.Top
	bubbles.Parent = water

	local wallH = 2.75
	local wallY = 2.65 + wallH / 2
	for _, spec in ipairs({
		{ Name = "GlassFront", Size = Vector3.new(0.12, wallH, 3.55), Offset = Vector3.new(1.32, wallY, 0) },
		{ Name = "GlassBack", Size = Vector3.new(0.12, wallH, 3.55), Offset = Vector3.new(-1.32, wallY, 0) },
		{ Name = "GlassNorth", Size = Vector3.new(2.52, wallH, 0.12), Offset = Vector3.new(0, wallY, -1.72) },
		{ Name = "GlassSouth", Size = Vector3.new(2.52, wallH, 0.12), Offset = Vector3.new(0, wallY, 1.72) },
	}) do
		CreatePart(model, {
			Name = spec.Name,
			Size = spec.Size,
			CFrame = origin * CFrame.new(spec.Offset),
			Color = Color3.fromRGB(190, 234, 255),
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.84,
			Reflectance = 0.12,
		})
	end

	local ledStrip = CreatePart(model, {
		Name = "LEDStrip",
		Size = Vector3.new(0.50, 0.12, 3.2),
		CFrame = origin * CFrame.new(0, 5.48, 0),
		Color = Color3.fromRGB(218, 242, 255),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
	})
	local ledLight = Instance.new("PointLight")
	ledLight.Color = Color3.fromRGB(215, 242, 255)
	ledLight.Range = 6.5
	ledLight.Brightness = 0.20
	ledLight.Parent = ledStrip

	local plaqueRefs = CreateStandPlaque(model, origin, slotIndex)
	local focusRefs = CreateTankFocusBillboard(water, slotIndex)

	local feedPrompt = Instance.new("ProximityPrompt")
	feedPrompt.Name = "FeedPrompt"
	feedPrompt.ActionText = "ให้อาหารปลากัด"
	feedPrompt.ObjectText = "โหล #" .. tostring(slotIndex)
	feedPrompt.KeyboardKeyCode = Enum.KeyCode.E
	feedPrompt.HoldDuration = 0
	feedPrompt.MaxActivationDistance = 7.5
	feedPrompt.Enabled = false
	feedPrompt.Parent = stand

	local scoopPrompt = Instance.new("ProximityPrompt")
	scoopPrompt.Name = "ScoopPrompt"
	scoopPrompt.ActionText = "ตักใส่โหลพกพา"
	scoopPrompt.ObjectText = "โหล #" .. tostring(slotIndex)
	scoopPrompt.KeyboardKeyCode = Enum.KeyCode.R
	scoopPrompt.UIOffset = Vector2.new(0, 68)
	scoopPrompt.HoldDuration = 0
	scoopPrompt.MaxActivationDistance = 7.5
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
		Plaque = plaqueRefs,
		Focus = focusRefs,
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
		Size = Vector3.new(7.6, 2.4, 4.4),
		CFrame = origin * CFrame.new(0, 1.2, 0),
		Color = Color3.fromRGB(92, 50, 58),
		Material = Enum.Material.Wood,
	})
	CreatePart(model, {
		Name = "BreedTrim",
		Size = Vector3.new(7.8, 0.2, 4.6),
		CFrame = origin * CFrame.new(0, 2.45, 0),
		Color = Color3.fromRGB(244, 142, 174),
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
		Size = Vector3.new(7.0, 2.5, 3.8),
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
		{ Name = "GlassFront", Size = Vector3.new(7.2, wallH, 0.14), Offset = Vector3.new(0, wallY, 1.97) },
		{ Name = "GlassBack", Size = Vector3.new(7.2, wallH, 0.14), Offset = Vector3.new(0, wallY, -1.97) },
		{ Name = "GlassLeft", Size = Vector3.new(0.14, wallH, 3.8), Offset = Vector3.new(-3.53, wallY, 0) },
		{ Name = "GlassRight", Size = Vector3.new(0.14, wallH, 3.8), Offset = Vector3.new(3.53, wallY, 0) },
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
		origin * CFrame.new(0, 6.3, -2.05),
		Vector3.new(7.0, 1.75, 0.28),
		"ตู้เพาะพันธุ์ปลากัด",
		"กด [E] เพื่อจับคู่พ่อพันธุ์-แม่พันธุ์",
		Color3.fromRGB(242, 138, 178)
	)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BreedPrompt"
	prompt.ActionText = "เปิดตู้เพาะพันธุ์ปลากัด"
	prompt.ObjectText = "ตู้เพาะพันธุ์"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 10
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
		Size = Vector3.new(5.2, 2.2, 3.0),
		CFrame = origin * CFrame.new(0, 1.1, 0),
		Color = Color3.fromRGB(48, 62, 84),
		Material = Enum.Material.Slate,
	})
	CreatePart(model, {
		Name = "MirrorPlate",
		Size = Vector3.new(4.2, 1.8, 0.16),
		CFrame = origin * CFrame.new(0, 3.2, -1.15),
		Color = Color3.fromRGB(215, 234, 250),
		Material = Enum.Material.Metal,
		Reflectance = 0.78,
	})
	CreatePart(model, {
		Name = "TrainWater",
		Size = Vector3.new(4.2, 1.8, 2.1),
		CFrame = origin * CFrame.new(0, 3.2, 0.1),
		Color = Color3.fromRGB(78, 178, 235),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.86,
		CanCollide = false,
	})

	-- Physical SurfaceGui sign instead of floating BillboardGui so it NEVER overlaps nearby tanks!
	CreateSurfaceHeader(
		model,
		origin * CFrame.new(0, 4.9, -1.25),
		Vector3.new(5.0, 1.45, 0.24),
		"แท่นฝึกซ้อมปลากัด",
		"[E] ซ้อมกระจก (+ATK) · [R] ว่ายน้ำ (+SPD)",
		Color3.fromRGB(92, 198, 255)
	)

	local mirrorPrompt = Instance.new("ProximityPrompt")
	mirrorPrompt.Name = "MirrorTrainPrompt"
	mirrorPrompt.ActionText = "ซ้อมพองครีบกับกระจก (+ATK/+EXP)"
	mirrorPrompt.ObjectText = "แท่นฝึกซ้อมปลากัด"
	mirrorPrompt.KeyboardKeyCode = Enum.KeyCode.E
	mirrorPrompt.HoldDuration = 0
	mirrorPrompt.MaxActivationDistance = 9
	mirrorPrompt.Parent = base

	local currentPrompt = Instance.new("ProximityPrompt")
	currentPrompt.Name = "CurrentTrainPrompt"
	currentPrompt.ActionText = "ซ้อมว่ายทวนน้ำ (+SPD/+HP/+EXP)"
	currentPrompt.ObjectText = "แท่นฝึกซ้อมปลากัด"
	currentPrompt.KeyboardKeyCode = Enum.KeyCode.R
	currentPrompt.UIOffset = Vector2.new(0, 68)
	currentPrompt.HoldDuration = 0
	currentPrompt.MaxActivationDistance = 9
	currentPrompt.Parent = base

	model.PrimaryPart = base
	model.Parent = parent
	return {
		Model = model,
		MirrorPrompt = mirrorPrompt,
		CurrentPrompt = currentPrompt,
	}
end

local function BuildPrivateFarmPavilion(parent: Instance, index: number, center: Vector3, yawDeg: number?)
	local farm = Instance.new("Model")
	farm.Name = "PrivateFarm_" .. tostring(index)
	local origin = CFrame.new(center) * CFrame.Angles(0, math.rad(yawDeg or 0), 0)

	-- Spacious 38x28 wooden village farm deck
	local deck = CreatePart(farm, {
		Name = "FarmDeck",
		Size = Vector3.new(38, 0.45, 28),
		CFrame = origin * CFrame.new(0, 0.225, 0),
		Color = Color3.fromRGB(122, 78, 48),
		Material = Enum.Material.WoodPlanks,
	})
	local trim = CreatePart(farm, {
		Name = "FarmTrim",
		Size = Vector3.new(38.8, 0.35, 28.8),
		CFrame = origin * CFrame.new(0, 0.175, 0),
		Color = Color3.fromRGB(216, 178, 78),
		Material = Enum.Material.Metal,
	})

	-- Low village perimeter railing leaving a wide front entrance arch at Z = +13.7
	for _, seg in ipairs({
		{ Size = Vector3.new(0.45, 1.4, 28), Pos = Vector3.new(-18.7, 1.1, 0) },
		{ Size = Vector3.new(0.45, 1.4, 28), Pos = Vector3.new(18.7, 1.1, 0) },
		{ Size = Vector3.new(38, 1.4, 0.45), Pos = Vector3.new(0, 1.1, -13.7) },
		{ Size = Vector3.new(12.5, 1.4, 0.45), Pos = Vector3.new(-12.5, 1.1, 13.7) },
		{ Size = Vector3.new(12.5, 1.4, 0.45), Pos = Vector3.new(12.5, 1.1, 13.7) },
	}) do
		CreatePart(farm, {
			Name = "FarmFence",
			Size = seg.Size,
			CFrame = origin * CFrame.new(seg.Pos),
			Color = Color3.fromRGB(94, 58, 34),
			Material = Enum.Material.Wood,
		})
	end

	-- Thai Roofed Entrance Arch & Farm Sign at Z = +13.7
	for _, xPost in ipairs({ -5.6, 5.6 }) do
		CreatePart(farm, {
			Name = "ArchPost",
			Size = Vector3.new(0.8, 8.2, 0.8),
			CFrame = origin * CFrame.new(xPost, 4.1, 13.7),
			Color = Color3.fromRGB(94, 58, 34),
			Material = Enum.Material.Wood,
		})
		local lantern = CreatePart(farm, {
			Name = "ArchLantern",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.85, 0.95, 0.85),
			CFrame = origin * CFrame.new(xPost, 6.2, 14.4),
			Color = Color3.fromRGB(255, 218, 138),
			Material = Enum.Material.Neon,
			CanCollide = false,
		})
		local pl = Instance.new("PointLight")
		pl.Color = Color3.fromRGB(255, 214, 140)
		pl.Range = 14
		pl.Brightness = 0.25
		pl.Parent = lantern
	end
	CreatePart(farm, {
		Name = "ArchRoof",
		Size = Vector3.new(13.6, 0.45, 2.2),
		CFrame = origin * CFrame.new(0, 8.55, 13.7),
		Color = Color3.fromRGB(158, 46, 42),
		Material = Enum.Material.Slate,
	})
	local ownerSign = CreateSurfaceHeader(
		farm,
		origin * CFrame.new(0, 7.2, 13.7),
		Vector3.new(11.4, 2.2, 0.35),
		"ฟาร์มปลากัดส่วนตัว #" .. tostring(index) .. " (ว่าง)",
		"พร้อมให้ผู้เล่นเข้าครอบครองอัตโนมัติ",
		Color3.fromRGB(248, 198, 72)
	)

	-- 10 spacious individual rearing tanks (4.6 studs apart so zero visual crowding!)
	local tanks = {}
	for row = 1, 5 do
		local zOff = -9.2 + (row - 1) * 4.6
		local westTank = BuildRearingTankSlot(farm, (row - 1) * 2 + 1, origin * CFrame.new(-13.4, 0.45, zOff))
		local eastTank = BuildRearingTankSlot(farm, (row - 1) * 2 + 2, origin * CFrame.new(13.4, 0.45, zOff) * CFrame.Angles(0, math.pi, 0))
		table.insert(tanks, westTank)
		table.insert(tanks, eastTank)
	end

	local breedingTank = BuildBreedingTank(farm, origin * CFrame.new(0, 0.45, -8.4))
	local trainingStation = BuildTrainingStation(farm, origin * CFrame.new(0, 0.45, 6.8))

	farm.PrimaryPart = deck
	farm.Parent = parent

	return {
		Index = index,
		Center = center,
		Origin = origin,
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
	if not betta then
		return ""
	end
	local c = betta.Color or {}
	local dna = betta.DNA
	local dnaSig = ""
	if typeof(dna) == "table" and typeof(dna.Morph) == "table" and typeof(dna.Body) == "table" and typeof(dna.Fin) == "table" and typeof(dna.Accent) == "table" and typeof(dna.Pattern) == "table" then
		dnaSig = string.format(
			"|%s,%s|%s,%s|%s,%s|%s,%s|%s,%s",
			tostring(dna.Morph[1]),
			tostring(dna.Morph[2]),
			tostring(dna.Body[1]),
			tostring(dna.Body[2]),
			tostring(dna.Fin[1]),
			tostring(dna.Fin[2]),
			tostring(dna.Accent[1]),
			tostring(dna.Accent[2]),
			tostring(dna.Pattern[1]),
			tostring(dna.Pattern[2])
		)
	end
	return string.format("%d_%d_%d_%s%s", c.R or 0, c.G or 0, c.B or 0, tostring(betta.Pattern or ""), dnaSig)
end

local function SetTankVisualEmpty(
	slot,
	plaqueTitle: string,
	plaqueSub: string,
	focusTitle: string?,
	focusSub: string?,
	focusHint: string?,
	borderColor: Color3?,
	bettaId: string?,
	canFeed: boolean?,
	canScoop: boolean?,
	scoopText: string?,
	showFocusWhenNear: boolean?
)
	slot.BettaId = bettaId
	slot.SpeciesKey = nil
	slot.ColorSig = nil
	if slot.FishModel then
		slot.FishModel:Destroy()
		slot.FishModel = nil
	end
	if slot.Water then
		slot.Water.Color = Color3.fromRGB(85, 188, 244)
	end
	local col = borderColor or Color3.fromRGB(80, 170, 240)
	if slot.Plaque then
		slot.Plaque.Title.Text = plaqueTitle
		slot.Plaque.Sub.Text = plaqueSub
		slot.Plaque.Stroke.Color = col
	end
	if slot.Focus then
		local hasFocus = (showFocusWhenNear == true)
		slot.Focus.Billboard:SetAttribute("HasFish", hasFocus)
		slot.Focus.Billboard.Enabled = false
		slot.Focus.BorderStroke.Color = col
		slot.Focus.TitleLabel.Text = focusTitle or plaqueTitle
		slot.Focus.StatsLabel.Text = focusSub or plaqueSub
		slot.Focus.BarsRow.Visible = false
		slot.Focus.CareLabel.Visible = hasFocus
		slot.Focus.CareLabel.Text = focusHint or ""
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
		s.Text = "กด [E] เพื่อจับคู่พ่อพันธุ์-แม่พันธุ์"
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
			SetTankVisualEmpty(slot, "โหล #" .. tostring(slot.Index) .. " (ว่าง)", "รอเจ้าของฟาร์ม", nil, nil, nil, Color3.fromRGB(80, 140, 200), nil, false, false, nil, false)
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
			-- Locked slot: NO floating billboard clutter! Only neat stand plaque.
			SetTankVisualEmpty(slot, "โหล #" .. tostring(i) .. " (ล็อก)", "อัปเกรดฟาร์มเพื่อปลดล็อก", nil, nil, nil, Color3.fromRGB(92, 98, 118), nil, false, false, nil, false)
		else
			local betta = sortedBettas[i]
			if not betta then
				SetTankVisualEmpty(slot, "โหล #" .. tostring(i) .. " (ว่าง)", "พร้อมใส่ปลากัดตัวใหม่", nil, nil, nil, Color3.fromRGB(72, 136, 198), nil, false, false, nil, false)
			else
				local loc = DataManager.GetBettaLocation(profile, betta.Id)
				if loc == "Jar" then
					SetTankVisualEmpty(
						slot,
						string.format("#%d %s", i, betta.Name),
						"อยู่ในโหลพกพา · กด [R] วางคืน",
						"อยู่ในโหลพกพา: " .. betta.Name,
						"Lv." .. tostring(betta.Level) .. " · กำลังถืออยู่ในมือ",
						"กด [R] หรือ [J] เพื่อปล่อยกลับลงโหล",
						Color3.fromRGB(248, 198, 72),
						betta.Id,
						false,
						true,
						"ปล่อย " .. betta.Name .. " กลับลงโหล",
						true
					)
				elseif loc == "Breeding" then
					SetTankVisualEmpty(
						slot,
						string.format("#%d %s", i, betta.Name),
						"กำลังผสมพันธุ์ในตู้แยก",
						nil,
						nil,
						nil,
						Color3.fromRGB(242, 138, 178),
						betta.Id,
						false,
						false,
						nil,
						false
					)
				elseif loc == "Arena" then
					SetTankVisualEmpty(
						slot,
						string.format("#%d %s", i, betta.Name),
						"กำลังอยู่ในสนามแข่ง",
						nil,
						nil,
						nil,
						Color3.fromRGB(238, 86, 94),
						betta.Id,
						false,
						false,
						nil,
						false
					)
				else
					-- Physically inside Farm Tank!
					slot.BettaId = betta.Id
					local isPrimary = (betta.Id == profile.EquippedBettaId)
					local hunger = math.clamp(math.floor((betta.Care and betta.Care.Hunger) or 90), 0, 100)
					local mood = math.clamp(math.floor((betta.Care and betta.Care.Mood) or 90), 0, 100)
					local clean = math.clamp(math.floor((betta.Care and betta.Care.Cleanliness) or 95), 0, 100)
					local accent = isPrimary and Color3.fromRGB(248, 198, 72) or Color3.fromRGB(78, 188, 248)

					if slot.Water then
						slot.Water.Color = (clean < 40) and Color3.fromRGB(108, 168, 128) or Color3.fromRGB(85, 188, 244)
					end

					if slot.Plaque then
						slot.Plaque.Title.Text = string.format("%s#%d %s (Lv.%d)", isPrimary and "★ " or "", i, betta.Name, betta.Level)
						slot.Plaque.Sub.Text = string.format("เลือด %d · กัด %d · อิ่ม %d%%", betta.Stats.HP, betta.Stats.ATK, hunger)
						slot.Plaque.Stroke.Color = accent
					end

					if slot.Focus then
						slot.Focus.Billboard:SetAttribute("HasFish", true)
						slot.Focus.BorderStroke.Color = accent
						slot.Focus.TitleLabel.Text = string.format("%s%s  (Lv.%d)", isPrimary and "★ " or "", betta.Name, betta.Level)
						slot.Focus.StatsLabel.Text = string.format("เลือด %d · กัด %d · เกราะ %d · เร็ว %d", betta.Stats.HP, betta.Stats.ATK, betta.Stats.DEF, betta.Stats.SPD)
						slot.Focus.BarsRow.Visible = true
						slot.Focus.CareLabel.Visible = false

						slot.Focus.HungerFill.Size = UDim2.fromScale(math.max(0.10, hunger / 100), 1)
						slot.Focus.HungerFill.BackgroundColor3 = (hunger < 35) and Color3.fromRGB(238, 78, 78) or Color3.fromRGB(64, 214, 122)
						slot.Focus.HungerTxt.Text = string.format("อิ่ม %d%%", hunger)

						slot.Focus.MoodFill.Size = UDim2.fromScale(math.max(0.10, mood / 100), 1)
						slot.Focus.MoodFill.BackgroundColor3 = (mood < 35) and Color3.fromRGB(238, 78, 78) or Color3.fromRGB(248, 172, 58)
						slot.Focus.MoodTxt.Text = string.format("คึก %d%%", mood)

						slot.Focus.CleanFill.Size = UDim2.fromScale(math.max(0.10, clean / 100), 1)
						slot.Focus.CleanFill.BackgroundColor3 = (clean < 40) and Color3.fromRGB(168, 188, 86) or Color3.fromRGB(68, 188, 248)
						slot.Focus.CleanTxt.Text = string.format("น้ำ %d%%", clean)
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
		local farm = BuildPrivateFarmPavilion(tanksFolder, spec.Index, spec.Center, spec.YawDeg)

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
			for _, slot in ipairs(farm.Tanks) do
				if slot.FishModel and slot.FishModel.PrimaryPart and slot.Water then
					slot.SwimPhase += dt * 1.2
					local p = slot.SwimPhase
					local wCF = slot.Water.CFrame
					local localPos = Vector3.new(math.sin(p * 1.4) * 0.48, math.sin(p * 1.7) * 0.32, math.sin(p) * 0.96)
					local pN = p + 0.08
					local nextPos = Vector3.new(math.sin(pN * 1.4) * 0.48, math.sin(pN * 1.7) * 0.32, math.sin(pN) * 0.96)
					slot.FishModel:PivotTo(CFrame.lookAt(wCF:PointToWorldSpace(localPos), wCF:PointToWorldSpace(nextPos)))
				end
			end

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
	if farm and farm.Origin then
		local standPos = (farm.Origin * CFrame.new(0, 3.5, 16.5)).Position
		local lookTarget = (farm.Origin * CFrame.new(0, 3.5, 0)).Position
		return CFrame.lookAt(standPos, lookTarget)
	end
	return CFrame.lookAt(Vector3.new(0, 3.5, -108), Vector3.new(0, 3.5, -135))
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
		local offsetZ = (math.random() - 0.5) * 1.8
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
