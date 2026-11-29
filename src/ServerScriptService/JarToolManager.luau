-- ServerScriptService/JarToolManager (ModuleScript)
-- Manages the portable 3D Betta Carry Jar Tool with strict physical conservation:
-- renders the mini 3D fish ONLY when CarriedBettaId is set (and not in Arena/Breeding),
-- otherwise shows clean empty water in the jar.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local SharedFolder = ReplicatedStorage:WaitForChild("Shared")
local BettaConfig = require(SharedFolder:WaitForChild("BettaConfig"))
local BettaModelBuilder = require(SharedFolder:WaitForChild("BettaModelBuilder"))
local DataManager = require(script.Parent:WaitForChild("DataManager"))

local JarToolManager = {}
local TOOL_NAME = "โหลปลากัดพกพา"
local RespawnConnections = {}

local function WeldParts(part0: BasePart, part1: BasePart)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = part0
	weld.Part1 = part1
	weld.Parent = part1
end

local function CreateJarVisualPart(parent: Instance, handle: BasePart, props)
	local part = Instance.new("Part")
	part.Name = props.Name or "JarPart"
	part.Shape = props.Shape or Enum.PartType.Cylinder
	part.Size = props.Size
	part.Color = props.Color
	part.Material = Enum.Material.SmoothPlastic
	part.Transparency = props.Transparency or 0
	part.Reflectance = props.Reflectance or 0
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.CFrame = handle.CFrame * props.Offset
	part.Parent = parent
	WeldParts(handle, part)
	return part
end

function JarToolManager.ApplyPlayerTrail(player: Player, profile)
	local character = player and player.Character
	if not character then
		return
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local baseSpeed = 18

	if root and root:IsA("BasePart") then
		for _, oldName in ipairs({ "TrailAttTop", "TrailAttBot", "BettaSimTrail", "BettaTrailSparkles" }) do
			local oldInst = root:FindFirstChild(oldName)
			if oldInst then
				oldInst:Destroy()
			end
		end

		local tKey = profile and profile.EquippedTrail or ""
		local trCfg = (tKey ~= "" and BettaConfig.Trails) and BettaConfig.Trails[tKey] or nil
		if trCfg then
			local att0 = Instance.new("Attachment")
			att0.Name = "TrailAttTop"
			att0.Position = Vector3.new(0, 1.2, 0.35)
			att0.Parent = root

			local att1 = Instance.new("Attachment")
			att1.Name = "TrailAttBot"
			att1.Position = Vector3.new(0, -1.2, 0.35)
			att1.Parent = root

			local c1 = Color3.fromRGB(trCfg.Color1[1], trCfg.Color1[2], trCfg.Color1[3])
			local c2 = Color3.fromRGB(trCfg.Color2[1], trCfg.Color2[2], trCfg.Color2[3])

			local trail = Instance.new("Trail")
			trail.Name = "BettaSimTrail"
			trail.Attachment0 = att0
			trail.Attachment1 = att1
			trail.Color = ColorSequence.new(c1, c2)
			trail.LightEmission = 0.85
			trail.Lifetime = 0.55
			trail.MinLength = 0.08
			trail.FaceCamera = true
			trail.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.12),
				NumberSequenceKeypoint.new(0.7, 0.45),
				NumberSequenceKeypoint.new(1, 1),
			})
			trail.WidthScale = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1.0),
				NumberSequenceKeypoint.new(1, 0.15),
			})
			trail.Parent = root

			local sparkles = Instance.new("ParticleEmitter")
			sparkles.Name = "BettaTrailSparkles"
			sparkles.Color = ColorSequence.new(c1, c2)
			sparkles.LightEmission = 0.9
			sparkles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.22), NumberSequenceKeypoint.new(1, 0) })
			sparkles.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(1, 1) })
			sparkles.Lifetime = NumberRange.new(0.45, 0.85)
			sparkles.Rate = 12
			sparkles.Speed = NumberRange.new(1.0, 2.5)
			sparkles.SpreadAngle = Vector2.new(80, 80)
			sparkles.Parent = root

			if humanoid then
				humanoid.WalkSpeed = baseSpeed + (trCfg.SpeedBonus or 4)
			end
			return
		end
	end

	if humanoid then
		humanoid.WalkSpeed = baseSpeed
	end
end

function JarToolManager.GiveOrUpdateJar(player: Player, profile)
	if not player or not player.Parent or not profile or not profile.Bettas then
		return
	end
	JarToolManager.ApplyPlayerTrail(player, profile)

	local carriedBetta = nil
	if profile.CarriedBettaId and profile.Bettas[profile.CarriedBettaId] then
		local loc = DataManager.GetBettaLocation(profile, profile.CarriedBettaId)
		if loc == "Jar" then
			carriedBetta = profile.Bettas[profile.CarriedBettaId]
		end
	end

	local character = player.Character
	local backpack = player:FindFirstChildOfClass("Backpack")
	local wasEquipped = false

	if character then
		local existingInChar = character:FindFirstChild(TOOL_NAME)
		if existingInChar then
			wasEquipped = true
			existingInChar:Destroy()
		end
	end
	if backpack then
		local existingInBag = backpack:FindFirstChild(TOOL_NAME)
		if existingInBag then
			existingInBag:Destroy()
		end
	end

	local tool = Instance.new("Tool")
	tool.Name = TOOL_NAME
	tool.RequiresHandle = true
	tool.CanBeDropped = false
	if carriedBetta then
		tool.ToolTip = string.format("ถือ: %s (Lv.%d) - ปล่อยที่มุมแดง/น้ำเงิน หรือกด [J]/[R] ใส่กลับโหล", carriedBetta.Name, carriedBetta.Level)
	else
		tool.ToolTip = "โหลพกพา (ว่าง) - เดินไปที่ฟาร์มกด [R] หรือกด [J] เพื่อตักปลากัดใส่โหล"
	end
	tool.Grip = CFrame.new(0, -0.45, -0.25)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(1.25, 1.6, 1.25)
	handle.Transparency = 1
	handle.Anchored = false
	handle.CanCollide = false
	handle.CanQuery = false
	handle.Massless = true
	handle.Parent = tool

	-- Upright cylindrical glass jar
	CreateJarVisualPart(tool, handle, {
		Name = "GlassBody",
		Size = Vector3.new(1.5, 1.25, 1.25),
		Color = Color3.fromRGB(200, 238, 255),
		Transparency = 0.80,
		Reflectance = 0.15,
		Offset = CFrame.Angles(0, 0, math.rad(90)),
	})

	-- Water inside jar
	CreateJarVisualPart(tool, handle, {
		Name = "JarWater",
		Size = Vector3.new(1.16, 1.12, 1.12),
		Color = Color3.fromRGB(80, 185, 240),
		Transparency = 0.88,
		Offset = CFrame.new(0, -0.08, 0) * CFrame.Angles(0, 0, math.rad(90)),
	})

	-- Jar lid
	CreateJarVisualPart(tool, handle, {
		Name = "JarLid",
		Size = Vector3.new(0.22, 1.20, 1.20),
		Color = carriedBetta and Color3.fromRGB(212, 165, 58) or Color3.fromRGB(45, 58, 82),
		Transparency = 0,
		Offset = CFrame.new(0, 0.82, 0) * CFrame.Angles(0, 0, math.rad(90)),
	})

	-- Only render mini 3D Betta inside jar when physically carrying a fish!
	if carriedBetta then
		local miniFish = BettaModelBuilder.CreateFishModel(carriedBetta, 0.40, false)
		miniFish.Name = "JarFish"
		miniFish:PivotTo(handle.CFrame * CFrame.new(0, -0.05, 0) * CFrame.Angles(0, math.rad(90), 0))
		miniFish.Parent = tool
		if miniFish.PrimaryPart then
			WeldParts(handle, miniFish.PrimaryPart)
		end
	end

	-- Mini overhead tag on jar (compact distance so it never overlaps farm tank cards)
	local billboard = Instance.new("BillboardGui")
	billboard.Name = "JarTag"
	billboard.Size = UDim2.fromOffset(156, 30)
	billboard.StudsOffset = Vector3.new(0, 1.25, 0)
	billboard.MaxDistance = 14
	billboard.Parent = handle

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(14, 20, 32)
	bg.BackgroundTransparency = 0.22
	bg.BorderSizePixel = 0
	bg.Parent = billboard
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 7)
	corner.Parent = bg

	local stroke = Instance.new("UIStroke")
	stroke.Color = carriedBetta and Color3.fromRGB(248, 198, 72) or Color3.fromRGB(84, 148, 224)
	stroke.Thickness = 1.4
	stroke.Parent = bg

	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -8, 1, -4)
	label.Position = UDim2.fromOffset(4, 2)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 11
	label.TextColor3 = carriedBetta and Color3.fromRGB(255, 232, 145) or Color3.fromRGB(165, 210, 255)
	label.Text = carriedBetta and string.format("ถือ: %s (Lv.%d)", carriedBetta.Name, carriedBetta.Level) or "โหลพกพา (ว่าง)"
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Parent = bg

	if wasEquipped and character then
		tool.Parent = character
	elseif backpack then
		tool.Parent = backpack
	end
end

function JarToolManager.EquipJarInHand(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not character or not humanoid or not backpack then
		return
	end
	local tool = backpack:FindFirstChild(TOOL_NAME)
	if tool and tool:IsA("Tool") then
		humanoid:EquipTool(tool)
	end
end

function JarToolManager.UnequipJar(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:UnequipTools()
	end
end

function JarToolManager.BindCharacterRespawn(player: Player, getProfileFn)
	if RespawnConnections[player.UserId] then
		RespawnConnections[player.UserId]:Disconnect()
	end
	RespawnConnections[player.UserId] = player.CharacterAdded:Connect(function(char)
		task.spawn(function()
			if char then
				char:WaitForChild("HumanoidRootPart", 5)
				char:WaitForChild("Humanoid", 5)
			end
			local profile = getProfileFn(player)
			if profile then
				JarToolManager.GiveOrUpdateJar(player, profile)
			end
		end)
	end)
end

function JarToolManager.CleanupPlayer(player: Player)
	if RespawnConnections[player.UserId] then
		RespawnConnections[player.UserId]:Disconnect()
		RespawnConnections[player.UserId] = nil
	end
end

return JarToolManager
