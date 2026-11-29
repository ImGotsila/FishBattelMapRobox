-- ServerScriptService/WorldBuilder (ModuleScript)
-- Builds the 420x420 Thai Betta Village with physical SurfaceGui wooden signboards (zero floating black boxes, zero emojis),
-- immediate village sights visible from Spawn, 5 West Thai stilt houses, 4 East Market shops, Canal & Bridge, and 32+ trees.

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local SharedFolder = ReplicatedStorage:WaitForChild("Shared")
local BettaModelBuilder = require(SharedFolder:WaitForChild("BettaModelBuilder"))

local WorldBuilder = {}
local LeaderboardRowLabels = {}

local function CreatePart(parent: Instance, props)
	local part = Instance.new("Part")
	part.Name = props.Name or "Part"
	part.Shape = props.Shape or Enum.PartType.Block
	part.Size = props.Size
	part.CFrame = props.CFrame
	part.Color = props.Color or Color3.fromRGB(255, 255, 255)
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

local function CreateSurfaceSign(parent: Instance, originCF: CFrame, sizeVec: Vector3, titleText: string, subText: string, borderColor: Color3, doubleSided: boolean?)
	local board = CreatePart(parent, {
		Name = "WoodenSignBoard",
		Size = sizeVec,
		CFrame = originCF,
		Color = Color3.fromRGB(58, 36, 22),
		Material = Enum.Material.Wood,
		CanCollide = false,
	})

	local faces = { Enum.NormalId.Front }
	if doubleSided then
		table.insert(faces, Enum.NormalId.Back)
	end

	for _, faceId in ipairs(faces) do
		local sg = Instance.new("SurfaceGui")
		sg.Name = "SignGui_" .. faceId.Name
		sg.Face = faceId
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 36
		sg.Parent = board

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.fromRGB(20, 24, 36)
		bg.BorderSizePixel = 0
		bg.Parent = sg

		local stroke = Instance.new("UIStroke")
		stroke.Color = borderColor
		stroke.Thickness = 4
		stroke.Parent = bg

		local t = Instance.new("TextLabel")
		t.Size = UDim2.new(1, -16, 0.45, 0)
		t.Position = UDim2.fromScale(0, 0.06) + UDim2.fromOffset(8, 0)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.GothamBold
		t.TextScaled = true
		t.TextColor3 = Color3.fromRGB(255, 224, 128)
		t.Text = titleText
		t.Parent = bg

		local sub = Instance.new("TextLabel")
		sub.Size = UDim2.new(1, -16, 0.42, 0)
		sub.Position = UDim2.fromScale(0, 0.52) + UDim2.fromOffset(8, 0)
		sub.BackgroundTransparency = 1
		sub.Font = Enum.Font.GothamMedium
		sub.TextScaled = true
		sub.TextColor3 = Color3.fromRGB(224, 238, 255)
		sub.Text = subText
		sub.Parent = bg
	end

	return board
end

local function ConfigureAtmosphereAndEffects()
	Lighting.ClockTime = 15.2
	Lighting.Brightness = 1.55
	Lighting.ExposureCompensation = -0.25
	Lighting.GlobalShadows = true
	Lighting.EnvironmentDiffuseScale = 0.55
	Lighting.EnvironmentSpecularScale = 0.45
	Lighting.Ambient = Color3.fromRGB(52, 58, 70)
	Lighting.OutdoorAmbient = Color3.fromRGB(88, 98, 118)

	local function ensureEffect(className: string, name: string)
		local existing = Lighting:FindFirstChild(name)
		if existing and existing:IsA(className) then
			return existing
		end
		if existing then
			existing:Destroy()
		end
		local inst = Instance.new(className)
		inst.Name = name
		inst.Parent = Lighting
		return inst
	end

	local atmo = ensureEffect("Atmosphere", "SanctuaryAtmosphere")
	atmo.Density = 0.24
	atmo.Offset = 0.20
	atmo.Color = Color3.fromRGB(198, 212, 228)
	atmo.Decay = Color3.fromRGB(102, 112, 128)
	atmo.Glare = 0.08
	atmo.Haze = 1.0

	local bloom = ensureEffect("BloomEffect", "SanctuaryBloom")
	bloom.Intensity = 0.12
	bloom.Size = 18
	bloom.Threshold = 1.15

	local sunRays = ensureEffect("SunRaysEffect", "SanctuarySunRays")
	sunRays.Intensity = 0.025
	sunRays.Spread = 0.25

	local cc = ensureEffect("ColorCorrectionEffect", "SanctuaryColorGrade")
	cc.Brightness = 0
	cc.Contrast = 0.08
	cc.Saturation = 0.06
	cc.TintColor = Color3.fromRGB(252, 249, 244)

	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	if terrain and not terrain:FindFirstChild("SanctuaryClouds") then
		local clouds = Instance.new("Clouds")
		clouds.Name = "SanctuaryClouds"
		clouds.Cover = 0.45
		clouds.Density = 0.55
		clouds.Color = Color3.fromRGB(245, 240, 232)
		clouds.Parent = terrain
	end
end

local function BuildRoadLamp(parent: Instance, pos: Vector3)
	CreatePart(parent, {
		Name = "RoadLampPost",
		Size = Vector3.new(0.5, 7.2, 0.5),
		CFrame = CFrame.new(pos + Vector3.new(0, 3.6, 0)),
		Color = Color3.fromRGB(48, 52, 62),
		Material = Enum.Material.Metal,
	})
	local bulb = CreatePart(parent, {
		Name = "RoadLampBulb",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.1, 1.1, 1.1),
		CFrame = CFrame.new(pos + Vector3.new(0, 7.5, 0)),
		Color = Color3.fromRGB(255, 224, 158),
		Material = Enum.Material.SmoothPlastic,
		CanCollide = false,
	})
	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 220, 150)
	pl.Range = 20
	pl.Brightness = 0.28
	pl.Parent = bulb
end

local function BuildRoadNetwork(parent: Instance)
	CreatePart(parent, {
		Name = "VillageGrass",
		Size = Vector3.new(380, 0.12, 380),
		CFrame = CFrame.new(0, 0.06, 12),
		Color = Color3.fromRGB(68, 120, 62),
		Material = Enum.Material.LeafyGrass,
	})

	CreatePart(parent, {
		Name = "TownSquare",
		Size = Vector3.new(62, 0.22, 62),
		CFrame = CFrame.new(0, 0.11, 10),
		Color = Color3.fromRGB(132, 122, 106),
		Material = Enum.Material.Sandstone,
	})

	-- Main North-South Avenue
	CreatePart(parent, {
		Name = "AvenueNorth",
		Size = Vector3.new(10.4, 0.26, 70),
		CFrame = CFrame.new(0, 0.13, -7),
		Color = Color3.fromRGB(118, 110, 98),
		Material = Enum.Material.Cobblestone,
	})
	CreatePart(parent, {
		Name = "AvenueSouth",
		Size = Vector3.new(10.4, 0.26, 60),
		CFrame = CFrame.new(0, 0.13, 68),
		Color = Color3.fromRGB(118, 110, 98),
		Material = Enum.Material.Cobblestone,
	})

	-- Main East-West Village Road (Z = 36)
	CreatePart(parent, {
		Name = "MainEastWestRoad",
		Size = Vector3.new(196, 0.26, 10.4),
		CFrame = CFrame.new(0, 0.13, 36),
		Color = Color3.fromRGB(118, 110, 98),
		Material = Enum.Material.Cobblestone,
	})

	-- Northern Scenic Loop Road (Z = -42)
	CreatePart(parent, {
		Name = "NorthLoopRoad",
		Size = Vector3.new(172, 0.24, 8.4),
		CFrame = CFrame.new(-2, 0.12, -42),
		Color = Color3.fromRGB(114, 106, 94),
		Material = Enum.Material.Cobblestone,
	})

	-- West & East Village Lanes
	CreatePart(parent, {
		Name = "WestVillageLane",
		Size = Vector3.new(8.2, 0.24, 96),
		CFrame = CFrame.new(-60, 0.12, 4),
		Color = Color3.fromRGB(114, 106, 94),
		Material = Enum.Material.Cobblestone,
	})
	CreatePart(parent, {
		Name = "EastMarketLane",
		Size = Vector3.new(8.2, 0.24, 96),
		CFrame = CFrame.new(60, 0.12, 4),
		Color = Color3.fromRGB(114, 106, 94),
		Material = Enum.Material.Cobblestone,
	})

	for _, pos in ipairs({
		Vector3.new(-6.2, 0, 26), Vector3.new(6.2, 0, 26),
		Vector3.new(-6.2, 0, 50), Vector3.new(6.2, 0, 50),
		Vector3.new(-6.2, 0, 84), Vector3.new(6.2, 0, 84),
		Vector3.new(-24, 0, 30), Vector3.new(24, 0, 30),
		Vector3.new(-48, 0, 30), Vector3.new(48, 0, 30),
		Vector3.new(-78, 0, 30), Vector3.new(78, 0, 30),
		Vector3.new(-32, 0, -37), Vector3.new(32, 0, -37),
	}) do
		BuildRoadLamp(parent, pos)
	end

	-- Physical wooden Village Signpost near Spawn (angled toward player)
	local signStand = CreatePart(parent, {
		Name = "VillageSignPost",
		Size = Vector3.new(0.6, 4.4, 0.6),
		CFrame = CFrame.new(10.5, 2.2, 30) * CFrame.Angles(0, math.rad(-25), 0),
		Color = Color3.fromRGB(102, 64, 36),
		Material = Enum.Material.Wood,
	})
	CreateSurfaceSign(
		parent,
		signStand.CFrame * CFrame.new(0, 2.3, 0),
		Vector3.new(7.4, 3.0, 0.35),
		"ป้ายบอกทางหมู่บ้านปลากัด",
		"ซ้าย: หมู่บ้านเรือนไทย | ขวา: ตลาดร้านค้า | ตรงไป: สนามกัดปลา",
		Color3.fromRGB(245, 195, 75),
		true
	)
end

local function BuildThaiHouse(parent: Instance, origin: CFrame, name: string, roofColor: Color3, interactiveCallback)
	local house = Instance.new("Model")
	house.Name = name

	local deck = CreatePart(house, {
		Name = "DeckFloor",
		Size = Vector3.new(14, 0.5, 14),
		CFrame = origin * CFrame.new(0, 2.2, 0),
		Color = Color3.fromRGB(118, 74, 44),
		Material = Enum.Material.WoodPlanks,
	})
	for _, xOff in ipairs({ -6.2, 0, 6.2 }) do
		for _, zOff in ipairs({ -6.2, 6.2 }) do
			CreatePart(house, {
				Name = "Stilt",
				Size = Vector3.new(0.85, 2.2, 0.85),
				CFrame = origin * CFrame.new(xOff, 1.1, zOff),
				Color = Color3.fromRGB(84, 52, 30),
				Material = Enum.Material.Wood,
			})
		end
	end

	for step = 0, 3 do
		CreatePart(house, {
			Name = "Stair_" .. step,
			Size = Vector3.new(4.2, 0.5, 1.0),
			CFrame = origin * CFrame.new(0, 0.25 + step * 0.5, 9.6 - step * 0.9),
			Color = Color3.fromRGB(110, 68, 40),
			Material = Enum.Material.WoodPlanks,
		})
	end

	CreatePart(house, {
		Name = "CabinBody",
		Size = Vector3.new(12, 6.2, 9.5),
		CFrame = origin * CFrame.new(0, 5.5, -1.5),
		Color = Color3.fromRGB(132, 86, 52),
		Material = Enum.Material.WoodPlanks,
	})

	CreatePart(house, {
		Name = "FrontDoor",
		Size = Vector3.new(2.6, 4.4, 0.2),
		CFrame = origin * CFrame.new(0, 4.7, 3.32),
		Color = Color3.fromRGB(76, 46, 26),
		Material = Enum.Material.Wood,
	})
	for _, xOff in ipairs({ -3.6, 3.6 }) do
		CreatePart(house, {
			Name = "WarmWindow",
			Size = Vector3.new(2.0, 2.2, 0.2),
			CFrame = origin * CFrame.new(xOff, 5.6, 3.32),
			Color = Color3.fromRGB(255, 218, 138),
			Material = Enum.Material.Neon,
		})
	end

	for _, xOff in ipairs({ -6.2, 6.2 }) do
		CreatePart(house, {
			Name = "VerandaPost",
			Size = Vector3.new(0.65, 6.4, 0.65),
			CFrame = origin * CFrame.new(xOff, 5.6, 6.2),
			Color = Color3.fromRGB(92, 54, 32),
			Material = Enum.Material.Wood,
		})
	end

	for _, side in ipairs({ { X = -4.2, Roll = 28 }, { X = 4.2, Roll = -28 } }) do
		CreatePart(house, {
			Name = "RoofSlope",
			Size = Vector3.new(9.2, 0.4, 16.4),
			CFrame = origin * CFrame.new(side.X, 10.2, 0) * CFrame.Angles(0, 0, math.rad(side.Roll)),
			Color = roofColor,
			Material = Enum.Material.Slate,
		})
	end
	CreatePart(house, {
		Name = "GoldRidge",
		Size = Vector3.new(0.55, 0.55, 16.8),
		CFrame = origin * CFrame.new(0, 12.2, 0),
		Color = Color3.fromRGB(238, 188, 66),
		Material = Enum.Material.Metal,
	})

	if interactiveCallback then
		CreateSurfaceSign(
			house,
			origin * CFrame.new(0, 9.2, 6.4),
			Vector3.new(8.2, 2.2, 0.35),
			"บ้านนักเพาะปลากัด (บ้านของคุณ)",
			"กด [E] พักผ่อนฟื้นฟูปลากัด 100%",
			Color3.fromRGB(115, 235, 165),
			true
		)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "RestPrompt"
		prompt.ActionText = "พักผ่อนฟื้นฟูปลากัดทุกตัว 100%"
		prompt.ObjectText = "บ้านของคุณ"
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 15
		prompt.Parent = deck
		prompt.Triggered:Connect(interactiveCallback)
	end

	house.PrimaryPart = deck
	house.Parent = parent
end

local function BuildShopkeeperNPC(parent: Instance, origin: CFrame, shirtColor: Color3, nameText: string)
	local npc = Instance.new("Model")
	npc.Name = "Shopkeeper_" .. nameText
	CreatePart(npc, {
		Name = "Torso",
		Size = Vector3.new(1.8, 2.0, 0.9),
		CFrame = origin * CFrame.new(0, 3.4, -0.5),
		Color = shirtColor,
	})
	CreatePart(npc, {
		Name = "Head",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.2, 1.2, 1.2),
		CFrame = origin * CFrame.new(0, 5.0, -0.5),
		Color = Color3.fromRGB(242, 200, 166),
	})
	npc.Parent = parent
end

local function BuildMarketBuilding(parent: Instance, origin: CFrame, name: string, roofColor: Color3, titleText: string, subText: string, promptAction: string, shirtColor: Color3, onTrigger, showFishes: boolean?)
	local bldg = Instance.new("Model")
	bldg.Name = name

	local floor = CreatePart(bldg, {
		Name = "ShopFloor",
		Size = Vector3.new(14, 0.5, 12),
		CFrame = origin * CFrame.new(0, 0.25, 0),
		Color = Color3.fromRGB(148, 132, 110),
		Material = Enum.Material.WoodPlanks,
	})
	local counter = CreatePart(bldg, {
		Name = "Counter",
		Size = Vector3.new(10.5, 2.4, 2.2),
		CFrame = origin * CFrame.new(0, 1.6, 2.8),
		Color = Color3.fromRGB(108, 66, 38),
		Material = Enum.Material.Wood,
	})
	CreatePart(bldg, {
		Name = "BackWall",
		Size = Vector3.new(13.2, 6.2, 0.8),
		CFrame = origin * CFrame.new(0, 3.6, -5.2),
		Color = Color3.fromRGB(122, 82, 54),
		Material = Enum.Material.WoodPlanks,
	})

	for _, xOff in ipairs({ -6.0, 6.0 }) do
		for _, zOff in ipairs({ -5.0, 5.0 }) do
			CreatePart(bldg, {
				Name = "CornerPost",
				Size = Vector3.new(0.75, 6.8, 0.75),
				CFrame = origin * CFrame.new(xOff, 3.9, zOff),
				Color = Color3.fromRGB(88, 52, 30),
				Material = Enum.Material.Wood,
			})
		end
	end

	for _, side in ipairs({ { Z = -3.4, Pitch = 22 }, { Z = 3.4, Pitch = -22 } }) do
		CreatePart(bldg, {
			Name = "MarketRoof",
			Size = Vector3.new(15.6, 0.4, 7.8),
			CFrame = origin * CFrame.new(0, 8.2, side.Z) * CFrame.Angles(math.rad(side.Pitch), 0, 0),
			Color = roofColor,
			Material = Enum.Material.Slate,
		})
	end

	BuildShopkeeperNPC(bldg, origin, shirtColor, name)

	if showFishes then
		for i, sp in ipairs({ "Plakat", "Halfmoon", "KoiGalaxy" }) do
			local f = BettaModelBuilder.CreateFishModel({
				Name = "MarketSample_" .. i,
				Species = sp,
				Color = (i == 1 and { R = 235, G = 52, B = 72 }) or (i == 2 and { R = 52, G = 165, B = 248 }) or { R = 185, G = 72, B = 245 },
			}, 0.9, true)
			f:PivotTo(origin * CFrame.new((i - 2) * 3.0, 3.4, 2.8) * CFrame.Angles(0, math.rad(90), 0))
			f.Parent = bldg
		end
	end

	CreateSurfaceSign(
		bldg,
		origin * CFrame.new(0, 7.2, 5.3),
		Vector3.new(10.5, 2.4, 0.35),
		titleText,
		subText,
		Color3.fromRGB(248, 195, 75),
		true
	)

	if onTrigger then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "InteractPrompt"
		prompt.ActionText = promptAction
		prompt.ObjectText = titleText
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 15
		prompt.Parent = counter
		prompt.Triggered:Connect(onTrigger)
	end

	bldg.PrimaryPart = floor
	bldg.Parent = parent
end

local function BuildThaiFightingPavilion(parent: Instance)
	local pavilion = Instance.new("Model")
	pavilion.Name = "ThaiFightingPavilion"
	local origin = CFrame.new(0, 0, 2)

	for _, pos in ipairs({
		Vector3.new(-13.4, 0, -5.4),
		Vector3.new(13.4, 0, -5.4),
		Vector3.new(-13.4, 0, 9.4),
		Vector3.new(13.4, 0, 9.4),
	}) do
		CreatePart(pavilion, {
			Name = "ColumnPlinth",
			Size = Vector3.new(1.8, 1.0, 1.8),
			CFrame = origin * CFrame.new(pos + Vector3.new(0, 0.5, 0)),
			Color = Color3.fromRGB(142, 134, 124),
			Material = Enum.Material.Concrete,
		})
		CreatePart(pavilion, {
			Name = "PavilionColumn",
			Size = Vector3.new(1.1, 12.2, 1.1),
			CFrame = origin * CFrame.new(pos + Vector3.new(0, 6.6, 0)),
			Color = Color3.fromRGB(104, 62, 34),
			Material = Enum.Material.Wood,
		})
	end

	for _, zOff in ipairs({ -5.4, 9.4 }) do
		CreatePart(pavilion, {
			Name = "CrossBeam",
			Size = Vector3.new(28.4, 0.9, 1.1),
			CFrame = origin * CFrame.new(0, 12.8, zOff),
			Color = Color3.fromRGB(94, 54, 30),
			Material = Enum.Material.Wood,
		})
	end

	for _, side in ipairs({ { Z = -4.2, Pitch = 22 }, { Z = 8.2, Pitch = -22 } }) do
		CreatePart(pavilion, {
			Name = "LowerRoofSlope",
			Size = Vector3.new(30.6, 0.4, 10.6),
			CFrame = origin * CFrame.new(0, 14.5, side.Z) * CFrame.Angles(math.rad(side.Pitch), 0, 0),
			Color = Color3.fromRGB(152, 38, 38),
			Material = Enum.Material.Slate,
		})
	end

	for _, side in ipairs({ { Z = -1.1, Pitch = 28 }, { Z = 5.1, Pitch = -28 } }) do
		CreatePart(pavilion, {
			Name = "UpperRoofSlope",
			Size = Vector3.new(24.0, 0.4, 7.2),
			CFrame = origin * CFrame.new(0, 16.8, side.Z) * CFrame.Angles(math.rad(side.Pitch), 0, 0),
			Color = Color3.fromRGB(172, 46, 42),
			Material = Enum.Material.Slate,
		})
	end

	CreatePart(pavilion, {
		Name = "PavilionGoldRidge",
		Size = Vector3.new(24.8, 0.65, 0.65),
		CFrame = origin * CFrame.new(0, 18.4, 2.0),
		Color = Color3.fromRGB(240, 192, 68),
		Material = Enum.Material.Metal,
	})

	for _, xOff in ipairs({ -12.4, 12.4 }) do
		CreatePart(pavilion, {
			Name = "ChofahFinial",
			Size = Vector3.new(0.5, 2.4, 0.5),
			CFrame = origin * CFrame.new(xOff, 19.3, 2.0) * CFrame.Angles(0, 0, math.rad((xOff < 0) and 22 or -22)),
			Color = Color3.fromRGB(245, 200, 72),
			Material = Enum.Material.Metal,
		})
	end

	for i, xOff in ipairs({ -11.4, 11.4 }) do
		for _, zOff in ipairs({ -5.2, 9.2 }) do
			CreatePart(pavilion, {
				Name = "LanternCord_" .. i,
				Size = Vector3.new(0.1, 1.6, 0.1),
				CFrame = origin * CFrame.new(xOff, 11.8, zOff),
				Color = Color3.fromRGB(45, 38, 32),
				CanCollide = false,
			})
			local lantern = CreatePart(pavilion, {
				Name = "PaperLantern_" .. i,
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(1.05, 1.25, 1.05),
				CFrame = origin * CFrame.new(xOff, 10.7, zOff),
				Color = Color3.fromRGB(255, 205, 128),
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
			})
			local pl = Instance.new("PointLight")
			pl.Color = Color3.fromRGB(255, 208, 125)
			pl.Range = 16
			pl.Brightness = 0.25
			pl.Parent = lantern
		end
	end

	CreatePart(pavilion, {
		Name = "RedCornerBanner",
		Size = Vector3.new(0.2, 5.2, 1.8),
		CFrame = origin * CFrame.new(-13.4, 8.6, 2.0),
		Color = Color3.fromRGB(215, 48, 62),
		Material = Enum.Material.Fabric,
		CanCollide = false,
	})
	CreatePart(pavilion, {
		Name = "BlueCornerBanner",
		Size = Vector3.new(0.2, 5.2, 1.8),
		CFrame = origin * CFrame.new(13.4, 8.6, 2.0),
		Color = Color3.fromRGB(48, 128, 232),
		Material = Enum.Material.Fabric,
		CanCollide = false,
	})

	-- High Roof Crest Sign & Rear Esports Arena Backdrop (100% clear of STADIUM_CAM_CF sightline)
	CreateSurfaceSign(
		pavilion,
		origin * CFrame.new(0, 15.8, 9.6),
		Vector3.new(13.6, 2.2, 0.36),
		"สังเวียนปลากัดแชมเปี้ยน — GRAND ARENA",
		"ศึกสายเลือดปลากัดไทย 1v1 · รางวัลโบนัสชนะต่อเนื่อง + สเตตัสแชมป์",
		Color3.fromRGB(248, 198, 72),
		true
	)

	CreatePart(pavilion, {
		Name = "BackdropPillarL",
		Size = Vector3.new(0.9, 9.2, 0.9),
		CFrame = origin * CFrame.new(-10.2, 4.6, -13.6),
		Color = Color3.fromRGB(94, 54, 30),
		Material = Enum.Material.Wood,
	})
	CreatePart(pavilion, {
		Name = "BackdropPillarR",
		Size = Vector3.new(0.9, 9.2, 0.9),
		CFrame = origin * CFrame.new(10.2, 4.6, -13.6),
		Color = Color3.fromRGB(94, 54, 30),
		Material = Enum.Material.Wood,
	})
	CreateSurfaceSign(
		pavilion,
		origin * CFrame.new(0, 6.4, -13.6),
		Vector3.new(19.6, 4.4, 0.45),
		"ชิงเจ้าสังเวียนปลากัดไทย · 1v1 CHAMPIONSHIP",
		"กติกา: ตักปลา [J] · ปล่อยมุมแดง/น้ำเงิน [E] · นับถอยหลัง 5 วิ · กดสกิล [1]/[2]",
		Color3.fromRGB(248, 198, 72),
		true
	)

	-- Festival Pennant Flag Strings high along left, right, and rear pavilion edges
	local pennantCols = {
		Color3.fromRGB(248, 198, 72),
		Color3.fromRGB(224, 58, 74),
		Color3.fromRGB(58, 168, 245),
		Color3.fromRGB(64, 204, 132),
	}
	for idx = 0, 7 do
		local zPos = -4.2 + idx * 1.85
		for _, xEdge in ipairs({ -13.4, 13.4 }) do
			CreatePart(pavilion, {
				Name = "SidePennant_" .. tostring(idx),
				Size = Vector3.new(0.14, 0.9, 1.0),
				CFrame = origin * CFrame.new(xEdge, 11.7, zPos),
				Color = pennantCols[(idx % #pennantCols) + 1],
				Material = Enum.Material.Fabric,
				CanCollide = false,
			})
		end
	end
	for idx = 0, 12 do
		local xPos = -11.4 + idx * 1.9
		CreatePart(pavilion, {
			Name = "RearPennant_" .. tostring(idx),
			Size = Vector3.new(1.0, 0.9, 0.14),
			CFrame = origin * CFrame.new(xPos, 11.7, -5.4),
			Color = pennantCols[(idx % #pennantCols) + 1],
			Material = Enum.Material.Fabric,
			CanCollide = false,
		})
	end

	-- Flanking Arena Rule Signposts (completely outside tank view)
	for _, rSpec in ipairs({
		{ Name = "ArenaRuleLeft", Pos = Vector3.new(-17.8, 0, 8.6), Yaw = 26, Title = "วิธีลงสนาม 1v1", Sub = "1) ตักปลา [J]  2) เดินปล่อยมุมแดง/น้ำเงิน [E]" },
		{ Name = "ArenaRuleRight", Pos = Vector3.new(17.8, 0, 8.6), Yaw = -26, Title = "โหมดดวล AI / PvP", Sub = "กด [B] ดวล AI ทันที · กด [M] จับคู่ PvP" },
	}) do
		local rOrigin = origin * CFrame.new(rSpec.Pos) * CFrame.Angles(0, math.rad(rSpec.Yaw), 0)
		CreatePart(pavilion, {
			Name = rSpec.Name .. "_Post",
			Size = Vector3.new(0.45, 4.4, 0.45),
			CFrame = rOrigin * CFrame.new(0, 2.2, 0),
			Color = Color3.fromRGB(96, 60, 34),
			Material = Enum.Material.Wood,
		})
		CreateSurfaceSign(
			pavilion,
			rOrigin * CFrame.new(0, 4.1, 0),
			Vector3.new(6.2, 2.2, 0.32),
			rSpec.Title,
			rSpec.Sub,
			Color3.fromRGB(115, 224, 255),
			true
		)
	end

	pavilion.Parent = parent
end

local function BuildLuckyWheelBooth(parent: Instance, origin: CFrame, onSpinPrompt)
	local booth = Instance.new("Model")
	booth.Name = "LuckyWheelPavilion"

	local deck = CreatePart(booth, {
		Name = "BoothDeck",
		Size = Vector3.new(9.5, 0.5, 8.0),
		CFrame = origin * CFrame.new(0, 0.25, 0),
		Color = Color3.fromRGB(122, 76, 44),
		Material = Enum.Material.WoodPlanks,
	})
	for _, xOff in ipairs({ -4.0, 4.0 }) do
		for _, zOff in ipairs({ -3.2, 3.2 }) do
			CreatePart(booth, {
				Name = "BoothPost",
				Size = Vector3.new(0.6, 6.2, 0.6),
				CFrame = origin * CFrame.new(xOff, 3.4, zOff),
				Color = Color3.fromRGB(92, 54, 30),
				Material = Enum.Material.Wood,
			})
		end
	end
	for _, side in ipairs({ { Z = -2.1, Pitch = 22 }, { Z = 2.1, Pitch = -22 } }) do
		CreatePart(booth, {
			Name = "BoothRoof",
			Size = Vector3.new(11.0, 0.35, 5.2),
			CFrame = origin * CFrame.new(0, 7.2, side.Z) * CFrame.Angles(math.rad(side.Pitch), 0, 0),
			Color = Color3.fromRGB(178, 52, 88),
			Material = Enum.Material.Slate,
		})
	end

	local counter = CreatePart(booth, {
		Name = "BoothCounter",
		Size = Vector3.new(6.8, 2.2, 1.8),
		CFrame = origin * CFrame.new(0, 1.5, 2.1),
		Color = Color3.fromRGB(102, 62, 34),
		Material = Enum.Material.Wood,
	})

	-- 3D Prize Wheel Prop
	local wheelCenter = origin * CFrame.new(0, 4.0, -1.6)
	CreatePart(booth, {
		Name = "WheelStand",
		Size = Vector3.new(0.5, 3.8, 0.5),
		CFrame = origin * CFrame.new(0, 2.2, -1.9),
		Color = Color3.fromRGB(48, 54, 68),
		Material = Enum.Material.Metal,
	})
	CreatePart(booth, {
		Name = "WheelRim",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.32, 3.8, 3.8),
		CFrame = wheelCenter * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(248, 198, 72),
		Material = Enum.Material.Metal,
		CanCollide = false,
	})
	local sliceCols = {
		Color3.fromRGB(46, 168, 112), Color3.fromRGB(62, 146, 245),
		Color3.fromRGB(235, 168, 42), Color3.fromRGB(232, 112, 54),
		Color3.fromRGB(52, 188, 212), Color3.fromRGB(178, 86, 238),
		Color3.fromRGB(228, 72, 138), Color3.fromRGB(250, 202, 58),
	}
	for sIdx = 1, 8 do
		local ang = math.rad((sIdx - 1) * 45)
		CreatePart(booth, {
			Name = "WheelSlice_" .. sIdx,
			Size = Vector3.new(0.9, 1.55, 0.40),
			CFrame = wheelCenter * CFrame.Angles(0, 0, ang) * CFrame.new(0, 0.88, 0.06),
			Color = sliceCols[sIdx],
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
		})
	end
	CreatePart(booth, {
		Name = "WheelHub",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(0.85, 0.85, 0.85),
		CFrame = wheelCenter * CFrame.new(0, 0, 0.25),
		Color = Color3.fromRGB(255, 224, 96),
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	CreatePart(booth, {
		Name = "WheelPointer",
		Size = Vector3.new(0.38, 0.72, 0.35),
		CFrame = wheelCenter * CFrame.new(0, 2.0, 0.22),
		Color = Color3.fromRGB(238, 52, 68),
		Material = Enum.Material.Neon,
		CanCollide = false,
	})

	CreateSurfaceSign(
		booth,
		origin * CFrame.new(0, 6.2, 3.4),
		Vector3.new(8.2, 2.1, 0.35),
		"ซุ้มวงล้อนำโชคหมู่บ้าน",
		"กด [E] หมุนวงล้อลุ้นแจ็คพอต +3,000 เหรียญ!",
		Color3.fromRGB(248, 198, 72),
		true
	)

	if onSpinPrompt then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "WheelPrompt"
		prompt.ActionText = "เปิดวงล้อนำโชคหมู่บ้าน"
		prompt.ObjectText = "ซุ้มวงล้อนำโชค"
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 14
		prompt.Parent = counter
		prompt.Triggered:Connect(onSpinPrompt)
	end

	booth.PrimaryPart = deck
	booth.Parent = parent
end

local function BuildChampionTrophyLeaderboard(parent: Instance, origin: CFrame)
	local stand = Instance.new("Model")
	stand.Name = "ChampionHallOfFame"
	table.clear(LeaderboardRowLabels)

	local base = CreatePart(stand, {
		Name = "PedestalBase",
		Size = Vector3.new(8.6, 0.6, 5.2),
		CFrame = origin * CFrame.new(0, 0.3, 0),
		Color = Color3.fromRGB(68, 74, 92),
		Material = Enum.Material.Marble,
	})
	CreatePart(stand, {
		Name = "TrophyPlinth",
		Size = Vector3.new(2.2, 1.4, 2.2),
		CFrame = origin * CFrame.new(0, 1.3, 1.4),
		Color = Color3.fromRGB(48, 54, 72),
		Material = Enum.Material.Marble,
	})
	-- 3D Golden Champion Cup
	CreatePart(stand, {
		Name = "TrophyStem",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.8, 0.45, 0.45),
		CFrame = origin * CFrame.new(0, 2.4, 1.4) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(248, 198, 68),
		Material = Enum.Material.Metal,
	})
	CreatePart(stand, {
		Name = "TrophyCup",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.3, 1.35, 1.35),
		CFrame = origin * CFrame.new(0, 3.25, 1.4) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(252, 210, 74),
		Material = Enum.Material.Metal,
	})

	-- Tall Hall of Fame Board behind Trophy
	for _, xP in ipairs({ -3.6, 3.6 }) do
		CreatePart(stand, {
			Name = "BoardPost",
			Size = Vector3.new(0.5, 7.6, 0.5),
			CFrame = origin * CFrame.new(xP, 3.8, -1.2),
			Color = Color3.fromRGB(88, 54, 30),
			Material = Enum.Material.Wood,
		})
	end
	local board = CreatePart(stand, {
		Name = "LeaderboardBoard",
		Size = Vector3.new(7.4, 4.8, 0.36),
		CFrame = origin * CFrame.new(0, 5.2, -1.2),
		Color = Color3.fromRGB(38, 28, 22),
		Material = Enum.Material.Wood,
		CanCollide = false,
	})
	for _, faceId in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local sg = Instance.new("SurfaceGui")
		sg.Face = faceId
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 36
		sg.Parent = board

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.fromRGB(12, 18, 30)
		bg.BorderSizePixel = 0
		bg.Parent = sg
		local st = Instance.new("UIStroke")
		st.Color = Color3.fromRGB(248, 198, 72)
		st.Thickness = 4
		st.Parent = bg

		local headLbl = Instance.new("TextLabel")
		headLbl.Size = UDim2.new(1, -16, 0.19, 0)
		headLbl.Position = UDim2.fromScale(0, 0.03) + UDim2.fromOffset(8, 0)
		headLbl.BackgroundTransparency = 1
		headLbl.Font = Enum.Font.GothamBold
		headLbl.TextScaled = true
		headLbl.TextColor3 = Color3.fromRGB(248, 198, 72)
		headLbl.Text = "ทำเนียบเจ้าสังเวียน — TOP FIGHTERS"
		headLbl.Parent = bg

		for rIdx = 1, 5 do
			local rowLbl = Instance.new("TextLabel")
			rowLbl.Size = UDim2.new(1, -20, 0.145, 0)
			rowLbl.Position = UDim2.fromScale(0, 0.23 + (rIdx - 1) * 0.15) + UDim2.fromOffset(10, 0)
			rowLbl.BackgroundTransparency = 1
			rowLbl.Font = Enum.Font.GothamMedium
			rowLbl.TextScaled = true
			rowLbl.TextXAlignment = Enum.TextXAlignment.Left
			rowLbl.TextColor3 = (rIdx == 1) and Color3.fromRGB(255, 224, 118) or Color3.fromRGB(215, 234, 255)
			rowLbl.Text = string.format("#%d  รอผู้ท้าชิงเข้าสู่เซิร์ฟเวอร์...", rIdx)
			rowLbl.Parent = bg
			table.insert(LeaderboardRowLabels, { Rank = rIdx, Label = rowLbl })
		end
	end

	stand.PrimaryPart = base
	stand.Parent = parent
end

function WorldBuilder.UpdateLeaderboardBoard(entries)
	for _, entry in ipairs(LeaderboardRowLabels) do
		local data = entries and entries[entry.Rank]
		if entry.Label and entry.Label.Parent then
			if data then
				entry.Label.Text = string.format("#%d %s · %d RP (ชนะ %d)", entry.Rank, tostring(data.DisplayName or "ผู้เล่น"), data.RankPoints or 1000, data.Wins or 0)
			else
				entry.Label.Text = string.format("#%d  --- ว่าง ---", entry.Rank)
			end
		end
	end
end

local function BuildCanalAndBridge(parent: Instance)
	CreatePart(parent, {
		Name = "CanalBed",
		Size = Vector3.new(280, 0.25, 15.5),
		CFrame = CFrame.new(0, 0.10, 68),
		Color = Color3.fromRGB(64, 72, 62),
		Material = Enum.Material.Sand,
	})
	CreatePart(parent, {
		Name = "CanalWater",
		Size = Vector3.new(280, 0.35, 14.0),
		CFrame = CFrame.new(0, 0.36, 68),
		Color = Color3.fromRGB(54, 152, 192),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.38,
		Reflectance = 0.25,
		CanCollide = false,
	})
	for _, zBank in ipairs({ 60.5, 75.5 }) do
		CreatePart(parent, {
			Name = "CanalBank",
			Size = Vector3.new(280, 0.85, 1.4),
			CFrame = CFrame.new(0, 0.42, zBank),
			Color = Color3.fromRGB(116, 118, 112),
			Material = Enum.Material.Rock,
		})
	end

	local bridge = Instance.new("Model")
	bridge.Name = "CanalBridge"
	for i = -4, 4 do
		local zPos = 68 + (i * 2.1)
		local archY = 1.65 - (math.abs(i) * 0.24)
		local pitch = (i < 0) and 8 or ((i > 0) and -8 or 0)
		CreatePart(bridge, {
			Name = "BridgePlank_" .. i,
			Size = Vector3.new(10.8, 0.45, 2.3),
			CFrame = CFrame.new(0, archY, zPos) * CFrame.Angles(math.rad(pitch), 0, 0),
			Color = Color3.fromRGB(118, 76, 46),
			Material = Enum.Material.WoodPlanks,
		})
		for _, xRail in ipairs({ -5.1, 5.1 }) do
			CreatePart(bridge, {
				Name = "BridgePost_" .. i,
				Size = Vector3.new(0.35, 1.4, 0.35),
				CFrame = CFrame.new(xRail, archY + 0.8, zPos),
				Color = Color3.fromRGB(92, 54, 30),
				Material = Enum.Material.Wood,
			})
		end
	end
	bridge.Parent = parent

	local gate = Instance.new("Model")
	gate.Name = "VillageGate"
	local gateOrigin = CFrame.new(0, 0, 94)
	for _, xOff in ipairs({ -6.0, 6.0 }) do
		CreatePart(gate, {
			Name = "GateColumn",
			Size = Vector3.new(1.3, 9.2, 1.3),
			CFrame = gateOrigin * CFrame.new(xOff, 4.6, 0),
			Color = Color3.fromRGB(106, 64, 36),
			Material = Enum.Material.Wood,
		})
	end
	CreatePart(gate, {
		Name = "GateBeam",
		Size = Vector3.new(14.5, 1.2, 1.8),
		CFrame = gateOrigin * CFrame.new(0, 9.0, 0),
		Color = Color3.fromRGB(94, 56, 32),
		Material = Enum.Material.Wood,
	})
	for _, side in ipairs({ { Z = -1.3, Pitch = 24 }, { Z = 1.3, Pitch = -24 } }) do
		CreatePart(gate, {
			Name = "GateRoof",
			Size = Vector3.new(16.2, 0.4, 3.6),
			CFrame = gateOrigin * CFrame.new(0, 10.6, side.Z) * CFrame.Angles(math.rad(side.Pitch), 0, 0),
			Color = Color3.fromRGB(158, 42, 42),
			Material = Enum.Material.Slate,
		})
	end
	CreateSurfaceSign(
		gate,
		gateOrigin * CFrame.new(0, 7.6, 0.4),
		Vector3.new(10.8, 2.4, 0.4),
		"หมู่บ้านปลากัดไทย (Betta Village)",
		"บ้านเรือนไทย - ตลาดร้านค้า - สระบัว - สนามประลอง",
		Color3.fromRGB(245, 195, 75),
		true
	)
	gate.Parent = parent
end

local function BuildLotusPond(parent: Instance, center: Vector3, index: number, onCatchPrompt)
	local pond = Instance.new("Model")
	pond.Name = "LotusPond_" .. tostring(index)

	CreatePart(pond, {
		Name = "PondBed",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.4, 11.4, 11.4),
		CFrame = CFrame.new(center + Vector3.new(0, 0.16, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(68, 76, 62),
		Material = Enum.Material.Sand,
	})

	CreatePart(pond, {
		Name = "PondWater",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.25, 10.6, 10.6),
		CFrame = CFrame.new(center + Vector3.new(0, 0.36, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(58, 148, 188),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.42,
		Reflectance = 0.25,
		CanCollide = false,
	})

	for i = 1, 14 do
		local ang = (i / 14) * math.pi * 2
		local r = 5.4 + ((i % 2 == 0) and 0.35 or -0.15)
		local rockPos = center + Vector3.new(math.cos(ang) * r, 0.42, math.sin(ang) * r)
		CreatePart(pond, {
			Name = "RimRock_" .. i,
			Size = Vector3.new(1.5 + (i % 3) * 0.4, 0.75 + (i % 2) * 0.35, 1.4),
			CFrame = CFrame.new(rockPos) * CFrame.Angles(math.rad((i * 11) % 15), ang, 0),
			Color = (i % 2 == 0) and Color3.fromRGB(118, 120, 116) or Color3.fromRGB(98, 102, 98),
			Material = Enum.Material.Rock,
		})
	end

	for i, off in ipairs({
		Vector3.new(-2.2, 0.50, -1.5),
		Vector3.new(1.8, 0.50, -2.0),
		Vector3.new(-1.4, 0.50, 2.2),
		Vector3.new(2.4, 0.50, 1.6),
	}) do
		CreatePart(pond, {
			Name = "LilyPad_" .. i,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.08, 1.45, 1.45),
			CFrame = CFrame.new(center + off) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(58, 142, 66),
			Material = Enum.Material.Grass,
			CanCollide = false,
		})
		if i % 2 == 1 then
			CreatePart(pond, {
				Name = "LotusBloom_" .. i,
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(0.55, 0.42, 0.55),
				CFrame = CFrame.new(center + off + Vector3.new(0, 0.20, 0)),
				Color = (i == 1) and Color3.fromRGB(248, 152, 185) or Color3.fromRGB(252, 238, 245),
				CanCollide = false,
			})
		end
	end

	local pondFish = BettaModelBuilder.CreateFishModel({
		Name = "PondOrnamentalBetta",
		Species = (index == 1) and "Halfmoon" or "KoiGalaxy",
		Color = (index == 1) and { R = 245, G = 95, B = 65 } or { R = 65, G = 185, B = 248 },
	}, 0.85, true)
	pondFish:PivotTo(CFrame.new(center + Vector3.new(0.6, 0.28, 0.8)) * CFrame.Angles(0, math.rad(index * 65), 0))
	pondFish.Parent = pond

	local signXOff = (index == 1) and -6.6 or 6.6
	local signPost = CreatePart(pond, {
		Name = "PondSignPost",
		Size = Vector3.new(0.38, 3.2, 0.38),
		CFrame = CFrame.new(center + Vector3.new(signXOff, 1.6, 3.8)),
		Color = Color3.fromRGB(96, 60, 34),
		Material = Enum.Material.Wood,
	})
	CreateSurfaceSign(
		pond,
		signPost.CFrame * CFrame.new(0, 1.6, 0),
		Vector3.new(4.8, 1.8, 0.3),
		"บ่อช้อนปลากัดทุ่งนา",
		"กด [E] ช้อนปลากัดป่า!",
		Color3.fromRGB(56, 204, 168),
		true
	)
	if onCatchPrompt then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "CatchPrompt"
		prompt.ActionText = "เล่นมินิเกมช้อนปลากัดทุ่งนา!"
		prompt.ObjectText = "บ่อสระบัว"
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 13
		prompt.Parent = signPost
		prompt.Triggered:Connect(onCatchPrompt)
	end

	pond.Parent = parent
end

local function BuildTropicalTree(parent: Instance, pos: Vector3, seed: number)
	local tree = Instance.new("Model")
	tree.Name = "TropicalTree_" .. tostring(seed)

	local h = 9.5 + (seed % 4) * 1.6
	local leanX = math.rad(((seed % 3) - 1) * 5)
	local leanZ = math.rad(((seed % 2 == 0) and 4 or -4))

	CreatePart(tree, {
		Name = "Trunk",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(h, 1.5, 1.5),
		CFrame = CFrame.new(pos + Vector3.new(0, h / 2, 0)) * CFrame.Angles(leanX, 0, math.rad(90) + leanZ),
		Color = Color3.fromRGB(98, 68, 44),
		Material = Enum.Material.Wood,
	})

	local topPos = pos + Vector3.new(0, h, 0)
	local shades = {
		Color3.fromRGB(58, 128, 52),
		Color3.fromRGB(72, 148, 62),
		Color3.fromRGB(48, 112, 46),
	}
	for i, off in ipairs({
		Vector3.new(0, 1.5, 0),
		Vector3.new(-2.2, 0.2, 1.4),
		Vector3.new(2.2, 0.4, -1.3),
		Vector3.new(1.3, -0.1, 2.1),
		Vector3.new(-1.6, 0.5, -1.9),
	}) do
		CreatePart(tree, {
			Name = "Canopy_" .. i,
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(5.8 - (i * 0.35), 4.4 - (i * 0.2), 5.8 - (i * 0.35)),
			CFrame = CFrame.new(topPos + off),
			Color = shades[((seed + i) % 3) + 1],
			Material = Enum.Material.LeafyGrass,
		})
	end

	tree.Parent = parent
end

local function BuildVillageForestAndPerimeter(parent: Instance)
	local treeCoords = {
		Vector3.new(-118, 0, -60), Vector3.new(-118, 0, -20), Vector3.new(-118, 0, 20), Vector3.new(-118, 0, 56), Vector3.new(-118, 0, 96),
		Vector3.new(118, 0, -60), Vector3.new(118, 0, -20), Vector3.new(118, 0, 20), Vector3.new(118, 0, 56), Vector3.new(118, 0, 96),
		Vector3.new(-80, 0, -88), Vector3.new(-40, 0, -88), Vector3.new(0, 0, -88), Vector3.new(40, 0, -88), Vector3.new(80, 0, -88),
		Vector3.new(-80, 0, 106), Vector3.new(-40, 0, 106), Vector3.new(40, 0, 106), Vector3.new(80, 0, 106),
		Vector3.new(-28, 0, 8), Vector3.new(28, 0, 8),
		Vector3.new(-32, 0, -24), Vector3.new(32, 0, -24),
		Vector3.new(-76, 0, -48), Vector3.new(76, 0, -48),
		Vector3.new(-98, 0, 48), Vector3.new(98, 0, 48),
		Vector3.new(-36, 0, 84), Vector3.new(36, 0, 84),
		Vector3.new(-102, 0, -40), Vector3.new(102, 0, -40),
		Vector3.new(-54, 0, 86),
	}
	for idx, pos in ipairs(treeCoords) do
		BuildTropicalTree(parent, pos, idx)
	end

	for i, seg in ipairs({
		{ Pos = Vector3.new(-74, 0, 114), Size = Vector3.new(120, 2.8, 0.5) },
		{ Pos = Vector3.new(74, 0, 114), Size = Vector3.new(120, 2.8, 0.5) },
		{ Pos = Vector3.new(0, 0, -94), Size = Vector3.new(268, 2.8, 0.5) },
		{ Pos = Vector3.new(-134, 0, 16), Size = Vector3.new(0.5, 2.8, 196) },
		{ Pos = Vector3.new(134, 0, 16), Size = Vector3.new(0.5, 2.8, 196) },
	}) do
		CreatePart(parent, {
			Name = "VillageFence_" .. i,
			Size = seg.Size,
			CFrame = CFrame.new(seg.Pos + Vector3.new(0, 1.4, 0)),
			Color = Color3.fromRGB(132, 118, 68),
			Material = Enum.Material.WoodPlanks,
		})
	end
end

function WorldBuilder.Initialize(callbacks)
	ConfigureAtmosphereAndEffects()

	local oldLobby = Workspace:FindFirstChild("LobbyDecor")
	if oldLobby then
		oldLobby:Destroy()
	end

	local worldFolder = Workspace:FindFirstChild("WorldDecor")
	if not worldFolder then
		worldFolder = Instance.new("Folder")
		worldFolder.Name = "WorldDecor"
		worldFolder.Parent = Workspace
	end
	worldFolder:ClearAllChildren()

	BuildRoadNetwork(worldFolder)
	BuildThaiFightingPavilion(worldFolder)
	BuildCanalAndBridge(worldFolder)
	BuildLuckyWheelBooth(worldFolder, CFrame.new(-22, 0, 24) * CFrame.Angles(0, math.rad(35), 0), function(triggerPlayer)
		if callbacks and callbacks.OnOpenShop then
			callbacks.OnOpenShop(triggerPlayer, "Minigame_LuckyWheel")
		end
	end)
	BuildChampionTrophyLeaderboard(worldFolder, CFrame.new(22, 0, 24) * CFrame.Angles(0, math.rad(-35), 0))
	local function openPondCatch(triggerPlayer)
		if callbacks and callbacks.OnOpenShop then
			callbacks.OnOpenShop(triggerPlayer, "Minigame_NetCatch")
		end
	end
	BuildLotusPond(worldFolder, Vector3.new(-16, 0, 48), 1, openPondCatch)
	BuildLotusPond(worldFolder, Vector3.new(16, 0, 48), 2, openPondCatch)

	-- West Residential District (first house clearly visible from Spawn at X=-38, Z=22!)
	BuildThaiHouse(worldFolder, CFrame.new(-38, 0, 22) * CFrame.Angles(0, math.rad(72), 0), "PlayerBreederHouse", Color3.fromRGB(165, 44, 42), function(triggerPlayer)
		if callbacks and callbacks.OnRestAtHome then
			callbacks.OnRestAtHome(triggerPlayer)
		end
	end)
	BuildThaiHouse(worldFolder, CFrame.new(-82, 0, 18) * CFrame.Angles(0, math.rad(90), 0), "VillageHouse_2", Color3.fromRGB(142, 68, 38))
	BuildThaiHouse(worldFolder, CFrame.new(-46, 0, 50) * CFrame.Angles(0, math.rad(180), 0), "VillageHouse_3", Color3.fromRGB(152, 48, 44))
	BuildThaiHouse(worldFolder, CFrame.new(-82, 0, -20) * CFrame.Angles(0, math.rad(90), 0), "VillageHouse_4", Color3.fromRGB(136, 72, 42))
	BuildThaiHouse(worldFolder, CFrame.new(-48, 0, -24) * CFrame.Angles(0, math.rad(90), 0), "VillageHouse_5", Color3.fromRGB(158, 44, 44))

	-- East Market & Shops Street (first shop clearly visible from Spawn at X=38, Z=22!)
	BuildMarketBuilding(
		worldFolder,
		CFrame.new(38, 0, 22) * CFrame.Angles(0, math.rad(-72), 0),
		"BettaSpeciesMarket",
		Color3.fromRGB(168, 48, 44),
		"ร้านขายปลากัดพันธุ์แท้",
		"กด [E] เพื่อซื้อปลากัดสายพันธุ์หายาก",
		"เปิดร้านขายปลากัด",
		Color3.fromRGB(220, 128, 42),
		function(triggerPlayer)
			if callbacks and callbacks.OnOpenShop then
				callbacks.OnOpenShop(triggerPlayer, "Shop")
			end
		end,
		true
	)
	BuildMarketBuilding(
		worldFolder,
		CFrame.new(80, 0, 18) * CFrame.Angles(0, math.rad(-90), 0),
		"FoodCareApothecary",
		Color3.fromRGB(48, 128, 86),
		"ร้านอาหารและยาบำรุงปลา",
		"กด [E] ซื้อ/ใช้อาหารและอุปกรณ์ฝึก",
		"เปิดเมนูไอเทม & อาหาร",
		Color3.fromRGB(54, 155, 98),
		function(triggerPlayer)
			if callbacks and callbacks.OnOpenShop then
				callbacks.OnOpenShop(triggerPlayer, "Items")
			end
		end,
		false
	)
	BuildMarketBuilding(
		worldFolder,
		CFrame.new(46, 0, 50) * CFrame.Angles(0, math.rad(180), 0),
		"TestTreasuryHall",
		Color3.fromRGB(205, 148, 42),
		"คลังแจกเงินและของทดสอบ",
		"กด [E] รับ +10,000 เหรียญและของครบชุด",
		"รับเงินและของทดสอบ +10,000",
		Color3.fromRGB(58, 128, 220),
		function(triggerPlayer)
			if callbacks and callbacks.OnGrantTest then
				callbacks.OnGrantTest(triggerPlayer)
			end
		end,
		false
	)
	BuildMarketBuilding(
		worldFolder,
		CFrame.new(80, 0, -20) * CFrame.Angles(0, math.rad(-90), 0),
		"VillageTeaHouse",
		Color3.fromRGB(122, 66, 38),
		"โรงน้ำชา & ลานจับคู่ปลากัด",
		"กด [E] เล่นมินิเกมจับคู่ปลากัดสายพันธุ์!",
		"เล่นมินิเกมจับคู่ปลากัด!",
		Color3.fromRGB(165, 95, 55),
		function(triggerPlayer)
			if callbacks and callbacks.OnOpenShop then
				callbacks.OnOpenShop(triggerPlayer, "Minigame_MemoryPearl")
			end
		end,
		false
	)

	BuildVillageForestAndPerimeter(worldFolder)
end

return WorldBuilder
