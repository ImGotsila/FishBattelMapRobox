-- ReplicatedStorage/Shared/BettaModelBuilder (ModuleScript)
-- Builds 3D Betta fish models oriented so -Z is forward (nose-first for TankManager, CombatManager, JarToolManager, BettaUI).
-- Automatically uses the imported 6-breed rigged MeshPart/Bone/SurfaceAppearance models from
-- ServerStorage.BettaAssets (server) or ReplicatedStorage.BettaClientAssets (client ViewportFrames)
-- whenever available, and falls back seamlessly to the sculpted procedural model before GLB import.

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local BettaConfig = require(script.Parent.BettaConfig)
local BettaGenes = require(script.Parent.BettaGenes)

local BettaModelBuilder = {}

local function ColorFromTable(colorTable, fallback: Color3): Color3
	if typeof(colorTable) == "table" and colorTable.R and colorTable.G and colorTable.B then
		return Color3.fromRGB(
			math.clamp(math.floor(colorTable.R), 0, 255),
			math.clamp(math.floor(colorTable.G), 0, 255),
			math.clamp(math.floor(colorTable.B), 0, 255)
		)
	end
	return fallback
end

local function CreatePart(props)
	local part = Instance.new("Part")
	part.Name = props.Name or "Part"
	part.Shape = props.Shape or Enum.PartType.Block
	part.Size = props.Size or Vector3.new(1, 1, 1)
	part.Color = props.Color or Color3.fromRGB(255, 255, 255)
	part.Material = props.Material or Enum.Material.SmoothPlastic
	part.Transparency = 0
	part.Reflectance = props.Reflectance or 0
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.Anchored = props.Anchored == true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CFrame = props.CFrame or CFrame.new()
	part.Parent = props.Parent

	if props.Ellipsoid then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end

	return part
end

local function WeldToBody(part: BasePart, body: BasePart)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = body
	weld.Part1 = part
	weld.Parent = part
end

local function GetBettaAssetContainer(): Folder?
	if RunService:IsServer() then
		local assets = ServerStorage:FindFirstChild("BettaAssets")
		if assets and assets:IsA("Folder") then
			return assets
		end
	end
	local clientAssets = ReplicatedStorage:FindFirstChild("BettaClientAssets")
	if clientAssets and clientAssets:IsA("Folder") then
		return clientAssets
	end
	return nil
end

local function AlignRiggedPivotNoseForward(model: Model, body: BasePart)
	local bones = {}
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("Bone") then
			bones[desc.Name] = desc
		end
	end
	local face = bones.FaceAnchor
	local tail = bones.Tail_Base or bones.TailUpper_Base
	if not (face and tail) then
		-- Standard GLB orientation from Betta_Fish_Model_Texture_Roblox_Kit: head along -X -> pivot +90 deg Y maps -X to -Z
		body.PivotOffset = CFrame.Angles(0, math.rad(90), 0)
		return
	end
	local tailPos = tail.WorldPosition
	if bones.TailLower_Base then
		tailPos = (tailPos + bones.TailLower_Base.WorldPosition) * 0.5
	end
	local worldForward = face.WorldPosition - tailPos
	if worldForward.Magnitude < 0.0001 then
		body.PivotOffset = CFrame.Angles(0, math.rad(90), 0)
		return
	end
	local worldUp = Vector3.yAxis
	if bones.Dorsal_Base and bones.Anal_Base then
		local u = bones.Dorsal_Base.WorldPosition - bones.Anal_Base.WorldPosition
		if u.Magnitude > 0.0001 then
			worldUp = u.Unit
		end
	end
	local localForward = body.CFrame:VectorToObjectSpace(worldForward).Unit
	local localUp = body.CFrame:VectorToObjectSpace(worldUp).Unit
	body.PivotOffset = CFrame.lookAt(Vector3.zero, localForward, localUp)
end

local function TryBuildRiggedBettaModel(bettaData, scale: number, isAnchored: boolean): Model?
	local assets = GetBettaAssetContainer()
	if not assets then
		return nil
	end
	local templates = assets:FindFirstChild("Templates")
	local looks = assets:FindFirstChild("Looks")
	if not (templates and looks) then
		return nil
	end

	local speciesKey = (bettaData and bettaData.Species) or "Plakat"
	local speciesInfo = BettaConfig.Species[speciesKey]
	local rawDNA = bettaData and bettaData.DNA
	local dna = rawDNA and BettaGenes.Deserialize(rawDNA) or nil
	local hasExplicitDNA = (dna ~= nil)

	if not dna then
		local breed = (speciesInfo and speciesInfo.ModelBreed) or BettaGenes.MapGameSpeciesToBreed(speciesKey)
		local preset = (bettaData and type(bettaData.Preset) == "string" and BettaGenes.Presets[bettaData.Preset])
			and bettaData.Preset
			or (speciesInfo and speciesInfo.DefaultPreset)
			or BettaGenes.DefaultPresetForSpecies(speciesKey)
		dna = BettaGenes.Founder(breed, preset)
	end

	local expressed = BettaGenes.Express(dna)
	local template = templates:FindFirstChild(expressed.Breed)
	if not (template and template:IsA("Model")) then
		return nil
	end

	local breedLooks = looks:FindFirstChild(expressed.Breed)
	local activePattern = expressed.Pattern
	local patternFolder = breedLooks and breedLooks:FindFirstChild(activePattern)
	if not (patternFolder and patternFolder:FindFirstChild("Body") and patternFolder:FindFirstChild("Fins")) then
		activePattern = "Solid"
		patternFolder = breedLooks and breedLooks:FindFirstChild("Solid")
	end
	if not (patternFolder and patternFolder:FindFirstChild("Body") and patternFolder:FindFirstChild("Fins")) then
		return nil
	end

	local bodySA = patternFolder:FindFirstChild("Body")
	local finsSA = patternFolder:FindFirstChild("Fins")
	if not (
		bodySA
		and bodySA:IsA("SurfaceAppearance")
		and bodySA:GetAttribute("HasColorMap") ~= false
		and finsSA
		and finsSA:IsA("SurfaceAppearance")
		and finsSA:GetAttribute("HasColorMap") ~= false
	) then
		return nil
	end

	local zoneColors = {
		Body = expressed.Body,
		Fin = expressed.Fin,
		Accent = expressed.Accent,
	}

	-- If legacy/NPC caller supplied only a custom RGB color without DNA, tint harmoniously from that RGB
	if not hasExplicitDNA and bettaData and typeof(bettaData.Color) == "table" and bettaData.Color.R then
		local baseCol = ColorFromTable(bettaData.Color, expressed.Body)
		local h, sat, val = baseCol:ToHSV()
		zoneColors.Body = baseCol
		zoneColors.Fin = Color3.fromHSV((h + 0.05) % 1, math.clamp(sat * 0.94, 0.35, 1), math.clamp(val * 1.06, 0.42, 1))
		zoneColors.Accent = Color3.fromHSV((h + 0.14) % 1, math.clamp(sat * 0.90, 0.32, 1), math.clamp(val * 0.96, 0.38, 1))
	end

	local model = template:Clone()
	model.Name = (bettaData and bettaData.Name) or expressed.Breed

	local body = model:FindFirstChild("Body", true)
	if not (body and body:IsA("BasePart")) then
		body = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	end
	if not body then
		model:Destroy()
		return nil
	end
	model.PrimaryPart = body

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("MeshPart") then
			local zone = desc:GetAttribute("ColorZone") or BettaGenes.GetColorZone(desc.Name)
			desc:SetAttribute("ColorZone", zone)
			if zone == "Body" or zone == "Fin" or zone == "Accent" then
				local sa = desc:FindFirstChildWhichIsA("SurfaceAppearance")
				local srcSA = (zone == "Body") and bodySA or finsSA
				if not sa or sa:GetAttribute("BettaPattern") ~= activePattern then
					local replacement = srcSA:Clone()
					replacement.Name = "FishSurface"
					replacement:SetAttribute("BettaPattern", activePattern)
					if sa then
						sa:Destroy()
					end
					replacement.Parent = desc
					sa = replacement
				end
				-- AlphaMode = Enum.AlphaMode.Overlay is inherited from Edit-mode staged Looks templates
				sa.Color = zoneColors[zone]
				desc.Color = (zone == "Accent") and zoneColors.Fin or zoneColors.Accent
				desc.Transparency = 0
			end
		end
		if desc:IsA("BasePart") then
			desc.Anchored = isAnchored
			desc.CanCollide = false
			desc.CanQuery = false
			desc.CanTouch = false
			desc.Massless = true
		end
	end

	if not isAnchored then
		for _, desc in ipairs(model:GetDescendants()) do
			if desc:IsA("BasePart") and desc ~= body then
				WeldToBody(desc, body)
			end
		end
	end

	AlignRiggedPivotNoseForward(model, body)

	-- Normalize GLB scale (~5.3..8.1 studs) to fit tanks, carry jars, arena, and UI viewports smoothly
	local extents = model:GetExtentsSize()
	local longest = math.max(extents.X, extents.Y, extents.Z, 1)
	local desiredFactor = math.min(0.36 * scale, (2.40 * scale) / longest)
	if desiredFactor > 0.01 then
		pcall(function()
			model:ScaleTo(desiredFactor)
		end)
	end

	model:SetAttribute("Breed", expressed.Breed)
	model:SetAttribute("Pattern", activePattern)
	model:SetAttribute("BodyColor", zoneColors.Body)
	model:SetAttribute("FinColor", zoneColors.Fin)
	model:SetAttribute("AccentColor", zoneColors.Accent)
	model:SetAttribute("FinSpeed", (bettaData and tonumber(bettaData.FinSpeed)) or 1)
	model:SetAttribute("FinStrength", (bettaData and tonumber(bettaData.FinStrength)) or 1)
	model:SetAttribute("FinPhase", Random.new():NextNumber(0, 2 * math.pi))
	pcall(function()
		model:SetAttribute("BettaDNA", HttpService:JSONEncode(dna))
		model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	end)

	if RunService:IsServer() then
		CollectionService:AddTag(model, "BettaSwimmer")
	end

	return model
end

function BettaModelBuilder.CreateFishModel(bettaData, scale: number?, anchored: boolean?)
	local s = scale or 1.0
	local isAnchored = (anchored ~= false)
	local speciesKey = (bettaData and bettaData.Species) or "Plakat"
	local speciesInfo = BettaConfig.Species[speciesKey] or BettaConfig.Species.Plakat
	local tailStyle = speciesInfo.TailStyle or "Short"
	local age = (bettaData and bettaData.Care and tonumber(bettaData.Care.Age)) or 1
	local ageMult = 1 + math.clamp((age - 1) * 0.02, 0, 0.18)
	s = s * ageMult
	if speciesKey == "Giant" or speciesKey == "GiantPlakat" then
		s = s * 1.18
	end

	local riggedModel = TryBuildRiggedBettaModel(bettaData, s, isAnchored)
	if riggedModel then
		return riggedModel
	end

	local baseColor = ColorFromTable(bettaData and bettaData.Color, Color3.fromRGB(235, 58, 78))
	local h, sat, val = baseColor:ToHSV()
	local finColor = Color3.fromHSV((h + 0.05) % 1, math.clamp(sat * 0.94, 0.38, 1), math.clamp(val * 1.08, 0.45, 1))
	local accentColor = Color3.fromHSV((h + 0.14) % 1, math.clamp(sat * 0.9, 0.35, 1), math.clamp(val * 0.95, 0.40, 1))
	local headColor = Color3.fromHSV(h, math.clamp(sat * 0.85, 0.3, 1), math.clamp(val * 0.78, 0.25, 0.9))

	local model = Instance.new("Model")
	model.Name = (bettaData and bettaData.Name) or "BettaFish"

	-- Iridescent shimmering teardrop primary body (head faces -Z)
	local body = CreatePart({
		Name = "Body",
		Size = Vector3.new(0.52 * s, 0.70 * s, 1.48 * s),
		Color = baseColor,
		Material = Enum.Material.Foil,
		Reflectance = 0.08,
		Anchored = isAnchored,
		Ellipsoid = true,
		Parent = model,
	})
	model.PrimaryPart = body

	if s >= 0.75 then
		local light = Instance.new("PointLight")
		light.Color = baseColor
		light.Range = 7 * s
		light.Brightness = 0.28
		light.Parent = body
	end

	-- Sculpted snout / head taper (-Z)
	local snout = CreatePart({
		Name = "Snout",
		Size = Vector3.new(0.36 * s, 0.42 * s, 0.52 * s),
		Color = headColor,
		Ellipsoid = true,
		CFrame = body.CFrame * CFrame.new(0, -0.02 * s, -0.58 * s),
		Parent = model,
	})
	WeldToBody(snout, body)

	-- Sculpted curved gill covers
	for _, side in ipairs({ { Name = "GillLeft", X = -0.21, Rot = 16 }, { Name = "GillRight", X = 0.21, Rot = -16 } }) do
		local gill = CreatePart({
			Name = side.Name,
			Size = Vector3.new(0.11 * s, 0.38 * s, 0.36 * s),
			Color = headColor,
			Material = Enum.Material.Foil,
			Ellipsoid = true,
			CFrame = body.CFrame * CFrame.new(side.X * s, -0.04 * s, -0.32 * s) * CFrame.Angles(0, math.rad(side.Rot), 0),
			Parent = model,
		})
		WeldToBody(gill, body)
	end

	-- 3-layer Eyes: white sclera + golden iris + black pupil
	for _, side in ipairs({ { Name = "EyeLeft", X = -0.19 }, { Name = "EyeRight", X = 0.19 } }) do
		local sclera = CreatePart({
			Name = side.Name .. "_Sclera",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.14 * s, 0.14 * s, 0.14 * s),
			Color = Color3.fromRGB(245, 248, 255),
			CFrame = body.CFrame * CFrame.new(side.X * s, 0.08 * s, -0.52 * s),
			Parent = model,
		})
		WeldToBody(sclera, body)

		local iris = CreatePart({
			Name = side.Name .. "_Iris",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.105 * s, 0.105 * s, 0.105 * s),
			Color = Color3.fromRGB(245, 195, 65),
			CFrame = body.CFrame * CFrame.new((side.X * 1.12) * s, 0.08 * s, -0.54 * s),
			Parent = model,
		})
		WeldToBody(iris, body)

		local pupil = CreatePart({
			Name = side.Name .. "_Pupil",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.07 * s, 0.07 * s, 0.07 * s),
			Color = Color3.fromRGB(12, 12, 18),
			CFrame = body.CFrame * CFrame.new((side.X * 1.22) * s, 0.08 * s, -0.56 * s),
			Parent = model,
		})
		WeldToBody(pupil, body)
	end

	-- Tapered curved dorsal veil fins (2 overlapping elliptical petals)
	for i, cfg in ipairs({
		{ Z = 0.06, Y = 0.42, H = 0.56, L = 0.68, Pitch = 22, Col = finColor },
		{ Z = 0.36, Y = 0.46, H = 0.68, L = 0.72, Pitch = 28, Col = accentColor },
	}) do
		local dorsal = CreatePart({
			Name = "DorsalFin_" .. i,
			Size = Vector3.new(0.075 * s, cfg.H * s, cfg.L * s),
			Color = cfg.Col,
			Ellipsoid = true,
			CFrame = body.CFrame * CFrame.new(0, cfg.Y * s, cfg.Z * s) * CFrame.Angles(math.rad(cfg.Pitch), 0, 0),
			Parent = model,
		})
		WeldToBody(dorsal, body)
	end

	-- Tapered curved ventral veil fins (2 overlapping elliptical petals)
	for i, cfg in ipairs({
		{ Z = 0.04, Y = -0.40, H = 0.52, L = 0.64, Pitch = -20, Col = accentColor },
		{ Z = 0.34, Y = -0.44, H = 0.64, L = 0.68, Pitch = -26, Col = finColor },
	}) do
		local ventral = CreatePart({
			Name = "VentralFin_" .. i,
			Size = Vector3.new(0.065 * s, cfg.H * s, cfg.L * s),
			Color = cfg.Col,
			Ellipsoid = true,
			CFrame = body.CFrame * CFrame.new(0, cfg.Y * s, cfg.Z * s) * CFrame.Angles(math.rad(cfg.Pitch), 0, 0),
			Parent = model,
		})
		WeldToBody(ventral, body)
	end

	-- Flowing pectoral fins
	for _, side in ipairs({ { Name = "PectoralLeft", X = -0.30, Rot = 34 }, { Name = "PectoralRight", X = 0.30, Rot = -34 } }) do
		local pec = CreatePart({
			Name = side.Name,
			Size = Vector3.new(0.055 * s, 0.34 * s, 0.46 * s),
			Color = finColor,
			Ellipsoid = true,
			CFrame = body.CFrame * CFrame.new(side.X * s, -0.06 * s, -0.14 * s) * CFrame.Angles(0, math.rad(side.Rot), 0),
			Parent = model,
		})
		WeldToBody(pec, body)
	end

	-- Graceful Species-Specific Elliptical Tail Fins (+Z rear)
	if tailStyle == "Fan" then
		-- Halfmoon: 5 tapered curved petals forming a lush 180-degree fan
		for i, deg in ipairs({ -46, -23, 0, 23, 46 }) do
			local fin = CreatePart({
				Name = "TailFan_" .. i,
				Size = Vector3.new(0.075 * s, 0.72 * s, 1.22 * s),
				Color = (i % 2 == 1) and finColor or accentColor,
				Ellipsoid = true,
				CFrame = body.CFrame * CFrame.new(0, math.sin(math.rad(deg)) * 0.36 * s, 1.04 * s) * CFrame.Angles(math.rad(deg), 0, 0),
				Parent = model,
			})
			WeldToBody(fin, body)
		end
	elseif tailStyle == "Crown" then
		-- Crowntail: 6 tapered spiked rays
		for i, deg in ipairs({ -44, -26, -9, 9, 26, 44 }) do
			local ray = CreatePart({
				Name = "TailCrown_" .. i,
				Size = Vector3.new(0.065 * s, 0.22 * s, 1.28 * s),
				Color = (i % 2 == 1) and finColor or accentColor,
				Ellipsoid = true,
				CFrame = body.CFrame * CFrame.new(0, math.sin(math.rad(deg)) * 0.40 * s, 1.04 * s) * CFrame.Angles(math.rad(deg), 0, 0),
				Parent = model,
			})
			WeldToBody(ray, body)
		end
	elseif tailStyle == "Galaxy" then
		-- Koi Galaxy: metallic body spots + 5-petal fan with glowing gold accents
		local goldColor = Color3.fromRGB(255, 212, 72)
		for i, offset in ipairs({ Vector3.new(-0.24, 0.14, -0.10), Vector3.new(0.24, -0.08, 0.22), Vector3.new(0, 0.28, 0.18) }) do
			local spot = CreatePart({
				Name = "GalaxySpot_" .. i,
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(0.14 * s, 0.14 * s, 0.22 * s),
				Color = (i == 2) and goldColor or Color3.fromRGB(245, 248, 255),
				Material = Enum.Material.Foil,
				CFrame = body.CFrame * CFrame.new(offset * s),
				Parent = model,
			})
			WeldToBody(spot, body)
		end

		for i, deg in ipairs({ -34, -17, 0, 17, 34 }) do
			local fin = CreatePart({
				Name = "TailGalaxy_" .. i,
				Size = Vector3.new(0.075 * s, 0.68 * s, 1.18 * s),
				Color = (i % 2 == 0) and accentColor or finColor,
				Ellipsoid = true,
				CFrame = body.CFrame * CFrame.new(0, math.sin(math.rad(deg)) * 0.32 * s, 1.02 * s) * CFrame.Angles(math.rad(deg), 0, 0),
				Parent = model,
			})
			WeldToBody(fin, body)

			if i % 2 == 1 then
				local stripe = CreatePart({
					Name = "GalaxyStripe_" .. i,
					Size = Vector3.new(0.095 * s, 0.16 * s, 0.86 * s),
					Color = goldColor,
					Material = Enum.Material.Neon,
					Ellipsoid = true,
					CFrame = body.CFrame * CFrame.new(0, math.sin(math.rad(deg)) * 0.32 * s, 0.98 * s) * CFrame.Angles(math.rad(deg), 0, 0),
					Parent = model,
				})
				WeldToBody(stripe, body)
			end
		end
	elseif tailStyle == "Koi" then
		-- Koi: tricolor calico spots + expressive rounded tail
		local spotColors = { Color3.fromRGB(245, 246, 250), Color3.fromRGB(32, 34, 42), Color3.fromRGB(242, 108, 38) }
		for i, offset in ipairs({ Vector3.new(-0.22, 0.14, -0.08), Vector3.new(0.22, -0.06, 0.18), Vector3.new(0, 0.24, 0.24) }) do
			local spot = CreatePart({
				Name = "KoiSpot_" .. i,
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(0.15 * s, 0.16 * s, 0.24 * s),
				Color = spotColors[i],
				Material = Enum.Material.SmoothPlastic,
				CFrame = body.CFrame * CFrame.new(offset * s),
				Parent = model,
			})
			WeldToBody(spot, body)
		end

		for i, deg in ipairs({ -30, 0, 30 }) do
			local fin = CreatePart({
				Name = "TailKoi_" .. i,
				Size = Vector3.new(0.08 * s, 0.72 * s, 1.02 * s),
				Color = (i == 2) and Color3.fromRGB(245, 246, 250) or finColor,
				Ellipsoid = true,
				CFrame = body.CFrame * CFrame.new(0, math.sin(math.rad(deg)) * 0.26 * s, 0.96 * s) * CFrame.Angles(math.rad(deg), 0, 0),
				Parent = model,
			})
			WeldToBody(fin, body)
		end
	else
		-- Plakat / Giant: muscular curved spade tail (2 layered elliptical petals)
		local tail = CreatePart({
			Name = "TailShort",
			Size = Vector3.new(0.085 * s, 0.78 * s, 0.84 * s),
			Color = finColor,
			Ellipsoid = true,
			CFrame = body.CFrame * CFrame.new(0, 0, 0.92 * s),
			Parent = model,
		})
		WeldToBody(tail, body)

		local rim = CreatePart({
			Name = "TailRim",
			Size = Vector3.new(0.095 * s, 0.84 * s, 0.42 * s),
			Color = accentColor,
			Ellipsoid = true,
			CFrame = body.CFrame * CFrame.new(0, 0, 1.14 * s),
			Parent = model,
		})
		WeldToBody(rim, body)
	end

	return model
end

local function CreateStaticItemPart(model: Model, centerPart: BasePart, props)
	local part = Instance.new("Part")
	part.Name = props.Name or "ItemPart"
	part.Shape = props.Shape or Enum.PartType.Block
	part.Size = props.Size or Vector3.new(1, 1, 1)
	part.Color = props.Color or Color3.fromRGB(255, 255, 255)
	part.Material = props.Material or Enum.Material.SmoothPlastic
	part.Transparency = props.Transparency or 0
	part.Reflectance = props.Reflectance or 0
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CFrame = centerPart.CFrame * (props.Offset or CFrame.new())
	part.Parent = model
	if props.Ellipsoid then
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
	end
	return part
end

function BettaModelBuilder.CreateItemModel(itemKey: string): Model
	local model = Instance.new("Model")
	model.Name = "ShopItem_" .. tostring(itemKey)

	local anchor = Instance.new("Part")
	anchor.Name = "CenterAnchor"
	anchor.Size = Vector3.new(0.2, 0.2, 0.2)
	anchor.Transparency = 1
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CFrame = CFrame.new(0, 0, 0)
	anchor.Parent = model
	model.PrimaryPart = anchor

	local function buildJarBottle(jarCol: Color3, capCol: Color3, contentCol: Color3, isFoil: boolean?)
		CreateStaticItemPart(model, anchor, {
			Name = "JarGlass",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(1.3, 1.05, 1.05),
			Color = jarCol,
			Transparency = 0.42,
			Offset = CFrame.new(0, -0.05, 0) * CFrame.Angles(0, 0, math.rad(90)),
		})
		CreateStaticItemPart(model, anchor, {
			Name = "JarFill",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.9, 0.86, 0.86),
			Color = contentCol,
			Material = isFoil and Enum.Material.Foil or Enum.Material.SmoothPlastic,
			Offset = CFrame.new(0, -0.18, 0) * CFrame.Angles(0, 0, math.rad(90)),
		})
		CreateStaticItemPart(model, anchor, {
			Name = "JarCap",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.28, 1.12, 1.12),
			Color = capCol,
			Material = Enum.Material.Metal,
			Offset = CFrame.new(0, 0.72, 0) * CFrame.Angles(0, 0, math.rad(90)),
		})
	end

	if itemKey == "Pellet" then
		buildJarBottle(Color3.fromRGB(225, 240, 255), Color3.fromRGB(54, 158, 92), Color3.fromRGB(168, 108, 54), false)
		for i, off in ipairs({ Vector3.new(-0.22, 0.35, 0.14), Vector3.new(0.22, 0.38, -0.12), Vector3.new(0, 0.44, 0.08) }) do
			CreateStaticItemPart(model, anchor, {
				Name = "PelletDot_" .. i,
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(0.24, 0.24, 0.24),
				Color = Color3.fromRGB(192, 128, 62),
				Offset = CFrame.new(off),
			})
		end
	elseif itemKey == "MosquitoLarva" then
		buildJarBottle(Color3.fromRGB(205, 242, 245), Color3.fromRGB(64, 128, 86), Color3.fromRGB(98, 152, 124), false)
		for i, off in ipairs({ Vector3.new(-0.18, 0.1, 0.15), Vector3.new(0.18, 0.22, -0.15), Vector3.new(0.02, -0.05, 0.18) }) do
			CreateStaticItemPart(model, anchor, {
				Name = "Larva_" .. i,
				Size = Vector3.new(0.14, 0.42, 0.14),
				Color = Color3.fromRGB(68, 64, 42),
				Ellipsoid = true,
				Offset = CFrame.new(off) * CFrame.Angles(math.rad(25 * i), 0, math.rad(20)),
			})
		end
	elseif itemKey == "Bloodworm" then
		buildJarBottle(Color3.fromRGB(255, 224, 228), Color3.fromRGB(196, 46, 56), Color3.fromRGB(186, 36, 46), false)
		for i = 1, 3 do
			CreateStaticItemPart(model, anchor, {
				Name = "Worm_" .. i,
				Size = Vector3.new(0.14, 0.14, 0.65),
				Color = Color3.fromRGB(238, 64, 72),
				Ellipsoid = true,
				Offset = CFrame.new((i - 2) * 0.22, 0.28, 0) * CFrame.Angles(0, math.rad(i * 35), math.rad(18)),
			})
		end
	elseif itemKey == "Artemia" then
		buildJarBottle(Color3.fromRGB(255, 236, 208), Color3.fromRGB(236, 132, 42), Color3.fromRGB(245, 158, 62), false)
	elseif itemKey == "PreMatchFormula" then
		buildJarBottle(Color3.fromRGB(238, 68, 56), Color3.fromRGB(248, 198, 72), Color3.fromRGB(198, 44, 42), true)
		CreateStaticItemPart(model, anchor, {
			Name = "ChampionBand",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.24, 1.12, 1.12),
			Color = Color3.fromRGB(248, 198, 72),
			Material = Enum.Material.Metal,
			Offset = CFrame.new(0, 0.06, 0) * CFrame.Angles(0, 0, math.rad(90)),
		})
	elseif itemKey == "GoldenPellet" then
		buildJarBottle(Color3.fromRGB(255, 238, 168), Color3.fromRGB(255, 206, 62), Color3.fromRGB(255, 198, 48), true)
		CreateStaticItemPart(model, anchor, {
			Name = "GoldStar",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.45, 0.45, 0.45),
			Color = Color3.fromRGB(255, 224, 96),
			Material = Enum.Material.Neon,
			Offset = CFrame.new(0, 1.05, 0),
		})
	elseif itemKey == "KetapangLeaf" then
		CreateStaticItemPart(model, anchor, {
			Name = "LeafMain",
			Size = Vector3.new(1.15, 0.14, 1.65),
			Color = Color3.fromRGB(138, 86, 44),
			Material = Enum.Material.Fabric,
			Ellipsoid = true,
			Offset = CFrame.Angles(math.rad(-25), math.rad(20), math.rad(10)),
		})
		CreateStaticItemPart(model, anchor, {
			Name = "LeafVein",
			Size = Vector3.new(0.12, 0.16, 1.85),
			Color = Color3.fromRGB(98, 58, 28),
			Offset = CFrame.Angles(math.rad(-25), math.rad(20), math.rad(10)),
		})
	elseif itemKey == "WaterConditioner" then
		buildJarBottle(Color3.fromRGB(98, 198, 255), Color3.fromRGB(240, 248, 255), Color3.fromRGB(64, 168, 245), false)
		CreateStaticItemPart(model, anchor, {
			Name = "DropperTip",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.42, 0.28, 0.28),
			Color = Color3.fromRGB(58, 152, 238),
			Offset = CFrame.new(0, 1.02, 0) * CFrame.Angles(0, 0, math.rad(90)),
		})
	elseif itemKey == "TrainingMirror" then
		CreateStaticItemPart(model, anchor, {
			Name = "MirrorStand",
			Size = Vector3.new(1.2, 0.18, 0.7),
			Color = Color3.fromRGB(108, 66, 38),
			Material = Enum.Material.Wood,
			Offset = CFrame.new(0, -0.68, 0),
		})
		CreateStaticItemPart(model, anchor, {
			Name = "MirrorFrame",
			Size = Vector3.new(1.25, 1.25, 0.16),
			Color = Color3.fromRGB(122, 74, 42),
			Material = Enum.Material.Wood,
			Offset = CFrame.new(0, 0.04, 0),
		})
		CreateStaticItemPart(model, anchor, {
			Name = "MirrorGlass",
			Size = Vector3.new(1.02, 1.02, 0.20),
			Color = Color3.fromRGB(215, 238, 255),
			Reflectance = 0.85,
			Offset = CFrame.new(0, 0.04, 0),
		})
	elseif itemKey == "VitaminDrop" then
		buildJarBottle(Color3.fromRGB(78, 214, 138), Color3.fromRGB(248, 198, 72), Color3.fromRGB(48, 178, 108), false)
		CreateStaticItemPart(model, anchor, {
			Name = "Pipette",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.42, 0.34, 0.34),
			Color = Color3.fromRGB(240, 248, 255),
			Offset = CFrame.new(0, 1.02, 0) * CFrame.Angles(0, 0, math.rad(90)),
		})
	elseif itemKey == "CritElixir" then
		CreateStaticItemPart(model, anchor, {
			Name = "PotionOrb",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(1.18, 1.18, 1.18),
			Color = Color3.fromRGB(186, 78, 248),
			Material = Enum.Material.Foil,
			Offset = CFrame.new(0, -0.14, 0),
		})
		CreateStaticItemPart(model, anchor, {
			Name = "PotionNeck",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.45, 0.45, 0.45),
			Color = Color3.fromRGB(220, 168, 255),
			Offset = CFrame.new(0, 0.52, 0) * CFrame.Angles(0, 0, math.rad(90)),
		})
		CreateStaticItemPart(model, anchor, {
			Name = "GoldCork",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.28, 0.52, 0.52),
			Color = Color3.fromRGB(248, 198, 72),
			Material = Enum.Material.Metal,
			Offset = CFrame.new(0, 0.80, 0) * CFrame.Angles(0, 0, math.rad(90)),
		})
	elseif itemKey == "SkillScroll" then
		CreateStaticItemPart(model, anchor, {
			Name = "ScrollRoll",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(1.55, 0.62, 0.62),
			Color = Color3.fromRGB(245, 228, 186),
			Material = Enum.Material.Fabric,
			Offset = CFrame.Angles(0, math.rad(25), math.rad(18)),
		})
		CreateStaticItemPart(model, anchor, {
			Name = "Ribbon",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.32, 0.68, 0.68),
			Color = Color3.fromRGB(218, 52, 68),
			Offset = CFrame.Angles(0, math.rad(25), math.rad(18)),
		})
		CreateStaticItemPart(model, anchor, {
			Name = "Seal",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.38, 0.38, 0.38),
			Color = Color3.fromRGB(255, 198, 62),
			Material = Enum.Material.Neon,
			Offset = CFrame.new(0, 0.25, 0.25),
		})
	elseif itemKey == "TankLevel2" or itemKey == "TankLevel3" then
		local tiers = (itemKey == "TankLevel3") and 3 or 2
		CreateStaticItemPart(model, anchor, {
			Name = "RackBase",
			Size = Vector3.new(1.5, 0.18, 0.9),
			Color = Color3.fromRGB(108, 66, 38),
			Material = Enum.Material.Wood,
			Offset = CFrame.new(0, -0.72, 0),
		})
		for t = 1, tiers do
			local y = -0.45 + (t - 1) * 0.56
			CreateStaticItemPart(model, anchor, {
				Name = "MiniTank_" .. t,
				Size = Vector3.new(1.3, 0.44, 0.78),
				Color = Color3.fromRGB(92, 196, 248),
				Transparency = 0.45,
				Offset = CFrame.new(0, y, 0),
			})
		end
	elseif itemKey == "WaterFilter" then
		CreateStaticItemPart(model, anchor, {
			Name = "FilterBody",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(1.3, 0.85, 0.85),
			Color = Color3.fromRGB(48, 62, 86),
			Material = Enum.Material.Metal,
			Offset = CFrame.new(0, -0.1, 0) * CFrame.Angles(0, 0, math.rad(90)),
		})
		CreateStaticItemPart(model, anchor, {
			Name = "FilterPipe",
			Size = Vector3.new(0.22, 0.7, 0.22),
			Color = Color3.fromRGB(64, 178, 245),
			Offset = CFrame.new(0.25, 0.65, 0),
		})
		CreateStaticItemPart(model, anchor, {
			Name = "FilterLED",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.24, 0.24, 0.24),
			Color = Color3.fromRGB(74, 242, 152),
			Material = Enum.Material.Neon,
			Offset = CFrame.new(0, 0.35, 0.42),
		})
	elseif itemKey == "AquaticPlants" then
		CreateStaticItemPart(model, anchor, {
			Name = "RiverStone",
			Size = Vector3.new(1.2, 0.36, 0.9),
			Color = Color3.fromRGB(112, 118, 116),
			Material = Enum.Material.Rock,
			Ellipsoid = true,
			Offset = CFrame.new(0, -0.52, 0),
		})
		for i, cfg in ipairs({
			{ X = -0.28, H = 1.1, R = -14, Col = Color3.fromRGB(48, 168, 88) },
			{ X = 0.0, H = 1.35, R = 4, Col = Color3.fromRGB(68, 198, 108) },
			{ X = 0.28, H = 1.0, R = 16, Col = Color3.fromRGB(42, 148, 78) },
		}) do
			CreateStaticItemPart(model, anchor, {
				Name = "LeafStem_" .. i,
				Size = Vector3.new(0.32, cfg.H, 0.32),
				Color = cfg.Col,
				Material = Enum.Material.Grass,
				Ellipsoid = true,
				Offset = CFrame.new(cfg.X, 0.1, 0) * CFrame.Angles(0, 0, math.rad(cfg.R)),
			})
		end
	elseif itemKey == "AutoFeeder" then
		CreateStaticItemPart(model, anchor, {
			Name = "FeederBox",
			Size = Vector3.new(1.15, 0.9, 0.88),
			Color = Color3.fromRGB(42, 54, 78),
			Material = Enum.Material.Metal,
			Offset = CFrame.new(0, -0.1, 0),
		})
		CreateStaticItemPart(model, anchor, {
			Name = "FoodDrum",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.75, 0.75, 0.75),
			Color = Color3.fromRGB(245, 185, 68),
			Offset = CFrame.new(-0.18, 0.45, 0) * CFrame.Angles(0, math.rad(90), 0),
		})
	elseif itemKey == "HeaterLamp" then
		CreateStaticItemPart(model, anchor, {
			Name = "LampArm",
			Size = Vector3.new(0.18, 1.3, 0.18),
			Color = Color3.fromRGB(58, 66, 84),
			Material = Enum.Material.Metal,
			Offset = CFrame.new(-0.45, 0, 0),
		})
		CreateStaticItemPart(model, anchor, {
			Name = "LampDome",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.55, 0.9, 0.9),
			Color = Color3.fromRGB(212, 82, 46),
			Material = Enum.Material.Metal,
			Offset = CFrame.new(0.15, 0.42, 0) * CFrame.Angles(0, 0, math.rad(90)),
		})
		CreateStaticItemPart(model, anchor, {
			Name = "WarmBulb",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.62, 0.62, 0.62),
			Color = Color3.fromRGB(255, 196, 88),
			Material = Enum.Material.Neon,
			Offset = CFrame.new(0.15, 0.08, 0),
		})
	elseif string.sub(itemKey, 1, 6) == "Theme_" then
		local tName = string.sub(itemKey, 7)
		local th = BettaConfig.FarmThemes and BettaConfig.FarmThemes[tName]
		local deckCol = th and Color3.fromRGB(th.DeckRGB[1], th.DeckRGB[2], th.DeckRGB[3]) or Color3.fromRGB(118, 76, 46)
		local trimCol = th and Color3.fromRGB(th.TrimRGB[1], th.TrimRGB[2], th.TrimRGB[3]) or Color3.fromRGB(212, 175, 78)
		local roofCol = th and Color3.fromRGB(th.RoofRGB[1], th.RoofRGB[2], th.RoofRGB[3]) or Color3.fromRGB(154, 42, 42)
		CreateStaticItemPart(model, anchor, {
			Name = "SwatchDeck",
			Size = Vector3.new(1.5, 0.25, 1.2),
			Color = deckCol,
			Offset = CFrame.new(0, -0.45, 0),
		})
		CreateStaticItemPart(model, anchor, {
			Name = "SwatchTrim",
			Size = Vector3.new(1.6, 0.14, 1.3),
			Color = trimCol,
			Offset = CFrame.new(0, -0.25, 0),
		})
		CreateStaticItemPart(model, anchor, {
			Name = "SwatchRoof",
			Size = Vector3.new(1.4, 0.65, 1.0),
			Color = roofCol,
			Offset = CFrame.new(0, 0.35, 0),
		})
	elseif string.sub(itemKey, 1, 6) == "Trail_" then
		local tKey = string.sub(itemKey, 7)
		local tr = BettaConfig.Trails and BettaConfig.Trails[tKey]
		local c1 = tr and Color3.fromRGB(tr.Color1[1], tr.Color1[2], tr.Color1[3]) or Color3.fromRGB(64, 198, 255)
		local c2 = tr and Color3.fromRGB(tr.Color2[1], tr.Color2[2], tr.Color2[3]) or Color3.fromRGB(255, 212, 72)
		for i = 1, 3 do
			CreateStaticItemPart(model, anchor, {
				Name = "TrailRibbon_" .. i,
				Size = Vector3.new(0.24, 0.28, 1.7 - (i * 0.15)),
				Color = (i % 2 == 1) and c1 or c2,
				Material = Enum.Material.Neon,
				Ellipsoid = true,
				Offset = CFrame.new((i - 2) * 0.36, (i - 2) * 0.18, 0) * CFrame.Angles(math.rad(18), math.rad(-22), math.rad(12 * i)),
			})
		end
	elseif itemKey == "GachaEgg" then
		CreateStaticItemPart(model, anchor, {
			Name = "MysteryEgg",
			Size = Vector3.new(1.05, 1.42, 1.05),
			Color = Color3.fromRGB(168, 78, 248),
			Material = Enum.Material.Foil,
			Ellipsoid = true,
			Offset = CFrame.new(0, 0, 0),
		})
		CreateStaticItemPart(model, anchor, {
			Name = "EggRing",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.14, 1.42, 1.42),
			Color = Color3.fromRGB(255, 206, 62),
			Material = Enum.Material.Neon,
			Offset = CFrame.Angles(math.rad(22), 0, math.rad(72)),
		})
	else
		buildJarBottle(Color3.fromRGB(225, 240, 255), Color3.fromRGB(248, 198, 72), Color3.fromRGB(82, 168, 245), false)
	end

	return model
end

-- Sculpted 3D Red Paddy Crab for the Wild Pond Catch minigame (-Z forward)
function BettaModelBuilder.CreatePaddyCrabModel(scale: number?): Model
	local s = scale or 1.0
	local model = Instance.new("Model")
	model.Name = "PaddyCrab3D"

	local shellCol = Color3.fromRGB(224, 54, 48)
	local clawCol = Color3.fromRGB(242, 82, 54)
	local legCol = Color3.fromRGB(178, 42, 38)

	local body = CreatePart({
		Name = "Carapace",
		Size = Vector3.new(1.25 * s, 0.56 * s, 0.98 * s),
		Color = shellCol,
		Material = Enum.Material.SmoothPlastic,
		Reflectance = 0.08,
		Anchored = true,
		Ellipsoid = true,
		Parent = model,
	})
	model.PrimaryPart = body

	for _, side in ipairs({ -1, 1 }) do
		-- Eye stalks + glossy black eyes
		local stalk = CreatePart({
			Name = "EyeStalk",
			Size = Vector3.new(0.10 * s, 0.28 * s, 0.10 * s),
			Color = clawCol,
			Anchored = true,
			CFrame = body.CFrame * CFrame.new(side * 0.28 * s, 0.26 * s, -0.36 * s),
			Parent = model,
		})
		WeldToBody(stalk, body)

		local eye = CreatePart({
			Name = "CrabEye",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.17 * s, 0.17 * s, 0.17 * s),
			Color = Color3.fromRGB(16, 16, 22),
			Anchored = true,
			CFrame = body.CFrame * CFrame.new(side * 0.28 * s, 0.40 * s, -0.38 * s),
			Parent = model,
		})
		WeldToBody(eye, body)

		-- Raised snapping pincer claws
		local arm = CreatePart({
			Name = "ClawArm",
			Size = Vector3.new(0.22 * s, 0.20 * s, 0.52 * s),
			Color = clawCol,
			Anchored = true,
			Ellipsoid = true,
			CFrame = body.CFrame * CFrame.new(side * 0.64 * s, 0.10 * s, -0.44 * s) * CFrame.Angles(0, math.rad(side * -24), 0),
			Parent = model,
		})
		WeldToBody(arm, body)

		local pincerA = CreatePart({
			Name = "PincerOuter",
			Size = Vector3.new(0.32 * s, 0.26 * s, 0.56 * s),
			Color = clawCol,
			Anchored = true,
			Ellipsoid = true,
			CFrame = body.CFrame * CFrame.new(side * 0.78 * s, 0.18 * s, -0.78 * s) * CFrame.Angles(0, math.rad(side * 16), 0),
			Parent = model,
		})
		WeldToBody(pincerA, body)

		local pincerB = CreatePart({
			Name = "PincerInner",
			Size = Vector3.new(0.18 * s, 0.18 * s, 0.42 * s),
			Color = Color3.fromRGB(255, 164, 96),
			Anchored = true,
			Ellipsoid = true,
			CFrame = body.CFrame * CFrame.new(side * 0.60 * s, 0.16 * s, -0.76 * s) * CFrame.Angles(0, math.rad(side * -18), 0),
			Parent = model,
		})
		WeldToBody(pincerB, body)

		-- 3 walking legs per side
		for legIdx = 1, 3 do
			local zOff = -0.18 + (legIdx - 1) * 0.26
			local leg = CreatePart({
				Name = "CrabLeg_" .. legIdx,
				Size = Vector3.new(0.58 * s, 0.12 * s, 0.14 * s),
				Color = legCol,
				Anchored = true,
				Ellipsoid = true,
				CFrame = body.CFrame * CFrame.new(side * 0.74 * s, -0.10 * s, zOff * s) * CFrame.Angles(0, math.rad(side * (legIdx - 2) * 14), math.rad(side * -24)),
				Parent = model,
			})
			WeldToBody(leg, body)
		end
	end

	return model
end

return BettaModelBuilder
