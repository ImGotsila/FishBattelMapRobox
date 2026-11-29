-- ServerScriptService/WorldBuilder (ModuleScript)
-- Builds the expanded 780x780 Thai Betta Village with:
-- 1) Wide-open Grand Arena Lawn (zero clutter beside/behind the stadium)
-- 2) Smooth Catmull-Rom curved village pathways connecting every district (zero rigid grid lines)
-- 3) Curving village canal with arched wooden bridge, moored rowboat, rice paddies & twin fishing docks
-- 4) West Thai Stilt House Hamlet & Festival Lucky Wheel Fairground
-- 5) East Winding Market Street & Tea House
-- 6) Northern Scenic Sala Park leading to the distant Private Farm Crescent

local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local SharedFolder = ReplicatedStorage:WaitForChild("Shared")
local BettaModelBuilder = require(SharedFolder:WaitForChild("BettaModelBuilder"))

local WorldBuilder = {}
local LeaderboardRowLabels = {}
local FireflyEmitters = {}
local PlayerVehicles = {}
local DayNightConn = nil
local VehicleHeartbeatConn = nil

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

-- Orient a building so its local +Z face (front stairs / shop counter / sign) faces targetPos
local function FaceFrontToward(pos: Vector3, targetPos: Vector3): CFrame
	local flatTarget = Vector3.new(targetPos.X, pos.Y, targetPos.Z)
	if (flatTarget - pos).Magnitude < 0.05 then
		return CFrame.new(pos)
	end
	return CFrame.lookAt(pos, flatTarget) * CFrame.Angles(0, math.pi, 0)
end

local function CreateSurfaceSign(parent: Instance, originCF: CFrame, sizeVec: Vector3, titleText: string, subText: string, borderColor: Color3, doubleSided: boolean?)
	local board = CreatePart(parent, {
		Name = "WoodenSignBoard",
		Size = sizeVec,
		CFrame = originCF,
		Color = Color3.fromRGB(72, 46, 28),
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
		sg.PixelsPerStud = 40
		sg.Parent = board

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.fromRGB(22, 30, 46)
		bg.BorderSizePixel = 0
		bg.Parent = sg

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.08, 0)
		corner.Parent = bg

		local stroke = Instance.new("UIStroke")
		stroke.Color = borderColor
		stroke.Thickness = 5
		stroke.Parent = bg

		local t = Instance.new("TextLabel")
		t.Size = UDim2.new(1, -20, 0.46, 0)
		t.Position = UDim2.fromScale(0, 0.06) + UDim2.fromOffset(10, 0)
		t.BackgroundTransparency = 1
		t.Font = Enum.Font.GothamBold
		t.TextScaled = true
		t.TextColor3 = Color3.fromRGB(255, 230, 128)
		t.Text = titleText
		t.Parent = bg

		local sub = Instance.new("TextLabel")
		sub.Size = UDim2.new(1, -20, 0.40, 0)
		sub.Position = UDim2.fromScale(0, 0.53) + UDim2.fromOffset(10, 0)
		sub.BackgroundTransparency = 1
		sub.Font = Enum.Font.GothamMedium
		sub.TextScaled = true
		sub.TextColor3 = Color3.fromRGB(232, 244, 255)
		sub.Text = subText
		sub.Parent = bg
	end

	return board
end

local function ConfigureAtmosphereAndEffects()
	Lighting.ClockTime = 15.4
	Lighting.Brightness = 1.65
	Lighting.ExposureCompensation = -0.20
	Lighting.GlobalShadows = true
	Lighting.EnvironmentDiffuseScale = 0.60
	Lighting.EnvironmentSpecularScale = 0.48
	Lighting.Ambient = Color3.fromRGB(58, 66, 78)
	Lighting.OutdoorAmbient = Color3.fromRGB(96, 108, 126)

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
	atmo.Density = 0.22
	atmo.Offset = 0.18
	atmo.Color = Color3.fromRGB(205, 222, 238)
	atmo.Decay = Color3.fromRGB(108, 120, 136)
	atmo.Glare = 0.06
	atmo.Haze = 0.9

	local bloom = ensureEffect("BloomEffect", "SanctuaryBloom")
	bloom.Intensity = 0.12
	bloom.Size = 18
	bloom.Threshold = 1.15

	local sunRays = ensureEffect("SunRaysEffect", "SanctuarySunRays")
	sunRays.Intensity = 0.03
	sunRays.Spread = 0.28

	local cc = ensureEffect("ColorCorrectionEffect", "SanctuaryColorGrade")
	cc.Brightness = 0.01
	cc.Contrast = 0.08
	cc.Saturation = 0.09
	cc.TintColor = Color3.fromRGB(253, 250, 244)

	local terrain = Workspace:FindFirstChildOfClass("Terrain")
	if terrain and not terrain:FindFirstChild("SanctuaryClouds") then
		local clouds = Instance.new("Clouds")
		clouds.Name = "SanctuaryClouds"
		clouds.Cover = 0.42
		clouds.Density = 0.52
		clouds.Color = Color3.fromRGB(248, 244, 236)
		clouds.Parent = terrain
	end

	-- Ensure Baseplate and SpawnLocation match the expanded village
	local baseplate = Workspace:FindFirstChild("Baseplate")
	if baseplate and baseplate:IsA("BasePart") then
		baseplate.Size = Vector3.new(780, 16, 780)
		baseplate.CFrame = CFrame.new(0, -8, 0)
		baseplate.Color = Color3.fromRGB(66, 122, 58)
	end
	local spawnLoc = Workspace:FindFirstChild("SpawnLocation")
	if spawnLoc and spawnLoc:IsA("BasePart") then
		spawnLoc.Size = Vector3.new(10, 0.5, 10)
		spawnLoc.CFrame = CFrame.new(0, 0.25, 58)
		spawnLoc.Transparency = 1
	end
end

-- Catmull-Rom 2D/3D interpolation passing smoothly through all waypoints
local function EvalCatmullRom(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: number): Vector3
	local t2 = t * t
	local t3 = t2 * t
	return 0.5 * (
		(2 * p1)
		+ (-p0 + p2) * t
		+ (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2
		+ (-p0 + 3 * p1 - 3 * p2 + p3) * t3
	)
end

local function SampleSplinePoints(waypoints: { Vector3 }, stepLength: number): { Vector3 }
	local n = #waypoints
	if n < 2 then
		return waypoints
	end
	local samples = { waypoints[1] }
	for i = 1, n - 1 do
		local p1 = waypoints[i]
		local p2 = waypoints[i + 1]
		local p0 = (i > 1) and waypoints[i - 1] or (p1 + (p1 - p2))
		local p3 = (i < n - 1) and waypoints[i + 2] or (p2 + (p2 - p1))
		local chord = (p2 - p1).Magnitude
		local subSteps = math.max(3, math.ceil((chord * 1.18) / math.max(1.5, stepLength)))
		for s = 1, subSteps do
			local t = s / subSteps
			local pt = EvalCatmullRom(p0, p1, p2, p3, t)
			table.insert(samples, Vector3.new(pt.X, 0, pt.Z))
		end
	end
	return samples
end

local function BuildVillageLantern(parent: Instance, pos: Vector3, faceTarget: Vector3?)
	local look = faceTarget and Vector3.new(faceTarget.X, pos.Y, faceTarget.Z) or (pos + Vector3.new(0, 0, 1))
	local cf = ((look - pos).Magnitude > 0.05) and CFrame.lookAt(pos, look) or CFrame.new(pos)

	CreatePart(parent, {
		Name = "LanternBase",
		Size = Vector3.new(1.1, 0.45, 1.1),
		CFrame = cf * CFrame.new(0, 0.225, 0),
		Color = Color3.fromRGB(112, 106, 98),
		Material = Enum.Material.Rock,
	})
	CreatePart(parent, {
		Name = "LanternPost",
		Size = Vector3.new(0.42, 6.8, 0.42),
		CFrame = cf * CFrame.new(0, 3.6, 0),
		Color = Color3.fromRGB(96, 62, 36),
		Material = Enum.Material.Wood,
	})
	CreatePart(parent, {
		Name = "LanternArm",
		Size = Vector3.new(0.32, 0.32, 1.6),
		CFrame = cf * CFrame.new(0, 6.85, -0.55),
		Color = Color3.fromRGB(96, 62, 36),
		Material = Enum.Material.Wood,
		CanCollide = false,
	})
	CreatePart(parent, {
		Name = "LanternCap",
		Size = Vector3.new(1.25, 0.25, 1.25),
		CFrame = cf * CFrame.new(0, 6.55, -1.15),
		Color = Color3.fromRGB(148, 46, 42),
		Material = Enum.Material.Slate,
		CanCollide = false,
	})
	local bulb = CreatePart(parent, {
		Name = "LanternGlow",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(0.95, 1.15, 0.95),
		CFrame = cf * CFrame.new(0, 5.95, -1.15),
		Color = Color3.fromRGB(255, 218, 138),
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	local pl = Instance.new("PointLight")
	pl.Color = Color3.fromRGB(255, 214, 140)
	pl.Range = 22
	pl.Brightness = 0.32
	pl.Parent = bulb
end

local function BuildCurvedPath(parent: Instance, pathName: string, waypoints: { Vector3 }, width: number, baseColor: Color3?, addLanternEvery: number?)
	local folder = Instance.new("Model")
	folder.Name = pathName
	local col = baseColor or Color3.fromRGB(154, 136, 112)
	local stoneCol = Color3.fromRGB(176, 164, 146)
	local curbCol = Color3.fromRGB(122, 108, 90)
	local pts = SampleSplinePoints(waypoints, 4.2)

	for i = 1, #pts - 1 do
		local a = pts[i]
		local b = pts[i + 1]
		local delta = b - a
		local segLen = delta.Magnitude
		if segLen > 0.05 then
			local mid = (a + b) * 0.5
			local yOff = 0.10 + ((i % 3) * 0.0012)
			local segCF = CFrame.lookAt(Vector3.new(mid.X, yOff, mid.Z), Vector3.new(b.X, yOff, b.Z))

			CreatePart(folder, {
				Name = "PathSeg_" .. i,
				Size = Vector3.new(width, 0.20, segLen + 0.45),
				CFrame = segCF,
				Color = col,
				Material = Enum.Material.Sandstone,
			})

			-- Rounded joint cap to eliminate any outer-corner notch on curves
			CreatePart(folder, {
				Name = "PathJoint_" .. i,
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.20, width, width),
				CFrame = CFrame.new(a.X, yOff, a.Z) * CFrame.Angles(0, 0, math.rad(90)),
				Color = col,
				Material = Enum.Material.Sandstone,
			})

			-- Decorative flagstone medallions & rustic curbstones
			if i % 2 == 0 then
				CreatePart(folder, {
					Name = "Flagstone_" .. i,
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(0.05, width * 0.46, width * 0.46),
					CFrame = CFrame.new(mid.X + ((i % 4 == 0) and 0.65 or -0.65), 0.215, mid.Z) * CFrame.Angles(0, 0, math.rad(90)),
					Color = stoneCol,
					Material = Enum.Material.Cobblestone,
					CanCollide = false,
				})
				for _, sideSign in ipairs({ -1, 1 }) do
					local curbPos = segCF:PointToWorldSpace(Vector3.new(sideSign * (width * 0.5 + 0.38), 0.08, 0))
					CreatePart(folder, {
						Name = "CurbStone_" .. i,
						Size = Vector3.new(0.68, 0.30, math.min(2.6, segLen * 0.68)),
						CFrame = CFrame.new(curbPos) * segCF.Rotation,
						Color = curbCol,
						Material = Enum.Material.Cobblestone,
						CanCollide = false,
					})
				end
			end

			if addLanternEvery and addLanternEvery > 0 and (i % addLanternEvery == 4) then
				local sideSign = ((math.floor(i / addLanternEvery) % 2) == 0) and 1 or -1
				local lampWorld = segCF:PointToWorldSpace(Vector3.new(sideSign * (width * 0.5 + 1.85), -yOff, 0))
				BuildVillageLantern(folder, Vector3.new(lampWorld.X, 0, lampWorld.Z), Vector3.new(mid.X, 0, mid.Z))
			end
		end
	end

	local lastPt = pts[#pts]
	if lastPt then
		CreatePart(folder, {
			Name = "PathEndCap",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.20, width, width),
			CFrame = CFrame.new(lastPt.X, 0.10, lastPt.Z) * CFrame.Angles(0, 0, math.rad(90)),
			Color = col,
			Material = Enum.Material.Sandstone,
		})
	end

	folder.Parent = parent
end

local function BuildFlowerBush(parent: Instance, pos: Vector3, flowerColor: Color3, scale: number?)
	local s = scale or 1.0
	local bush = CreatePart(parent, {
		Name = "VillageBush",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(2.8 * s, 1.9 * s, 2.8 * s),
		CFrame = CFrame.new(pos + Vector3.new(0, 0.85 * s, 0)),
		Color = Color3.fromRGB(54, 134, 58),
		Material = Enum.Material.LeafyGrass,
		CanCollide = false,
	})
	for i, off in ipairs({
		Vector3.new(-0.6, 0.75, 0.45),
		Vector3.new(0.55, 0.82, -0.35),
		Vector3.new(0.15, 0.90, 0.55),
	}) do
		CreatePart(parent, {
			Name = "FlowerDot_" .. i,
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.42 * s, 0.42 * s, 0.42 * s),
			CFrame = bush.CFrame * CFrame.new(off * s),
			Color = flowerColor,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
		})
	end
end

local function BuildWoodenBench(parent: Instance, originCF: CFrame)
	local bench = Instance.new("Model")
	bench.Name = "VillageBench"
	CreatePart(bench, {
		Name = "SeatPlank",
		Size = Vector3.new(4.8, 0.28, 1.5),
		CFrame = originCF * CFrame.new(0, 1.45, 0),
		Color = Color3.fromRGB(124, 78, 46),
		Material = Enum.Material.WoodPlanks,
	})
	CreatePart(bench, {
		Name = "BackRest",
		Size = Vector3.new(4.8, 1.15, 0.24),
		CFrame = originCF * CFrame.new(0, 2.25, -0.65) * CFrame.Angles(math.rad(-10), 0, 0),
		Color = Color3.fromRGB(114, 70, 40),
		Material = Enum.Material.WoodPlanks,
	})
	for _, xOff in ipairs({ -1.9, 1.9 }) do
		CreatePart(bench, {
			Name = "BenchLeg",
			Size = Vector3.new(0.36, 1.45, 1.35),
			CFrame = originCF * CFrame.new(xOff, 0.725, 0),
			Color = Color3.fromRGB(86, 52, 30),
			Material = Enum.Material.Wood,
		})
	end
	bench.Parent = parent
end

local function BuildThaiSalaGazebo(parent: Instance, originCF: CFrame)
	local sala = Instance.new("Model")
	sala.Name = "VillageSalaRest"

	CreatePart(sala, {
		Name = "SalaPlatform",
		Size = Vector3.new(12, 0.7, 12),
		CFrame = originCF * CFrame.new(0, 0.35, 0),
		Color = Color3.fromRGB(128, 84, 50),
		Material = Enum.Material.WoodPlanks,
	})
	for _, x in ipairs({ -5.1, 5.1 }) do
		for _, z in ipairs({ -5.1, 5.1 }) do
			CreatePart(sala, {
				Name = "SalaPost",
				Size = Vector3.new(0.68, 7.2, 0.68),
				CFrame = originCF * CFrame.new(x, 3.95, z),
				Color = Color3.fromRGB(94, 58, 34),
				Material = Enum.Material.Wood,
			})
		end
	end
	for _, side in ipairs({ { Z = -3.0, Pitch = 24 }, { Z = 3.0, Pitch = -24 } }) do
		CreatePart(sala, {
			Name = "SalaRoof",
			Size = Vector3.new(13.8, 0.38, 7.2),
			CFrame = originCF * CFrame.new(0, 8.6, side.Z) * CFrame.Angles(math.rad(side.Pitch), 0, 0),
			Color = Color3.fromRGB(156, 46, 40),
			Material = Enum.Material.Slate,
		})
	end
	CreatePart(sala, {
		Name = "SalaRidge",
		Size = Vector3.new(14.2, 0.45, 0.45),
		CFrame = originCF * CFrame.new(0, 10.1, 0),
		Color = Color3.fromRGB(240, 192, 68),
		Material = Enum.Material.Metal,
	})
	BuildWoodenBench(sala, originCF * CFrame.new(0, 0.7, -3.2))
	sala.Parent = parent
end

local function BuildCurvedRoadNetwork(parent: Instance)
	-- Lush expanded 720x720 village meadow
	CreatePart(parent, {
		Name = "VillageGrass",
		Size = Vector3.new(720, 0.12, 720),
		CFrame = CFrame.new(0, 0.06, 0),
		Color = Color3.fromRGB(68, 126, 62),
		Material = Enum.Material.LeafyGrass,
	})

	-- Circular Grand Arena Courtyard (leaving all 4 sides around the arena open and spacious!)
	CreatePart(parent, {
		Name = "GrandArenaOuterRing",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.14, 62, 62),
		CFrame = CFrame.new(0, 0.07, 2) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(168, 152, 128),
		Material = Enum.Material.Cobblestone,
	})
	CreatePart(parent, {
		Name = "GrandArenaPlaza",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.18, 56, 56),
		CFrame = CFrame.new(0, 0.09, 2) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(148, 134, 114),
		Material = Enum.Material.Sandstone,
	})

	-- Circular Spawn Courtyard Medallion at (0, 0, 58)
	CreatePart(parent, {
		Name = "SpawnPlazaCircle",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.22, 22, 22),
		CFrame = CFrame.new(0, 0.11, 58) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(162, 144, 118),
		Material = Enum.Material.Sandstone,
	})

	-- 1) Winding South-to-Arena Promenade (Canal Bridge -> Spawn -> Grand Arena)
	BuildCurvedPath(parent, "SouthArenaPromenade", {
		Vector3.new(0, 0, 96),
		Vector3.new(-9, 0, 77),
		Vector3.new(0, 0, 58),
		Vector3.new(9, 0, 42),
		Vector3.new(0, 0, 27),
	}, 10.5, Color3.fromRGB(156, 138, 114), 8)

	-- 2) Winding North Scenic Park Path (Grand Arena North -> Sala Park -> Farm Crescent Crossroads)
	BuildCurvedPath(parent, "NorthParkWindingPath", {
		Vector3.new(0, 0, -25),
		Vector3.new(-16, 0, -52),
		Vector3.new(12, 0, -82),
		Vector3.new(0, 0, -110),
	}, 9.6, Color3.fromRGB(152, 134, 110), 8)

	-- 3) Sweeping Northern Private Farm Crescent Road (Far North, well away from Arena!)
	BuildCurvedPath(parent, "NorthernFarmCrescentRoad", {
		Vector3.new(-108, 0, -96),
		Vector3.new(-86, 0, -106),
		Vector3.new(-44, 0, -124),
		Vector3.new(0, 0, -110),
		Vector3.new(44, 0, -124),
		Vector3.new(86, 0, -106),
		Vector3.new(108, 0, -96),
	}, 9.4, Color3.fromRGB(148, 130, 106), 9)

	-- Short curved garden driveways to each of the 4 Private Farms
	BuildCurvedPath(parent, "FarmDrive_1", { Vector3.new(-86, 0, -106), Vector3.new(-87, 0, -117) }, 7.6)
	BuildCurvedPath(parent, "FarmDrive_2", { Vector3.new(-34, 0, -121), Vector3.new(-31, 0, -138) }, 7.6)
	BuildCurvedPath(parent, "FarmDrive_3", { Vector3.new(34, 0, -121), Vector3.new(31, 0, -138) }, 7.6)
	BuildCurvedPath(parent, "FarmDrive_4", { Vector3.new(86, 0, -106), Vector3.new(87, 0, -117) }, 7.6)

	-- 4) East Winding Market & Tea House Loop
	BuildCurvedPath(parent, "EastMarketCurvedLoop", {
		Vector3.new(0, 0, 58),
		Vector3.new(38, 0, 65),
		Vector3.new(78, 0, 52),
		Vector3.new(112, 0, 26),
		Vector3.new(132, 0, -8),
		Vector3.new(126, 0, -50),
		Vector3.new(104, 0, -82),
		Vector3.new(86, 0, -106),
	}, 9.4, Color3.fromRGB(154, 136, 112), 9)

	-- 5) West Winding Stilt-House Hamlet & Fairground Loop
	BuildCurvedPath(parent, "WestHamletCurvedLoop", {
		Vector3.new(0, 0, 58),
		Vector3.new(-38, 0, 66),
		Vector3.new(-78, 0, 54),
		Vector3.new(-114, 0, 26),
		Vector3.new(-134, 0, -10),
		Vector3.new(-126, 0, -52),
		Vector3.new(-104, 0, -82),
		Vector3.new(-86, 0, -106),
	}, 9.4, Color3.fromRGB(154, 136, 112), 9)

	-- 6) Southern Countryside Bund Paths (Bridge -> Lotus Ponds & Village Gate)
	BuildCurvedPath(parent, "SouthGatePath", {
		Vector3.new(0, 0, 120),
		Vector3.new(7, 0, 148),
		Vector3.new(0, 0, 180),
	}, 9.2, Color3.fromRGB(150, 132, 108), 7)

	BuildCurvedPath(parent, "WestPondBundPath", {
		Vector3.new(0, 0, 124),
		Vector3.new(-24, 0, 136),
		Vector3.new(-46, 0, 148),
	}, 6.8, Color3.fromRGB(144, 126, 98), 0)

	BuildCurvedPath(parent, "EastPondBundPath", {
		Vector3.new(0, 0, 124),
		Vector3.new(24, 0, 136),
		Vector3.new(46, 0, 148),
	}, 6.8, Color3.fromRGB(144, 126, 98), 0)

	-- Friendly Village Directional Signpost right next to Spawn
	local signOrigin = CFrame.new(13.5, 0, 51) * CFrame.Angles(0, math.rad(-28), 0)
	CreatePart(parent, {
		Name = "VillageSignPost",
		Size = Vector3.new(0.65, 5.2, 0.65),
		CFrame = signOrigin * CFrame.new(0, 2.6, 0),
		Color = Color3.fromRGB(98, 62, 34),
		Material = Enum.Material.Wood,
	})
	CreateSurfaceSign(
		parent,
		signOrigin * CFrame.new(0, 4.4, 0),
		Vector3.new(8.8, 3.2, 0.36),
		"ป้ายบอกทางหมู่บ้านปลากัดไทย",
		"ตรงไป: สนามแข่ง · เหนือ: ฟาร์มส่วนตัว · ซ้าย: เรือนไทย/วงล้อ · ขวา: ตลาด",
		Color3.fromRGB(248, 202, 78),
		true
	)

	-- Open-lawn low park benches & flowers at a respectful distance around the Grand Plaza (never blocking sightlines!)
	BuildWoodenBench(parent, FaceFrontToward(Vector3.new(-32, 0, 18), Vector3.new(0, 0, 2)))
	BuildWoodenBench(parent, FaceFrontToward(Vector3.new(32, 0, 18), Vector3.new(0, 0, 2)))
	BuildThaiSalaGazebo(parent, FaceFrontToward(Vector3.new(-32, 0, -64), Vector3.new(-10, 0, -56)))

	local flowerColors = {
		Color3.fromRGB(255, 132, 168),
		Color3.fromRGB(255, 208, 74),
		Color3.fromRGB(132, 208, 255),
	}
	for idx, fPos in ipairs({
		Vector3.new(-33, 0, 26), Vector3.new(33, 0, 26),
		Vector3.new(-33, 0, -14), Vector3.new(33, 0, -14),
		Vector3.new(-14, 0, 56), Vector3.new(15, 0, 58),
		Vector3.new(-24, 0, -56), Vector3.new(22, 0, -76),
	}) do
		BuildFlowerBush(parent, fPos, flowerColors[((idx - 1) % #flowerColors) + 1], 1.05)
	end
end

local function BuildClayJarProp(parent: Instance, pos: Vector3)
	CreatePart(parent, {
		Name = "ThaiClayJar",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.8, 2.1, 1.8),
		CFrame = CFrame.new(pos + Vector3.new(0, 1.0, 0)),
		Color = Color3.fromRGB(136, 74, 48),
		Material = Enum.Material.Slate,
	})
	CreatePart(parent, {
		Name = "ClayJarRim",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.24, 1.25, 1.25),
		CFrame = CFrame.new(pos + Vector3.new(0, 1.98, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(218, 168, 68),
		Material = Enum.Material.Metal,
	})
end

local function BuildThaiHouse(parent: Instance, origin: CFrame, name: string, roofColor: Color3, interactiveCallback)
	local house = Instance.new("Model")
	house.Name = name

	local deck = CreatePart(house, {
		Name = "DeckFloor",
		Size = Vector3.new(15, 0.5, 15),
		CFrame = origin * CFrame.new(0, 2.2, 0),
		Color = Color3.fromRGB(122, 78, 46),
		Material = Enum.Material.WoodPlanks,
	})
	for _, xOff in ipairs({ -6.6, 0, 6.6 }) do
		for _, zOff in ipairs({ -6.6, 6.6 }) do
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
			Size = Vector3.new(4.4, 0.5, 1.05),
			CFrame = origin * CFrame.new(0, 0.25 + step * 0.5, 10.2 - step * 0.9),
			Color = Color3.fromRGB(110, 68, 40),
			Material = Enum.Material.WoodPlanks,
		})
	end

	CreatePart(house, {
		Name = "CabinBody",
		Size = Vector3.new(12.6, 6.4, 9.8),
		CFrame = origin * CFrame.new(0, 5.6, -1.6),
		Color = Color3.fromRGB(136, 88, 54),
		Material = Enum.Material.WoodPlanks,
	})

	CreatePart(house, {
		Name = "FrontDoor",
		Size = Vector3.new(2.7, 4.5, 0.2),
		CFrame = origin * CFrame.new(0, 4.75, 3.35),
		Color = Color3.fromRGB(76, 46, 26),
		Material = Enum.Material.Wood,
	})
	for _, xOff in ipairs({ -3.8, 3.8 }) do
		CreatePart(house, {
			Name = "WarmWindow",
			Size = Vector3.new(2.1, 2.2, 0.2),
			CFrame = origin * CFrame.new(xOff, 5.6, 3.35),
			Color = Color3.fromRGB(255, 220, 142),
			Material = Enum.Material.Neon,
		})
	end

	for _, xOff in ipairs({ -6.6, 6.6 }) do
		CreatePart(house, {
			Name = "VerandaPost",
			Size = Vector3.new(0.65, 6.5, 0.65),
			CFrame = origin * CFrame.new(xOff, 5.65, 6.6),
			Color = Color3.fromRGB(92, 54, 32),
			Material = Enum.Material.Wood,
		})
	end

	for _, side in ipairs({ { X = -4.4, Roll = 28 }, { X = 4.4, Roll = -28 } }) do
		CreatePart(house, {
			Name = "RoofSlope",
			Size = Vector3.new(9.6, 0.42, 17.2),
			CFrame = origin * CFrame.new(side.X, 10.4, 0) * CFrame.Angles(0, 0, math.rad(side.Roll)),
			Color = roofColor,
			Material = Enum.Material.Slate,
		})
	end
	CreatePart(house, {
		Name = "GoldRidge",
		Size = Vector3.new(0.55, 0.55, 17.6),
		CFrame = origin * CFrame.new(0, 12.45, 0),
		Color = Color3.fromRGB(240, 192, 68),
		Material = Enum.Material.Metal,
	})

	-- Traditional dragon water jar beside the stairs
	BuildClayJarProp(house, (origin * CFrame.new(4.2, 0, 9.2)).Position)

	if interactiveCallback then
		CreateSurfaceSign(
			house,
			origin * CFrame.new(0, 9.2, 7.0),
			Vector3.new(8.6, 2.3, 0.35),
			"บ้านพักนักเพาะปลากัด",
			"กด [E] พักผ่อนฟื้นฟูปลากัดทุกตัวเต็ม 100%",
			Color3.fromRGB(115, 238, 168),
			true
		)
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "RestPrompt"
		prompt.ActionText = "พักผ่อนฟื้นฟูปลากัดทุกตัว 100%"
		prompt.ObjectText = "บ้านของคุณ"
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 16
		prompt.Parent = deck
		prompt.Triggered:Connect(interactiveCallback)
	end

	house.PrimaryPart = deck
	house.Parent = parent
end

local function BuildShopkeeperNPC(parent: Instance, origin: CFrame, shirtColor: Color3, nameText: string)
	local npc = Instance.new("Model")
	npc.Name = "Shopkeeper_" .. nameText
	local rootCF = origin * CFrame.new(0, 3.3, -0.4)
	CreatePart(npc, {
		Name = "Torso",
		Size = Vector3.new(1.85, 2.0, 0.92),
		CFrame = rootCF,
		Color = shirtColor,
	})
	local head = CreatePart(npc, {
		Name = "Head",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.28, 1.28, 1.28),
		CFrame = rootCF * CFrame.new(0, 1.65, 0),
		Color = Color3.fromRGB(244, 204, 170),
	})
	for _, xEye in ipairs({ -0.22, 0.22 }) do
		CreatePart(npc, {
			Name = "Eye",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.16, 0.18, 0.12),
			CFrame = head.CFrame * CFrame.new(xEye, 0.08, 0.58),
			Color = Color3.fromRGB(22, 22, 30),
			CanCollide = false,
		})
	end
	CreatePart(npc, {
		Name = "Smile",
		Size = Vector3.new(0.34, 0.08, 0.10),
		CFrame = head.CFrame * CFrame.new(0, -0.16, 0.60),
		Color = Color3.fromRGB(172, 74, 68),
		CanCollide = false,
	})
	for _, xArm in ipairs({ -1.32, 1.32 }) do
		CreatePart(npc, {
			Name = "Arm",
			Size = Vector3.new(0.75, 1.8, 0.75),
			CFrame = rootCF * CFrame.new(xArm, 0.05, 0.2) * CFrame.Angles(math.rad(-18), 0, 0),
			Color = Color3.fromRGB(244, 204, 170),
			CanCollide = false,
		})
	end
	CreatePart(npc, {
		Name = "FarmerHat",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.22, 2.15, 2.15),
		CFrame = head.CFrame * CFrame.new(0, 0.62, 0) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(218, 182, 112),
		Material = Enum.Material.Fabric,
		CanCollide = false,
	})
	npc.Parent = parent
end

local function BuildMarketBuilding(parent: Instance, origin: CFrame, name: string, roofColor: Color3, titleText: string, subText: string, promptAction: string, shirtColor: Color3, onTrigger, showFishes: boolean?)
	local bldg = Instance.new("Model")
	bldg.Name = name

	local floor = CreatePart(bldg, {
		Name = "ShopFloor",
		Size = Vector3.new(15, 0.5, 13),
		CFrame = origin * CFrame.new(0, 0.25, 0),
		Color = Color3.fromRGB(152, 134, 112),
		Material = Enum.Material.WoodPlanks,
	})
	local counter = CreatePart(bldg, {
		Name = "Counter",
		Size = Vector3.new(11.0, 2.4, 2.3),
		CFrame = origin * CFrame.new(0, 1.6, 3.0),
		Color = Color3.fromRGB(112, 68, 40),
		Material = Enum.Material.Wood,
	})
	CreatePart(bldg, {
		Name = "BackWall",
		Size = Vector3.new(14.0, 6.4, 0.8),
		CFrame = origin * CFrame.new(0, 3.7, -5.6),
		Color = Color3.fromRGB(126, 84, 56),
		Material = Enum.Material.WoodPlanks,
	})

	for _, xOff in ipairs({ -6.4, 6.4 }) do
		for _, zOff in ipairs({ -5.4, 5.4 }) do
			CreatePart(bldg, {
				Name = "CornerPost",
				Size = Vector3.new(0.75, 7.0, 0.75),
				CFrame = origin * CFrame.new(xOff, 4.0, zOff),
				Color = Color3.fromRGB(88, 52, 30),
				Material = Enum.Material.Wood,
			})
		end
	end

	for _, side in ipairs({ { Z = -3.6, Pitch = 22 }, { Z = 3.6, Pitch = -22 } }) do
		CreatePart(bldg, {
			Name = "MarketRoof",
			Size = Vector3.new(16.6, 0.42, 8.4),
			CFrame = origin * CFrame.new(0, 8.4, side.Z) * CFrame.Angles(math.rad(side.Pitch), 0, 0),
			Color = roofColor,
			Material = Enum.Material.Slate,
		})
	end

	BuildShopkeeperNPC(bldg, origin, shirtColor, name)

	if showFishes then
		for i, sp in ipairs({ "Plakat", "Halfmoon", "KoiGalaxy" }) do
			local jar = CreatePart(bldg, {
				Name = "DisplayJar_" .. i,
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(1.5, 1.35, 1.35),
				CFrame = origin * CFrame.new((i - 2) * 3.2, 3.55, 3.0) * CFrame.Angles(0, 0, math.rad(90)),
				Color = Color3.fromRGB(190, 236, 255),
				Transparency = 0.72,
				CanCollide = false,
			})
			local _ = jar
			local f = BettaModelBuilder.CreateFishModel({
				Name = "MarketSample_" .. i,
				Species = sp,
				Color = (i == 1 and { R = 235, G = 52, B = 72 }) or (i == 2 and { R = 52, G = 165, B = 248 }) or { R = 185, G = 72, B = 245 },
			}, 0.78, true)
			f:PivotTo(origin * CFrame.new((i - 2) * 3.2, 3.50, 3.0) * CFrame.Angles(0, math.rad(90), 0))
			f.Parent = bldg
		end
	end

	CreateSurfaceSign(
		bldg,
		origin * CFrame.new(0, 7.3, 5.8),
		Vector3.new(11.0, 2.5, 0.35),
		titleText,
		subText,
		Color3.fromRGB(248, 198, 76),
		true
	)

	if onTrigger then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "InteractPrompt"
		prompt.ActionText = promptAction
		prompt.ObjectText = titleText
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 16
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

	-- Open-air 4-column Royal Thai Pavilion (clean 360-degree sightlines all around the Arena!)
	for _, pos in ipairs({
		Vector3.new(-13.8, 0, -5.8),
		Vector3.new(13.8, 0, -5.8),
		Vector3.new(-13.8, 0, 9.8),
		Vector3.new(13.8, 0, 9.8),
	}) do
		CreatePart(pavilion, {
			Name = "ColumnPlinth",
			Size = Vector3.new(1.9, 1.0, 1.9),
			CFrame = origin * CFrame.new(pos + Vector3.new(0, 0.5, 0)),
			Color = Color3.fromRGB(152, 142, 130),
			Material = Enum.Material.Marble,
		})
		CreatePart(pavilion, {
			Name = "PavilionColumn",
			Size = Vector3.new(1.15, 12.6, 1.15),
			CFrame = origin * CFrame.new(pos + Vector3.new(0, 6.8, 0)),
			Color = Color3.fromRGB(108, 64, 36),
			Material = Enum.Material.Wood,
		})
	end

	for _, zOff in ipairs({ -5.8, 9.8 }) do
		CreatePart(pavilion, {
			Name = "CrossBeam",
			Size = Vector3.new(29.2, 0.9, 1.1),
			CFrame = origin * CFrame.new(0, 13.1, zOff),
			Color = Color3.fromRGB(94, 54, 30),
			Material = Enum.Material.Wood,
		})
	end

	for _, side in ipairs({ { Z = -4.3, Pitch = 22 }, { Z = 8.3, Pitch = -22 } }) do
		CreatePart(pavilion, {
			Name = "LowerRoofSlope",
			Size = Vector3.new(31.8, 0.42, 11.0),
			CFrame = origin * CFrame.new(0, 14.8, side.Z) * CFrame.Angles(math.rad(side.Pitch), 0, 0),
			Color = Color3.fromRGB(158, 40, 38),
			Material = Enum.Material.Slate,
		})
	end

	for _, side in ipairs({ { Z = -1.1, Pitch = 28 }, { Z = 5.1, Pitch = -28 } }) do
		CreatePart(pavilion, {
			Name = "UpperRoofSlope",
			Size = Vector3.new(24.8, 0.42, 7.4),
			CFrame = origin * CFrame.new(0, 17.1, side.Z) * CFrame.Angles(math.rad(side.Pitch), 0, 0),
			Color = Color3.fromRGB(178, 48, 44),
			Material = Enum.Material.Slate,
		})
	end

	CreatePart(pavilion, {
		Name = "PavilionGoldRidge",
		Size = Vector3.new(25.6, 0.65, 0.65),
		CFrame = origin * CFrame.new(0, 18.8, 2.0),
		Color = Color3.fromRGB(245, 198, 72),
		Material = Enum.Material.Metal,
	})

	for _, xOff in ipairs({ -12.8, 12.8 }) do
		CreatePart(pavilion, {
			Name = "ChofahFinial",
			Size = Vector3.new(0.5, 2.5, 0.5),
			CFrame = origin * CFrame.new(xOff, 19.7, 2.0) * CFrame.Angles(0, 0, math.rad((xOff < 0) and 22 or -22)),
			Color = Color3.fromRGB(248, 204, 76),
			Material = Enum.Material.Metal,
		})
	end

	for i, xOff in ipairs({ -11.8, 11.8 }) do
		for _, zOff in ipairs({ -5.6, 9.6 }) do
			local lantern = CreatePart(pavilion, {
				Name = "PaperLantern_" .. i,
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(1.1, 1.3, 1.1),
				CFrame = origin * CFrame.new(xOff, 11.2, zOff),
				Color = Color3.fromRGB(255, 212, 132),
				Material = Enum.Material.Neon,
				CanCollide = false,
			})
			local pl = Instance.new("PointLight")
			pl.Color = Color3.fromRGB(255, 210, 130)
			pl.Range = 18
			pl.Brightness = 0.26
			pl.Parent = lantern
		end
	end

	-- High Roof Crest Sign ONLY (keeps ground level behind and beside the arena 100% open & unobstructed!)
	CreateSurfaceSign(
		pavilion,
		origin * CFrame.new(0, 16.0, 10.0),
		Vector3.new(14.8, 2.3, 0.36),
		"สนามประลองปลากัดกลางหมู่บ้าน",
		"ตักปลาใส่โหล [J] · ปล่อยมุมแดงหรือน้ำเงิน [E] · กดดวล AI [B]",
		Color3.fromRGB(248, 202, 76),
		true
	)

	pavilion.Parent = parent
end

local function BuildLuckyWheelBooth(parent: Instance, origin: CFrame, onSpinPrompt)
	local booth = Instance.new("Model")
	booth.Name = "LuckyWheelPavilion"

	local deck = CreatePart(booth, {
		Name = "BoothDeck",
		Size = Vector3.new(11.0, 0.5, 9.0),
		CFrame = origin * CFrame.new(0, 0.25, 0),
		Color = Color3.fromRGB(126, 80, 46),
		Material = Enum.Material.WoodPlanks,
	})
	for _, xOff in ipairs({ -4.6, 4.6 }) do
		for _, zOff in ipairs({ -3.6, 3.6 }) do
			CreatePart(booth, {
				Name = "BoothPost",
				Size = Vector3.new(0.65, 6.6, 0.65),
				CFrame = origin * CFrame.new(xOff, 3.55, zOff),
				Color = Color3.fromRGB(92, 54, 30),
				Material = Enum.Material.Wood,
			})
		end
	end
	for _, side in ipairs({ { Z = -2.3, Pitch = 22 }, { Z = 2.3, Pitch = -22 } }) do
		CreatePart(booth, {
			Name = "BoothRoof",
			Size = Vector3.new(12.2, 0.38, 5.8),
			CFrame = origin * CFrame.new(0, 7.5, side.Z) * CFrame.Angles(math.rad(side.Pitch), 0, 0),
			Color = Color3.fromRGB(186, 56, 94),
			Material = Enum.Material.Slate,
		})
	end

	local counter = CreatePart(booth, {
		Name = "BoothCounter",
		Size = Vector3.new(7.4, 2.2, 1.9),
		CFrame = origin * CFrame.new(0, 1.5, 2.4),
		Color = Color3.fromRGB(106, 64, 36),
		Material = Enum.Material.Wood,
	})

	local wheelCenter = origin * CFrame.new(0, 4.2, -1.6)
	CreatePart(booth, {
		Name = "WheelStand",
		Size = Vector3.new(0.55, 4.0, 0.55),
		CFrame = origin * CFrame.new(0, 2.3, -1.9),
		Color = Color3.fromRGB(48, 54, 68),
		Material = Enum.Material.Metal,
	})
	CreatePart(booth, {
		Name = "WheelRim",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.34, 4.2, 4.2),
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
			Size = Vector3.new(0.95, 1.7, 0.42),
			CFrame = wheelCenter * CFrame.Angles(0, 0, ang) * CFrame.new(0, 0.96, 0.06),
			Color = sliceCols[sIdx],
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
		})
	end
	CreatePart(booth, {
		Name = "WheelHub",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(0.9, 0.9, 0.9),
		CFrame = wheelCenter * CFrame.new(0, 0, 0.25),
		Color = Color3.fromRGB(255, 224, 96),
		Material = Enum.Material.Neon,
		CanCollide = false,
	})

	CreateSurfaceSign(
		booth,
		origin * CFrame.new(0, 6.5, 3.8),
		Vector3.new(9.0, 2.2, 0.35),
		"ซุ้มวงล้อนำโชคงานวัด",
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
		prompt.MaxActivationDistance = 15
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
		Size = Vector3.new(9.0, 0.6, 5.4),
		CFrame = origin * CFrame.new(0, 0.3, 0),
		Color = Color3.fromRGB(72, 78, 96),
		Material = Enum.Material.Marble,
	})
	CreatePart(stand, {
		Name = "TrophyPlinth",
		Size = Vector3.new(2.2, 1.4, 2.2),
		CFrame = origin * CFrame.new(0, 1.3, 1.5),
		Color = Color3.fromRGB(48, 54, 72),
		Material = Enum.Material.Marble,
	})
	CreatePart(stand, {
		Name = "TrophyStem",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.8, 0.45, 0.45),
		CFrame = origin * CFrame.new(0, 2.4, 1.5) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(248, 198, 68),
		Material = Enum.Material.Metal,
	})
	CreatePart(stand, {
		Name = "TrophyCup",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.3, 1.4, 1.4),
		CFrame = origin * CFrame.new(0, 3.25, 1.5) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(252, 210, 74),
		Material = Enum.Material.Metal,
	})

	for _, xP in ipairs({ -3.8, 3.8 }) do
		CreatePart(stand, {
			Name = "BoardPost",
			Size = Vector3.new(0.5, 7.8, 0.5),
			CFrame = origin * CFrame.new(xP, 3.9, -1.2),
			Color = Color3.fromRGB(88, 54, 30),
			Material = Enum.Material.Wood,
		})
	end
	local board = CreatePart(stand, {
		Name = "LeaderboardBoard",
		Size = Vector3.new(7.8, 5.0, 0.36),
		CFrame = origin * CFrame.new(0, 5.3, -1.2),
		Color = Color3.fromRGB(38, 28, 22),
		Material = Enum.Material.Wood,
		CanCollide = false,
	})
	for _, faceId in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local sg = Instance.new("SurfaceGui")
		sg.Face = faceId
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 38
		sg.Parent = board

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.fromRGB(16, 24, 40)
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
		headLbl.Text = "ทำเนียบเจ้าสังเวียนหมู่บ้าน"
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

local function BuildThaiWoodenBoat(parent: Instance, originCF: CFrame)
	local boat = Instance.new("Model")
	boat.Name = "ThaiCanalRowboat"
	CreatePart(boat, {
		Name = "HullCenter",
		Size = Vector3.new(2.8, 0.65, 8.8),
		CFrame = originCF * CFrame.new(0, 0.12, 0),
		Color = Color3.fromRGB(112, 68, 38),
		Material = Enum.Material.WoodPlanks,
		CanCollide = false,
	})
	for _, zTip in ipairs({ -4.8, 4.8 }) do
		CreatePart(boat, {
			Name = "HullTip",
			Size = Vector3.new(1.6, 0.72, 2.2),
			CFrame = originCF * CFrame.new(0, 0.36, zTip) * CFrame.Angles(math.rad((zTip < 0) and 14 or -14), 0, 0),
			Color = Color3.fromRGB(98, 58, 32),
			Material = Enum.Material.Wood,
			CanCollide = false,
		})
	end
	for _, zSeat in ipairs({ -2.0, 0.4, 2.6 }) do
		CreatePart(boat, {
			Name = "BoatSeat",
			Size = Vector3.new(2.6, 0.18, 0.75),
			CFrame = originCF * CFrame.new(0, 0.48, zSeat),
			Color = Color3.fromRGB(134, 86, 48),
			Material = Enum.Material.WoodPlanks,
			CanCollide = false,
		})
	end
	boat.Parent = parent
end

local function BuildCurvedCanalBridgeAndCountryside(parent: Instance)
	local canalModel = Instance.new("Model")
	canalModel.Name = "CurvedVillageCanal"

	local canalWaypoints = {
		Vector3.new(-320, 0, 134),
		Vector3.new(-210, 0, 118),
		Vector3.new(-105, 0, 102),
		Vector3.new(0, 0, 108),
		Vector3.new(105, 0, 102),
		Vector3.new(210, 0, 118),
		Vector3.new(320, 0, 134),
	}
	local pts = SampleSplinePoints(canalWaypoints, 12)
	local canalW = 16.5

	for i = 1, #pts - 1 do
		local a = pts[i]
		local b = pts[i + 1]
		local len = (b - a).Magnitude
		if len > 0.1 then
			local mid = (a + b) * 0.5
			local segCF = CFrame.lookAt(Vector3.new(mid.X, 0.08, mid.Z), Vector3.new(b.X, 0.08, b.Z))

			CreatePart(canalModel, {
				Name = "CanalBed_" .. i,
				Size = Vector3.new(canalW + 1.6, 0.20, len + 1.8),
				CFrame = segCF,
				Color = Color3.fromRGB(72, 82, 68),
				Material = Enum.Material.Sand,
			})
			CreatePart(canalModel, {
				Name = "CanalWater_" .. i,
				Size = Vector3.new(canalW, 0.34, len + 1.8),
				CFrame = segCF * CFrame.new(0, 0.28 + ((i % 2) * 0.001), 0),
				Color = Color3.fromRGB(54, 158, 198),
				Material = Enum.Material.SmoothPlastic,
				Transparency = 0.32,
				Reflectance = 0.24,
				CanCollide = false,
			})
			for _, side in ipairs({ -1, 1 }) do
				local bankCF = segCF * CFrame.new(side * (canalW * 0.5 + 0.9), 0.36, 0)
				CreatePart(canalModel, {
					Name = "CanalBank_" .. i,
					Size = Vector3.new(1.8, 0.78, len + 1.6),
					CFrame = bankCF,
					Color = Color3.fromRGB(118, 120, 112),
					Material = Enum.Material.Rock,
				})
			end
		end
	end
	canalModel.Parent = parent

	-- Moored Thai wooden rowboats on the curving canal
	BuildThaiWoodenBoat(parent, CFrame.new(-28, 0.34, 105) * CFrame.Angles(0, math.rad(78), 0))
	BuildThaiWoodenBoat(parent, CFrame.new(34, 0.34, 105) * CFrame.Angles(0, math.rad(-82), 0))

	-- Arched Teakwood Bridge spanning the canal at (0, 0, 108)
	local bridge = Instance.new("Model")
	bridge.Name = "CanalBridge"
	for i = -5, 5 do
		local zPos = 108 + (i * 2.2)
		local archY = 1.85 - (math.abs(i) * 0.24)
		local pitch = (i < 0) and 8 or ((i > 0) and -8 or 0)
		CreatePart(bridge, {
			Name = "BridgePlank_" .. i,
			Size = Vector3.new(11.4, 0.45, 2.45),
			CFrame = CFrame.new(0, archY, zPos) * CFrame.Angles(math.rad(pitch), 0, 0),
			Color = Color3.fromRGB(122, 78, 46),
			Material = Enum.Material.WoodPlanks,
		})
		for _, xRail in ipairs({ -5.4, 5.4 }) do
			CreatePart(bridge, {
				Name = "BridgePost_" .. i,
				Size = Vector3.new(0.38, 1.5, 0.38),
				CFrame = CFrame.new(xRail, archY + 0.85, zPos),
				Color = Color3.fromRGB(92, 54, 30),
				Material = Enum.Material.Wood,
			})
		end
	end
	bridge.Parent = parent

	-- Lush Green Rice Paddy Plots flanking the Lotus Ponds
	for _, xField in ipairs({ -112, 112 }) do
		local paddy = Instance.new("Model")
		paddy.Name = "RicePaddyField"
		local pOrigin = CFrame.new(xField, 0, 152)
		CreatePart(paddy, {
			Name = "PaddyWater",
			Size = Vector3.new(54, 0.22, 38),
			CFrame = pOrigin * CFrame.new(0, 0.12, 0),
			Color = Color3.fromRGB(84, 168, 96),
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.28,
			CanCollide = false,
		})
		for r = -2, 2 do
			for c = -3, 3 do
				CreatePart(paddy, {
					Name = "RiceShoot",
					Size = Vector3.new(1.1, 1.4, 1.1),
					CFrame = pOrigin * CFrame.new(c * 6.8, 0.8, r * 6.4),
					Color = Color3.fromRGB(108, 188, 72),
					Material = Enum.Material.Grass,
					CanCollide = false,
				})
			end
		end
		paddy.Parent = parent
	end

	-- Southern Grand Village Entrance Gate at (0, 0, 184)
	local gate = Instance.new("Model")
	gate.Name = "VillageGate"
	local gateOrigin = CFrame.new(0, 0, 184)
	for _, xOff in ipairs({ -6.8, 6.8 }) do
		CreatePart(gate, {
			Name = "GateColumn",
			Size = Vector3.new(1.4, 10.2, 1.4),
			CFrame = gateOrigin * CFrame.new(xOff, 5.1, 0),
			Color = Color3.fromRGB(106, 64, 36),
			Material = Enum.Material.Wood,
		})
	end
	CreatePart(gate, {
		Name = "GateBeam",
		Size = Vector3.new(16.2, 1.3, 1.9),
		CFrame = gateOrigin * CFrame.new(0, 9.8, 0),
		Color = Color3.fromRGB(94, 56, 32),
		Material = Enum.Material.Wood,
	})
	for _, side in ipairs({ { Z = -1.4, Pitch = 24 }, { Z = 1.4, Pitch = -24 } }) do
		CreatePart(gate, {
			Name = "GateRoof",
			Size = Vector3.new(18.0, 0.42, 3.8),
			CFrame = gateOrigin * CFrame.new(0, 11.5, side.Z) * CFrame.Angles(math.rad(side.Pitch), 0, 0),
			Color = Color3.fromRGB(162, 44, 42),
			Material = Enum.Material.Slate,
		})
	end
	CreateSurfaceSign(
		gate,
		gateOrigin * CFrame.new(0, 8.2, 0.4),
		Vector3.new(12.2, 2.6, 0.4),
		"ยินดีต้อนรับสู่ หมู่บ้านปลากัดไทย",
		"ดินแดนนักเพาะปลากัด · ทางเดินชมธรรมชาติ · สังเวียนแชมป์",
		Color3.fromRGB(248, 200, 76),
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
		Size = Vector3.new(0.4, 18.0, 18.0),
		CFrame = CFrame.new(center + Vector3.new(0, 0.16, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(68, 78, 62),
		Material = Enum.Material.Sand,
	})

	local pondWater = CreatePart(pond, {
		Name = "PondWater",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.28, 17.0, 17.0),
		CFrame = CFrame.new(center + Vector3.new(0, 0.36, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(52, 154, 192),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.36,
		Reflectance = 0.25,
		CanCollide = false,
	})

	local fireflies = Instance.new("ParticleEmitter")
	fireflies.Name = "EveningFireflies"
	fireflies.Color = ColorSequence.new(Color3.fromRGB(255, 238, 118))
	fireflies.LightEmission = 1
	fireflies.Size = NumberSequence.new(0.18)
	fireflies.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	fireflies.Lifetime = NumberRange.new(2.2, 4.0)
	fireflies.Rate = 10
	fireflies.Speed = NumberRange.new(0.5, 1.4)
	fireflies.SpreadAngle = Vector2.new(60, 60)
	fireflies.Enabled = false
	fireflies.Parent = pondWater
	table.insert(FireflyEmitters, fireflies)

	for i = 1, 18 do
		local ang = (i / 18) * math.pi * 2
		local r = 8.6 + ((i % 2 == 0) and 0.4 or -0.2)
		local rockPos = center + Vector3.new(math.cos(ang) * r, 0.44, math.sin(ang) * r)
		CreatePart(pond, {
			Name = "RimRock_" .. i,
			Size = Vector3.new(1.8 + (i % 3) * 0.4, 0.8 + (i % 2) * 0.35, 1.5),
			CFrame = CFrame.new(rockPos) * CFrame.Angles(math.rad((i * 11) % 15), ang, 0),
			Color = (i % 2 == 0) and Color3.fromRGB(118, 122, 116) or Color3.fromRGB(98, 104, 98),
			Material = Enum.Material.Rock,
		})
	end

	for i, off in ipairs({
		Vector3.new(-3.4, 0.52, -2.4),
		Vector3.new(2.8, 0.52, -3.0),
		Vector3.new(-2.2, 0.52, 3.2),
		Vector3.new(3.6, 0.52, 2.2),
		Vector3.new(0.2, 0.52, -0.4),
	}) do
		CreatePart(pond, {
			Name = "LilyPad_" .. i,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.08, 1.9, 1.9),
			CFrame = CFrame.new(center + off) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(58, 148, 68),
			Material = Enum.Material.Grass,
			CanCollide = false,
		})
		if i % 2 == 1 then
			CreatePart(pond, {
				Name = "LotusBloom_" .. i,
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(0.68, 0.52, 0.68),
				CFrame = CFrame.new(center + off + Vector3.new(0, 0.24, 0)),
				Color = (i == 1) and Color3.fromRGB(248, 142, 182) or Color3.fromRGB(252, 236, 245),
				CanCollide = false,
			})
		end
	end

	-- Multiple real 3D wild Bettas visible swimming in the lotus pond!
	for fIdx, fSpec in ipairs({
		{ Sp = "Plakat", Off = Vector3.new(-1.8, 0.30, 1.2), Yaw = 35, Col = { R = 238, G = 62, B = 78 } },
		{ Sp = "Halfmoon", Off = Vector3.new(2.0, 0.30, -1.0), Yaw = -125, Col = { R = 52, G = 178, B = 248 } },
		{ Sp = "KoiGalaxy", Off = Vector3.new(0.4, 0.30, 2.6), Yaw = 110, Col = { R = 248, G = 198, B = 58 } },
	}) do
		local pondFish = BettaModelBuilder.CreateFishModel({
			Name = "PondWildBetta_" .. fIdx,
			Species = fSpec.Sp,
			Color = fSpec.Col,
		}, 0.95, true)
		pondFish:PivotTo(CFrame.new(center + fSpec.Off) * CFrame.Angles(0, math.rad(fSpec.Yaw), 0))
		pondFish.Parent = pond
	end

	-- Wooden fishing pier / dock facing the bund path
	local dockDir = (index == 1) and 1 or -1
	local dockOrigin = CFrame.new(center + Vector3.new(dockDir * 6.8, 0.65, -4.6)) * CFrame.Angles(0, math.rad(dockDir * -35), 0)
	local dockPlank = CreatePart(pond, {
		Name = "FishingDock",
		Size = Vector3.new(4.4, 0.35, 6.8),
		CFrame = dockOrigin,
		Color = Color3.fromRGB(122, 78, 46),
		Material = Enum.Material.WoodPlanks,
	})
	local signPost = CreatePart(pond, {
		Name = "PondSignPost",
		Size = Vector3.new(0.42, 3.8, 0.42),
		CFrame = dockOrigin * CFrame.new(0, 1.9, -2.6),
		Color = Color3.fromRGB(96, 60, 34),
		Material = Enum.Material.Wood,
	})
	CreateSurfaceSign(
		pond,
		signPost.CFrame * CFrame.new(0, 1.8, 0),
		Vector3.new(5.8, 2.0, 0.32),
		"สระบัวช้อนปลากัดทุ่งนา",
		"กด [E] ใช้กระชอนช้อนปลากัดป่า!",
		Color3.fromRGB(56, 214, 172),
		true
	)
	if onCatchPrompt then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "CatchPrompt"
		prompt.ActionText = "ช้อนปลากัดทุ่งนา!"
		prompt.ObjectText = "สระบัวธรรมชาติ"
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 15
		prompt.Parent = dockPlank
		prompt.Triggered:Connect(onCatchPrompt)
	end

	pond.Parent = parent
end

local function BuildTropicalTree(parent: Instance, pos: Vector3, seed: number)
	local tree = Instance.new("Model")
	tree.Name = "TropicalTree_" .. tostring(seed)

	local h = 10.5 + (seed % 4) * 1.8
	local leanX = math.rad(((seed % 3) - 1) * 5)
	local leanZ = math.rad(((seed % 2 == 0) and 4 or -4))

	CreatePart(tree, {
		Name = "Trunk",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(h, 1.6, 1.6),
		CFrame = CFrame.new(pos + Vector3.new(0, h / 2, 0)) * CFrame.Angles(leanX, 0, math.rad(90) + leanZ),
		Color = Color3.fromRGB(98, 68, 44),
		Material = Enum.Material.Wood,
	})

	local topPos = pos + Vector3.new(0, h, 0)
	local shades = {
		Color3.fromRGB(58, 132, 52),
		Color3.fromRGB(74, 152, 64),
		Color3.fromRGB(48, 114, 46),
	}
	for i, off in ipairs({
		Vector3.new(0, 1.6, 0),
		Vector3.new(-2.4, 0.2, 1.5),
		Vector3.new(2.4, 0.4, -1.4),
		Vector3.new(1.4, -0.1, 2.2),
		Vector3.new(-1.8, 0.5, -2.0),
	}) do
		CreatePart(tree, {
			Name = "Canopy_" .. i,
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(6.4 - (i * 0.35), 4.8 - (i * 0.2), 6.4 - (i * 0.35)),
			CFrame = CFrame.new(topPos + off),
			Color = shades[((seed + i) % 3) + 1],
			Material = Enum.Material.LeafyGrass,
		})
	end

	tree.Parent = parent
end

local function BuildVillageForestAndPerimeter(parent: Instance)
	-- Trees placed strictly outside the Central Open Arena Lawn (R > 68 from (0,0,2)) and between village districts
	local treeCoords = {
		-- Northern backdrop behind the 4 Private Farms
		Vector3.new(-145, 0, -152), Vector3.new(-118, 0, -168), Vector3.new(-64, 0, -174),
		Vector3.new(0, 0, -182),
		Vector3.new(64, 0, -174), Vector3.new(118, 0, -168), Vector3.new(145, 0, -152),
		-- Garden trees between the 4 Private Farms
		Vector3.new(-62, 0, -142), Vector3.new(0, 0, -148), Vector3.new(62, 0, -142),
		-- Scenic North Park (far from Arena)
		Vector3.new(-52, 0, -78), Vector3.new(48, 0, -76),
		-- West Stilt House Hamlet grove
		Vector3.new(-178, 0, 56), Vector3.new(-184, 0, 12), Vector3.new(-182, 0, -34), Vector3.new(-168, 0, -86),
		Vector3.new(-118, 0, 88), Vector3.new(-152, 0, 62),
		-- East Market Street grove
		Vector3.new(178, 0, 56), Vector3.new(184, 0, 12), Vector3.new(182, 0, -34), Vector3.new(168, 0, -86),
		Vector3.new(118, 0, 88), Vector3.new(152, 0, 62),
		-- Southern Canal & Rice Paddy trees
		Vector3.new(-155, 0, 138), Vector3.new(-86, 0, 178), Vector3.new(-32, 0, 186),
		Vector3.new(32, 0, 186), Vector3.new(86, 0, 178), Vector3.new(155, 0, 138),
		Vector3.new(-68, 0, 92), Vector3.new(68, 0, 92),
	}
	for idx, pos in ipairs(treeCoords) do
		BuildTropicalTree(parent, pos, idx)
	end

	-- Gentle rolling green hills framing the distant horizon
	for i, hill in ipairs({
		{ Pos = Vector3.new(-260, -4, -180), Size = Vector3.new(160, 34, 140) },
		{ Pos = Vector3.new(0, -5, -265), Size = Vector3.new(240, 38, 120) },
		{ Pos = Vector3.new(260, -4, -180), Size = Vector3.new(160, 34, 140) },
		{ Pos = Vector3.new(-275, -5, 40), Size = Vector3.new(120, 30, 220) },
		{ Pos = Vector3.new(275, -5, 40), Size = Vector3.new(120, 30, 220) },
	}) do
		CreatePart(parent, {
			Name = "DistantHill_" .. i,
			Shape = Enum.PartType.Ball,
			Size = hill.Size,
			CFrame = CFrame.new(hill.Pos),
			Color = Color3.fromRGB(62, 118, 56),
			Material = Enum.Material.LeafyGrass,
		})
	end

	-- Rustic bamboo/wood village boundary fence (expanded 440 x 390 playable perimeter)
	for i, seg in ipairs({
		{ Pos = Vector3.new(-118, 0, 198), Size = Vector3.new(204, 2.8, 0.5) },
		{ Pos = Vector3.new(118, 0, 198), Size = Vector3.new(204, 2.8, 0.5) },
		{ Pos = Vector3.new(0, 0, -198), Size = Vector3.new(440, 2.8, 0.5) },
		{ Pos = Vector3.new(-220, 0, 0), Size = Vector3.new(0.5, 2.8, 396) },
		{ Pos = Vector3.new(220, 0, 0), Size = Vector3.new(0.5, 2.8, 396) },
	}) do
		CreatePart(parent, {
			Name = "VillageFence_" .. i,
			Size = seg.Size,
			CFrame = CFrame.new(seg.Pos + Vector3.new(0, 1.4, 0)),
			Color = Color3.fromRGB(136, 116, 72),
			Material = Enum.Material.WoodPlanks,
		})
	end
end

-- =====================================================================
-- MODERN VILLAGE ADAPTATIONS: VENDING MACHINES, SPORT CRUISER SPAWNERS & DAY/NIGHT
-- =====================================================================

local function BuildVendingMachine(parent: Instance, origin: CFrame, machineIndex: number, onOpenShop, onQuickDispense)
	local vm = Instance.new("Model")
	vm.Name = "BettaVendingMachine_" .. tostring(machineIndex)

	local body = CreatePart(vm, {
		Name = "CabinetBody",
		Size = Vector3.new(4.2, 6.8, 2.8),
		CFrame = origin * CFrame.new(0, 3.4, 0),
		Color = Color3.fromRGB(32, 48, 78),
		Material = Enum.Material.Metal,
	})
	-- Warm Thai wood side frame so modern vending machine blends into the village aesthetic
	for _, xSide in ipairs({ -2.18, 2.18 }) do
		CreatePart(vm, {
			Name = "WoodTrimSide",
			Size = Vector3.new(0.22, 6.9, 2.95),
			CFrame = origin * CFrame.new(xSide, 3.45, 0),
			Color = Color3.fromRGB(118, 74, 44),
			Material = Enum.Material.Wood,
		})
	end
	CreatePart(vm, {
		Name = "WoodRoofCanopy",
		Size = Vector3.new(4.9, 0.38, 3.6),
		CFrame = origin * CFrame.new(0, 7.0, 0.25) * CFrame.Angles(math.rad(-8), 0, 0),
		Color = Color3.fromRGB(168, 48, 44),
		Material = Enum.Material.Slate,
	})

	-- Illuminated interior display recess
	local backGlow = CreatePart(vm, {
		Name = "DisplayBackLight",
		Size = Vector3.new(3.1, 3.6, 0.15),
		CFrame = origin * CFrame.new(-0.32, 4.2, 0.85),
		Color = Color3.fromRGB(215, 244, 255),
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	local vmLight = Instance.new("PointLight")
	vmLight.Color = Color3.fromRGB(185, 234, 255)
	vmLight.Range = 14
	vmLight.Brightness = 0.32
	vmLight.Parent = backGlow

	-- 3 Shelves with colorful 3D Betta food cans & vitamin bottles
	local canColors = {
		Color3.fromRGB(238, 68, 68),
		Color3.fromRGB(252, 204, 62),
		Color3.fromRGB(64, 198, 128),
		Color3.fromRGB(68, 168, 248),
		Color3.fromRGB(186, 86, 248),
		Color3.fromRGB(245, 142, 54),
	}
	for row = 1, 3 do
		local yShelf = 2.85 + (row - 1) * 1.1
		CreatePart(vm, {
			Name = "Shelf_" .. row,
			Size = Vector3.new(3.0, 0.08, 0.65),
			CFrame = origin * CFrame.new(-0.32, yShelf, 1.12),
			Color = Color3.fromRGB(84, 98, 122),
			Material = Enum.Material.Metal,
			CanCollide = false,
		})
		for col = 1, 4 do
			local cIdx = ((row + col) % #canColors) + 1
			CreatePart(vm, {
				Name = "FoodCan",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.62, 0.42, 0.42),
				CFrame = origin * CFrame.new(-1.42 + (col - 1) * 0.72, yShelf + 0.35, 1.14) * CFrame.Angles(0, 0, math.rad(90)),
				Color = canColors[cIdx],
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
			})
		end
	end

	-- Clear glass window & glowing keypad
	CreatePart(vm, {
		Name = "GlassWindow",
		Size = Vector3.new(3.15, 3.7, 0.10),
		CFrame = origin * CFrame.new(-0.32, 4.2, 1.42),
		Color = Color3.fromRGB(195, 238, 255),
		Transparency = 0.74,
		Reflectance = 0.18,
		CanCollide = false,
	})
	CreatePart(vm, {
		Name = "CoinKeypad",
		Size = Vector3.new(0.58, 1.8, 0.14),
		CFrame = origin * CFrame.new(1.62, 4.1, 1.42),
		Color = Color3.fromRGB(64, 224, 152),
		Material = Enum.Material.Neon,
		CanCollide = false,
	})
	local tray = CreatePart(vm, {
		Name = "PickupTray",
		Size = Vector3.new(2.8, 0.65, 0.35),
		CFrame = origin * CFrame.new(-0.2, 1.35, 1.38),
		Color = Color3.fromRGB(18, 24, 38),
		Material = Enum.Material.Metal,
		CanCollide = false,
	})

	CreateSurfaceSign(
		vm,
		origin * CFrame.new(0, 6.35, 1.44) * CFrame.Angles(0, math.pi, 0),
		Vector3.new(4.0, 0.95, 0.14),
		"ตู้กดอาหารปลากัด 24 ชม.",
		"[E] เลือกซื้อ · [R] กดด่วนไรแดง x3",
		Color3.fromRGB(72, 228, 178),
		false
	)

	local shopPrompt = Instance.new("ProximityPrompt")
	shopPrompt.Name = "VendingShopPrompt"
	shopPrompt.ObjectText = "ตู้อัตโนมัติอาหารปลา"
	shopPrompt.ActionText = "เปิดเลือกอาหาร & วิตามิน"
	shopPrompt.KeyboardKeyCode = Enum.KeyCode.E
	shopPrompt.HoldDuration = 0
	shopPrompt.MaxActivationDistance = 12
	shopPrompt.Parent = body
	shopPrompt.Triggered:Connect(function(plr)
		if onOpenShop then
			onOpenShop(plr)
		end
	end)

	local quickPrompt = Instance.new("ProximityPrompt")
	quickPrompt.Name = "VendingQuickPrompt"
	quickPrompt.ObjectText = "ตู้อัตโนมัติอาหารปลา"
	quickPrompt.ActionText = "กดด่วน! ไรแดงสด x3 (90 เหรียญ)"
	quickPrompt.KeyboardKeyCode = Enum.KeyCode.R
	quickPrompt.UIOffset = Vector2.new(0, 68)
	quickPrompt.HoldDuration = 0
	quickPrompt.MaxActivationDistance = 12
	quickPrompt.Parent = body
	quickPrompt.Triggered:Connect(function(plr)
		if onQuickDispense then
			local ok = onQuickDispense(plr)
			if ok then
				local dropCan = CreatePart(vm, {
					Name = "DispensedCan",
					Shape = Enum.PartType.Cylinder,
					Size = Vector3.new(0.65, 0.45, 0.45),
					CFrame = tray.CFrame * CFrame.new(0, 0.45, 0.15),
					Color = Color3.fromRGB(238, 62, 68),
					Material = Enum.Material.Neon,
					CanCollide = false,
				})
				task.delay(1.2, function()
					if dropCan and dropCan.Parent then
						dropCan:Destroy()
					end
				end)
			end
		end
	end)

	vm.PrimaryPart = body
	vm.Parent = parent
end

local function WeldCarPart(chassis: BasePart, part: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = chassis
	w.Part1 = part
	w.Parent = part
end

local function BuildCruiserModel(originCF: CFrame, paintColor: Color3, isStaticDisplay: boolean): (Model, VehicleSeat?)
	local car = Instance.new("Model")
	car.Name = isStaticDisplay and "DisplayVillageCruiser" or "PlayerVillageCruiser"

	local function makeCarPart(name: string, shape, sizeVec: Vector3, col: Color3, mat, offsetCF: CFrame, collide: boolean?, trans: number?)
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = shape or Enum.PartType.Block
		p.Size = sizeVec
		p.Color = col
		p.Material = mat or Enum.Material.SmoothPlastic
		p.Transparency = trans or 0
		p.Anchored = isStaticDisplay
		p.CanCollide = (collide == true)
		p.CanQuery = isStaticDisplay
		p.Massless = (name ~= "Chassis")
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.CFrame = originCF * offsetCF
		p.Parent = car
		return p
	end

	local chassis = makeCarPart("Chassis", Enum.PartType.Block, Vector3.new(4.8, 1.1, 8.8), paintColor, Enum.Material.SmoothPlastic, CFrame.new(0, 1.5, 0), true, 0)
	if not isStaticDisplay then
		chassis.CustomPhysicalProperties = PhysicalProperties.new(1.2, 0.05, 0.0, 100, 100)
	end
	car.PrimaryPart = chassis

	-- Aerodynamic Sport Hood, Racing Stripe, Fenders, Windshield & Spoiler
	local hood = makeCarPart("SportHood", Enum.PartType.Block, Vector3.new(4.5, 0.55, 3.2), paintColor, Enum.Material.SmoothPlastic, CFrame.new(0, 2.15, -2.5) * CFrame.Angles(math.rad(6), 0, 0), false, 0)
	local stripe = makeCarPart("RacingStripe", Enum.PartType.Block, Vector3.new(1.1, 0.58, 8.6), Color3.fromRGB(255, 232, 118), Enum.Material.SmoothPlastic, CFrame.new(0, 1.82, 0), false, 0)
	local rearDeck = makeCarPart("RearDeck", Enum.PartType.Block, Vector3.new(4.6, 0.65, 2.4), paintColor, Enum.Material.SmoothPlastic, CFrame.new(0, 2.2, 3.0), false, 0)
	local spoiler = makeCarPart("SportSpoiler", Enum.PartType.Block, Vector3.new(4.9, 0.22, 0.95), Color3.fromRGB(28, 34, 48), Enum.Material.Metal, CFrame.new(0, 3.05, 4.0) * CFrame.Angles(math.rad(10), 0, 0), false, 0)
	local windshield = makeCarPart("Windshield", Enum.PartType.Block, Vector3.new(4.3, 1.35, 0.22), Color3.fromRGB(185, 236, 255), Enum.Material.SmoothPlastic, CFrame.new(0, 2.85, -1.0) * CFrame.Angles(math.rad(-28), 0, 0), false, 0.45)

	for _, xSide in ipairs({ -1.75, 1.75 }) do
		local hl = makeCarPart("Headlight", Enum.PartType.Ball, Vector3.new(0.75, 0.55, 0.45), Color3.fromRGB(255, 248, 195), Enum.Material.Neon, CFrame.new(xSide, 1.75, -4.35), false, 0)
		local tl = makeCarPart("Taillight", Enum.PartType.Block, Vector3.new(0.95, 0.36, 0.22), Color3.fromRGB(248, 58, 68), Enum.Material.Neon, CFrame.new(xSide, 1.85, 4.42), false, 0)
		if not isStaticDisplay then
			WeldCarPart(chassis, hl)
			WeldCarPart(chassis, tl)
		end
	end

	for _, wOff in ipairs({
		Vector3.new(-2.45, 1.1, -2.7),
		Vector3.new(2.45, 1.1, -2.7),
		Vector3.new(-2.45, 1.1, 2.7),
		Vector3.new(2.45, 1.1, 2.7),
	}) do
		local wheel = makeCarPart("Wheel", Enum.PartType.Cylinder, Vector3.new(0.75, 2.1, 2.1), Color3.fromRGB(26, 30, 38), Enum.Material.SmoothPlastic, CFrame.new(wOff) * CFrame.Angles(0, 0, math.rad(90)), false, 0)
		local rim = makeCarPart("WheelRim", Enum.PartType.Cylinder, Vector3.new(0.80, 1.15, 1.15), Color3.fromRGB(238, 198, 78), Enum.Material.Metal, CFrame.new(wOff) * CFrame.Angles(0, 0, math.rad(90)), false, 0)
		if not isStaticDisplay then
			WeldCarPart(chassis, wheel)
			WeldCarPart(chassis, rim)
		end
	end

	local seat: VehicleSeat? = nil
	if not isStaticDisplay then
		WeldCarPart(chassis, hood)
		WeldCarPart(chassis, stripe)
		WeldCarPart(chassis, rearDeck)
		WeldCarPart(chassis, spoiler)
		WeldCarPart(chassis, windshield)

		local vs = Instance.new("VehicleSeat")
		vs.Name = "DriverSeat"
		vs.Size = Vector3.new(2.2, 0.6, 2.2)
		vs.Color = Color3.fromRGB(36, 42, 56)
		vs.Material = Enum.Material.Fabric
		vs.MaxSpeed = 46
		vs.Torque = 20
		vs.TurnSpeed = 1.6
		vs.HeadsUpDisplay = false
		vs.Anchored = false
		vs.CanCollide = false
		vs.CFrame = originCF * CFrame.new(0, 2.05, 0.35)
		vs.Parent = car
		WeldCarPart(chassis, vs)
		seat = vs

		-- Keep cruiser upright over bridges & curves so kids never flip upside down!
		local bg = Instance.new("BodyGyro")
		bg.Name = "UprightStabilizer"
		bg.MaxTorque = Vector3.new(400000, 0, 400000)
		bg.P = 18000
		bg.D = 900
		bg.CFrame = CFrame.new()
		bg.Parent = chassis
	end

	return car, seat
end

function WorldBuilder.SpawnPlayerCruiser(player: Player, customSpawnCF: CFrame?)
	if not player or not player.Parent then
		return false, "ไม่พบผู้เล่น"
	end
	local old = PlayerVehicles[player.UserId]
	if old and old.Model and old.Model.Parent then
		old.Model:Destroy()
	end
	PlayerVehicles[player.UserId] = nil

	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")

	local spawnCF = customSpawnCF
	if not spawnCF then
		if root and root:IsA("BasePart") then
			local flatLook = Vector3.new(root.CFrame.LookVector.X, 0, root.CFrame.LookVector.Z)
			if flatLook.Magnitude < 0.1 then
				flatLook = Vector3.new(0, 0, -1)
			end
			local pos = Vector3.new(root.Position.X, 0.5, root.Position.Z) + flatLook.Unit * 7.5
			-- Keep spawned cars outside the central Stadium ring
			if (Vector3.new(pos.X, 0, pos.Z) - Vector3.new(0, 0, 2)).Magnitude < 24 then
				pos = Vector3.new(25, 0.5, 68)
			end
			spawnCF = CFrame.lookAt(pos, pos + flatLook.Unit)
		else
			spawnCF = CFrame.new(25, 0.5, 68)
		end
	end

	local palette = {
		Color3.fromRGB(238, 58, 68),
		Color3.fromRGB(48, 152, 248),
		Color3.fromRGB(52, 204, 132),
		Color3.fromRGB(168, 82, 245),
		Color3.fromRGB(248, 168, 42),
	}
	local paint = palette[(math.abs(player.UserId) % #palette) + 1]

	local worldFolder = Workspace:FindFirstChild("WorldDecor") or Workspace
	local carModel, seat = BuildCruiserModel(spawnCF, paint, false)
	carModel.Parent = worldFolder

	PlayerVehicles[player.UserId] = {
		Model = carModel,
		Chassis = carModel.PrimaryPart,
		Seat = seat,
		SteerYaw = math.atan2(-spawnCF.LookVector.X, -spawnCF.LookVector.Z),
	}

	if hum and seat then
		task.defer(function()
			if hum.Parent and seat.Parent then
				seat:Sit(hum)
			end
		end)
	end
	return true, "เสกรถสปอร์ตมินิชมหมู่บ้านแล้ว! กด [W/A/S/D] ขับเที่ยวตามทางโค้งได้เลย!"
end

function WorldBuilder.CleanupPlayer(player: Player)
	if not player then
		return
	end
	local entry = PlayerVehicles[player.UserId]
	if entry and entry.Model and entry.Model.Parent then
		entry.Model:Destroy()
	end
	PlayerVehicles[player.UserId] = nil
end

local function BuildSportCarSpawnerPad(parent: Instance, origin: CFrame, padIndex: number, displayColor: Color3)
	local padModel = Instance.new("Model")
	padModel.Name = "SportCruiserSpawner_" .. tostring(padIndex)

	local padBase = CreatePart(padModel, {
		Name = "SpawnerPad",
		Size = Vector3.new(9.5, 0.28, 13.5),
		CFrame = origin * CFrame.new(0, 0.14, 0),
		Color = Color3.fromRGB(34, 44, 66),
		Material = Enum.Material.Slate,
	})
	CreatePart(padModel, {
		Name = "NeonRim",
		Size = Vector3.new(9.9, 0.18, 13.9),
		CFrame = origin * CFrame.new(0, 0.10, 0),
		Color = Color3.fromRGB(64, 214, 255),
		Material = Enum.Material.Neon,
	})

	local displayCar = BuildCruiserModel(origin * CFrame.new(0, 0.25, -1.2), displayColor, true)
	displayCar.Parent = padModel

	local signPost = CreatePart(padModel, {
		Name = "CarSignPost",
		Size = Vector3.new(0.45, 4.8, 0.45),
		CFrame = origin * CFrame.new(-4.2, 2.4, 5.2),
		Color = Color3.fromRGB(92, 58, 34),
		Material = Enum.Material.Wood,
	})
	CreateSurfaceSign(
		padModel,
		signPost.CFrame * CFrame.new(0, 2.1, 0),
		Vector3.new(6.8, 2.1, 0.30),
		"จุดเสกรถสปอร์ตชมหมู่บ้าน",
		"กด [E] เรียกรถขับชมวิวตามทางโค้งฟรี!",
		Color3.fromRGB(64, 218, 255),
		true
	)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SpawnCruiserPrompt"
	prompt.ObjectText = "จุดเรียกรถสปอร์ตมินิ"
	prompt.ActionText = "เสกรถสปอร์ตขับชมหมู่บ้านฟรี!"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 15
	prompt.Parent = padBase
	prompt.Triggered:Connect(function(plr)
		local spawnOutCF = origin * CFrame.new(0, 0.6, 10.5)
		local _, msg = WorldBuilder.SpawnPlayerCruiser(plr, spawnOutCF)
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local notify = remotes and remotes:FindFirstChild("Notify")
		if notify then
			notify:FireClient(plr, msg, false)
		end
	end)

	padModel.Parent = parent
end

local function StartVehicleAndDayNightLoops()
	local RunService = game:GetService("RunService")

	if VehicleHeartbeatConn then
		VehicleHeartbeatConn:Disconnect()
	end
	VehicleHeartbeatConn = RunService.Heartbeat:Connect(function(dt)
		for uid, entry in pairs(PlayerVehicles) do
			local chassis = entry.Chassis
			local seat = entry.Seat
			if not chassis or not chassis.Parent or not seat or not seat.Parent then
				PlayerVehicles[uid] = nil
			else
				if seat.Occupant then
					if chassis.Anchored then
						chassis.Anchored = false
					end
					local throttle = seat.ThrottleFloat
					local steer = seat.SteerFloat
					if math.abs(throttle) > 0.02 or math.abs(steer) > 0.02 then
						local turnDir = (throttle >= -0.05) and 1 or -1
						entry.SteerYaw -= steer * 2.15 * dt * turnDir
					end
					local lookDir = Vector3.new(-math.sin(entry.SteerYaw), 0, -math.cos(entry.SteerYaw))
					local targetSpeed = throttle * 46
					local curVel = chassis.AssemblyLinearVelocity
					local horizVel = Vector3.new(curVel.X, 0, curVel.Z):Lerp(lookDir * targetSpeed, math.clamp(dt * 8, 0, 1))

					-- Gently steer away from entering the Stadium center fountain/stage
					local distArena = (Vector3.new(chassis.Position.X, 0, chassis.Position.Z) - Vector3.new(0, 0, 2)).Magnitude
					if distArena < 18 then
						local pushOut = (Vector3.new(chassis.Position.X, 0, chassis.Position.Z) - Vector3.new(0, 0, 2)).Unit
						horizVel = pushOut * 22
					end

					chassis.AssemblyLinearVelocity = Vector3.new(horizVel.X, math.clamp(curVel.Y, -45, 18), horizVel.Z)
					local gyro = chassis:FindFirstChild("UprightStabilizer")
					if gyro and gyro:IsA("BodyGyro") then
						gyro.MaxTorque = Vector3.new(400000, 400000, 400000)
						gyro.CFrame = CFrame.lookAt(Vector3.zero, lookDir)
					end
				else
					-- Keep empty parked cruisers gently stationary so they never roll into canals
					if not chassis.Anchored and chassis.AssemblyLinearVelocity.Magnitude < 1.5 then
						chassis.Anchored = true
					end
				end
			end
		end
	end)

	-- Gentle scenic Day/Night Cycle (never pitch-black at night; warm lanterns + fireflies glow at evening!)
	if DayNightConn then
		DayNightConn:Disconnect()
	end
	local cycleClock = 14.5
	DayNightConn = RunService.Heartbeat:Connect(function(dt)
		-- Smoothly advance ~1 game hour every 16 seconds (~6.4 minutes per full 24h day, faster through late night)
		local isNight = (cycleClock >= 19.0 or cycleClock < 6.2)
		local rate = isNight and 0.16 or 0.055
		cycleClock = (cycleClock + dt * rate) % 24
		Lighting.ClockTime = cycleClock

		if isNight then
			Lighting.Brightness = 1.15
			Lighting.Ambient = Color3.fromRGB(68, 78, 104)
			Lighting.OutdoorAmbient = Color3.fromRGB(88, 102, 136)
		else
			Lighting.Brightness = 1.65
			Lighting.Ambient = Color3.fromRGB(58, 66, 78)
			Lighting.OutdoorAmbient = Color3.fromRGB(96, 108, 126)
		end

		for _, em in ipairs(FireflyEmitters) do
			if em and em.Parent and em.Enabled ~= isNight then
				em.Enabled = isNight
			end
		end
	end)
end

function WorldBuilder.Initialize(callbacks)
	ConfigureAtmosphereAndEffects()

	local oldLobby = Workspace:FindFirstChild("LobbyDecor")
	if oldLobby then
		oldLobby:Destroy()
	end
	table.clear(FireflyEmitters)

	local worldFolder = Workspace:FindFirstChild("WorldDecor")
	if not worldFolder then
		worldFolder = Instance.new("Folder")
		worldFolder.Name = "WorldDecor"
		worldFolder.Parent = Workspace
	end
	worldFolder:ClearAllChildren()

	BuildCurvedRoadNetwork(worldFolder)
	BuildThaiFightingPavilion(worldFolder)
	BuildCurvedCanalBridgeAndCountryside(worldFolder)

	-- Fairground Lucky Wheel along the West winding road (108 studs away from the Arena!)
	BuildLuckyWheelBooth(
		worldFolder,
		FaceFrontToward(Vector3.new(-76, 0, 78), Vector3.new(-62, 0, 58)),
		function(triggerPlayer)
			if callbacks and callbacks.OnOpenShop then
				callbacks.OnOpenShop(triggerPlayer, "Minigame_LuckyWheel")
			end
		end
	)

	-- Hall of Fame Trophy Monument near the South-East Promenade entrance (well clear of Arena sides!)
	BuildChampionTrophyLeaderboard(
		worldFolder,
		FaceFrontToward(Vector3.new(34, 0, 44), Vector3.new(8, 0, 52))
	)

	-- Twin Scenic Lotus Ponds south of the curving canal
	local function openPondCatch(triggerPlayer)
		if callbacks and callbacks.OnOpenShop then
			callbacks.OnOpenShop(triggerPlayer, "Minigame_NetCatch")
		end
	end
	BuildLotusPond(worldFolder, Vector3.new(-56, 0, 154), 1, openPondCatch)
	BuildLotusPond(worldFolder, Vector3.new(56, 0, 154), 2, openPondCatch)

	-- West Winding Stilt-House Hamlet (all facing the curved village road!)
	BuildThaiHouse(
		worldFolder,
		FaceFrontToward(Vector3.new(-136, 0, 34), Vector3.new(-112, 0, 24)),
		"PlayerBreederHouse",
		Color3.fromRGB(168, 46, 44),
		function(triggerPlayer)
			if callbacks and callbacks.OnRestAtHome then
				callbacks.OnRestAtHome(triggerPlayer)
			end
		end
	)
	BuildThaiHouse(worldFolder, FaceFrontToward(Vector3.new(-158, 0, -10), Vector3.new(-134, 0, -10)), "VillageHouse_2", Color3.fromRGB(144, 70, 40))
	BuildThaiHouse(worldFolder, FaceFrontToward(Vector3.new(-118, 0, 68), Vector3.new(-96, 0, 56)), "VillageHouse_3", Color3.fromRGB(154, 50, 46))
	BuildThaiHouse(worldFolder, FaceFrontToward(Vector3.new(-150, 0, -56), Vector3.new(-126, 0, -52)), "VillageHouse_4", Color3.fromRGB(138, 74, 44))
	BuildThaiHouse(worldFolder, FaceFrontToward(Vector3.new(-122, 0, -88), Vector3.new(-102, 0, -80)), "VillageHouse_5", Color3.fromRGB(160, 46, 46))

	-- East Winding Market Street (all facing the curved market road!)
	BuildMarketBuilding(
		worldFolder,
		FaceFrontToward(Vector3.new(134, 0, 34), Vector3.new(110, 0, 24)),
		"BettaSpeciesMarket",
		Color3.fromRGB(172, 50, 46),
		"ร้านขายปลากัดพันธุ์แท้",
		"กด [E] เลือกซื้อปลากัดสายพันธุ์หายาก",
		"เปิดร้านขายปลากัด",
		Color3.fromRGB(224, 132, 44),
		function(triggerPlayer)
			if callbacks and callbacks.OnOpenShop then
				callbacks.OnOpenShop(triggerPlayer, "Shop")
			end
		end,
		true
	)
	BuildMarketBuilding(
		worldFolder,
		FaceFrontToward(Vector3.new(156, 0, -8), Vector3.new(132, 0, -8)),
		"FoodCareApothecary",
		Color3.fromRGB(48, 132, 88),
		"ร้านอาหารและยาบำรุงปลา",
		"กด [E] ซื้ออาหารปลากัดและวิตามิน",
		"เปิดร้านอาหาร & ยา",
		Color3.fromRGB(54, 158, 98),
		function(triggerPlayer)
			if callbacks and callbacks.OnOpenShop then
				callbacks.OnOpenShop(triggerPlayer, "Items")
			end
		end,
		false
	)
	BuildMarketBuilding(
		worldFolder,
		FaceFrontToward(Vector3.new(86, 0, 74), Vector3.new(76, 0, 52)),
		"TestTreasuryHall",
		Color3.fromRGB(208, 152, 44),
		"ศาลาของขวัญประจำหมู่บ้าน",
		"กด [E] รับฟรี +10,000 เหรียญและอาหารครบชุด",
		"รับของขวัญ +10,000 เหรียญ",
		Color3.fromRGB(58, 132, 224),
		function(triggerPlayer)
			if callbacks and callbacks.OnGrantTest then
				callbacks.OnGrantTest(triggerPlayer)
			end
		end,
		false
	)
	BuildMarketBuilding(
		worldFolder,
		FaceFrontToward(Vector3.new(148, 0, -54), Vector3.new(124, 0, -48)),
		"VillageTeaHouse",
		Color3.fromRGB(126, 68, 40),
		"โรงน้ำชา & ลานจับคู่ปลากัด",
		"กด [E] เล่นมินิเกมเปิดการ์ดจับคู่ปลากัด!",
		"เล่นมินิเกมจับคู่ปลากัด!",
		Color3.fromRGB(168, 98, 56),
		function(triggerPlayer)
			if callbacks and callbacks.OnOpenShop then
				callbacks.OnOpenShop(triggerPlayer, "Minigame_MemoryPearl")
			end
		end,
		false
	)

	BuildVillageForestAndPerimeter(worldFolder)

	-- Automated Betta Food & Vitamin Vending Machines (Spawn Promenade & Northern Farm Crossroads)
	local openFoodTab = function(plr)
		if callbacks and callbacks.OnOpenShop then
			callbacks.OnOpenShop(plr, "Care")
		end
	end
	local quickBuyBloodworm = function(plr)
		if callbacks and callbacks.OnQuickVendingBuy then
			return callbacks.OnQuickVendingBuy(plr)
		end
		return false
	end
	BuildVendingMachine(worldFolder, FaceFrontToward(Vector3.new(-19, 0, 52), Vector3.new(-4, 0, 56)), 1, openFoodTab, quickBuyBloodworm)
	BuildVendingMachine(worldFolder, FaceFrontToward(Vector3.new(12, 0, -104), Vector3.new(0, 0, -110)), 2, openFoodTab, quickBuyBloodworm)

	-- Sport Cruiser Spawner Pads (South Spawn Promenade & Northern Farm Crossroads)
	BuildSportCarSpawnerPad(worldFolder, FaceFrontToward(Vector3.new(26, 0, 68), Vector3.new(12, 0, 62)), 1, Color3.fromRGB(238, 58, 68))
	BuildSportCarSpawnerPad(worldFolder, FaceFrontToward(Vector3.new(-16, 0, -102), Vector3.new(-4, 0, -110)), 2, Color3.fromRGB(52, 162, 248))

	StartVehicleAndDayNightLoops()
end

return WorldBuilder
