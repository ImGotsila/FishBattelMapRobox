-- ServerScriptService/WorldBuilder (ModuleScript)
-- Builds the expanded 780x780 Thai Betta Village with:
-- 1) Wide-open Grand Arena Lawn (zero clutter beside/behind the stadium)
-- 2) Smooth Catmull-Rom curved village pathways connecting every district (zero rigid grid lines)
-- 3) Curving village canal with arched wooden bridge, moored rowboat, rice paddies & twin fishing docks
-- 4) West Thai Stilt House Hamlet & Festival Lucky Wheel Fairground
-- 5) East Winding Market Street & Tea House
-- 6) Northern Scenic Sala Park leading to the distant Private Farm Crescent

local Debris = game:GetService("Debris")
local InsertService = game:GetService("InsertService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local SharedFolder = ReplicatedStorage:WaitForChild("Shared")
local BettaModelBuilder = require(SharedFolder:WaitForChild("BettaModelBuilder"))

local WorldBuilder = {}
local LeaderboardRowLabels = {}
local FireflyEmitters = {}
local PlayerVehicles = {}
local PlayerCarVariant = {}
local ArenaFireworkPads = {}
local ProtectedZones = {}
local RoadSamplePoints = {}
local DayNightConn = nil
local VehicleHeartbeatConn = nil
local FireworkSkyToken = 0
local InventoryLoadStarted = false

-- ===== Baked World support =====
-- WorldDecor สามารถ "Bake" ลง Workspace ตอน Edit (ไม่ต้องกด Play) แล้วแก้ไขใน Studio ได้อิสระ
-- ตอนรันเกม ถ้า WorldDecor มี Attribute Baked = true จะ "ไม่ล้าง/ไม่สร้างใหม่" แต่แค่ผูกปุ่ม (ProximityPrompt) กลับให้
local RunService = game:GetService("RunService")
local PendingPrompts = {} -- [ProximityPrompt] = handler (ใช้ผูกกลับกับของที่ Bake ไว้)

local function ConnectPrompt(prompt: ProximityPrompt, fn)
	if not fn then
		return
	end
	PendingPrompts[prompt] = fn
	prompt.Triggered:Connect(fn)
end

-- คีย์คงที่จากลำดับชื่อใน Hierarchy (ไม่ขึ้นกับตำแหน่ง จึงย้ายชิ้นส่วนใน Studio ได้)
local function KeyOf(inst: Instance, root: Instance): string
	local parts = {}
	local cur: Instance? = inst
	while cur and cur ~= root do
		local parent = cur.Parent
		local idx = 1
		if parent then
			for _, sib in ipairs(parent:GetChildren()) do
				if sib == cur then
					break
				end
				if sib.Name == cur.Name then
					idx += 1
				end
			end
		end
		table.insert(parts, 1, cur.Name .. "~" .. idx)
		cur = parent
	end
	return table.concat(parts, "/")
end

local INVENTORY_ASSET_IDS = {
	Cars = {
		{ Id = 15500402955, Name = "2023 Sports Car // Rosh" },
		{ Id = 6810376207, Name = "2019 Sports Car // Rosh" },
		{ Id = 3538190934, Name = "yay" },
		{ Id = 2810302648, Name = "a CAR" },
	},
	Barriers = {
		{ Id = 124644138584895, Name = "Roadbarrier" },
	},
	SakuraTrees = {
		{ Id = 3725991689, Name = "Sakura Tree" },
	},
	SakuraFlowers = {
		{ Id = 101176034116232, Name = "[UPDATED!]  Sakura Flower Tree Plant Preppy Low Po" },
	},
	GreenTrees = {
		{ Id = 134415912049856, Name = "ShortTree" },
		{ Id = 94055093701018, Name = "ShortSpruce" },
	},
	DeadTrees = {
		{ Id = 139664456469994, Name = "[NEW!] Dead Forest Tree Model" },
	},
	Bushes = {
		{ Id = 15022313886, Name = "Bushes" },
		{ Id = 115308480678894, Name = "Arbusto densos" },
	},
	Plants = {
		{ Id = 76571880079471, Name = "Planta 1" },
		{ Id = 110041835584960, Name = "Planta 2" },
		{ Id = 80849694547329, Name = "Planta 3" },
	},
	Rocks = {
		{ Id = 126771651786952, Name = "Rock5" },
		{ Id = 80706818511305, Name = "Rock4" },
		{ Id = 137199252341412, Name = "MeshPart" },
	},
	Minigames = {
		{ Id = 6312437586, Name = "Big Bass Wheel - Arcade Game" },
		{ Id = 6312410980, Name = "Spin N Win - Arcade Game" },
		{ Id = 6312490490, Name = "Crazy Curves - Arcade Game" },
		{ Id = 6485560874, Name = "Drop Zone - Arcade Game" },
	},
	Fireworks = {
		{ Id = 5289125756, Name = "HD Fireworks Skybox" },
	},
	NPCs = {
		{ Id = 12872908895, Name = "NPC Spawn" },
	},
}

local CustomAssets = {
	Cars = {},
	SakuraTrees = {},
	GreenTrees = {},
	DeadTrees = {},
	SakuraFlowers = {},
	Bushes = {},
	Plants = {},
	Rocks = {},
	Barriers = {},
	Minigames = {},
	Fireworks = {},
	NPCs = {},
}

local function ResetSpatialRegistries()
	table.clear(ProtectedZones)
	table.clear(RoadSamplePoints)
	table.clear(ArenaFireworkPads)
end

local function RegisterProtectedZone(pos: Vector3, radius: number)
	table.insert(ProtectedZones, { Pos = Vector3.new(pos.X, 0, pos.Z), Radius = radius })
end

local function IsClearForDecor(pos: Vector3, minDistFromRoad: number, minDistFromZone: number): boolean
	local flat = Vector3.new(pos.X, 0, pos.Z)
	-- Keep outside central Grand Arena & Spawn Plaza
	if (flat - Vector3.new(0, 0, 2)).Magnitude < 29 then
		return false
	end
	if (flat - Vector3.new(0, 0, 58)).Magnitude < 12 then
		return false
	end
	-- Keep outside 4 Private Farms
	for _, farmPos in ipairs({
		Vector3.new(-92, 0, -135),
		Vector3.new(-32, 0, -156),
		Vector3.new(32, 0, -156),
		Vector3.new(92, 0, -135),
	}) do
		if (flat - farmPos).Magnitude < 27 then
			return false
		end
	end
	for _, z in ipairs(ProtectedZones) do
		if (flat - z.Pos).Magnitude < (z.Radius + minDistFromZone) then
			return false
		end
	end
	if minDistFromRoad > 0 then
		for _, rPt in ipairs(RoadSamplePoints) do
			if (flat - rPt.Pos).Magnitude < (rPt.HalfWidth + minDistFromRoad) then
				return false
			end
		end
	end
	return true
end

-- True when pos lies on (or within `margin` studs of) any road surface. Roads are built first, so this is reliable for decor.
local function IsOnRoad(pos: Vector3, margin: number): boolean
	for _, rPt in ipairs(RoadSamplePoints) do
		local dx, dz = pos.X - rPt.Pos.X, pos.Z - rPt.Pos.Z
		local reach = rPt.HalfWidth + margin
		if dx * dx + dz * dz < reach * reach then
			return true
		end
	end
	return false
end

local function ClassifyCustomBucket(inst: Instance, folderHint: string?): string?
	local hint = folderHint and string.lower(folderHint) or ""
	local nameLow = string.lower(inst.Name)

	if hint == "npcs" then
		return "NPCs"
	end
	if hint == "cars" or hint == "vehicles" then
		return "Cars"
	elseif hint == "fireworks" then
		return "Fireworks"
	elseif hint == "minigames" or hint == "arcade" then
		return "Minigames"
	elseif hint == "barriers" or hint == "roadbarriers" then
		return "Barriers"
	elseif hint == "rocks" or hint == "stones" then
		return "Rocks"
	elseif hint == "flowers" or hint == "sakuraflowers" then
		return "SakuraFlowers"
	elseif hint == "bushes" then
		return "Bushes"
	elseif hint == "plants" or hint == "foliage" then
		return "Plants"
	elseif hint == "deadtrees" then
		return "DeadTrees"
	elseif hint == "sakuratrees" or hint == "sakura" then
		local okSize, _, sz = pcall(function()
			if inst:IsA("Model") then
				return inst:GetBoundingBox()
			elseif inst:IsA("BasePart") then
				return inst.CFrame, inst.Size
			end
			return CFrame.new(), Vector3.new(0, 0, 0)
		end)
		if okSize and sz and sz.Y > 0 and sz.Y < 7.5 then
			return "SakuraFlowers"
		end
		return "SakuraTrees"
	elseif hint == "trees" or hint == "greentrees" then
		if string.find(nameLow, "dead") then
			return "DeadTrees"
		elseif string.find(nameLow, "sakura") then
			return "SakuraTrees"
		end
		return "GreenTrees"
	end

	-- Auto-classify flat-dumped models inside CustomModels by name or contents
	if inst:FindFirstChildWhichIsA("VehicleSeat", true)
		or string.find(nameLow, "car")
		or string.find(nameLow, "rosh")
		or string.find(nameLow, "yay")
		or string.find(nameLow, "supercar")
		or string.find(nameLow, "sport")
		or string.find(nameLow, "vehicle")
	then
		return "Cars"
	end
	if inst:IsA("Sky") or string.find(nameLow, "firework") or string.find(nameLow, "pyro") or string.find(nameLow, "skybox") then
		return "Fireworks"
	end
	if string.find(nameLow, "wheel") or string.find(nameLow, "bass") or string.find(nameLow, "arcade") or string.find(nameLow, "slot") or string.find(nameLow, "minigame") or string.find(nameLow, "crazy") or string.find(nameLow, "drop zone") or string.find(nameLow, "spin") then
		return "Minigames"
	end
	if string.find(nameLow, "barrier") or string.find(nameLow, "roadbarrier") then
		return "Barriers"
	end
	if string.find(nameLow, "dead") then
		return "DeadTrees"
	end
	if string.find(nameLow, "sakura") then
		if string.find(nameLow, "flower") or string.find(nameLow, "plant") or string.find(nameLow, "updated") then
			return "SakuraFlowers"
		end
		if string.find(nameLow, "tree") then
			return "SakuraTrees"
		end
		local okSize, _, sz = pcall(function()
			if inst:IsA("Model") then
				return inst:GetBoundingBox()
			elseif inst:IsA("BasePart") then
				return inst.CFrame, inst.Size
			end
			return CFrame.new(), Vector3.new(0, 0, 0)
		end)
		if okSize and sz and sz.Y > 8.0 then
			return "SakuraTrees"
		end
		return "SakuraFlowers"
	end
	if string.find(nameLow, "spruce") or string.find(nameLow, "pine") or string.find(nameLow, "shorttree") or string.find(nameLow, "tree") then
		return "GreenTrees"
	end
	if string.find(nameLow, "bush") or string.find(nameLow, "arbusto") or string.find(nameLow, "hedge") then
		return "Bushes"
	end
	if string.find(nameLow, "planta") or string.find(nameLow, "plant") or string.find(nameLow, "fern") or string.find(nameLow, "grass") then
		return "Plants"
	end
	if string.find(nameLow, "flower") or string.find(nameLow, "blossom") or string.find(nameLow, "bloom") then
		return "SakuraFlowers"
	end
	if string.find(nameLow, "rock") or string.find(nameLow, "stone") or string.find(nameLow, "boulder") or inst:IsA("MeshPart") then
		return "Rocks"
	end
	return nil
end

local function LoadMissingAssetsFromInventory(): number
	local cacheRoot = ServerStorage:FindFirstChild("InventoryAssetCache")
	if not cacheRoot then
		cacheRoot = Instance.new("Folder")
		cacheRoot.Name = "InventoryAssetCache"
		cacheRoot.Parent = ServerStorage
	end

	local loadedCount = 0
	local pending = 0
	for bucketName, assetList in pairs(INVENTORY_ASSET_IDS) do
		local bucketCache = cacheRoot:FindFirstChild(bucketName)
		if not bucketCache then
			bucketCache = Instance.new("Folder")
			bucketCache.Name = bucketName
			bucketCache.Parent = cacheRoot
		end
		for _, entry in ipairs(assetList) do
			if not bucketCache:FindFirstChild(entry.Name) then
				pending += 1
				task.spawn(function()
					local ok, loaded = pcall(function()
						return InsertService:LoadAsset(entry.Id)
					end)
					if ok and loaded then
						local children = loaded:GetChildren()
						local chosen = loaded
						if #children == 1 and (children[1]:IsA("Model") or children[1]:IsA("BasePart") or children[1]:IsA("Sky")) then
							chosen = children[1]
						end
						chosen.Name = entry.Name
						chosen.Parent = bucketCache
						if chosen ~= loaded then
							loaded:Destroy()
						end
						loadedCount += 1
					else
						warn("[WorldBuilder] โหลดโมเดลจากคลังไม่ได้: " .. entry.Name .. " (" .. entry.Id .. ") : " .. tostring(loaded))
					end
					pending -= 1
				end)
			end
		end
	end

	-- wait for all (max 25 sec) so one stuck request cannot block forever
	local t0 = os.clock()
	while pending > 0 and os.clock() - t0 < 25 do
		task.wait(0.2)
	end
	return loadedCount
end

local function ScanCustomModels()
	for _, bucket in pairs(CustomAssets) do
		table.clear(bucket)
	end

	local roots = {}
	local function addRoot(candidate: Instance?)
		if candidate then
			table.insert(roots, candidate)
		end
	end
	addRoot(ReplicatedStorage:FindFirstChild("CustomModels"))
	addRoot(ServerStorage:FindFirstChild("CustomModels"))
	addRoot(ServerStorage:FindFirstChild("InventoryAssetCache"))
	for _, root in ipairs(roots) do
		if root then
			for _, child in ipairs(root:GetChildren()) do
				if child:IsA("Folder") then
					for _, subItem in ipairs(child:GetChildren()) do
						if subItem:IsA("Model") or subItem:IsA("BasePart") or subItem:IsA("Sky") then
							local bucketName = ClassifyCustomBucket(subItem, child.Name)
							if bucketName and CustomAssets[bucketName] then
								table.insert(CustomAssets[bucketName], subItem)
							end
						end
					end
				elseif child:IsA("Model") or child:IsA("BasePart") or child:IsA("Sky") then
					local bucketName = ClassifyCustomBucket(child, nil)
					if bucketName and CustomAssets[bucketName] then
						table.insert(CustomAssets[bucketName], child)
					end
				end
			end
		end
	end
end

local function StripUnsafeScriptsAndMovers(root: Instance, keepScripts: boolean?, staticModel: boolean?)
	for _, desc in ipairs(root:GetDescendants()) do
		if (not keepScripts and (desc:IsA("Script") or desc:IsA("LocalScript")))
			or (staticModel and (desc:IsA("BodyMover") or desc:IsA("Constraint") or desc:IsA("JointInstance")))
		then
			desc:Destroy()
		end
	end
end

local function CloneCustomAsset(template: Instance, targetPos: Vector3, yawRad: number, targetHeight: number?, options)
	local opts = options or {}
	local cloned = template:Clone()
	local model: Model
	if cloned:IsA("Model") then
		model = cloned
	else
		model = Instance.new("Model")
		model.Name = cloned.Name
		cloned.Parent = model
		if cloned:IsA("BasePart") then
			model.PrimaryPart = cloned
		end
	end

	StripUnsafeScriptsAndMovers(model, opts.KeepScripts == true, opts.Static ~= false)

	local okBox, _, boxSize = pcall(function()
		return model:GetBoundingBox()
	end)
	if okBox and targetHeight and boxSize and boxSize.Y > 0.05 then
		local ratio = math.clamp(targetHeight / boxSize.Y, 0.15, 4.0)
		pcall(function()
			model:ScaleTo(ratio)
		end)
	end

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = (opts.Anchored ~= false)
			desc.CanCollide = (opts.CanCollide == true)
			desc.CanQuery = (opts.CanQuery == true)
		end
	end

	local sinkY = opts.SinkY or 0.12
	local okPivot, cfBox, szBox = pcall(function()
		return model:GetBoundingBox()
	end)
	if okPivot and cfBox and szBox then
		local pivotCF = model:GetPivot()
		local minY = cfBox.Position.Y - (szBox.Y * 0.5)
		local pivotOffsetY = pivotCF.Position.Y - minY
		local finalPos = Vector3.new(targetPos.X, targetPos.Y + pivotOffsetY - sinkY, targetPos.Z)
		model:PivotTo(CFrame.new(finalPos) * CFrame.Angles(0, yawRad, 0))
	else
		model:PivotTo(CFrame.new(targetPos) * CFrame.Angles(0, yawRad, 0))
	end

	if opts.Parent then
		model.Parent = opts.Parent
	end
	return model
end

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

local function BuildRockFormation(parent: Instance, pos: Vector3, seed: number?, scale: number?)
	if IsOnRoad(pos, 1.5) then
		return nil
	end
	local sd = seed or 1
	local s = scale or 1.0
	if #CustomAssets.Rocks > 0 then
		local group = Instance.new("Model")
		group.Name = "CustomRockCluster_" .. tostring(sd)
		local count = (sd % 2 == 0) and 2 or 1
		for rIdx = 1, count do
			local tpl = CustomAssets.Rocks[((sd + rIdx - 2) % #CustomAssets.Rocks) + 1]
			local off = (rIdx == 1) and Vector3.zero or Vector3.new(((sd % 2 == 0) and 1.8 or -1.8) * s, 0, 1.3 * s)
			local hTarget = ((rIdx == 1) and 2.8 or 1.7) * s
			CloneCustomAsset(tpl, pos + off, math.rad((sd * 53 + rIdx * 97) % 360), hTarget, {
				Parent = group,
				CanCollide = (rIdx == 1),
				CanQuery = false,
				SinkY = 0.25,
			})
		end
		group.Parent = parent
		return group
	end

	local cluster = Instance.new("Model")
	cluster.Name = "RockFormation_" .. tostring(sd)
	local yaw = math.rad((sd * 47) % 360)
	local origin = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)
	local rockShades = {
		Color3.fromRGB(116, 120, 118),
		Color3.fromRGB(98, 102, 100),
		Color3.fromRGB(132, 134, 126),
	}

	-- Main boulder
	CreatePart(cluster, {
		Name = "MainBoulder",
		Size = Vector3.new(3.2 * s, 2.2 * s, 2.6 * s),
		CFrame = origin * CFrame.new(0, 0.78 * s, 0) * CFrame.Angles(math.rad(6), math.rad(14), math.rad(-8)),
		Color = rockShades[(sd % 3) + 1],
		Material = Enum.Material.Slate,
	})
	-- Secondary leaning boulder
	CreatePart(cluster, {
		Name = "SideBoulder",
		Size = Vector3.new(2.1 * s, 1.45 * s, 1.9 * s),
		CFrame = origin * CFrame.new(1.55 * s, 0.52 * s, 0.75 * s) * CFrame.Angles(math.rad(-12), math.rad(32), math.rad(10)),
		Color = rockShades[((sd + 1) % 3) + 1],
		Material = Enum.Material.Rock,
	})
	-- Smaller pebble accent
	CreatePart(cluster, {
		Name = "Pebble",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.35 * s, 0.95 * s, 1.25 * s),
		CFrame = origin * CFrame.new(-1.35 * s, 0.34 * s, -0.65 * s),
		Color = rockShades[((sd + 2) % 3) + 1],
		Material = Enum.Material.Slate,
		CanCollide = false,
	})
	if sd % 2 == 0 then
		CreatePart(cluster, {
			Name = "MossCap",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(1.5 * s, 0.45 * s, 1.3 * s),
			CFrame = origin * CFrame.new(0.1 * s, 1.65 * s, 0.1 * s),
			Color = Color3.fromRGB(74, 136, 62),
			Material = Enum.Material.LeafyGrass,
			CanCollide = false,
		})
	end
	cluster.Parent = parent
	return cluster
end

local function BuildDenseBush(parent: Instance, pos: Vector3, seed: number?, scale: number?)
	local sd = seed or 1
	local s = scale or 1.0
	if #CustomAssets.Bushes > 0 then
		local tpl = CustomAssets.Bushes[((sd - 1) % #CustomAssets.Bushes) + 1]
		return CloneCustomAsset(tpl, pos, math.rad((sd * 73) % 360), 2.8 * s, {
			Parent = parent,
			CanCollide = false,
			CanQuery = false,
			SinkY = 0.18,
		})
	end

	local bush = Instance.new("Model")
	bush.Name = "DenseBush_" .. tostring(sd)
	local shades = {
		Color3.fromRGB(52, 128, 54),
		Color3.fromRGB(64, 142, 60),
		Color3.fromRGB(44, 110, 48),
	}
	local origin = CFrame.new(pos) * CFrame.Angles(0, math.rad((sd * 37) % 360), 0)
	for i, lobe in ipairs({
		{ Off = Vector3.new(0, 0.95, 0), Size = Vector3.new(3.1, 2.1, 2.9) },
		{ Off = Vector3.new(-0.95, 0.72, 0.55), Size = Vector3.new(2.1, 1.6, 2.0) },
		{ Off = Vector3.new(0.95, 0.78, -0.45), Size = Vector3.new(2.2, 1.65, 2.1) },
		{ Off = Vector3.new(0.25, 0.65, 0.95), Size = Vector3.new(1.8, 1.4, 1.8) },
	}) do
		CreatePart(bush, {
			Name = "BushLobe_" .. i,
			Shape = Enum.PartType.Ball,
			Size = lobe.Size * s,
			CFrame = origin * CFrame.new(lobe.Off * s),
			Color = shades[((sd + i) % 3) + 1],
			Material = Enum.Material.LeafyGrass,
			CanCollide = false,
			CanQuery = false,
		})
	end
	bush.Parent = parent
	return bush
end

local function BuildFoliagePlant(parent: Instance, pos: Vector3, seed: number?, scale: number?)
	local sd = seed or 1
	local s = scale or 1.0
	if #CustomAssets.Plants > 0 then
		local tpl = CustomAssets.Plants[((sd - 1) % #CustomAssets.Plants) + 1]
		return CloneCustomAsset(tpl, pos, math.rad((sd * 61) % 360), 2.3 * s, {
			Parent = parent,
			CanCollide = false,
			CanQuery = false,
			SinkY = 0.14,
		})
	end

	local plant = Instance.new("Model")
	plant.Name = "FoliagePlant_" .. tostring(sd)
	local style = (sd % 3) + 1
	local origin = CFrame.new(pos) * CFrame.Angles(0, math.rad((sd * 59) % 360), 0)

	if style == 1 then
		-- Radial tropical fern (Planta 1 style)
		for f = 1, 6 do
			local ang = (f / 6) * math.pi * 2
			CreatePart(plant, {
				Name = "FernFrond_" .. f,
				Size = Vector3.new(0.45 * s, 0.08 * s, 1.85 * s),
				CFrame = origin * CFrame.Angles(0, ang, 0) * CFrame.new(0, 0.48 * s, 0.75 * s) * CFrame.Angles(math.rad(-26), 0, 0),
				Color = (f % 2 == 0) and Color3.fromRGB(68, 148, 62) or Color3.fromRGB(54, 126, 52),
				Material = Enum.Material.Grass,
				CanCollide = false,
				CanQuery = false,
			})
		end
	elseif style == 2 then
		-- Tall ornamental grass tuft (Planta 2 style)
		for b = 1, 7 do
			local ang = (b / 7) * math.pi * 2
			local rOff = 0.28 * s
			CreatePart(plant, {
				Name = "GrassBlade_" .. b,
				Size = Vector3.new(0.16 * s, 2.2 * s, 0.16 * s),
				CFrame = origin * CFrame.Angles(0, ang, 0) * CFrame.new(rOff, 0.95 * s, 0) * CFrame.Angles(0, 0, math.rad(-14)),
				Color = (b % 2 == 0) and Color3.fromRGB(92, 164, 68) or Color3.fromRGB(72, 144, 58),
				Material = Enum.Material.Grass,
				CanCollide = false,
				CanQuery = false,
			})
		end
	else
		-- Low broad-leaf shrub (Planta 3 style)
		for l = 1, 5 do
			local ang = (l / 5) * math.pi * 2
			CreatePart(plant, {
				Name = "LeafCluster_" .. l,
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(1.15 * s, 0.65 * s, 0.85 * s),
				CFrame = origin * CFrame.Angles(0, ang, 0) * CFrame.new(0, 0.35 * s, 0.55 * s),
				Color = Color3.fromRGB(58, 136, 56),
				Material = Enum.Material.LeafyGrass,
				CanCollide = false,
				CanQuery = false,
			})
		end
	end

	plant.Parent = parent
	return plant
end

local function BuildFlowerBush(parent: Instance, pos: Vector3, flowerColor: Color3, scale: number?, seed: number?)
	local s = scale or 1.0
	local sd = seed or math.round(math.abs(pos.X * 7 + pos.Z * 13))
	if #CustomAssets.SakuraFlowers > 0 and (sd % 2 == 0) then
		local tpl = CustomAssets.SakuraFlowers[((sd - 1) % #CustomAssets.SakuraFlowers) + 1]
		return CloneCustomAsset(tpl, pos, math.rad((sd * 43) % 360), 2.7 * s, {
			Parent = parent,
			CanCollide = false,
			CanQuery = false,
			SinkY = 0.14,
		})
	end

	local flowerModel = Instance.new("Model")
	flowerModel.Name = "FlowerCluster_" .. tostring(sd)

	local bush = CreatePart(flowerModel, {
		Name = "VillageBush",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(2.7 * s, 1.75 * s, 2.7 * s),
		CFrame = CFrame.new(pos + Vector3.new(0, 0.78 * s, 0)),
		Color = Color3.fromRGB(54, 134, 58),
		Material = Enum.Material.LeafyGrass,
		CanCollide = false,
		CanQuery = false,
	})
	CreatePart(flowerModel, {
		Name = "LeafSkirt",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(3.1 * s, 0.95 * s, 3.1 * s),
		CFrame = CFrame.new(pos + Vector3.new(0, 0.42 * s, 0)),
		Color = Color3.fromRGB(46, 118, 50),
		Material = Enum.Material.LeafyGrass,
		CanCollide = false,
		CanQuery = false,
	})

	local accentCol = Color3.fromRGB(255, 240, 145)
	for i, off in ipairs({
		Vector3.new(-0.72, 0.68, 0.52),
		Vector3.new(0.68, 0.76, -0.45),
		Vector3.new(0.18, 0.88, 0.68),
		Vector3.new(-0.35, 0.84, -0.62),
		Vector3.new(0.75, 0.64, 0.45),
		Vector3.new(-0.10, 0.94, -0.05),
	}) do
		CreatePart(flowerModel, {
			Name = "FlowerDot_" .. i,
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.52 * s, 0.44 * s, 0.52 * s),
			CFrame = bush.CFrame * CFrame.new(off * s),
			Color = flowerColor,
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
		})
		if i % 2 == 1 then
			CreatePart(flowerModel, {
				Name = "FlowerCenter_" .. i,
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(0.22 * s, 0.22 * s, 0.22 * s),
				CFrame = bush.CFrame * CFrame.new((off + Vector3.new(0, 0.16, 0)) * s),
				Color = accentCol,
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
				CanQuery = false,
			})
		end
	end
	flowerModel.Parent = parent
	return flowerModel
end

local function BuildSakuraTree(parent: Instance, pos: Vector3, seed: number?)
	if IsOnRoad(pos, 3.5) then
		return nil -- never grow trees on the road
	end
	local sd = seed or 1
	if #CustomAssets.SakuraTrees > 0 then
		local tpl = CustomAssets.SakuraTrees[((sd - 1) % #CustomAssets.SakuraTrees) + 1]
		return CloneCustomAsset(tpl, pos, math.rad((sd * 67) % 360), 14.5 + (sd % 3) * 1.5, {
			Parent = parent,
			CanCollide = true,
			CanQuery = true,
			SinkY = 0.22,
		})
	end

	local tree = Instance.new("Model")
	tree.Name = "SakuraTree_" .. tostring(sd)
	local h = 11.2 + (sd % 3) * 1.6
	local yaw = math.rad((sd * 53) % 360)
	local origin = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)

	CreatePart(tree, {
		Name = "Trunk",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(h, 1.75, 1.75),
		CFrame = origin * CFrame.new(0, h * 0.46, 0) * CFrame.Angles(math.rad(6), 0, math.rad(96)),
		Color = Color3.fromRGB(82, 54, 42),
		Material = Enum.Material.Wood,
	})
	-- Spreading branches
	for bIdx, bAng in ipairs({ -35, 25, 140 }) do
		CreatePart(tree, {
			Name = "Branch_" .. bIdx,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(4.8, 0.9, 0.9),
			CFrame = origin * CFrame.Angles(0, math.rad(bAng), 0) * CFrame.new(1.8, h * 0.78, 0) * CFrame.Angles(0, 0, math.rad(42)),
			Color = Color3.fromRGB(82, 54, 42),
			Material = Enum.Material.Wood,
			CanCollide = false,
		})
	end

	local blossomShades = {
		Color3.fromRGB(255, 182, 206),
		Color3.fromRGB(255, 204, 222),
		Color3.fromRGB(246, 158, 192),
	}
	local centerCanopy = nil
	for i, lobe in ipairs({
		{ Off = Vector3.new(0, h + 1.4, 0), Sz = Vector3.new(9.2, 5.4, 9.2) },
		{ Off = Vector3.new(-3.4, h + 0.1, 2.2), Sz = Vector3.new(6.8, 4.4, 6.8) },
		{ Off = Vector3.new(3.5, h + 0.4, -2.0), Sz = Vector3.new(7.0, 4.5, 7.0) },
		{ Off = Vector3.new(2.2, h - 0.2, 3.2), Sz = Vector3.new(6.2, 4.0, 6.2) },
		{ Off = Vector3.new(-2.8, h + 0.6, -2.8), Sz = Vector3.new(6.4, 4.2, 6.4) },
		{ Off = Vector3.new(0, h + 2.6, 0.4), Sz = Vector3.new(5.8, 3.6, 5.8) },
	}) do
		local c = CreatePart(tree, {
			Name = "SakuraCanopy_" .. i,
			Shape = Enum.PartType.Ball,
			Size = lobe.Sz,
			CFrame = origin * CFrame.new(lobe.Off),
			Color = blossomShades[((sd + i) % 3) + 1],
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
			CanQuery = false,
		})
		if i == 1 then
			centerCanopy = c
		end
	end

	if centerCanopy then
		local petals = Instance.new("ParticleEmitter")
		petals.Name = "SakuraPetals"
		petals.Color = ColorSequence.new(Color3.fromRGB(255, 196, 218), Color3.fromRGB(255, 232, 240))
		petals.Size = NumberSequence.new(0.22, 0.14)
		petals.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 0.9) })
		petals.Lifetime = NumberRange.new(3.5, 5.5)
		petals.Rate = 2.5
		petals.Speed = NumberRange.new(1.2, 2.2)
		petals.Acceleration = Vector3.new(0.8, -1.6, 0.4)
		petals.SpreadAngle = Vector2.new(55, 55)
		petals.RotSpeed = NumberRange.new(-60, 60)
		petals.Parent = centerCanopy
	end

	tree.Parent = parent
	return tree
end

local function BuildGreenTree(parent: Instance, pos: Vector3, seed: number?)
	if IsOnRoad(pos, 3.5) then
		return nil -- never grow trees on the road
	end
	local sd = seed or 1
	if #CustomAssets.GreenTrees > 0 then
		local tpl = CustomAssets.GreenTrees[((sd - 1) % #CustomAssets.GreenTrees) + 1]
		return CloneCustomAsset(tpl, pos, math.rad((sd * 71) % 360), 12.0 + (sd % 3) * 1.8, {
			Parent = parent,
			CanCollide = true,
			CanQuery = true,
			SinkY = 0.20,
		})
	end

	local tree = Instance.new("Model")
	tree.Name = "VillageGreenTree_" .. tostring(sd)
	local style = (sd % 3) + 1

	if style == 2 then
		-- Tiered Evergreen Spruce (ShortSpruce style)
		local h = 11.5 + (sd % 3) * 1.4
		CreatePart(tree, {
			Name = "Trunk",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(h * 0.55, 1.35, 1.35),
			CFrame = CFrame.new(pos + Vector3.new(0, h * 0.275, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(86, 58, 36),
			Material = Enum.Material.Wood,
		})
		for tier = 1, 4 do
			local tierY = (h * 0.36) + (tier - 1) * (h * 0.16)
			local tierW = 7.4 - (tier - 1) * 1.35
			CreatePart(tree, {
				Name = "SpruceTier_" .. tier,
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(tierW, 2.8, tierW),
				CFrame = CFrame.new(pos + Vector3.new(0, tierY, 0)),
				Color = (tier % 2 == 0) and Color3.fromRGB(46, 112, 54) or Color3.fromRGB(56, 128, 62),
				Material = Enum.Material.LeafyGrass,
				CanCollide = false,
				CanQuery = false,
			})
		end
	else
		-- Lush Tropical / ShortTree style
		local h = (style == 3) and (8.2 + (sd % 3) * 1.1) or (11.2 + (sd % 4) * 1.5)
		local leanX = math.rad(((sd % 3) - 1) * 4)
		local leanZ = math.rad(((sd % 2 == 0) and 3 or -3))

		CreatePart(tree, {
			Name = "Trunk",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(h, 1.55, 1.55),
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
		local cScale = (style == 3) and 0.85 or 1.05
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
				Size = Vector3.new((6.4 - i * 0.35) * cScale, (4.8 - i * 0.2) * cScale, (6.4 - i * 0.35) * cScale),
				CFrame = CFrame.new(topPos + off * cScale),
				Color = shades[((sd + i) % 3) + 1],
				Material = Enum.Material.LeafyGrass,
				CanCollide = false,
				CanQuery = false,
			})
		end
	end

	tree.Parent = parent
	return tree
end

local function BuildDeadTree(parent: Instance, pos: Vector3, seed: number?)
	if IsOnRoad(pos, 3.5) then
		return nil -- never grow trees on the road
	end
	local sd = seed or 1
	if #CustomAssets.DeadTrees > 0 then
		local tpl = CustomAssets.DeadTrees[((sd - 1) % #CustomAssets.DeadTrees) + 1]
		return CloneCustomAsset(tpl, pos, math.rad((sd * 89) % 360), 12.5, {
			Parent = parent,
			CanCollide = true,
			CanQuery = true,
			SinkY = 0.2,
		})
	end

	local tree = Instance.new("Model")
	tree.Name = "DeadForestTree_" .. tostring(sd)
	local origin = CFrame.new(pos) * CFrame.Angles(0, math.rad((sd * 47) % 360), 0)
	CreatePart(tree, {
		Name = "Trunk",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(10.5, 1.2, 1.2),
		CFrame = origin * CFrame.new(0, 5.1, 0) * CFrame.Angles(math.rad(6), 0, math.rad(94)),
		Color = Color3.fromRGB(92, 76, 62),
		Material = Enum.Material.Wood,
	})
	for i, spec in ipairs({
		{ Off = Vector3.new(1.5, 8.2, 0.6), Yaw = 20, Roll = 48, Len = 4.5 },
		{ Off = Vector3.new(-1.6, 8.8, -0.5), Yaw = 170, Roll = 52, Len = 4.2 },
		{ Off = Vector3.new(0.4, 9.6, 1.3), Yaw = 95, Roll = 40, Len = 3.4 },
	}) do
		CreatePart(tree, {
			Name = "DeadBranch_" .. i,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(spec.Len, 0.55, 0.55),
			CFrame = origin * CFrame.new(spec.Off) * CFrame.Angles(0, math.rad(spec.Yaw), math.rad(spec.Roll)),
			Color = Color3.fromRGB(84, 70, 58),
			Material = Enum.Material.Wood,
			CanCollide = false,
		})
	end
	tree.Parent = parent
	return tree
end

local function BuildRoadBarrier(parent: Instance, originCF: CFrame)
	if #CustomAssets.Barriers > 0 then
		local tpl = CustomAssets.Barriers[1]
		local _, yaw, _ = originCF:ToEulerAnglesYXZ()
		return CloneCustomAsset(tpl, originCF.Position, yaw, 3.2, {
			Parent = parent,
			CanCollide = true,
			CanQuery = true,
			SinkY = 0.05,
		})
	end

	local barrier = Instance.new("Model")
	barrier.Name = "Roadbarrier"
	for _, xPost in ipairs({ -2.4, 2.4 }) do
		CreatePart(barrier, {
			Name = "SteelPost",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(3.0, 0.34, 0.34),
			CFrame = originCF * CFrame.new(xPost, 1.5, 0) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(132, 138, 146),
			Material = Enum.Material.Metal,
		})
	end
	for _, yPlank in ipairs({ 1.1, 1.85, 2.6 }) do
		CreatePart(barrier, {
			Name = "WoodRail",
			Size = Vector3.new(6.2, 0.48, 0.24),
			CFrame = originCF * CFrame.new(0, yPlank, 0),
			Color = Color3.fromRGB(174, 142, 92),
			Material = Enum.Material.WoodPlanks,
		})
	end
	barrier.Parent = parent
	return barrier
end

local function BuildCurvedPath(parent: Instance, pathName: string, waypoints: { Vector3 }, width: number, baseColor: Color3?, addLanternEvery: number?)
	local folder = Instance.new("Model")
	folder.Name = pathName
	local col = baseColor or Color3.fromRGB(154, 136, 112)
	local stoneCol = Color3.fromRGB(176, 164, 146)
	local curbCol = Color3.fromRGB(122, 108, 90)
	local pts = SampleSplinePoints(waypoints, 4.2)
	local roadFlowerPalette = {
		Color3.fromRGB(255, 136, 178),
		Color3.fromRGB(255, 208, 76),
		Color3.fromRGB(138, 212, 255),
		Color3.fromRGB(255, 172, 206),
	}

	for _, sPt in ipairs(pts) do
		table.insert(RoadSamplePoints, { Pos = Vector3.new(sPt.X, 0, sPt.Z), HalfWidth = width * 0.5 })
	end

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

			-- Roadside botanical border (flowers, ferns, grasses, dense bushes, edge rocks)
			if i % 3 == 1 then
				local sideSign = ((i % 6) == 1) and 1 or -1
				local borderPos = segCF:PointToWorldSpace(Vector3.new(sideSign * (width * 0.5 + 2.8), -yOff, 0))
				local flatBorder = Vector3.new(borderPos.X, 0, borderPos.Z)
				if IsClearForDecor(flatBorder, 0.8, 1.0) then
					local kind = i % 4
					if kind == 1 then
						BuildFlowerBush(folder, flatBorder, roadFlowerPalette[(i % #roadFlowerPalette) + 1], 0.92, i)
					elseif kind == 2 then
						BuildFoliagePlant(folder, flatBorder, i, 1.0)
					elseif kind == 3 then
						BuildDenseBush(folder, flatBorder, i, 0.85)
					else
						BuildRockFormation(folder, flatBorder, i, 0.65)
					end
				end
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
	BuildWoodenBench(parent, FaceFrontToward(Vector3.new(-32, 0, -14), Vector3.new(0, 0, 2)))
	BuildWoodenBench(parent, FaceFrontToward(Vector3.new(32, 0, -14), Vector3.new(0, 0, 2)))
	BuildThaiSalaGazebo(parent, FaceFrontToward(Vector3.new(-32, 0, -64), Vector3.new(-10, 0, -56)))
	BuildThaiSalaGazebo(parent, FaceFrontToward(Vector3.new(32, 0, -68), Vector3.new(10, 0, -62)))

	-- 6 Ornate Fireworks Launch Pedestals ringing the Grand Arena Plaza (R = 30.5)
	for fIdx = 1, 6 do
		local ang = math.rad((fIdx - 1) * 60 + 30)
		local pPos = Vector3.new(math.cos(ang) * 30.5, 0, 2 + math.sin(ang) * 30.5)
		local ped = CreatePart(parent, {
			Name = "ArenaFireworkPedestal_" .. fIdx,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.85, 2.6, 2.6),
			CFrame = CFrame.new(pPos + Vector3.new(0, 0.425, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(168, 42, 46),
			Material = Enum.Material.Marble,
		})
		CreatePart(parent, {
			Name = "FireworkGoldCap_" .. fIdx,
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.22, 2.0, 2.0),
			CFrame = CFrame.new(pPos + Vector3.new(0, 0.92, 0)) * CFrame.Angles(0, 0, math.rad(90)),
			Color = Color3.fromRGB(248, 202, 74),
			Material = Enum.Material.Metal,
			CanCollide = false,
		})
		table.insert(ArenaFireworkPads, ped)
	end

	-- 4 Sculpted Sakura & Boulder Zen Gardens framing the Grand Arena (diagonal corners, clear of roads)
	local zenColors = {
		Color3.fromRGB(255, 168, 202),
		Color3.fromRGB(255, 212, 82),
		Color3.fromRGB(142, 216, 255),
		Color3.fromRGB(255, 138, 178),
	}
	for zIdx, zSpec in ipairs({
		{ Pos = Vector3.new(-42, 0, -34), Yaw = 35 },
		{ Pos = Vector3.new(42, 0, -34), Yaw = -35 },
		{ Pos = Vector3.new(-44, 0, 34), Yaw = 145 },
		{ Pos = Vector3.new(44, 0, 32), Yaw = -145 },
	}) do
		local c = zSpec.Pos
		BuildSakuraTree(parent, c + Vector3.new(-2.2, 0, -1.8), zIdx * 11)
		BuildRockFormation(parent, c + Vector3.new(2.8, 0, 1.8), zIdx * 7, 1.25)
		BuildFlowerBush(parent, c + Vector3.new(1.8, 0, -2.5), zenColors[zIdx], 1.15, zIdx * 13)
		BuildFlowerBush(parent, c + Vector3.new(-2.8, 0, 2.4), zenColors[((zIdx) % 4) + 1], 1.0, zIdx * 17)
		BuildFoliagePlant(parent, c + Vector3.new(0.2, 0, 3.2), zIdx * 19, 1.1)
		BuildFoliagePlant(parent, c + Vector3.new(-4.0, 0, 0.2), zIdx * 23, 1.05)
	end

	-- Rich flower beds, ferns, bushes & accent stones around Grand Plaza, Spawn & North Park
	local flowerColors = {
		Color3.fromRGB(255, 132, 168),
		Color3.fromRGB(255, 208, 74),
		Color3.fromRGB(132, 208, 255),
		Color3.fromRGB(255, 168, 214),
	}
	for idx, fPos in ipairs({
		Vector3.new(-33, 0, 26), Vector3.new(33, 0, 26),
		Vector3.new(-33, 0, -14), Vector3.new(33, 0, -14),
		Vector3.new(-14, 0, 56), Vector3.new(15, 0, 58),
		Vector3.new(-11, 0, 68), Vector3.new(12, 0, 48),
		Vector3.new(-24, 0, -56), Vector3.new(22, 0, -76),
		Vector3.new(-24, 0, -78), Vector3.new(24, 0, -56),
		Vector3.new(-36, 0, 2), Vector3.new(36, 0, 2),
	}) do
		BuildFlowerBush(parent, fPos, flowerColors[((idx - 1) % #flowerColors) + 1], 1.1, idx + 40)
		if idx % 2 == 0 then
			BuildFoliagePlant(parent, fPos + Vector3.new(2.2, 0, -1.6), idx + 70, 1.0)
		end
	end
	BuildSakuraTree(parent, Vector3.new(-22, 0, -40), 101)
	BuildSakuraTree(parent, Vector3.new(24, 0, -42), 102)
	BuildSakuraTree(parent, Vector3.new(-20, 0, 74), 103)
	BuildSakuraTree(parent, Vector3.new(16, 0, 78), 104)
	BuildRockFormation(parent, Vector3.new(-26, 0, -44), 105, 1.0)
	BuildRockFormation(parent, Vector3.new(28, 0, -46), 106, 1.05)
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
		ConnectPrompt(prompt, interactiveCallback)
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
		ConnectPrompt(prompt, onTrigger)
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
		ConnectPrompt(prompt, onSpinPrompt)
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

	-- Wooden-slat Roadbarrier props flanking the bridge approaches & canal edge
	for _, bCF in ipairs({
		CFrame.new(-9.0, 0, 95) * CFrame.Angles(0, math.rad(28), 0),
		CFrame.new(9.0, 0, 95) * CFrame.Angles(0, math.rad(-28), 0),
		CFrame.new(-9.0, 0, 121) * CFrame.Angles(0, math.rad(-28), 0),
		CFrame.new(9.0, 0, 121) * CFrame.Angles(0, math.rad(28), 0),
		CFrame.new(-22, 0, 95) * CFrame.Angles(0, math.rad(8), 0),
		CFrame.new(22, 0, 95) * CFrame.Angles(0, math.rad(-8), 0),
	}) do
		BuildRoadBarrier(parent, bCF)
	end

	-- River boulders, reeds, ferns, bushes & Sakura trees along both curved canal shorelines
	for i = 2, #pts - 1, 2 do
		local pt = pts[i]
		if math.abs(pt.X) > 15 then
			for _, side in ipairs({ -1, 1 }) do
				local bankPos = Vector3.new(pt.X, 0, pt.Z + side * (canalW * 0.5 + 3.4))
				if IsClearForDecor(bankPos, 3.5, 2.0) then
					local seed = i * 13 + (side == 1 and 7 or 3)
					if i % 4 == 0 then
						BuildRockFormation(parent, bankPos, seed, 1.1)
						BuildFoliagePlant(parent, bankPos + Vector3.new(2.1, 0, side * 1.1), seed + 1, 1.2)
					elseif i % 4 == 2 then
						BuildDenseBush(parent, bankPos, seed, 1.0)
						if math.abs(pt.X) < 170 then
							BuildSakuraTree(parent, bankPos + Vector3.new(0, 0, side * 3.8), seed + 5)
						end
					end
				end
			end
		end
	end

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

	-- Gate welcome sakura trees, flower beds & boulders
	for gIdx, gX in ipairs({ -12.5, 12.5 }) do
		BuildSakuraTree(parent, Vector3.new(gX, 0, 184), 210 + gIdx)
		BuildFlowerBush(parent, Vector3.new(gX * 0.72, 0, 180), Color3.fromRGB(255, 154, 194), 1.15, 220 + gIdx)
		BuildRockFormation(parent, Vector3.new(gX * 1.12, 0, 188), 230 + gIdx, 1.1)
	end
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
		ConnectPrompt(prompt, onCatchPrompt)
	end

	pond.Parent = parent
end

local function BuildVillageForestAndPerimeter(parent: Instance)
	local forestFolder = Instance.new("Model")
	forestFolder.Name = "LushVillageForest"

	-- Curated anchor trees around farms, park, hamlets, market & countryside (Sakura + Green trees)
	local curatedTrees = {
		{ Pos = Vector3.new(-145, 0, -152), Kind = "Sakura" },
		{ Pos = Vector3.new(-118, 0, -168), Kind = "Green" },
		{ Pos = Vector3.new(-64, 0, -174), Kind = "Sakura" },
		{ Pos = Vector3.new(0, 0, -182), Kind = "Green" },
		{ Pos = Vector3.new(64, 0, -174), Kind = "Sakura" },
		{ Pos = Vector3.new(118, 0, -168), Kind = "Green" },
		{ Pos = Vector3.new(145, 0, -152), Kind = "Sakura" },
		{ Pos = Vector3.new(-62, 0, -142), Kind = "Sakura" },
		{ Pos = Vector3.new(0, 0, -148), Kind = "Sakura" },
		{ Pos = Vector3.new(62, 0, -142), Kind = "Green" },
		{ Pos = Vector3.new(-52, 0, -78), Kind = "Sakura" },
		{ Pos = Vector3.new(48, 0, -76), Kind = "Sakura" },
		{ Pos = Vector3.new(-178, 0, 56), Kind = "Green" },
		{ Pos = Vector3.new(-184, 0, 12), Kind = "Sakura" },
		{ Pos = Vector3.new(-182, 0, -34), Kind = "Green" },
		{ Pos = Vector3.new(-168, 0, -86), Kind = "Sakura" },
		{ Pos = Vector3.new(-118, 0, 88), Kind = "Sakura" },
		{ Pos = Vector3.new(-152, 0, 62), Kind = "Green" },
		{ Pos = Vector3.new(178, 0, 56), Kind = "Green" },
		{ Pos = Vector3.new(184, 0, 12), Kind = "Sakura" },
		{ Pos = Vector3.new(182, 0, -34), Kind = "Green" },
		{ Pos = Vector3.new(168, 0, -86), Kind = "Sakura" },
		{ Pos = Vector3.new(118, 0, 88), Kind = "Sakura" },
		{ Pos = Vector3.new(152, 0, 62), Kind = "Green" },
		{ Pos = Vector3.new(-155, 0, 138), Kind = "Green" },
		{ Pos = Vector3.new(-86, 0, 178), Kind = "Sakura" },
		{ Pos = Vector3.new(-32, 0, 186), Kind = "Green" },
		{ Pos = Vector3.new(32, 0, 186), Kind = "Green" },
		{ Pos = Vector3.new(86, 0, 178), Kind = "Sakura" },
		{ Pos = Vector3.new(155, 0, 138), Kind = "Green" },
		{ Pos = Vector3.new(-68, 0, 92), Kind = "Sakura" },
		{ Pos = Vector3.new(68, 0, 92), Kind = "Sakura" },
	}
	for idx, spec in ipairs(curatedTrees) do
		if spec.Kind == "Sakura" then
			BuildSakuraTree(forestFolder, spec.Pos, idx)
		else
			BuildGreenTree(forestFolder, spec.Pos, idx)
		end
	end

	-- LOCKED_LAYOUT_BEGIN (generated by scripts/gen_locked_layout.py; positions are FIXED, no RNG)
	local LockedTrees = {
		{ -198, 65, "Green" },
		{ -143, 174, "Green" },
		{ -44, 82, "Sakura" },
		{ 137, -115, "Green" },
		{ -197, -7, "Green" },
		{ 59, -28, "Sakura" },
		{ -206, 24, "Green" },
		{ 118, 161, "Green" },
		{ 45, -186, "Dead" },
		{ 204, -188, "Green" },
		{ 97, -10, "Green" },
		{ -28, 37, "Sakura" },
		{ -192, 169, "Green" },
		{ 99, 87, "Green" },
		{ -95, -64, "Sakura" },
		{ -152, -181, "Green" },
		{ -121, -104, "Green" },
		{ 142, 89, "Sakura" },
		{ -122, -185, "Green" },
		{ -115, 51, "Green" },
		{ 64, 42, "Sakura" },
		{ -31, -74, "Green" },
		{ 77, -38, "Green" },
		{ 128, 55, "Sakura" },
		{ 177, 81, "Green" },
		{ -66, 182, "Green" },
		{ -15, -85, "Sakura" },
		{ -39, -186, "Green" },
		{ -91, -21, "Green" },
		{ 204, 83, "Sakura" },
		{ 31, -21, "Green" },
		{ 168, -106, "Green" },
		{ 139, -185, "Sakura" },
		{ -113, -37, "Green" },
		{ 192, -117, "Green" },
		{ 176, 174, "Sakura" },
		{ -69, -65, "Green" },
		{ 87, -178, "Green" },
		{ 39, 170, "Sakura" },
		{ -127, 154, "Green" },
		{ -110, -11, "Green" },
		{ -181, 145, "Sakura" },
		{ -107, 171, "Green" },
		{ -62, -20, "Green" },
		{ -171, 164, "Sakura" },
		{ 109, 57, "Green" },
		{ 57, -4, "Green" },
		{ 83, 137, "Sakura" },
		{ 123, 138, "Green" },
		{ -196, -149, "Green" },
		{ -29, -17, "Sakura" },
		{ 98, -53, "Green" },
		{ 199, 161, "Green" },
		{ -97, -169, "Sakura" },
		{ 37, -42, "Green" },
		{ 158, 184, "Green" },
		{ 63, 185, "Sakura" },
		{ -44, -100, "Green" },
		{ -182, -51, "Green" },
		{ 91, 11, "Sakura" },
		{ -160, 185, "Green" },
		{ 134, -89, "Green" },
		{ 89, -69, "Sakura" },
		{ 196, 40, "Green" },
		{ -138, -124, "Green" },
		{ 174, -159, "Sakura" },
		{ -175, -104, "Green" },
		{ 202, -141, "Green" },
		{ -109, 135, "Sakura" },
		{ -184, 81, "Green" },
		{ -203, -78, "Green" },
		{ 17, -51, "Sakura" },
	}
	local LockedRocks = {
		{ 120, -12, 0.9 },
		{ -162, -36, 0.9 },
		{ 200, -86, 1.35 },
		{ 14, 77, 1.1 },
		{ -89, 166, 1.35 },
		{ -102, 17, 1.35 },
		{ -170, 34, 0.9 },
		{ -58, -172, 1.2 },
		{ 193, -106, 0.9 },
		{ -137, -114, 0.9 },
		{ -139, -76, 0.9 },
		{ 164, 7, 1.2 },
		{ 87, 185, 1.35 },
		{ 134, -127, 1.35 },
		{ -189, 182, 1.1 },
		{ 179, -134, 1.0 },
		{ -207, -23, 1.0 },
		{ -35, -42, 1.2 },
		{ 14, 92, 1.2 },
		{ -88, -37, 1.0 },
		{ -145, 133, 1.1 },
		{ -68, -154, 1.1 },
		{ -207, -161, 1.0 },
		{ 29, 92, 1.1 },
		{ 135, -171, 1.1 },
		{ 128, 181, 0.9 },
		{ -116, 152, 1.35 },
		{ -174, 61, 1.2 },
		{ -172, -39, 1.35 },
		{ -168, -88, 1.35 },
		{ 181, 48, 1.2 },
		{ 32, 30, 1.2 },
		{ 13, -127, 1.1 },
		{ -192, -122, 1.0 },
		{ 205, -159, 1.35 },
		{ -67, -165, 1.1 },
		{ 58, 18, 1.1 },
		{ -38, -62, 0.9 },
		{ -184, -22, 0.9 },
		{ -90, 0, 1.0 },
		{ 89, 158, 1.0 },
		{ 128, -138, 1.1 },
		{ -98, -33, 1.35 },
		{ -158, 134, 0.9 },
		{ 155, 170, 1.2 },
		{ 9, -45, 0.9 },
		{ 88, -57, 1.0 },
		{ 189, -153, 1.35 },
		{ 192, 186, 1.0 },
		{ -177, -73, 1.2 },
		{ 150, 49, 1.2 },
		{ 163, -133, 1.1 },
		{ -125, 133, 1.0 },
		{ 60, 7, 0.9 },
		{ -173, 151, 1.2 },
	}
	local LockedPlants = {
		{ 71, -64, 1.0 },
		{ 191, -2, 1.1 },
		{ 119, 68, 1.2 },
		{ 121, 47, 1.0 },
		{ 167, -146, 1.2 },
		{ 164, -119, 0.95 },
		{ 180, 165, 1.2 },
		{ 29, -65, 1.1 },
		{ -159, -172, 1.0 },
		{ -136, 58, 1.1 },
		{ -52, -78, 1.2 },
		{ 157, 132, 0.95 },
		{ -98, 161, 0.95 },
		{ -78, 131, 1.1 },
		{ -173, -18, 1.1 },
		{ -66, -87, 1.2 },
		{ 179, -12, 1.1 },
		{ -16, 172, 1.1 },
		{ 32, 2, 1.1 },
		{ 99, 145, 0.95 },
		{ -144, -6, 1.2 },
		{ -72, 139, 1.1 },
		{ 203, -53, 1.1 },
		{ 205, 133, 1.1 },
		{ -86, 35, 1.1 },
		{ -125, -123, 1.0 },
		{ 67, -87, 1.0 },
		{ 79, -78, 0.95 },
		{ 154, 19, 1.1 },
		{ 160, -33, 1.0 },
		{ 55, -63, 1.2 },
		{ 180, 66, 0.95 },
		{ -133, 142, 1.2 },
		{ 141, 52, 1.2 },
		{ -156, 60, 1.2 },
		{ 72, -165, 1.2 },
		{ 186, 174, 1.0 },
		{ 112, -55, 1.0 },
		{ 66, -154, 1.0 },
		{ -73, -82, 1.2 },
		{ 192, -141, 1.2 },
		{ -99, 173, 1.0 },
		{ -11, -133, 1.0 },
		{ 58, 75, 1.0 },
		{ 41, 32, 1.0 },
		{ 75, 19, 1.1 },
		{ 0, -91, 1.0 },
		{ 61, -94, 1.0 },
		{ 116, -23, 0.95 },
		{ -29, 49, 1.2 },
		{ 175, -73, 1.0 },
		{ -156, 171, 1.1 },
		{ 111, -175, 1.0 },
		{ -182, -161, 1.1 },
		{ 146, -27, 1.1 },
		{ 164, 66, 1.1 },
		{ 6, -136, 1.1 },
		{ 113, 8, 1.1 },
		{ -166, 176, 1.0 },
		{ 146, -171, 0.95 },
		{ -88, 154, 0.95 },
		{ -15, 42, 1.2 },
		{ -175, -3, 1.2 },
		{ 89, -22, 1.1 },
		{ 160, -22, 0.95 },
		{ 80, 5, 1.1 },
		{ 158, -175, 0.95 },
		{ -157, -120, 0.95 },
		{ 107, 169, 1.0 },
		{ -53, 19, 1.2 },
		{ -64, -56, 1.2 },
		{ -62, 136, 1.1 },
		{ -52, -96, 1.0 },
		{ 184, -144, 1.1 },
		{ 193, -17, 1.1 },
		{ -37, 29, 1.0 },
		{ 198, 68, 0.95 },
		{ -164, -65, 0.95 },
		{ 102, -163, 1.2 },
		{ 172, 27, 1.1 },
		{ 65, 1, 1.1 },
		{ 145, -158, 1.0 },
		{ -190, 68, 1.0 },
		{ 182, -106, 1.0 },
		{ 105, -18, 0.95 },
		{ -146, 91, 1.0 },
		{ -41, 181, 1.1 },
		{ -47, 3, 1.2 },
		{ 64, -173, 1.2 },
		{ -161, -137, 0.95 },
		{ -49, 53, 1.1 },
		{ 134, 160, 0.95 },
		{ 133, -152, 1.2 },
		{ -124, 170, 1.2 },
		{ 144, 183, 1.2 },
		{ -146, 74, 0.95 },
		{ 91, 0, 0.95 },
		{ -168, -27, 1.1 },
		{ 88, -33, 0.95 },
		{ 113, 90, 1.1 },
		{ 163, 39, 1.2 },
		{ 20, -60, 1.1 },
		{ 164, 142, 1.2 },
		{ -170, 137, 1.1 },
		{ 167, -77, 1.1 },
		{ -166, -130, 1.0 },
		{ 11, -182, 1.2 },
		{ -155, 153, 1.1 },
		{ 42, -31, 1.1 },
		{ 177, -64, 1.2 },
		{ -130, 89, 1.0 },
		{ -199, -163, 0.95 },
		{ 200, -172, 1.0 },
		{ 189, 55, 1.1 },
		{ -181, 19, 0.95 },
		{ -160, 68, 1.1 },
		{ -189, 33, 0.95 },
		{ -164, -114, 0.95 },
		{ 133, 86, 1.1 },
		{ 194, 144, 0.95 },
		{ 14, -30, 0.95 },
		{ -55, 178, 1.0 },
		{ 138, 20, 1.1 },
		{ 35, -77, 1.1 },
		{ -193, -25, 1.2 },
		{ -79, -181, 1.2 },
		{ -48, 30, 1.2 },
		{ -32, 83, 1.2 },
		{ -205, 1, 1.0 },
		{ 186, 37, 1.1 },
		{ 169, -43, 0.95 },
		{ -61, 35, 0.95 },
		{ 70, 141, 1.2 },
		{ -12, 155, 1.0 },
		{ -141, -149, 1.1 },
		{ 32, 164, 0.95 },
		{ -41, -52, 0.95 },
		{ 183, -166, 1.1 },
		{ -108, 8, 1.1 },
		{ -149, 180, 1.1 },
	}
	-- LOCKED_LAYOUT_END

	-- Trees / rocks / plants use FIXED coordinates (no RNG). Anything that would touch a road or protected zone is skipped.
	local flowerPalette = {
		Color3.fromRGB(255, 142, 184),
		Color3.fromRGB(255, 212, 76),
		Color3.fromRGB(136, 212, 255),
		Color3.fromRGB(255, 176, 214),
		Color3.fromRGB(255, 134, 96),
	}

	for i, t in ipairs(LockedTrees) do
		local pos = Vector3.new(t[1], 0, t[2])
		if IsClearForDecor(pos, 7.5, 2.5) then
			if t[3] == "Dead" then
				BuildDeadTree(forestFolder, pos, i + 500)
				BuildRockFormation(forestFolder, pos + Vector3.new(2.8, 0, 1.8), i + 600, 1.2)
			elseif t[3] == "Sakura" then
				BuildSakuraTree(forestFolder, pos, i + 100)
			else
				BuildGreenTree(forestFolder, pos, i + 200)
			end
		end
	end

	for i, r in ipairs(LockedRocks) do
		local pos = Vector3.new(r[1], 0, r[2])
		if IsClearForDecor(pos, 5.2, 1.8) then
			BuildRockFormation(forestFolder, pos, i + 300, r[3])
			if i % 2 == 0 then
				BuildFoliagePlant(forestFolder, pos + Vector3.new(2.2 * r[3], 0, 1.6 * r[3]), i + 400, 1.0)
			end
		end
	end

	for i, g in ipairs(LockedPlants) do
		local pos = Vector3.new(g[1], 0, g[2])
		if IsClearForDecor(pos, 3.6, 1.2) then
			local roll = i % 3
			if roll == 1 then
				BuildFlowerBush(forestFolder, pos, flowerPalette[(i % #flowerPalette) + 1], g[3], i + 700)
			elseif roll == 2 then
				BuildDenseBush(forestFolder, pos, i + 800, g[3])
			else
				BuildFoliagePlant(forestFolder, pos, i + 900, g[3])
			end
		end
	end

	-- Scenic outer rocky mountain ridges & rolling green hills framing the horizon
	for i, hill in ipairs({
		{ Pos = Vector3.new(-260, -4, -180), Size = Vector3.new(160, 34, 140) },
		{ Pos = Vector3.new(0, -5, -265), Size = Vector3.new(240, 38, 120) },
		{ Pos = Vector3.new(260, -4, -180), Size = Vector3.new(160, 34, 140) },
		{ Pos = Vector3.new(-275, -5, 40), Size = Vector3.new(120, 30, 220) },
		{ Pos = Vector3.new(275, -5, 40), Size = Vector3.new(120, 30, 220) },
	}) do
		CreatePart(forestFolder, {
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
		CreatePart(forestFolder, {
			Name = "VillageFence_" .. i,
			Size = seg.Size,
			CFrame = CFrame.new(seg.Pos + Vector3.new(0, 1.4, 0)),
			Color = Color3.fromRGB(136, 116, 72),
			Material = Enum.Material.WoodPlanks,
		})
	end

	forestFolder.Parent = parent
end

local function BuildFestivalArcadePlaza(parent: Instance, callbacks)
	local plaza = Instance.new("Model")
	plaza.Name = "FestivalArcadePlaza"

	local plazaCenter = Vector3.new(-74, 0, 76)
	CreatePart(plaza, {
		Name = "FairgroundDeck",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.20, 44, 44),
		CFrame = CFrame.new(plazaCenter + Vector3.new(0, 0.10, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(168, 146, 120),
		Material = Enum.Material.Cobblestone,
	})
	CreatePart(plaza, {
		Name = "FairgroundTrimRing",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.14, 46, 46),
		CFrame = CFrame.new(plazaCenter + Vector3.new(0, 0.07, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(196, 72, 92),
		Material = Enum.Material.Brick,
	})

	local function buildProceduralCabinet(originCF: CFrame, name: string, cabinetCol: Color3, accentCol: Color3, titleText: string, subText: string, isBigWheel: boolean)
		local cab = Instance.new("Model")
		cab.Name = name
		local body = CreatePart(cab, {
			Name = "CabinetBody",
			Size = isBigWheel and Vector3.new(4.4, 7.6, 3.0) or Vector3.new(3.6, 6.2, 2.6),
			CFrame = originCF * CFrame.new(0, isBigWheel and 3.8 or 3.1, 0),
			Color = cabinetCol,
			Material = Enum.Material.Metal,
		})
		if isBigWheel then
			local wheel = CreatePart(cab, {
				Name = "BassWheelDisc",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(0.55, 3.9, 3.9),
				CFrame = originCF * CFrame.new(0, 5.2, 1.35) * CFrame.Angles(0, math.rad(90), 0),
				Color = Color3.fromRGB(250, 202, 58),
				Material = Enum.Material.Neon,
				CanCollide = false,
			})
			CreatePart(cab, {
				Name = "WheelCenter",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(1.1, 1.1, 1.1),
				CFrame = wheel.CFrame * CFrame.new(0.25, 0, 0),
				Color = Color3.fromRGB(54, 186, 248),
				Material = Enum.Material.SmoothPlastic,
				CanCollide = false,
			})
			CreatePart(cab, {
				Name = "TopBobber",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(1.3, 1.3, 1.3),
				CFrame = originCF * CFrame.new(0, 8.4, 0),
				Color = Color3.fromRGB(238, 56, 68),
				Material = Enum.Material.Neon,
				CanCollide = false,
			})
		else
			CreatePart(cab, {
				Name = "ArcadeScreen",
				Size = Vector3.new(2.7, 2.4, 0.16),
				CFrame = originCF * CFrame.new(0, 4.1, 1.32) * CFrame.Angles(math.rad(-10), 0, 0),
				Color = accentCol,
				Material = Enum.Material.Neon,
				CanCollide = false,
			})
			CreatePart(cab, {
				Name = "ControlDeck",
				Size = Vector3.new(3.4, 0.45, 1.2),
				CFrame = originCF * CFrame.new(0, 2.55, 1.55),
				Color = Color3.fromRGB(36, 44, 62),
				Material = Enum.Material.SmoothPlastic,
			})
		end
		CreateSurfaceSign(
			cab,
			originCF * CFrame.new(0, isBigWheel and 7.2 or 5.8, 1.55) * CFrame.Angles(0, math.pi, 0),
			Vector3.new(4.2, 1.1, 0.14),
			titleText,
			subText,
			accentCol,
			false
		)
		cab.PrimaryPart = body
		cab.Parent = plaza
		return body
	end

	local stations = {
		{
			Name = "BigBassWheelStation",
			Origin = FaceFrontToward(Vector3.new(-57, 0, 84), Vector3.new(-68, 0, 72)),
			Color = Color3.fromRGB(32, 92, 186),
			Accent = Color3.fromRGB(64, 224, 255),
			Title = "ตู้วงล้อปลาใหญ่ Big Bass",
			Sub = "[E] หมุนวงล้อ · [R] ช้อนปลากัด",
			PromptAction = "เล่นวงล้อ Big Bass!",
			Tab = "Minigame_LuckyWheel",
			AltTab = "Minigame_NetCatch",
			IsBigWheel = true,
			MatchHint = "bass",
			CustomIdx = 1,
		},
		{
			Name = "SpinNWinArcade",
			Origin = FaceFrontToward(Vector3.new(-90, 0, 64), Vector3.new(-74, 0, 72)),
			Color = Color3.fromRGB(128, 52, 168),
			Accent = Color3.fromRGB(248, 168, 255),
			Title = "ตู้หมุน Spin N Win",
			Sub = "[E] หมุนวงล้อ · [R] จับคู่ไข่มุก",
			PromptAction = "เล่นตู้ Spin N Win!",
			Tab = "Minigame_LuckyWheel",
			AltTab = "Minigame_MemoryPearl",
			IsBigWheel = false,
			MatchHint = "spin",
			CustomIdx = 2,
		},
		{
			Name = "CrazyCurvesArcade",
			Origin = FaceFrontToward(Vector3.new(-62, 0, 93), Vector3.new(-72, 0, 76)),
			Color = Color3.fromRGB(184, 54, 62),
			Accent = Color3.fromRGB(255, 210, 78),
			Title = "ตู้อาร์เคด Crazy Curves",
			Sub = "[E] ฝึกกระจก · [R] ฝึกล่องน้ำเชี่ยว",
			PromptAction = "เล่นตู้ Crazy Curves!",
			Tab = "Minigame_Mirror",
			AltTab = "Minigame_Current",
			IsBigWheel = false,
			MatchHint = "crazy",
			CustomIdx = 3,
		},
		{
			Name = "DropZoneArcade",
			Origin = FaceFrontToward(Vector3.new(-88, 0, 89), Vector3.new(-74, 0, 76)),
			Color = Color3.fromRGB(46, 138, 108),
			Accent = Color3.fromRGB(108, 248, 178),
			Title = "ตู้อาร์เคด Drop Zone",
			Sub = "[E] ฝึกโล่ป้องกัน · [R] ช้อนปลากัด",
			PromptAction = "เล่นตู้ Drop Zone!",
			Tab = "Minigame_Shield",
			AltTab = "Minigame_NetCatch",
			IsBigWheel = false,
			MatchHint = "drop",
			CustomIdx = 4,
		},
	}

	local function pickArcadeTemplate(matchHint: string, fallbackIdx: number): Instance?
		if #CustomAssets.Minigames == 0 then
			return nil
		end
		for _, item in ipairs(CustomAssets.Minigames) do
			if string.find(string.lower(item.Name), matchHint) then
				return item
			end
		end
		return CustomAssets.Minigames[((fallbackIdx - 1) % #CustomAssets.Minigames) + 1]
	end

	for _, st in ipairs(stations) do
		local anchorPart: BasePart? = nil
		local tpl = pickArcadeTemplate(st.MatchHint, st.CustomIdx)
		if tpl then
			local _, yaw, _ = st.Origin:ToEulerAnglesYXZ()
			local customCab = CloneCustomAsset(tpl, st.Origin.Position, yaw, st.IsBigWheel and 7.8 or 6.8, {
				Parent = plaza,
				CanCollide = true,
				CanQuery = true,
				SinkY = 0.05,
			})
			anchorPart = customCab.PrimaryPart or customCab:FindFirstChildWhichIsA("BasePart", true)
			if anchorPart then
				CreateSurfaceSign(
					customCab,
					st.Origin * CFrame.new(0, 7.6, 1.5) * CFrame.Angles(0, math.pi, 0),
					Vector3.new(4.4, 1.1, 0.14),
					st.Title,
					st.Sub,
					st.Accent,
					true
				)
			end
		end
		if not anchorPart then
			anchorPart = buildProceduralCabinet(st.Origin, st.Name, st.Color, st.Accent, st.Title, st.Sub, st.IsBigWheel)
		end

		if anchorPart and callbacks and callbacks.OnOpenShop then
			local p1 = Instance.new("ProximityPrompt")
			p1.Name = st.Name .. "_Prompt"
			p1.ObjectText = st.Title
			p1.ActionText = st.PromptAction
			p1.KeyboardKeyCode = Enum.KeyCode.E
			p1.HoldDuration = 0
			p1.MaxActivationDistance = 14
			p1.Parent = anchorPart
			ConnectPrompt(p1, function(plr)
				callbacks.OnOpenShop(plr, st.Tab)
			end)

			if st.AltTab then
				local altLabels = {
					Minigame_NetCatch = "เล่นมินิเกมช้อนปลากัด",
					Minigame_MemoryPearl = "เล่นมินิเกมจับคู่ปลากัด",
					Minigame_Current = "เล่นมินิเกมฝึกล่องน้ำเชี่ยว",
				}
				local p2 = Instance.new("ProximityPrompt")
				p2.Name = st.Name .. "_AltPrompt"
				p2.ObjectText = st.Title
				p2.ActionText = altLabels[st.AltTab] or "เล่นมินิเกมเสริม"
				p2.KeyboardKeyCode = Enum.KeyCode.R
				p2.UIOffset = Vector2.new(0, 68)
				p2.HoldDuration = 0
				p2.MaxActivationDistance = 14
				p2.Parent = anchorPart
				ConnectPrompt(p2, function(plr)
					callbacks.OnOpenShop(plr, st.AltTab)
				end)
			end
		end
	end

	-- Fairground floral perimeter, Sakura trees, rocks & lanterns
	for i, dPos in ipairs({
		Vector3.new(-54, 0, 62), Vector3.new(-92, 0, 88), Vector3.new(-54, 0, 96), Vector3.new(-94, 0, 78),
	}) do
		BuildFlowerBush(plaza, dPos, (i % 2 == 0) and Color3.fromRGB(255, 208, 72) or Color3.fromRGB(255, 136, 184), 1.15, 1200 + i)
		BuildFoliagePlant(plaza, dPos + Vector3.new(1.8, 0, -1.4), 1210 + i, 1.05)
	end
	BuildSakuraTree(plaza, Vector3.new(-96, 0, 82), 1220)
	BuildSakuraTree(plaza, Vector3.new(-52, 0, 92), 1221)
	BuildRockFormation(plaza, Vector3.new(-88, 0, 94), 1222, 1.15)
	BuildVillageLantern(plaza, Vector3.new(-60, 0, 68), plazaCenter)
	BuildVillageLantern(plaza, Vector3.new(-86, 0, 84), plazaCenter)

	plaza.Parent = parent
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
	ConnectPrompt(shopPrompt, function(plr)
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
	ConnectPrompt(quickPrompt, function(plr)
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

local SUPERCAR_STYLES = {
	{ Name = "2023 Rosh Sport (น้ำเงิน)", Body = Color3.fromRGB(36, 102, 224), Accent = Color3.fromRGB(255, 220, 88), Rim = Color3.fromRGB(220, 226, 236), WingH = 0.85 },
	{ Name = "2019 Hypercar (ขาวมุก)", Body = Color3.fromRGB(242, 246, 252), Accent = Color3.fromRGB(48, 206, 255), Rim = Color3.fromRGB(36, 42, 54), WingH = 1.05 },
	{ Name = "Shadow GT (ดำด้าน)", Body = Color3.fromRGB(34, 38, 46), Accent = Color3.fromRGB(238, 56, 72), Rim = Color3.fromRGB(245, 194, 66), WingH = 0.72 },
	{ Name = "Exotic Wedge (เงินสปอร์ต)", Body = Color3.fromRGB(198, 214, 232), Accent = Color3.fromRGB(255, 152, 48), Rim = Color3.fromRGB(238, 202, 78), WingH = 0.92 },
}

local function GetCarVariantCount(): number
	if #CustomAssets.Cars > 0 then
		return #CustomAssets.Cars
	end
	return #SUPERCAR_STYLES
end

local function BuildCruiserModel(originCF: CFrame, paintColor: Color3, isStaticDisplay: boolean, variantIndex: number?): (Model, VehicleSeat?, string)
	local vIdx = variantIndex or 1

	if #CustomAssets.Cars > 0 then
		local carIdx = ((vIdx - 1) % #CustomAssets.Cars) + 1
		local tpl = CustomAssets.Cars[carIdx]
		local car = Instance.new("Model")
		car.Name = isStaticDisplay and ("DisplayCustomCar_" .. tpl.Name) or ("PlayerCustomCar_" .. tpl.Name)

		local visualClone = CloneCustomAsset(tpl, Vector3.new(0, 0, 0), 0, nil, {
			KeepScripts = false,
			Static = true,
			Anchored = true,
			CanCollide = false,
			CanQuery = isStaticDisplay,
			SinkY = 0,
		})
		local okBox, cfBox, szBox = pcall(function()
			return visualClone:GetBoundingBox()
		end)
		local yawAlign = 0
		if okBox and szBox then
			local maxHoriz = math.max(szBox.X, szBox.Z)
			if maxHoriz > 0.1 then
				local targetLen = 11.0
				local scaleRatio = math.clamp(targetLen / maxHoriz, 0.25, 3.0)
				pcall(function()
					visualClone:ScaleTo(scaleRatio)
				end)
			end
			local _, cf2, sz2 = pcall(function()
				return visualClone:GetBoundingBox()
			end)
			if sz2 and sz2.X > sz2.Z * 1.15 then
				yawAlign = math.rad(90)
			end
		end

		-- Place visual clone flush onto originCF
		local okFinal, cfFinal, szFinal = pcall(function()
			return visualClone:GetBoundingBox()
		end)
		if okFinal and cfFinal and szFinal then
			local pCF = visualClone:GetPivot()
			local minY = cfFinal.Position.Y - (szFinal.Y * 0.5)
			local liftY = pCF.Position.Y - minY
			visualClone:PivotTo(originCF * CFrame.new(0, liftY + 0.05, 0) * CFrame.Angles(0, yawAlign, 0))
		else
			visualClone:PivotTo(originCF * CFrame.new(0, 1.5, 0) * CFrame.Angles(0, yawAlign, 0))
		end

		if isStaticDisplay then
			visualClone.Parent = car
			for _, desc in ipairs(visualClone:GetDescendants()) do
				if desc:IsA("BasePart") then
					desc.Anchored = true
					desc.CanCollide = false
					desc.CanQuery = true
				end
			end
			car.PrimaryPart = visualClone.PrimaryPart or visualClone:FindFirstChildWhichIsA("BasePart", true)
			return car, nil, tpl.Name
		end

		local chassis = Instance.new("Part")
		chassis.Name = "Chassis"
		chassis.Size = Vector3.new(5.0, 1.2, 9.6)
		chassis.Transparency = 1
		chassis.Anchored = false
		chassis.CanCollide = true
		chassis.CanQuery = false
		chassis.TopSurface = Enum.SurfaceType.Smooth
		chassis.BottomSurface = Enum.SurfaceType.Smooth
		chassis.CustomPhysicalProperties = PhysicalProperties.new(1.2, 0.05, 0.0, 100, 100)
		chassis.CFrame = originCF * CFrame.new(0, 1.4, 0)
		chassis.Parent = car
		car.PrimaryPart = chassis

		visualClone.Parent = car
		for _, desc in ipairs(visualClone:GetDescendants()) do
			if desc:IsA("BasePart") then
				desc.Anchored = false
				desc.CanCollide = false
				desc.CanQuery = false
				desc.Massless = true
				WeldCarPart(chassis, desc)
			end
		end

		local vs = Instance.new("VehicleSeat")
		vs.Name = "DriverSeat"
		vs.Size = Vector3.new(2.2, 0.6, 2.2)
		vs.Transparency = 1
		vs.MaxSpeed = 52
		vs.Torque = 24
		vs.TurnSpeed = 1.75
		vs.HeadsUpDisplay = false
		vs.Anchored = false
		vs.CanCollide = false
		vs.CFrame = originCF * CFrame.new(0, 2.0, 0.25)
		vs.Parent = car
		WeldCarPart(chassis, vs)

		local bg = Instance.new("BodyGyro")
		bg.Name = "UprightStabilizer"
		bg.MaxTorque = Vector3.new(400000, 0, 400000)
		bg.P = 18000
		bg.D = 900
		bg.CFrame = CFrame.new()
		bg.Parent = chassis

		return car, vs, tpl.Name
	end

	-- Upgraded 4-style sleek Supercar procedural builder
	local style = SUPERCAR_STYLES[((vIdx - 1) % #SUPERCAR_STYLES) + 1]
	local bodyCol = isStaticDisplay and style.Body or (paintColor or style.Body)
	local accentCol = style.Accent
	local rimCol = style.Rim

	local car = Instance.new("Model")
	car.Name = isStaticDisplay and "DisplayVillageSupercar" or "PlayerVillageSupercar"

	local function makeCarPart(name: string, shape, sizeVec: Vector3, col: Color3, mat, offsetCF: CFrame, collide: boolean?, trans: number?, refl: number?)
		local p = Instance.new("Part")
		p.Name = name
		p.Shape = shape or Enum.PartType.Block
		p.Size = sizeVec
		p.Color = col
		p.Material = mat or Enum.Material.SmoothPlastic
		p.Transparency = trans or 0
		p.Reflectance = refl or 0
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

	local chassis = makeCarPart("Chassis", Enum.PartType.Block, Vector3.new(5.1, 0.95, 9.8), Color3.fromRGB(24, 28, 36), Enum.Material.Metal, CFrame.new(0, 1.35, 0), true, 0, 0.08)
	if not isStaticDisplay then
		chassis.CustomPhysicalProperties = PhysicalProperties.new(1.2, 0.05, 0.0, 100, 100)
	end
	car.PrimaryPart = chassis

	local partsToWeld = {}
	local function addPart(name: string, shape, sizeVec: Vector3, col: Color3, mat, offsetCF: CFrame, trans: number?, refl: number?)
		local p = makeCarPart(name, shape, sizeVec, col, mat, offsetCF, false, trans, refl)
		table.insert(partsToWeld, p)
		return p
	end

	-- Low wedge nose, sculpted body, side air intakes, tinted cockpit canopy & rear diffuser
	addPart("FrontSplitter", Enum.PartType.Block, Vector3.new(5.3, 0.22, 1.4), Color3.fromRGB(22, 24, 30), Enum.Material.Metal, CFrame.new(0, 0.92, -4.55))
	addPart("FrontAccentLip", Enum.PartType.Block, Vector3.new(4.9, 0.12, 0.35), accentCol, Enum.Material.Neon, CFrame.new(0, 0.96, -5.18))
	addPart("AeroHood", Enum.PartType.Block, Vector3.new(4.8, 0.62, 3.6), bodyCol, Enum.Material.SmoothPlastic, CFrame.new(0, 1.88, -2.9) * CFrame.Angles(math.rad(8), 0, 0), 0, 0.14)
	addPart("CenterBody", Enum.PartType.Block, Vector3.new(5.1, 0.85, 4.4), bodyCol, Enum.Material.SmoothPlastic, CFrame.new(0, 1.72, 0.4), 0, 0.14)
	addPart("RacingStripe", Enum.PartType.Block, Vector3.new(0.85, 0.66, 9.2), accentCol, Enum.Material.SmoothPlastic, CFrame.new(0, 1.76, -0.1))
	addPart("CockpitCanopy", Enum.PartType.Block, Vector3.new(4.2, 1.05, 3.4), Color3.fromRGB(28, 42, 62), Enum.Material.Glass, CFrame.new(0, 2.52, 0.15), 0.32, 0.25)
	addPart("Windshield", Enum.PartType.Block, Vector3.new(4.15, 1.28, 0.22), Color3.fromRGB(175, 228, 255), Enum.Material.Glass, CFrame.new(0, 2.48, -1.55) * CFrame.Angles(math.rad(-42), 0, 0), 0.38, 0.28)
	addPart("RearEngineDeck", Enum.PartType.Block, Vector3.new(4.8, 0.72, 2.7), bodyCol, Enum.Material.SmoothPlastic, CFrame.new(0, 2.02, 3.35) * CFrame.Angles(math.rad(-4), 0, 0), 0, 0.14)
	addPart("RearDiffuser", Enum.PartType.Block, Vector3.new(4.9, 0.42, 0.8), Color3.fromRGB(20, 24, 30), Enum.Material.Metal, CFrame.new(0, 1.05, 4.8))
	addPart("GTWing", Enum.PartType.Block, Vector3.new(5.4, 0.20, 1.15), Color3.fromRGB(24, 28, 36), Enum.Material.Metal, CFrame.new(0, 2.35 + style.WingH, 4.45) * CFrame.Angles(math.rad(10), 0, 0))
	addPart("GTWingTrim", Enum.PartType.Block, Vector3.new(5.45, 0.10, 0.24), accentCol, Enum.Material.Neon, CFrame.new(0, 2.38 + style.WingH, 4.98) * CFrame.Angles(math.rad(10), 0, 0))

	for _, xSide in ipairs({ -2.42, 2.42 }) do
		addPart("SideSkirt", Enum.PartType.Block, Vector3.new(0.45, 0.34, 6.2), accentCol, Enum.Material.SmoothPlastic, CFrame.new(xSide, 1.08, 0.1))
		addPart("SideIntake", Enum.PartType.Block, Vector3.new(0.48, 0.72, 1.8), Color3.fromRGB(22, 26, 34), Enum.Material.Metal, CFrame.new(xSide, 1.82, 1.65))
		addPart("WingStrut", Enum.PartType.Block, Vector3.new(0.18, style.WingH, 0.42), Color3.fromRGB(32, 36, 44), Enum.Material.Metal, CFrame.new(xSide * 0.62, 2.2 + style.WingH * 0.45, 4.4))
	end

	for _, xSide in ipairs({ -1.78, 1.78 }) do
		addPart("HeadlightDRL", Enum.PartType.Block, Vector3.new(1.05, 0.28, 0.35), Color3.fromRGB(235, 248, 255), Enum.Material.Neon, CFrame.new(xSide, 1.56, -4.85))
		addPart("TaillightBar", Enum.PartType.Block, Vector3.new(1.25, 0.26, 0.22), Color3.fromRGB(255, 52, 68), Enum.Material.Neon, CFrame.new(xSide, 1.78, 4.88))
		addPart("ExhaustTip", Enum.PartType.Cylinder, Vector3.new(0.45, 0.42, 0.42), Color3.fromRGB(190, 202, 214), Enum.Material.Metal, CFrame.new(xSide * 0.52, 1.08, 5.05) * CFrame.Angles(0, math.rad(90), 0))
	end

	for _, wOff in ipairs({
		Vector3.new(-2.55, 1.08, -3.0),
		Vector3.new(2.55, 1.08, -3.0),
		Vector3.new(-2.55, 1.08, 3.0),
		Vector3.new(2.55, 1.08, 3.0),
	}) do
		addPart("SportTire", Enum.PartType.Cylinder, Vector3.new(0.85, 2.18, 2.18), Color3.fromRGB(24, 28, 34), Enum.Material.SmoothPlastic, CFrame.new(wOff) * CFrame.Angles(0, 0, math.rad(90)))
		addPart("AlloyRim", Enum.PartType.Cylinder, Vector3.new(0.90, 1.32, 1.32), rimCol, Enum.Material.Metal, CFrame.new(wOff) * CFrame.Angles(0, 0, math.rad(90)))
	end

	local seat: VehicleSeat? = nil
	if not isStaticDisplay then
		for _, p in ipairs(partsToWeld) do
			WeldCarPart(chassis, p)
		end

		local vs = Instance.new("VehicleSeat")
		vs.Name = "DriverSeat"
		vs.Size = Vector3.new(2.2, 0.6, 2.2)
		vs.Color = Color3.fromRGB(36, 42, 56)
		vs.Material = Enum.Material.Fabric
		vs.MaxSpeed = 52
		vs.Torque = 24
		vs.TurnSpeed = 1.75
		vs.HeadsUpDisplay = false
		vs.Anchored = false
		vs.CanCollide = false
		vs.CFrame = originCF * CFrame.new(0, 1.95, 0.25)
		vs.Parent = car
		WeldCarPart(chassis, vs)
		seat = vs

		-- Keep supercar upright over bridges & curves so kids never flip upside down!
		local bg = Instance.new("BodyGyro")
		bg.Name = "UprightStabilizer"
		bg.MaxTorque = Vector3.new(400000, 0, 400000)
		bg.P = 18000
		bg.D = 900
		bg.CFrame = CFrame.new()
		bg.Parent = chassis
	end

	return car, seat, style.Name
end

function WorldBuilder.SpawnPlayerCruiser(player: Player, customSpawnCF: CFrame?, variantIndex: number?)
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

	local chosenVariant = variantIndex or PlayerCarVariant[player.UserId]
	if not chosenVariant then
		chosenVariant = (math.abs(player.UserId) % math.max(1, GetCarVariantCount())) + 1
		PlayerCarVariant[player.UserId] = chosenVariant
	end

	local style = SUPERCAR_STYLES[((chosenVariant - 1) % #SUPERCAR_STYLES) + 1]
	local worldFolder = Workspace:FindFirstChild("WorldDecor") or Workspace
	local carModel, seat, carLabel = BuildCruiserModel(spawnCF, style.Body, false, chosenVariant)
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
	return true, string.format("เสกรถซูเปอร์คาร์ [%s] แล้ว! กด [W/A/S/D] ขับชมหมู่บ้านได้เลย!", carLabel)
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
	PlayerCarVariant[player.UserId] = nil
end

local function BuildSportCarSpawnerPad(parent: Instance, origin: CFrame, padIndex: number, displayColor: Color3)
	local padModel = Instance.new("Model")
	padModel.Name = "SportCruiserSpawner_" .. tostring(padIndex)

	local padBase = CreatePart(padModel, {
		Name = "SpawnerPad",
		Size = Vector3.new(10.5, 0.28, 14.5),
		CFrame = origin * CFrame.new(0, 0.14, 0),
		Color = Color3.fromRGB(34, 44, 66),
		Material = Enum.Material.Slate,
	})
	CreatePart(padModel, {
		Name = "NeonRim",
		Size = Vector3.new(10.9, 0.18, 14.9),
		CFrame = origin * CFrame.new(0, 0.10, 0),
		Color = Color3.fromRGB(64, 214, 255),
		Material = Enum.Material.Neon,
	})

	-- Protective Roadbarrier props flanking the supercar pad
	BuildRoadBarrier(padModel, origin * CFrame.new(-5.8, 0, 0) * CFrame.Angles(0, math.rad(90), 0))
	BuildRoadBarrier(padModel, origin * CFrame.new(5.8, 0, 0) * CFrame.Angles(0, math.rad(-90), 0))

	local currentPadVariant = ((padIndex - 1) % math.max(1, GetCarVariantCount())) + 1
	local displayCar, _, initialCarName = BuildCruiserModel(origin * CFrame.new(0, 0.25, -1.0), displayColor, true, currentPadVariant)
	displayCar.Parent = padModel

	local signPost = CreatePart(padModel, {
		Name = "CarSignPost",
		Size = Vector3.new(0.45, 4.8, 0.45),
		CFrame = origin * CFrame.new(-4.5, 2.4, 5.5),
		Color = Color3.fromRGB(92, 58, 34),
		Material = Enum.Material.Wood,
	})
	CreateSurfaceSign(
		padModel,
		signPost.CFrame * CFrame.new(0, 2.1, 0),
		Vector3.new(7.4, 2.2, 0.30),
		"โชว์รูมรถสปอร์ตหมู่บ้าน",
		"[E] เรียกรถขับชมวิว · [R] เปลี่ยนรุ่นรถ (" .. initialCarName .. ")",
		Color3.fromRGB(64, 218, 255),
		true
	)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "SpawnCruiserPrompt"
	prompt.ObjectText = "จุดเรียกรถซูเปอร์คาร์"
	prompt.ActionText = "เสกรถสปอร์ตขับชมหมู่บ้านฟรี!"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 15
	prompt.Parent = padBase
	ConnectPrompt(prompt, function(plr)
		PlayerCarVariant[plr.UserId] = currentPadVariant
		local spawnOutCF = origin * CFrame.new(0, 0.6, 11.2)
		local _, msg = WorldBuilder.SpawnPlayerCruiser(plr, spawnOutCF, currentPadVariant)
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local notify = remotes and remotes:FindFirstChild("Notify")
		if notify then
			notify:FireClient(plr, msg, false)
		end
	end)

	local switchPrompt = Instance.new("ProximityPrompt")
	switchPrompt.Name = "SwitchCarModelPrompt"
	switchPrompt.ObjectText = "เปลี่ยนรุ่นรถสปอร์ต"
	switchPrompt.ActionText = "สลับรุ่นรถสปอร์ต"
	switchPrompt.KeyboardKeyCode = Enum.KeyCode.R
	switchPrompt.UIOffset = Vector2.new(0, 68)
	switchPrompt.HoldDuration = 0
	switchPrompt.MaxActivationDistance = 15
	switchPrompt.Parent = padBase
	ConnectPrompt(switchPrompt, function(plr)
		local count = math.max(1, GetCarVariantCount())
		currentPadVariant = (currentPadVariant % count) + 1
		PlayerCarVariant[plr.UserId] = currentPadVariant
		if displayCar and displayCar.Parent then
			displayCar:Destroy()
		end
		local nextCar, _, carName = BuildCruiserModel(origin * CFrame.new(0, 0.25, -1.0), displayColor, true, currentPadVariant)
		nextCar.Parent = padModel
		displayCar = nextCar
		local remotes = ReplicatedStorage:FindFirstChild("Remotes")
		local notify = remotes and remotes:FindFirstChild("Notify")
		if notify then
			notify:FireClient(plr, "เปลี่ยนเป็นรถรุ่น: " .. carName .. " แล้ว! กด [E] เพื่อขับได้เลย", false)
		end
	end)

	padModel.Parent = parent
end

function WorldBuilder.LaunchCelebrationFireworks(centerPos: Vector3?, waves: number?, isGrandArena: boolean?)
	local originCenter = centerPos or Vector3.new(0, 0, 2)
	local totalWaves = math.clamp(waves or 4, 1, 8)
	local useArenaPads = (isGrandArena ~= false) and (#ArenaFireworkPads > 0)

	-- Activate HD Fireworks Skybox temporarily if present in CustomAssets.Fireworks
	local physicalFireworks = {}
	local skyTemplate: Sky? = nil
	for _, fwItem in ipairs(CustomAssets.Fireworks) do
		if fwItem:IsA("Sky") then
			skyTemplate = fwItem
		else
			local embeddedSky = fwItem:FindFirstChildWhichIsA("Sky", true)
			if embeddedSky then
				skyTemplate = embeddedSky
			end
			if fwItem:IsA("BasePart") or fwItem:FindFirstChildWhichIsA("BasePart", true) then
				table.insert(physicalFireworks, fwItem)
			end
		end
	end
	if skyTemplate then
		FireworkSkyToken += 1
		local mySkyToken = FireworkSkyToken
		local oldSky = Lighting:FindFirstChild("VictoryFireworksSky")
		if oldSky then
			oldSky:Destroy()
		end
		local activeSky = skyTemplate:Clone()
		activeSky.Name = "VictoryFireworksSky"
		activeSky.Parent = Lighting
		local skyDur = math.max(4.5, totalWaves * 0.9 + 2.5)
		task.delay(skyDur, function()
			if FireworkSkyToken == mySkyToken and activeSky and activeSky.Parent then
				activeSky:Destroy()
			end
		end)
	end

	local fxFolder = Workspace:FindFirstChild("CelebrationFireworksFX")
	if not fxFolder then
		fxFolder = Instance.new("Folder")
		fxFolder.Name = "CelebrationFireworksFX"
		fxFolder.Parent = Workspace
	end

	local palette = {
		Color3.fromRGB(255, 212, 68),
		Color3.fromRGB(255, 118, 184),
		Color3.fromRGB(64, 224, 255),
		Color3.fromRGB(255, 86, 86),
		Color3.fromRGB(112, 248, 148),
		Color3.fromRGB(196, 122, 255),
	}

	local function spawnSingleRocket(launchPos: Vector3, burstHeight: number, color: Color3, customIdx: number)
		-- If user placed physical 3D Fireworks models in CustomModels, also trigger at the burst apex
		if #physicalFireworks > 0 then
			local tpl = physicalFireworks[((customIdx - 1) % #physicalFireworks) + 1]
			local customBurst = CloneCustomAsset(tpl, launchPos + Vector3.new(0, burstHeight, 0), math.random() * math.pi * 2, nil, {
				KeepScripts = true,
				Static = true,
				Anchored = true,
				CanCollide = false,
				CanQuery = false,
				Parent = fxFolder,
				SinkY = 0,
			})
			for _, desc in ipairs(customBurst:GetDescendants()) do
				if desc:IsA("ParticleEmitter") then
					desc.Enabled = true
					pcall(function()
						desc:Emit(45)
					end)
				elseif desc:IsA("Sound") then
					pcall(function()
						desc:Play()
					end)
				end
			end
			Debris:AddItem(customBurst, 6.0)
		end

		local rocket = Instance.new("Part")
		rocket.Name = "FireworkRocket"
		rocket.Shape = Enum.PartType.Ball
		rocket.Size = Vector3.new(0.75, 0.75, 0.75)
		rocket.Color = Color3.fromRGB(255, 242, 168)
		rocket.Material = Enum.Material.Neon
		rocket.Anchored = true
		rocket.CanCollide = false
		rocket.CanQuery = false
		rocket.CFrame = CFrame.new(launchPos + Vector3.new(0, 1.2, 0))
		rocket.Parent = fxFolder

		local att0 = Instance.new("Attachment")
		att0.Position = Vector3.new(0, 0.3, 0)
		att0.Parent = rocket
		local att1 = Instance.new("Attachment")
		att1.Position = Vector3.new(0, -0.3, 0)
		att1.Parent = rocket

		local trail = Instance.new("Trail")
		trail.Attachment0 = att0
		trail.Attachment1 = att1
		trail.Color = ColorSequence.new(Color3.fromRGB(255, 224, 110), color)
		trail.Lifetime = 0.55
		trail.LightEmission = 1
		trail.WidthScale = NumberSequence.new(1, 0)
		trail.Parent = rocket

		local riseEm = Instance.new("ParticleEmitter")
		riseEm.Color = ColorSequence.new(Color3.fromRGB(255, 220, 110))
		riseEm.LightEmission = 1
		riseEm.Size = NumberSequence.new(0.35, 0.05)
		riseEm.Lifetime = NumberRange.new(0.3, 0.5)
		riseEm.Rate = 45
		riseEm.Speed = NumberRange.new(2, 6)
		riseEm.Parent = rocket

		local targetPos = launchPos + Vector3.new(math.random(-5, 5), burstHeight, math.random(-5, 5))
		local flightTime = 0.65 + math.random() * 0.32
		local tw = TweenService:Create(rocket, TweenInfo.new(flightTime, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = targetPos,
		})
		tw:Play()

		task.delay(flightTime, function()
			if not rocket.Parent then
				return
			end
			rocket.Transparency = 1
			riseEm.Enabled = false

			local burstAnchor = Instance.new("Part")
			burstAnchor.Name = "FireworkBurst"
			burstAnchor.Size = Vector3.new(1, 1, 1)
			burstAnchor.Transparency = 1
			burstAnchor.Anchored = true
			burstAnchor.CanCollide = false
			burstAnchor.CanQuery = false
			burstAnchor.Position = targetPos
			burstAnchor.Parent = fxFolder

			local flash = Instance.new("PointLight")
			flash.Color = color
			flash.Range = 46
			flash.Brightness = 4.2
			flash.Parent = burstAnchor
			TweenService:Create(flash, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Brightness = 0 }):Play()

			local mainBurst = Instance.new("ParticleEmitter")
			mainBurst.Color = ColorSequence.new(Color3.fromRGB(255, 255, 240), color)
			mainBurst.LightEmission = 1
			mainBurst.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.3), NumberSequenceKeypoint.new(0.5, 0.8), NumberSequenceKeypoint.new(1, 0) })
			mainBurst.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.75, 0.2), NumberSequenceKeypoint.new(1, 1) })
			mainBurst.Lifetime = NumberRange.new(1.2, 2.1)
			mainBurst.Speed = NumberRange.new(22, 40)
			mainBurst.Drag = 2.6
			mainBurst.Acceleration = Vector3.new(0, -14, 0)
			mainBurst.SpreadAngle = Vector2.new(180, 180)
			mainBurst.Rate = 0
			mainBurst.Parent = burstAnchor
			mainBurst:Emit(70)

			local glitter = Instance.new("ParticleEmitter")
			glitter.Color = ColorSequence.new(Color3.fromRGB(255, 236, 130), color)
			glitter.LightEmission = 1
			glitter.Size = NumberSequence.new(0.55, 0.1)
			glitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
			glitter.Lifetime = NumberRange.new(1.5, 2.5)
			glitter.Speed = NumberRange.new(8, 22)
			glitter.Drag = 1.8
			glitter.Acceleration = Vector3.new(0, -18, 0)
			glitter.SpreadAngle = Vector2.new(180, 180)
			glitter.Rate = 0
			glitter.Parent = burstAnchor
			glitter:Emit(45)

			-- Expanding glowing shockwave halo
			local halo = Instance.new("Part")
			halo.Name = "FireworkHalo"
			halo.Shape = Enum.PartType.Cylinder
			halo.Size = Vector3.new(0.3, 2.0, 2.0)
			halo.Color = color
			halo.Material = Enum.Material.Neon
			halo.Transparency = 0.25
			halo.Anchored = true
			halo.CanCollide = false
			halo.CanQuery = false
			halo.CFrame = CFrame.new(targetPos) * CFrame.Angles(0, 0, math.rad(90))
			halo.Parent = fxFolder
			TweenService:Create(halo, TweenInfo.new(0.65, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
				Size = Vector3.new(0.15, 22, 22),
				Transparency = 1,
			}):Play()

			Debris:AddItem(rocket, 1.0)
			Debris:AddItem(burstAnchor, 3.6)
			Debris:AddItem(halo, 0.75)
		end)
	end

	task.spawn(function()
		for w = 1, totalWaves do
			local launchPoints = {}
			if useArenaPads then
				for _, pad in ipairs(ArenaFireworkPads) do
					if pad and pad.Parent then
						table.insert(launchPoints, pad.Position)
					end
				end
			end
			if #launchPoints == 0 then
				for k = 1, 4 do
					local ang = math.rad((k - 1) * 90 + w * 22)
					table.insert(launchPoints, originCenter + Vector3.new(math.cos(ang) * 11, 0, math.sin(ang) * 11))
				end
			end

			for idx, lPos in ipairs(launchPoints) do
				if (w + idx) % 2 == 0 or w == totalWaves then
					local col = palette[((w + idx - 1) % #palette) + 1]
					local burstH = 26 + ((w * 3 + idx * 5) % 16)
					task.delay((idx - 1) * 0.08, function()
						spawnSingleRocket(lPos, burstH, col, w + idx)
					end)
				end
			end

			if w < totalWaves then
				task.wait(0.65)
			end
		end
	end)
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
					local targetSpeed = throttle * 52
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

local function RegisterVillageProtectedZones()
	-- Canal corridor & Village Gate
	for x = -240, 240, 24 do
		local zCanal = (math.abs(x) > 100) and 118 or 106
		RegisterProtectedZone(Vector3.new(x, 0, zCanal), 15)
	end
	RegisterProtectedZone(Vector3.new(0, 0, 184), 14)

	-- Rice Paddies & Lotus Ponds
	RegisterProtectedZone(Vector3.new(-112, 0, 152), 34)
	RegisterProtectedZone(Vector3.new(112, 0, 152), 34)
	RegisterProtectedZone(Vector3.new(-56, 0, 154), 15)
	RegisterProtectedZone(Vector3.new(56, 0, 154), 15)

	-- West Festival Fairground & Lucky Wheel
	RegisterProtectedZone(Vector3.new(-74, 0, 76), 25)
	RegisterProtectedZone(Vector3.new(-76, 0, 78), 16)

	-- Trophy Leaderboard, Vending Machines, Car Spawner Pads & Salas
	RegisterProtectedZone(Vector3.new(34, 0, 44), 10)
	RegisterProtectedZone(Vector3.new(-19, 0, 52), 7)
	RegisterProtectedZone(Vector3.new(12, 0, -104), 7)
	RegisterProtectedZone(Vector3.new(26, 0, 68), 13)
	RegisterProtectedZone(Vector3.new(-16, 0, -102), 13)
	RegisterProtectedZone(Vector3.new(-32, 0, -64), 10)
	RegisterProtectedZone(Vector3.new(32, 0, -68), 10)

	-- West Stilt Houses
	for _, hPos in ipairs({
		Vector3.new(-136, 0, 34), Vector3.new(-158, 0, -10),
		Vector3.new(-118, 0, 68), Vector3.new(-150, 0, -56), Vector3.new(-122, 0, -88),
	}) do
		RegisterProtectedZone(hPos, 16)
	end

	-- East Market Buildings
	for _, mPos in ipairs({
		Vector3.new(134, 0, 34), Vector3.new(156, 0, -8),
		Vector3.new(86, 0, 74), Vector3.new(148, 0, -54),
	}) do
		RegisterProtectedZone(mPos, 15)
	end
end

local function Safe(label: string, fn: (...any) -> ...any, ...: any)
	local ok, err = pcall(fn, ...)
	if not ok then
		warn("[WorldBuilder] ขั้นตอน '" .. label .. "' พลาด: " .. tostring(err))
	end
	return ok
end

-- สร้างเนื้อหาโลกทั้งหมดลงใน worldFolder (ใช้ทั้งตอน Bake, ตอนรันแบบสร้างสด และตอนสร้างชั่วคราวเพื่อดึง handler)
local function BuildWorldContents(worldFolder: Instance, callbacks)
	ResetSpatialRegistries()
	Safe("ProtectedZones", RegisterVillageProtectedZones)
	table.clear(FireflyEmitters)
	table.clear(PendingPrompts)

	Safe("Roads", BuildCurvedRoadNetwork, worldFolder)
	Safe("Pavilion", BuildThaiFightingPavilion, worldFolder)
	Safe("Canal", BuildCurvedCanalBridgeAndCountryside, worldFolder)

	-- Fairground Lucky Wheel & Expanded Minigame Arcade Plaza along the West winding road
	Safe("ArcadePlaza", BuildFestivalArcadePlaza, worldFolder, callbacks)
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

	-- Twin Scenic Lotus Ponds south of the curving canal (ringed with lush boulders, flowers & Sakura trees!)
	local function openPondCatch(triggerPlayer)
		if callbacks and callbacks.OnOpenShop then
			callbacks.OnOpenShop(triggerPlayer, "Minigame_NetCatch")
		end
	end
	BuildLotusPond(worldFolder, Vector3.new(-56, 0, 154), 1, openPondCatch)
	BuildLotusPond(worldFolder, Vector3.new(56, 0, 154), 2, openPondCatch)
	for pIdx, pCenter in ipairs({ Vector3.new(-56, 0, 154), Vector3.new(56, 0, 154) }) do
		for k = 1, 6 do
			local ang = math.rad((k - 1) * 60 + 25)
			local rimPos = pCenter + Vector3.new(math.cos(ang) * 12.2, 0, math.sin(ang) * 12.2)
			if k % 2 == 0 then
				BuildRockFormation(worldFolder, rimPos, 1400 + pIdx * 10 + k, 1.05)
				BuildFoliagePlant(worldFolder, rimPos + Vector3.new(1.5, 0, 1.2), 1450 + pIdx * 10 + k, 1.1)
			else
				BuildFlowerBush(worldFolder, rimPos, Color3.fromRGB(255, 148, 192), 1.05, 1480 + pIdx * 10 + k)
			end
		end
		BuildSakuraTree(worldFolder, pCenter + Vector3.new((pIdx == 1) and -14 or 14, 0, 10), 1500 + pIdx)
	end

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

	-- Yard gardens around the West Hamlet stilt houses
	for hIdx, hGarden in ipairs({
		Vector3.new(-148, 0, 46), Vector3.new(-170, 0, 2),
		Vector3.new(-132, 0, 78), Vector3.new(-162, 0, -68), Vector3.new(-136, 0, -98),
	}) do
		BuildSakuraTree(worldFolder, hGarden, 1600 + hIdx)
		BuildFlowerBush(worldFolder, hGarden + Vector3.new(3.6, 0, 2.2), Color3.fromRGB(255, 198, 78), 1.05, 1620 + hIdx)
		BuildRockFormation(worldFolder, hGarden + Vector3.new(-3.2, 0, -2.0), 1640 + hIdx, 0.95)
	end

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

	-- Market street planters, Sakura trees & decorative rocks
	for mIdx, mGarden in ipairs({
		Vector3.new(146, 0, 44), Vector3.new(168, 0, 6),
		Vector3.new(96, 0, 86), Vector3.new(158, 0, -66),
	}) do
		BuildSakuraTree(worldFolder, mGarden, 1700 + mIdx)
		BuildFlowerBush(worldFolder, mGarden + Vector3.new(-3.2, 0, 2.4), Color3.fromRGB(255, 142, 186), 1.05, 1720 + mIdx)
		BuildRockFormation(worldFolder, mGarden + Vector3.new(3.0, 0, -2.0), 1740 + mIdx, 0.95)
	end

	Safe("Forest", BuildVillageForestAndPerimeter, worldFolder)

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
	Safe("CarPad1", BuildSportCarSpawnerPad, worldFolder, FaceFrontToward(Vector3.new(26, 0, 68), Vector3.new(12, 0, 62)), 1, Color3.fromRGB(238, 58, 68))
	Safe("CarPad2", BuildSportCarSpawnerPad, worldFolder, FaceFrontToward(Vector3.new(-16, 0, -102), Vector3.new(-4, 0, -110)), 2, Color3.fromRGB(52, 162, 248))

end

local function LogCustomCounts()
	local counts = {}
	for k, v in pairs(CustomAssets) do
		table.insert(counts, k .. "=" .. #v)
	end
	print("[WorldBuilder] CustomModels พบ: " .. table.concat(counts, ", "))
end

-- ประทับ BakeId ให้ของที่โค้ดต้องใช้ตอนรัน (ปุ่ม, แท่นพลุ, หิ่งห้อย, ป้ายอันดับ)
local function StampBakeIds(root: Instance)
	local function stamp(inst: Instance?)
		if inst and inst:IsDescendantOf(root) then
			inst:SetAttribute("BakeId", KeyOf(inst, root))
		end
	end
	for prompt in pairs(PendingPrompts) do
		stamp(prompt)
	end
	for _, pad in ipairs(ArenaFireworkPads) do
		stamp(pad)
	end
	for _, em in ipairs(FireflyEmitters) do
		stamp(em)
	end
	for _, entry in ipairs(LeaderboardRowLabels) do
		stamp(entry.Label)
	end
end

-- ผูก handler/ตารางตอนรัน จากโลกชั่วคราว (scratch) ไปยังของที่ Bake ไว้ใน Workspace
local function RebindToBaked(scratch: Instance, baked: Instance)
	local index = {}
	for _, d in ipairs(baked:GetDescendants()) do
		local id = d:GetAttribute("BakeId")
		if id then
			index[id] = d
		end
	end
	local function map(inst: Instance?): Instance?
		if not inst then
			return nil
		end
		return index[KeyOf(inst, scratch)]
	end

	local missing = 0
	for prompt, fn in pairs(PendingPrompts) do
		local target = map(prompt)
		if target and target:IsA("ProximityPrompt") then
			target.Triggered:Connect(fn)
		else
			missing += 1
		end
	end

	local pads, emitters, labels = {}, {}, {}
	for _, pad in ipairs(ArenaFireworkPads) do
		local t = map(pad)
		if t then
			table.insert(pads, t)
		end
	end
	for _, em in ipairs(FireflyEmitters) do
		local t = map(em)
		if t then
			table.insert(emitters, t)
		end
	end
	for _, entry in ipairs(LeaderboardRowLabels) do
		local t = map(entry.Label)
		if t then
			table.insert(labels, { Rank = entry.Rank, Label = t })
		end
	end
	table.clear(ArenaFireworkPads)
	table.clear(FireflyEmitters)
	table.clear(LeaderboardRowLabels)
	for _, v in ipairs(pads) do
		table.insert(ArenaFireworkPads, v)
	end
	for _, v in ipairs(emitters) do
		table.insert(FireflyEmitters, v)
	end
	for _, v in ipairs(labels) do
		table.insert(LeaderboardRowLabels, v)
	end
	table.clear(PendingPrompts)
	if missing > 0 then
		warn("[WorldBuilder] มีปุ่มโต้ตอบ " .. missing .. " จุดที่หาในโลกที่ Bake ไม่เจอ (อาจถูกลบ/เปลี่ยนชื่อ) — ถ้าต้องการ ให้ Bake ใหม่ด้วย force")
	end
end

local function WorldIsBaked(): boolean
	local live = Workspace:FindFirstChild("WorldDecor")
	return RunService:IsRunning()
		and live ~= nil
		and live:GetAttribute("Baked") == true
		and ReplicatedStorage:GetAttribute("ForceRuntimeWorld") ~= true
end

function WorldBuilder.Initialize(callbacks)
	Safe("Atmosphere", ConfigureAtmosphereAndEffects)
	Safe("ScanCustomModels", ScanCustomModels)
	LogCustomCounts()

	local oldLobby = Workspace:FindFirstChild("LobbyDecor")
	if oldLobby then
		oldLobby:Destroy()
	end

	-- โหมด Baked: ใช้โลกที่วางไว้ใน Workspace ตามเดิม ไม่ล้าง ไม่วางใหม่
	if WorldIsBaked() then
		local live = Workspace:FindFirstChild("WorldDecor")
		local scratch = Instance.new("Folder")
		scratch.Name = "_WorldHandlerScratch"
		scratch.Parent = ServerStorage
		BuildWorldContents(scratch, callbacks)
		RebindToBaked(scratch, live)
		scratch:Destroy()
		Safe("VehicleLoops", StartVehicleAndDayNightLoops)
		print("[WorldBuilder] ใช้โลกที่ Bake ไว้ใน Workspace.WorldDecor (ไม่สร้างใหม่) ชิ้นส่วน: " .. #live:GetDescendants())
		return
	end

	local worldFolder = Workspace:FindFirstChild("WorldDecor")
	if not worldFolder then
		worldFolder = Instance.new("Folder")
		worldFolder.Name = "WorldDecor"
		worldFolder.Parent = Workspace
	end
	worldFolder:ClearAllChildren()
	BuildWorldContents(worldFolder, callbacks)

	Safe("VehicleLoops", StartVehicleAndDayNightLoops)
	print("[WorldBuilder] สร้างหมู่บ้านเสร็จ ชิ้นส่วนใน WorldDecor: " .. #worldFolder:GetDescendants())

	-- ดึงโมเดลจริงจากคลัง (ทำเบื้องหลัง) แล้วสร้างหมู่บ้านใหม่ด้วยโมเดลจริงเมื่อโหลดสำเร็จ
	if not InventoryLoadStarted and ReplicatedStorage:GetAttribute("DisableInventoryLoad") ~= true then
		InventoryLoadStarted = true
		task.spawn(function()
			local n = LoadMissingAssetsFromInventory()
			print("[WorldBuilder] โหลดโมเดลจากคลังสำเร็จ " .. n .. " ชิ้น")
			if n > 0 then
				WorldBuilder.Initialize(callbacks)
			end
			if callbacks and callbacks.OnInventoryLoaded then
				pcall(callbacks.OnInventoryLoaded)
			end
		end)
	end
end

-- Bake: สร้างโลกลง Workspace.WorldDecor ตอน Edit (ไม่ต้อง Play) แล้วแก้ไขต่อใน Studio ได้
-- เรียกจาก Command Bar: ดู scripts/studio/BakeWorld.luau
-- force = true จะล้างแล้วสร้างใหม่ (ระวัง: งานที่แก้เองใน WorldDecor จะหาย)
function WorldBuilder.Bake(force: boolean?): (boolean, string)
	if RunService:IsRunning() then
		return false, "Bake ต้องเรียกตอนไม่ได้รันเกม (โหมด Edit) เท่านั้น"
	end

	local folder = Workspace:FindFirstChild("WorldDecor")
	if folder and not force then
		if folder:GetAttribute("Baked") == true then
			return false, "WorldDecor ถูก Bake ไว้แล้ว — ไม่สร้างทับ (แก้ไขใน Workspace ได้เลย) ถ้าต้องการสร้างใหม่จริงๆ ให้ใช้ BakeWorld ตัว force"
		elseif #folder:GetChildren() > 0 then
			return false, "WorldDecor มีของอยู่แล้ว (ไม่ได้มาจาก Bake) — ไม่สร้างทับ ใช้ตัว force ถ้าต้องการล้างและสร้างใหม่"
		end
	end

	Safe("Atmosphere", ConfigureAtmosphereAndEffects)
	Safe("ScanCustomModels", ScanCustomModels)
	local missing = false
	for _, bucket in pairs(CustomAssets) do
		if #bucket == 0 then
			missing = true
		end
	end
	if missing then
		print("[WorldBuilder/Bake] โหลดโมเดลจากคลังเพิ่ม (ถ้ามีสิทธิ์)...")
		Safe("LoadInventory", LoadMissingAssetsFromInventory)
		Safe("ScanCustomModels", ScanCustomModels)
	end
	LogCustomCounts()

	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "WorldDecor"
		folder.Parent = Workspace
	end
	folder:ClearAllChildren()
	folder:SetAttribute("Baked", nil)

	-- callbacks จำลอง: ให้ builder สร้างปุ่ม ProximityPrompt ครบ (ของจริงจะผูกตอนรัน)
	local stub = setmetatable({}, {
		__index = function()
			return function() end
		end,
	})
	BuildWorldContents(folder, stub)
	StampBakeIds(folder)
	table.clear(PendingPrompts)
	folder:SetAttribute("Baked", true)

	local msg = "Bake เสร็จ: " .. #folder:GetDescendants() .. " ชิ้นส่วนใน Workspace.WorldDecor — แก้ไขได้เลย แล้วกด Save (Ctrl+S)"
	print("[WorldBuilder] " .. msg)
	return true, msg
end

return WorldBuilder
