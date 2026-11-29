-- ServerScriptService/TestClientManager (ModuleScript)
-- Spawns 2 simulated NPC Rival Test Clients carrying Betta jars who walk to Stadium corners to fight.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SharedFolder = ReplicatedStorage:WaitForChild("Shared")
local BettaConfig = require(SharedFolder:WaitForChild("BettaConfig"))
local BettaModelBuilder = require(SharedFolder:WaitForChild("BettaModelBuilder"))

local TestClientManager = {}
local Clients = {}
local HeartbeatConn = nil

local CLIENT_DEFS = {
	{
		Index = 1,
		Name = "สมชาย_TestClient",
		DisplayName = "[AI] ลุงสมชาย",
		HomePos = Vector3.new(19, 0, 17),
		ShirtColor = Color3.fromRGB(48, 125, 225),
		PantsColor = Color3.fromRGB(32, 42, 62),
		SkinColor = Color3.fromRGB(238, 194, 156),
		Species = "Halfmoon",
		FishName = "มังกรฟ้า (สมชาย)",
		FishColor = { R = 45, G = 160, B = 250 },
		IdleSpeech = "มาแข่งปลากัดกันหนู!",
	},
	{
		Index = 2,
		Name = "เจ๊แดง_TestClient",
		DisplayName = "[AI] ป้าแดง",
		HomePos = Vector3.new(-19, 0, 17),
		ShirtColor = Color3.fromRGB(220, 62, 78),
		PantsColor = Color3.fromRGB(42, 34, 48),
		SkinColor = Color3.fromRGB(244, 204, 172),
		Species = "Crowntail",
		FishName = "เพลิงโลกันตร์ (ป้าแดง)",
		FishColor = { R = 240, G = 52, B = 75 },
		IdleSpeech = "มุมแดงพร้อมดวลจ้า!",
	},
}

local function CreatePart(parent: Instance, props)
	local part = Instance.new("Part")
	part.Name = props.Name or "Part"
	part.Shape = props.Shape or Enum.PartType.Block
	part.Size = props.Size
	part.Color = props.Color
	part.Material = Enum.Material.SmoothPlastic
	part.Transparency = props.Transparency or 0
	part.Anchored = props.Anchored == true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CFrame = props.CFrame
	part.Parent = parent
	return part
end

local function Weld(p0: BasePart, p1: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = p0
	w.Part1 = p1
	w.Parent = p1
end

local function BuildNPC(def)
	local model = Instance.new("Model")
	model.Name = def.Name

	local rootCF = CFrame.lookAt(def.HomePos + Vector3.new(0, 3.0, 0), Vector3.new(0, 3.0, 2))

	local torso = CreatePart(model, {
		Name = "Torso",
		Size = Vector3.new(2.0, 2.0, 1.0),
		Color = def.ShirtColor,
		Anchored = true,
		CFrame = rootCF,
	})
	model.PrimaryPart = torso

	local head = CreatePart(model, {
		Name = "Head",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.25, 1.25, 1.25),
		Color = def.SkinColor,
		CFrame = rootCF * CFrame.new(0, 1.65, 0),
	})
	Weld(torso, head)

	local leftLeg = CreatePart(model, {
		Name = "LeftLeg",
		Size = Vector3.new(0.9, 2.0, 0.95),
		Color = def.PantsColor,
		CFrame = rootCF * CFrame.new(-0.52, -2.0, 0),
	})
	Weld(torso, leftLeg)

	local rightLeg = CreatePart(model, {
		Name = "RightLeg",
		Size = Vector3.new(0.9, 2.0, 0.95),
		Color = def.PantsColor,
		CFrame = rootCF * CFrame.new(0.52, -2.0, 0),
	})
	Weld(torso, rightLeg)

	local leftArm = CreatePart(model, {
		Name = "LeftArm",
		Size = Vector3.new(0.85, 2.0, 0.85),
		Color = def.ShirtColor,
		CFrame = rootCF * CFrame.new(-1.45, 0, 0),
	})
	Weld(torso, leftArm)

	-- Right arm raised forward holding the mini Betta jar
	local rightArm = CreatePart(model, {
		Name = "RightArm",
		Size = Vector3.new(0.85, 1.9, 0.85),
		Color = def.ShirtColor,
		CFrame = rootCF * CFrame.new(1.45, 0.15, -0.55) * CFrame.Angles(math.rad(65), 0, 0),
	})
	Weld(torso, rightArm)

	local jarGlass = CreatePart(model, {
		Name = "JarGlass",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(1.2, 1.0, 1.0),
		Color = Color3.fromRGB(195, 235, 255),
		Transparency = 0.78,
		CFrame = rootCF * CFrame.new(1.45, 0.55, -1.25) * CFrame.Angles(0, 0, math.rad(90)),
	})
	Weld(torso, jarGlass)

	local miniFish = BettaModelBuilder.CreateFishModel({
		Name = def.FishName,
		Species = def.Species,
		Color = def.FishColor,
	}, 0.34, false)
	miniFish:PivotTo(rootCF * CFrame.new(1.45, 0.50, -1.25) * CFrame.Angles(0, math.rad(90), 0))
	miniFish.Parent = model
	if miniFish.PrimaryPart then
		Weld(torso, miniFish.PrimaryPart)
	end

	-- Overhead Nametag + Speech Bubble (compact MaxDistance so it never clutters distant views)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "ClientTag"
	billboard.Size = UDim2.fromOffset(188, 52)
	billboard.StudsOffset = Vector3.new(0, 2.9, 0)
	billboard.MaxDistance = 34
	billboard.Parent = head

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(18, 22, 34)
	bg.BackgroundTransparency = 0.18
	bg.BorderSizePixel = 0
	bg.Parent = billboard
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, 8)
	c.Parent = bg
	local s = Instance.new("UIStroke")
	s.Color = def.ShirtColor
	s.Thickness = 1.8
	s.Parent = bg

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Name = "NameLabel"
	nameLbl.Size = UDim2.new(1, -10, 0, 22)
	nameLbl.Position = UDim2.fromOffset(5, 4)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = Enum.Font.GothamBold
	nameLbl.TextSize = 13
	nameLbl.TextColor3 = Color3.fromRGB(255, 255, 255)
	nameLbl.Text = def.DisplayName
	nameLbl.Parent = bg

	local speechLbl = Instance.new("TextLabel")
	speechLbl.Name = "SpeechLabel"
	speechLbl.Size = UDim2.new(1, -10, 0, 30)
	speechLbl.Position = UDim2.fromOffset(5, 27)
	speechLbl.BackgroundTransparency = 1
	speechLbl.Font = Enum.Font.Gotham
	speechLbl.TextSize = 11
	speechLbl.TextColor3 = Color3.fromRGB(185, 230, 255)
	speechLbl.TextWrapped = true
	speechLbl.Text = def.IdleSpeech
	speechLbl.Parent = bg

	return {
		Index = def.Index,
		Def = def,
		Model = model,
		SpeechLabel = speechLbl,
		CurrentPos = def.HomePos,
		TargetPos = nil,
		FacePos = Vector3.new(0, 0, 2),
		OnArrived = nil,
		WalkTime = 0,
	}
end

function TestClientManager.Initialize()
	local folder = Workspace:FindFirstChild("TestClients")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "TestClients"
		folder.Parent = Workspace
	end
	folder:ClearAllChildren()
	table.clear(Clients)

	for _, def in ipairs(CLIENT_DEFS) do
		local entry = BuildNPC(def)
		entry.Model.Parent = folder
		Clients[def.Index] = entry
	end

	if HeartbeatConn then
		HeartbeatConn:Disconnect()
	end
	HeartbeatConn = RunService.Heartbeat:Connect(function(dt)
		for _, client in ipairs(Clients) do
			if client.TargetPos and client.Model and client.Model.PrimaryPart then
				local toTarget = Vector3.new(client.TargetPos.X - client.CurrentPos.X, 0, client.TargetPos.Z - client.CurrentPos.Z)
				local dist = toTarget.Magnitude
				local speed = 15
				if dist <= 0.35 then
					client.CurrentPos = client.TargetPos
					client.TargetPos = nil
					local look = client.FacePos or Vector3.new(0, 0, 2)
					local rootPos = client.CurrentPos + Vector3.new(0, 3.0, 0)
					client.Model:PivotTo(CFrame.lookAt(rootPos, Vector3.new(look.X, 3.0, look.Z)))
					local cb = client.OnArrived
					client.OnArrived = nil
					if cb then
						task.spawn(cb)
					end
				else
					client.WalkTime += dt
					local step = math.min(dist, speed * dt)
					local dir = toTarget.Unit
					client.CurrentPos += dir * step
					local bobY = math.abs(math.sin(client.WalkTime * 11)) * 0.28
					local rootPos = client.CurrentPos + Vector3.new(0, 3.0 + bobY, 0)
					local lookAhead = rootPos + Vector3.new(dir.X, 0, dir.Z) * 4
					client.Model:PivotTo(CFrame.lookAt(rootPos, lookAhead))
				end
			end
		end
	end)
end

function TestClientManager.GetClientInfo(clientIndex: number)
	local client = Clients[clientIndex]
	if not client then
		return { Index = clientIndex, Name = "AI Rival" }
	end
	return {
		Index = clientIndex,
		Name = client.Def.DisplayName,
	}
end

function TestClientManager.SetSpeech(clientIndex: number, text: string)
	local client = Clients[clientIndex]
	if client and client.SpeechLabel then
		client.SpeechLabel.Text = text
	end
end

function TestClientManager.WalkToPosition(clientIndex: number, targetPos: Vector3, facePos: Vector3, speechText: string?, onArrived)
	local client = Clients[clientIndex]
	if not client then
		if onArrived then
			onArrived()
		end
		return
	end
	if speechText then
		TestClientManager.SetSpeech(clientIndex, speechText)
	end
	client.TargetPos = Vector3.new(targetPos.X, 0, targetPos.Z)
	client.FacePos = facePos
	client.OnArrived = onArrived
end

function TestClientManager.ReturnHome(clientIndex: number)
	local client = Clients[clientIndex]
	if not client then
		return
	end
	TestClientManager.WalkToPosition(
		clientIndex,
		client.Def.HomePos,
		Vector3.new(0, 0, 2),
		client.Def.IdleSpeech,
		nil
	)
end

function TestClientManager.CreateRivalBetta(clientIndex: number, targetLevel: number?)
	local client = Clients[clientIndex]
	local def = client and client.Def or CLIENT_DEFS[1]
	local spec = BettaConfig.Species[def.Species] or BettaConfig.Species.Halfmoon
	local lvl = math.max(1, targetLevel or 3)
	local bonusLevels = lvl - 1
	return {
		Id = "TEST_CLIENT_" .. tostring(clientIndex) .. "_" .. tostring(math.random(100, 999)),
		Name = def.FishName,
		Species = def.Species,
		Rarity = spec.DefaultRarity or "Uncommon",
		Passive = spec.DefaultPassive or "IronScales",
		Level = lvl,
		Exp = 0,
		Stats = {
			HP = spec.BaseStats.HP + bonusLevels * 10,
			ATK = spec.BaseStats.ATK + bonusLevels * 3,
			DEF = spec.BaseStats.DEF + bonusLevels * 2,
			SPD = spec.BaseStats.SPD + bonusLevels * 1,
			CRIT = spec.BaseStats.CRIT,
		},
		Skills = table.clone(spec.DefaultSkills),
		Care = { Hunger = 90, Mood = 90, Cleanliness = 95, Age = math.clamp(lvl, 1, 10), LastUpdated = os.time() },
		Color = table.clone(def.FishColor),
	}
end

return TestClientManager
