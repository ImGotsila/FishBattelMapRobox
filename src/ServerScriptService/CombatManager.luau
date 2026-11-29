-- ServerScriptService/CombatManager (ModuleScript)
-- Thai-style Betta Fighting Stadium (Red Corner vs Blue Corner), high Pavilion SurfaceGui scoreboard,
-- 3-2-1 Divider Countdown, 60fps 3D fish combat choreography, VFX, floating popups, PvP, AI Test Clients, and Exhibition mode.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SharedFolder = ReplicatedStorage:WaitForChild("Shared")
local BettaConfig = require(SharedFolder:WaitForChild("BettaConfig"))
local BettaModelBuilder = require(SharedFolder:WaitForChild("BettaModelBuilder"))

local DataManager = require(script.Parent:WaitForChild("DataManager"))
local BettaManager = require(script.Parent:WaitForChild("BettaManager"))
local TestClientManager = require(script.Parent:WaitForChild("TestClientManager"))

local CombatManager = {}
local ActiveMatches = {}

local STADIUM_CENTER = Vector3.new(0, 0, 2)
local RED_PAD_POS = Vector3.new(-11.5, 0.15, 2)
local BLUE_PAD_POS = Vector3.new(11.5, 0.15, 2)

local Stadium = {
	Model = nil,
	Water = nil,
	CenterDivider = nil,
	DividerBaseCF = nil,
	TitleLabels = {},
	SubLabels = {},
	RedCornerLabels = {},
	BlueCornerLabels = {},
	ThemeParts = {
		Platform = nil,
		Stand = nil,
		Sand = nil,
		Water = nil,
		FloodLamps = {},
		FloodLights = {},
	},
	Red = nil,
	Blue = nil,
	IsBusy = false,
	ActiveMatch = nil,
	VictorySpin = nil,
	SwimConn = nil,
}

local OnProfileUpdatedCallback = nil
local OnCornerPromptCallback = nil
local OnVictoryCelebrationCallback = nil

local function GetCombatEvent()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	return remotes:WaitForChild("CombatEvent")
end

local function GetNotifyRemote()
	local remotes = ReplicatedStorage:WaitForChild("Remotes")
	return remotes:FindFirstChild("Notify")
end

local function NotifyPlayer(player: Player?, msg: string, isError: boolean?)
	local notify = GetNotifyRemote()
	if notify and player and player.Parent then
		notify:FireClient(player, msg, isError == true)
	end
end

local function CreatePart(parent: Instance, props)
	local part = Instance.new("Part")
	part.Name = props.Name or "Part"
	part.Shape = props.Shape or Enum.PartType.Block
	part.Size = props.Size
	part.CFrame = props.CFrame
	part.Color = props.Color or Color3.fromRGB(180, 225, 255)
	part.Material = props.Material or Enum.Material.SmoothPlastic
	part.Transparency = props.Transparency or 0
	part.Reflectance = props.Reflectance or 0
	part.Anchored = true
	part.CanCollide = (props.CanCollide ~= false)
	part.CanQuery = props.CanQuery ~= false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function SetScoreboard(title: string, sub: string)
	for _, lbl in ipairs(Stadium.TitleLabels) do
		lbl.Text = title
	end
	for _, lbl in ipairs(Stadium.SubLabels) do
		lbl.Text = sub
	end
end

local function SetCornerBoardNames(redText: string, blueText: string)
	for _, lbl in ipairs(Stadium.RedCornerLabels) do
		lbl.Text = redText
	end
	for _, lbl in ipairs(Stadium.BlueCornerLabels) do
		lbl.Text = blueText
	end
end

local function RefreshStagingScoreboard()
	if Stadium.ActiveMatch then
		return
	end
	local redText = Stadium.Red and Stadium.Red.Betta.Name or "ว่าง (กด E ปล่อยปลา)"
	local blueText = Stadium.Blue and Stadium.Blue.Betta.Name or "ว่าง (กด E ปล่อยปลา)"
	SetScoreboard("สนามประลองปลากัด (มุมแดง VS มุมน้ำเงิน)", string.format("[มุมแดง] %s   |   [มุมน้ำเงิน] %s", redText, blueText))
	SetCornerBoardNames(redText, blueText)
end

local function ApplyArenaTheme(themeKey: string?)
	local themes = BettaConfig.ArenaThemes
	if not themes then
		return
	end
	local cfg = themes[themeKey or "Standard"] or themes.Standard
	if not cfg then
		return
	end
	local tp = Stadium.ThemeParts
	if tp.Platform then
		tp.Platform.Color = Color3.fromRGB(cfg.PlatformRGB[1], cfg.PlatformRGB[2], cfg.PlatformRGB[3])
	end
	if tp.Stand then
		tp.Stand.Color = Color3.fromRGB(cfg.StandRGB[1], cfg.StandRGB[2], cfg.StandRGB[3])
	end
	if tp.Sand then
		tp.Sand.Color = Color3.fromRGB(cfg.SandRGB[1], cfg.SandRGB[2], cfg.SandRGB[3])
	end
	if tp.Water then
		tp.Water.Color = Color3.fromRGB(cfg.WaterRGB[1], cfg.WaterRGB[2], cfg.WaterRGB[3])
	end
	local lampCol = Color3.fromRGB(cfg.LampRGB[1], cfg.LampRGB[2], cfg.LampRGB[3])
	for _, lamp in ipairs(tp.FloodLamps) do
		lamp.Color = lampCol
	end
	for _, light in ipairs(tp.FloodLights) do
		light.Color = lampCol
	end
end

local function BuildStadium()
	local arenaFolder = Workspace:FindFirstChild("CombatArena")
	if not arenaFolder then
		arenaFolder = Instance.new("Folder")
		arenaFolder.Name = "CombatArena"
		arenaFolder.Parent = Workspace
	end
	arenaFolder:ClearAllChildren()
	table.clear(Stadium.TitleLabels)
	table.clear(Stadium.SubLabels)
	table.clear(Stadium.RedCornerLabels)
	table.clear(Stadium.BlueCornerLabels)
	table.clear(Stadium.ThemeParts.FloodLamps)
	table.clear(Stadium.ThemeParts.FloodLights)

	local model = Instance.new("Model")
	model.Name = "Stadium"
	local origin = CFrame.new(STADIUM_CENTER)

	local stage = CreatePart(model, {
		Name = "StagePlatform",
		Size = Vector3.new(28, 0.5, 16),
		CFrame = origin * CFrame.new(0, 0.25, 0),
		Color = Color3.fromRGB(38, 44, 58),
		Material = Enum.Material.Slate,
	})
	Stadium.ThemeParts.Platform = stage

	local stand = CreatePart(model, {
		Name = "ArenaStand",
		Size = Vector3.new(19.0, 2.4, 11.4),
		CFrame = origin * CFrame.new(0, 1.5, 0),
		Color = Color3.fromRGB(32, 38, 52),
		Material = Enum.Material.Marble,
	})
	Stadium.ThemeParts.Stand = stand

	CreatePart(model, {
		Name = "ArenaBase",
		Size = Vector3.new(18.2, 0.3, 10.4),
		CFrame = origin * CFrame.new(0, 2.85, 0),
		Color = Color3.fromRGB(22, 26, 36),
		Material = Enum.Material.Slate,
	})

	local sand = CreatePart(model, {
		Name = "ArenaSand",
		Size = Vector3.new(17.6, 0.25, 9.8),
		CFrame = origin * CFrame.new(0, 3.1, 0),
		Color = Color3.fromRGB(190, 174, 138),
		Material = Enum.Material.Sand,
		CanCollide = false,
	})
	Stadium.ThemeParts.Sand = sand

	local water = CreatePart(model, {
		Name = "ArenaWater",
		Size = Vector3.new(17.8, 5.4, 9.8),
		CFrame = origin * CFrame.new(0, 5.8, 0),
		Color = Color3.fromRGB(70, 168, 238),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.92,
		CanCollide = false,
	})
	Stadium.ThemeParts.Water = water

	local bubbles = Instance.new("ParticleEmitter")
	bubbles.Name = "ArenaBubbles"
	bubbles.Color = ColorSequence.new(Color3.fromRGB(225, 248, 255))
	bubbles.Size = NumberSequence.new(0.14)
	bubbles.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	bubbles.Lifetime = NumberRange.new(1.2, 2.4)
	bubbles.Rate = 8
	bubbles.Speed = NumberRange.new(1.0, 2.0)
	bubbles.EmissionDirection = Enum.NormalId.Top
	bubbles.Parent = water

	local wallH = 5.8
	local wallY = 3.0 + wallH / 2
	for _, spec in ipairs({
		{ Name = "GlassFront", Size = Vector3.new(18.4, wallH, 0.16), Offset = Vector3.new(0, wallY, 5.05) },
		{ Name = "GlassBack", Size = Vector3.new(18.4, wallH, 0.16), Offset = Vector3.new(0, wallY, -5.05) },
		{ Name = "GlassLeft", Size = Vector3.new(0.16, wallH, 9.94), Offset = Vector3.new(-9.12, wallY, 0) },
		{ Name = "GlassRight", Size = Vector3.new(0.16, wallH, 9.94), Offset = Vector3.new(9.12, wallY, 0) },
	}) do
		CreatePart(model, {
			Name = spec.Name,
			Size = spec.Size,
			CFrame = origin * CFrame.new(spec.Offset),
			Color = Color3.fromRGB(195, 234, 255),
			Material = Enum.Material.SmoothPlastic,
			Transparency = 0.86,
			Reflectance = 0.15,
		})
	end

	local dividerCF = origin * CFrame.new(0, 5.8, 0)
	local divider = CreatePart(model, {
		Name = "CenterDivider",
		Size = Vector3.new(0.16, 5.2, 9.6),
		CFrame = dividerCF,
		Color = Color3.fromRGB(255, 230, 145),
		Material = Enum.Material.SmoothPlastic,
		Transparency = 0.55,
		CanCollide = false,
	})

	local redPad = CreatePart(model, {
		Name = "RedCornerPad",
		Size = Vector3.new(4.2, 0.35, 4.2),
		CFrame = CFrame.new(RED_PAD_POS + Vector3.new(0, 0.45, 0)),
		Color = Color3.fromRGB(220, 58, 72),
		Material = Enum.Material.Neon,
	})
	local redPrompt = Instance.new("ProximityPrompt")
	redPrompt.Name = "RedCornerPrompt"
	redPrompt.ActionText = "ปล่อยปลาลงมุมแดง (จากโหลพกพา)"
	redPrompt.ObjectText = "มุมแดง"
	redPrompt.KeyboardKeyCode = Enum.KeyCode.E
	redPrompt.HoldDuration = 0
	redPrompt.MaxActivationDistance = 12
	redPrompt.Parent = redPad
	redPrompt.Triggered:Connect(function(triggerPlayer)
		if OnCornerPromptCallback then
			OnCornerPromptCallback(triggerPlayer, "Red")
		end
	end)

	local bluePad = CreatePart(model, {
		Name = "BlueCornerPad",
		Size = Vector3.new(4.2, 0.35, 4.2),
		CFrame = CFrame.new(BLUE_PAD_POS + Vector3.new(0, 0.45, 0)),
		Color = Color3.fromRGB(52, 138, 240),
		Material = Enum.Material.Neon,
	})
	local bluePrompt = Instance.new("ProximityPrompt")
	bluePrompt.Name = "BlueCornerPrompt"
	bluePrompt.ActionText = "ปล่อยปลาลงมุมน้ำเงิน (จากโหลพกพา)"
	bluePrompt.ObjectText = "มุมน้ำเงิน"
	bluePrompt.KeyboardKeyCode = Enum.KeyCode.E
	bluePrompt.HoldDuration = 0
	bluePrompt.MaxActivationDistance = 12
	bluePrompt.Parent = bluePad
	bluePrompt.Triggered:Connect(function(triggerPlayer)
		if OnCornerPromptCallback then
			OnCornerPromptCallback(triggerPlayer, "Blue")
		end
	end)

	for tier = 1, 3 do
		CreatePart(model, {
			Name = "BleacherTier_" .. tier,
			Size = Vector3.new(22, 0.8 * tier, 1.8),
			CFrame = origin * CFrame.new(0, 0.4 * tier, -7.2 - (tier * 1.9)),
			Color = (tier % 2 == 1) and Color3.fromRGB(84, 96, 122) or Color3.fromRGB(64, 74, 96),
			Material = Enum.Material.WoodPlanks,
		})
	end

	for i, offset in ipairs({
		Vector3.new(-10.2, 0, -5.6),
		Vector3.new(10.2, 0, -5.6),
		Vector3.new(-10.2, 0, 5.6),
		Vector3.new(10.2, 0, 5.6),
	}) do
		CreatePart(model, {
			Name = "FloodPole_" .. i,
			Size = Vector3.new(0.55, 10.5, 0.55),
			CFrame = origin * CFrame.new(offset + Vector3.new(0, 5.25, 0)),
			Color = Color3.fromRGB(45, 50, 62),
			Material = Enum.Material.Metal,
		})
		local lamp = CreatePart(model, {
			Name = "FloodLamp_" .. i,
			Size = Vector3.new(1.2, 0.55, 1.2),
			CFrame = origin * CFrame.new(offset + Vector3.new(0, 10.6, 0)),
			Color = Color3.fromRGB(255, 244, 212),
			Material = Enum.Material.SmoothPlastic,
			CanCollide = false,
		})
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 245, 215)
		light.Range = 22
		light.Brightness = 0.35
		light.Parent = lamp
		table.insert(Stadium.ThemeParts.FloodLamps, lamp)
		table.insert(Stadium.ThemeParts.FloodLights, light)
	end

	-- High Pavilion Scoreboard Sign (SurfaceGui mounted high at Y=11.4 so the battle tank view is 100% clear)
	local scoreBoard = CreatePart(model, {
		Name = "StadiumScoreboardSign",
		Size = Vector3.new(14.2, 2.5, 0.4),
		CFrame = origin * CFrame.new(0, 11.4, 8.4),
		Color = Color3.fromRGB(58, 36, 22),
		Material = Enum.Material.Wood,
		CanCollide = false,
	})
	CreatePart(model, {
		Name = "ScoreboardGoldTrim",
		Size = Vector3.new(14.6, 0.24, 0.52),
		CFrame = origin * CFrame.new(0, 12.75, 8.4),
		Color = Color3.fromRGB(248, 198, 72),
		Material = Enum.Material.Metal,
		CanCollide = false,
	})
	for _, faceId in ipairs({ Enum.NormalId.Front, Enum.NormalId.Back }) do
		local sg = Instance.new("SurfaceGui")
		sg.Face = faceId
		sg.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		sg.PixelsPerStud = 36
		sg.Parent = scoreBoard

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.fromRGB(16, 20, 32)
		bg.BorderSizePixel = 0
		bg.Parent = sg
		local s = Instance.new("UIStroke")
		s.Color = Color3.fromRGB(245, 185, 65)
		s.Thickness = 4
		s.Parent = bg

		local titleLbl = Instance.new("TextLabel")
		titleLbl.Size = UDim2.new(1, -16, 0.46, 0)
		titleLbl.Position = UDim2.fromScale(0, 0.06) + UDim2.fromOffset(8, 0)
		titleLbl.BackgroundTransparency = 1
		titleLbl.Font = Enum.Font.GothamBold
		titleLbl.TextScaled = true
		titleLbl.TextColor3 = Color3.fromRGB(255, 228, 138)
		titleLbl.Text = "สนามประลองปลากัด (มุมแดง VS มุมน้ำเงิน)"
		titleLbl.Parent = bg

		local subLbl = Instance.new("TextLabel")
		subLbl.Size = UDim2.new(1, -16, 0.40, 0)
		subLbl.Position = UDim2.fromScale(0, 0.54) + UDim2.fromOffset(8, 0)
		subLbl.BackgroundTransparency = 1
		subLbl.Font = Enum.Font.GothamMedium
		subLbl.TextScaled = true
		subLbl.TextColor3 = Color3.fromRGB(220, 238, 255)
		subLbl.Text = "[มุมแดง] ว่าง (กด E ปล่อยปลา)   |   [มุมน้ำเงิน] ว่าง (กด E ปล่อยปลา)"
		subLbl.Parent = bg

		table.insert(Stadium.TitleLabels, titleLbl)
		table.insert(Stadium.SubLabels, subLbl)
	end

	-- Side Corner Signage Boards (Red Corner & Blue Corner, outside camera view)
	for _, cornerCfg in ipairs({
		{ Name = "RedCornerBoard", X = -14.8, Yaw = 28, Header = "มุมแดง · RED CORNER", Accent = Color3.fromRGB(232, 68, 78), List = Stadium.RedCornerLabels },
		{ Name = "BlueCornerBoard", X = 14.8, Yaw = -28, Header = "มุมน้ำเงิน · BLUE CORNER", Accent = Color3.fromRGB(58, 148, 245), List = Stadium.BlueCornerLabels },
	}) do
		local cOrigin = origin * CFrame.new(cornerCfg.X, 0, 2.0) * CFrame.Angles(0, math.rad(cornerCfg.Yaw), 0)
		CreatePart(model, {
			Name = cornerCfg.Name .. "_Pole",
			Size = Vector3.new(0.45, 5.2, 0.45),
			CFrame = cOrigin * CFrame.new(0, 2.6, 0),
			Color = Color3.fromRGB(88, 52, 30),
			Material = Enum.Material.Wood,
			CanCollide = false,
		})
		local board = CreatePart(model, {
			Name = cornerCfg.Name,
			Size = Vector3.new(4.8, 2.0, 0.32),
			CFrame = cOrigin * CFrame.new(0, 4.3, 0),
			Color = Color3.fromRGB(48, 30, 20),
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
			bg.BackgroundColor3 = Color3.fromRGB(16, 20, 32)
			bg.BorderSizePixel = 0
			bg.Parent = sg
			local st = Instance.new("UIStroke")
			st.Color = cornerCfg.Accent
			st.Thickness = 4
			st.Parent = bg

			local hLbl = Instance.new("TextLabel")
			hLbl.Size = UDim2.new(1, -12, 0.44, 0)
			hLbl.Position = UDim2.fromScale(0, 0.06) + UDim2.fromOffset(6, 0)
			hLbl.BackgroundTransparency = 1
			hLbl.Font = Enum.Font.GothamBold
			hLbl.TextScaled = true
			hLbl.TextColor3 = cornerCfg.Accent
			hLbl.Text = cornerCfg.Header
			hLbl.Parent = bg

			local fighterLbl = Instance.new("TextLabel")
			fighterLbl.Size = UDim2.new(1, -12, 0.42, 0)
			fighterLbl.Position = UDim2.fromScale(0, 0.52) + UDim2.fromOffset(6, 0)
			fighterLbl.BackgroundTransparency = 1
			fighterLbl.Font = Enum.Font.GothamMedium
			fighterLbl.TextScaled = true
			fighterLbl.TextColor3 = Color3.fromRGB(240, 246, 255)
			fighterLbl.Text = "ว่าง (กด E ปล่อยปลา)"
			fighterLbl.Parent = bg
			table.insert(cornerCfg.List, fighterLbl)
		end
	end

	model.PrimaryPart = stage
	model.Parent = arenaFolder

	Stadium.Model = model
	Stadium.Water = water
	Stadium.CenterDivider = divider
	Stadium.DividerBaseCF = dividerCF
end

local function SetDividerOpen(open: boolean)
	if not Stadium.CenterDivider or not Stadium.DividerBaseCF then
		return
	end
	if open then
		Stadium.CenterDivider.CFrame = Stadium.DividerBaseCF * CFrame.new(0, 6.2, 0)
		Stadium.CenterDivider.Transparency = 1
	else
		Stadium.CenterDivider.CFrame = Stadium.DividerBaseCF
		Stadium.CenterDivider.Transparency = 0.55
	end
end

local function SpawnRingVFX(worldPos: Vector3, color: Color3, maxSize: number)
	if not Stadium.Model then
		return
	end
	local ring = CreatePart(Stadium.Model, {
		Name = "VFX_Ring",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(0.18, 1.2, 1.2),
		CFrame = CFrame.new(worldPos) * CFrame.Angles(0, 0, math.rad(90)),
		Color = color,
		Material = Enum.Material.Neon,
		Transparency = 0.15,
		CanCollide = false,
		CanQuery = false,
	})
	task.spawn(function()
		for i = 1, 10 do
			if not ring.Parent then
				break
			end
			local t = i / 10
			local sz = 1.2 + (maxSize - 1.2) * t
			ring.Size = Vector3.new(0.18, sz, sz)
			ring.Transparency = 0.15 + t * 0.85
			task.wait(0.03)
		end
		if ring.Parent then
			ring:Destroy()
		end
	end)
end

local function SpawnAuraVFX(worldPos: Vector3, color: Color3)
	if not Stadium.Model then
		return
	end
	for i = 1, 4 do
		local orb = CreatePart(Stadium.Model, {
			Name = "VFX_Orb_" .. i,
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(0.45, 0.45, 0.45),
			CFrame = CFrame.new(worldPos + Vector3.new((math.random() - 0.5) * 2.0, -0.5, (math.random() - 0.5) * 2.0)),
			Color = color,
			Material = Enum.Material.Neon,
			Transparency = 0.1,
			CanCollide = false,
			CanQuery = false,
		})
		task.spawn(function()
			for s = 1, 12 do
				if not orb.Parent then
					break
				end
				orb.CFrame = orb.CFrame * CFrame.new(0, 0.22, 0)
				orb.Transparency = s / 12
				task.wait(0.04)
			end
			if orb.Parent then
				orb:Destroy()
			end
		end)
	end
end

local function SpawnFloatingPopup(worldPos: Vector3, text: string, color: Color3)
	if not Stadium.Model then
		return
	end
	local anchor = CreatePart(Stadium.Model, {
		Name = "DamagePopup",
		Size = Vector3.new(0.2, 0.2, 0.2),
		CFrame = CFrame.new(worldPos + Vector3.new((math.random() - 0.5) * 1.2, 1.2, 0)),
		Transparency = 1,
		CanCollide = false,
		CanQuery = false,
	})
	local bb = Instance.new("BillboardGui")
	bb.Size = UDim2.fromOffset(170, 42)
	bb.AlwaysOnTop = true
	bb.Parent = anchor

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.fromScale(1, 1)
	lbl.BackgroundTransparency = 1
	lbl.Font = Enum.Font.GothamBlack
	lbl.TextSize = 22
	lbl.TextColor3 = color
	lbl.TextStrokeTransparency = 0.2
	lbl.Text = text
	lbl.Parent = bb

	task.spawn(function()
		for i = 1, 18 do
			if not anchor.Parent then
				break
			end
			anchor.CFrame = anchor.CFrame * CFrame.new(0, 0.14, 0)
			lbl.TextTransparency = math.max(0, (i - 8) / 10)
			task.wait(0.04)
		end
		if anchor.Parent then
			anchor:Destroy()
		end
	end)
end

local function CreateFighterState(slot, side: string)
	local bettaData = slot.Betta
	local mood = (bettaData.Care and bettaData.Care.Mood) or 80
	local hunger = (bettaData.Care and bettaData.Care.Hunger) or 80
	local moodBonus = (mood >= 80) and 1.1 or 1.0
	local hungerPenalty = (hunger < 20) and 0.8 or 1.0

	local ownerProfile = slot.Player and DataManager.GetProfile(slot.Player)
	local skillTree = ownerProfile and ownerProfile.SkillTree or nil
	local passive = bettaData.Passive and BettaConfig.Passives and BettaConfig.Passives[bettaData.Passive]
	local dsLv = BettaConfig.GetSkillLevel(skillTree, "DragonScales")
	local dsCfg = BettaConfig.SkillTree and BettaConfig.SkillTree.DragonScales
	local dsBonus = (dsLv > 0 and dsCfg and dsCfg.BonusValues and dsCfg.BonusValues[dsLv]) or 0
	local hpMult = ((passive and passive.HpMult) or 1.0) * (1.0 + dsBonus)
	local atkMult = (passive and passive.AtkMult) or 1.0
	local defMult = (passive and passive.DefMult) or 1.0
	local critAdd = (passive and passive.CritAdd) or 0.0
	local enMult = (passive and passive.EnMult) or 1.0
	local afLv = BettaConfig.GetSkillLevel(skillTree, "ArenaFury")
	local afCfg = BettaConfig.SkillTree and BettaConfig.SkillTree.ArenaFury
	local afExtra = (afLv > 0 and afCfg and afCfg.BonusValues and afCfg.BonusValues[afLv]) or 0
	local startEn = math.min(100, 25 + afExtra)

	local maxHP = math.max(10, math.round(bettaData.Stats.HP * hpMult))
	return {
		Side = side,
		Player = slot.Player,
		ClientIndex = slot.ClientIndex,
		OwnerName = slot.OwnerName,
		IsBot = (slot.Type == "Bot"),
		Betta = bettaData,
		MaxHP = maxHP,
		CurrentHP = maxHP,
		ATK = math.floor(bettaData.Stats.ATK * moodBonus * hungerPenalty * atkMult),
		DEF = math.round(bettaData.Stats.DEF * defMult),
		SPD = bettaData.Stats.SPD,
		CRIT = math.min(0.75, (bettaData.Stats.CRIT or 0.1) + critAdd),
		EnMult = enMult,
		StartEnergy = startEn,
		Energy = startEn,
		MaxEnergy = 100,
		Cooldowns = {},
		BuffMultiplier = 1.0,
		BuffExpiresAt = 0,
		Model = slot.Model,
		HomeOffset = (side == "Red") and Vector3.new(-4.3, 0, 0) or Vector3.new(4.3, 0, 0),
		CurrentWorldPos = nil,
		DashUntil = 0,
		DashTargetPos = nil,
		RecoilUntil = 0,
		SwimSeed = (side == "Red") and 0 or 2.2,
	}
end

local function SerializeFighter(fighter)
	return {
		Side = fighter.Side,
		OwnerName = fighter.OwnerName,
		IsBot = fighter.IsBot,
		MaxHP = fighter.MaxHP,
		CurrentHP = fighter.CurrentHP,
		Energy = fighter.Energy,
		MaxEnergy = fighter.MaxEnergy,
		ATK = fighter.ATK,
		DEF = fighter.DEF,
		SPD = fighter.SPD,
		Betta = {
			Id = fighter.Betta.Id,
			Name = fighter.Betta.Name,
			Species = fighter.Betta.Species,
			Rarity = fighter.Betta.Rarity,
			Passive = fighter.Betta.Passive,
			Level = fighter.Betta.Level,
			Skills = table.clone(fighter.Betta.Skills),
			Stats = table.clone(fighter.Betta.Stats),
		},
	}
end

local function GetActiveBuff(fighter): number
	if os.clock() < (fighter.BuffExpiresAt or 0) then
		return fighter.BuffMultiplier or 1.0
	end
	return 1.0
end

local function CalculateDamage(attacker, defender, skillMultiplier: number?): (number, boolean)
	local mult = skillMultiplier or 1.0
	local buff = GetActiveBuff(attacker)
	local rawDamage = (attacker.ATK * buff * mult) - (defender.DEF * 0.4)
	local isCrit = math.random() <= attacker.CRIT
	if isCrit then
		rawDamage *= 1.5
	end
	return math.max(5, math.floor(rawDamage)), isCrit
end

local function GetAudiencePlayers(match): { Player }
	local seen = {}
	local list = {}
	local function add(p)
		if p and p.Parent and not seen[p.UserId] then
			seen[p.UserId] = true
			table.insert(list, p)
		end
	end
	add(match.P1.Player)
	add(match.P2.Player)
	for _, specPlayer in ipairs(match.Spectators or {}) do
		add(specPlayer)
	end
	return list
end

local function FireCombatAudience(match, eventType: string, payloadBuilder)
	local combatEvent = GetCombatEvent()
	for _, p in ipairs(GetAudiencePlayers(match)) do
		combatEvent:FireClient(p, eventType, payloadBuilder(p))
	end
end

local function SanitizeMatchConfig(rawConfig)
	local totalRounds = BettaConfig.Constants.DefaultRounds or 3
	local roundSeconds = BettaConfig.Constants.DefaultRoundSeconds or 30
	local arenaTheme = "Standard"
	if typeof(rawConfig) == "table" then
		local r = tonumber(rawConfig.TotalRounds)
		if r == 1 or r == 3 or r == 5 then
			totalRounds = r
		end
		local t = tonumber(rawConfig.RoundSeconds)
		if t == 15 or t == 30 or t == 45 or t == 60 then
			roundSeconds = t
		end
		if typeof(rawConfig.ArenaTheme) == "string" and BettaConfig.ArenaThemes and BettaConfig.ArenaThemes[rawConfig.ArenaTheme] then
			arenaTheme = rawConfig.ArenaTheme
		end
	end
	return {
		TotalRounds = totalRounds,
		RoundSeconds = roundSeconds,
		ArenaTheme = arenaTheme,
	}
end

local function BroadcastStateUpdate(match)
	local nowClk = os.clock()
	FireCombatAudience(match, "StateUpdate", function(viewer: Player)
		local p2Perspective = (match.P2.Player == viewer)
		local you = p2Perspective and match.P2 or match.P1
		local enemy = p2Perspective and match.P1 or match.P2
		local cdRem = {}
		for _, sk in ipairs(you.Betta.Skills or {}) do
			local expAt = you.Cooldowns[sk] or 0
			cdRem[sk] = (expAt > nowClk) and (math.round((expAt - nowClk) * 10) / 10) or 0
		end
		return {
			YouHP = you.CurrentHP,
			YouMaxHP = you.MaxHP,
			YouEN = you.Energy,
			YouBuff = GetActiveBuff(you) > 1.0,
			YouCooldowns = cdRem,
			EnemyHP = enemy.CurrentHP,
			EnemyMaxHP = enemy.MaxHP,
			EnemyEN = enemy.Energy,
			EnemyBuff = GetActiveBuff(enemy) > 1.0,
			CurrentRound = match.CurrentRound,
			TotalRounds = match.TotalRounds,
			TimeLeft = match.TimeLeft,
			RedWins = match.RedWins,
			BlueWins = match.BlueWins,
			WinsNeeded = match.WinsNeeded,
			YouSide = you.Side,
			EnemySide = enemy.Side,
			YouWins = (you.Side == "Red") and match.RedWins or match.BlueWins,
			EnemyWins = (enemy.Side == "Red") and match.RedWins or match.BlueWins,
			InIntermission = match.InIntermission,
		}
	end)
	SetScoreboard(
		string.format("ยก %d/%d | %s (%d) VS (%d) %s", match.CurrentRound, match.TotalRounds, match.P1.Betta.Name, match.RedWins, match.BlueWins, match.P2.Betta.Name),
		string.format("เวลา %ds  |  HP %d/%d  VS  HP %d/%d", math.max(0, math.floor(match.TimeLeft or 0)), match.P1.CurrentHP, match.P1.MaxHP, match.P2.CurrentHP, match.P2.MaxHP)
	)
	SetCornerBoardNames(
		string.format("%s (%d/%d HP)", match.P1.Betta.Name, math.max(0, math.floor(match.P1.CurrentHP)), match.P1.MaxHP),
		string.format("%s (%d/%d HP)", match.P2.Betta.Name, math.max(0, math.floor(match.P2.CurrentHP)), match.P2.MaxHP)
	)
end

local function TriggerAttackAnimation(attacker, defender, color: Color3, ringSize: number)
	local now = os.clock()
	attacker.DashUntil = now + 0.24
	attacker.DashTargetPos = defender.CurrentWorldPos
	defender.RecoilUntil = now + 0.22
	if defender.CurrentWorldPos then
		SpawnRingVFX(defender.CurrentWorldPos, color, ringSize)
	end
end

local function ReturnFighterFromArena(fighter)
	if not fighter or not fighter.Player or not fighter.Player.Parent then
		return
	end
	local profile = DataManager.GetProfile(fighter.Player)
	if not profile then
		return
	end
	profile.ArenaBettaId = nil
	if fighter.Betta and fighter.Betta.Id and profile.Bettas[fighter.Betta.Id] then
		profile.CarriedBettaId = fighter.Betta.Id
	end
	DataManager.SyncClient(fighter.Player)
	if OnProfileUpdatedCallback then
		OnProfileUpdatedCallback(fighter.Player, profile)
	end
end

local function FinishMatch(match, winner, loser, reason: string?)
	if match.IsFinished then
		return
	end
	match.IsFinished = true

	if match.P1.Player then
		ActiveMatches[match.P1.Player.UserId] = nil
	end
	if match.P2.Player then
		ActiveMatches[match.P2.Player.UserId] = nil
	end

	local isExhibition = match.IsExhibition
	local isBotMatch = match.IsBotMatch
	local baseWinCoins = isBotMatch and BettaConfig.Constants.BotWinCoins or BettaConfig.Constants.PvPWinCoins
	local winPoints = isBotMatch and BettaConfig.Constants.BotWinPoints or BettaConfig.Constants.PvPWinPoints
	local baseWinExp = isBotMatch and BettaConfig.Constants.BotWinExp or BettaConfig.Constants.PvPWinExp
	local lossExp = isBotMatch and BettaConfig.Constants.BotLossExp or BettaConfig.Constants.PvPLossExp

	local luckyMult = (winner and winner.Betta and winner.Betta.Passive == "LuckyScales") and 1.25 or 1.0
	local winCoins = math.round(baseWinCoins * luckyMult)
	local winExp = math.round(baseWinExp * luckyMult)

	local winnerLeveled = false
	local loserLeveled = false
	local actualWinnerCoins = winCoins
	local streakBonusText = ""

	if not isExhibition then
		if winner.Player and winner.Player.Parent then
			local winProfile = DataManager.GetProfile(winner.Player)
			if winProfile then
				winProfile.Stats = winProfile.Stats or { Wins = 0, Losses = 0, RankPoints = 1000, Streak = 0 }
				winProfile.Stats.Wins += 1
				winProfile.Stats.Streak += 1
				local streakBonus = (winProfile.Stats.Streak >= 2) and (math.min(5, winProfile.Stats.Streak) * 10) or 0
				actualWinnerCoins = winCoins + streakBonus
				if streakBonus > 0 then
					streakBonusText = string.format(" | โบนัสชนะติด %d ตา +%d เหรียญ", winProfile.Stats.Streak, streakBonus)
				end
				winProfile.Coins += actualWinnerCoins
				winProfile.Points += winPoints
				winProfile.Stats.RankPoints += (isBotMatch and 12 or 25)
				BettaManager.IncrementQuest(winProfile, "Win1", 1)

				local winBetta = winProfile.Bettas[winner.Betta.Id]
				if winBetta then
					winnerLeveled = BettaManager.AddExp(winBetta, winExp, winProfile)
				end
			end
		end

		if loser.Player and loser.Player.Parent then
			local loseProfile = DataManager.GetProfile(loser.Player)
			if loseProfile then
				loseProfile.Stats = loseProfile.Stats or { Wins = 0, Losses = 0, RankPoints = 1000, Streak = 0 }
				loseProfile.Stats.Losses += 1
				loseProfile.Stats.Streak = 0
				loseProfile.Stats.RankPoints = math.max(100, (loseProfile.Stats.RankPoints or 1000) - 10)

				local loseBetta = loseProfile.Bettas[loser.Betta.Id]
				if loseBetta then
					loserLeveled = BettaManager.AddExp(loseBetta, lossExp, loseProfile)
				end
			end
		end
	end

	ReturnFighterFromArena(match.P1)
	ReturnFighterFromArena(match.P2)

	local scoreSummary = string.format("สกอร์รวม %d - %d (จาก %d ยก)", match.RedWins or 0, match.BlueWins or 0, match.TotalRounds or 1)
	local finalReason = ((reason and reason ~= "") and (reason .. " | " .. scoreSummary) or scoreSummary) .. streakBonusText

	FireCombatAudience(match, "MatchEnd", function(viewer: Player)
		if isExhibition or (viewer ~= winner.Player and viewer ~= loser.Player) then
			return {
				IsSpectator = true,
				WinnerName = winner.Betta.Name,
				WinnerSide = winner.Side,
				Won = false,
				RewardCoins = 0,
				RewardPoints = 0,
				RewardExp = 0,
				RedWins = match.RedWins,
				BlueWins = match.BlueWins,
				TotalRounds = match.TotalRounds,
				Reason = finalReason,
			}
		end
		local isWin = (viewer == winner.Player)
		return {
			MatchId = match.Id,
			IsBotMatch = isBotMatch,
			IsSpectator = false,
			WinnerName = winner.Betta.Name,
			WinnerSide = winner.Side,
			Won = isWin,
			RewardCoins = isWin and actualWinnerCoins or 0,
			RewardPoints = isWin and winPoints or 0,
			RewardExp = isWin and winExp or lossExp,
			LeveledUp = isWin and winnerLeveled or loserLeveled,
			RedWins = match.RedWins,
			BlueWins = match.BlueWins,
			TotalRounds = match.TotalRounds,
			Reason = finalReason,
		}
	end)

	Stadium.VictorySpin = winner
	SetScoreboard("แชมป์สังเวียน: " .. winner.Betta.Name .. "!", scoreSummary)
	if OnVictoryCelebrationCallback then
		task.spawn(OnVictoryCelebrationCallback, winner, isExhibition)
	end

	if winner.ClientIndex then
		TestClientManager.SetSpeech(winner.ClientIndex, "ฮ่าๆ ชนะยกตัดสินแล้ว!")
	end
	if loser.ClientIndex then
		TestClientManager.SetSpeech(loser.ClientIndex, "โห แพ้เลย ยกหน้าต้องล้างตา!")
	end

	task.delay(2.5, function()
		Stadium.VictorySpin = nil
		if Stadium.ActiveMatch == match then
			Stadium.ActiveMatch = nil
		end
		if match.P1.Model then
			match.P1.Model:Destroy()
		end
		if match.P2.Model then
			match.P2.Model:Destroy()
		end
		if match.P1.ClientIndex then
			TestClientManager.ReturnHome(match.P1.ClientIndex)
		end
		if match.P2.ClientIndex then
			TestClientManager.ReturnHome(match.P2.ClientIndex)
		end
		Stadium.Red = nil
		Stadium.Blue = nil
		Stadium.IsBusy = false
		SetDividerOpen(false)
		ApplyArenaTheme("Standard")
		RefreshStagingScoreboard()
	end)
end

local function ExecuteSkill(match, userState, enemyState, skillKey: string): boolean
	if match.IsFinished or match.InIntermission or match.RoundEnding then
		return false
	end
	local skill = BettaConfig.Skills[skillKey]
	if not skill then
		return false
	end
	if not table.find(userState.Betta.Skills, skillKey) then
		return false
	end

	local now = os.clock()
	if (userState.Cooldowns[skillKey] or 0) > now then
		return false
	end
	if userState.Energy < skill.EnergyCost then
		return false
	end

	userState.Energy -= skill.EnergyCost
	userState.Cooldowns[skillKey] = now + skill.Cooldown

	local payloadBase = {
		SkillKey = skillKey,
		Skill = skill.Name,
		Cooldown = skill.Cooldown,
	}

	if skill.Type == "Damage" then
		local dmg, isCrit = CalculateDamage(userState, enemyState, skill.PowerMultiplier)
		enemyState.CurrentHP = math.max(0, enemyState.CurrentHP - dmg)
		local vfxColor = (skillKey == "TailWhip") and Color3.fromRGB(70, 225, 255) or Color3.fromRGB(255, 115, 55)
		TriggerAttackAnimation(userState, enemyState, vfxColor, (skillKey == "TailWhip") and 4.6 or 3.6)

		if enemyState.CurrentWorldPos then
			SpawnFloatingPopup(
				enemyState.CurrentWorldPos,
				isCrit and string.format("CRIT -%d!", dmg) or string.format("-%d", dmg),
				isCrit and Color3.fromRGB(255, 215, 65) or Color3.fromRGB(255, 95, 95)
			)
		end

		FireCombatAudience(match, "SkillUsed", function(viewer: Player)
			local p = table.clone(payloadBase)
			p.Caster = (viewer == userState.Player) and "You" or ((viewer == enemyState.Player) and "Enemy" or userState.Betta.Name)
			p.Damage = dmg
			p.Crit = isCrit
			return p
		end)
	elseif skill.Type == "Heal" then
		userState.CurrentHP = math.min(userState.MaxHP, userState.CurrentHP + skill.HealAmount)
		if userState.CurrentWorldPos then
			SpawnAuraVFX(userState.CurrentWorldPos, Color3.fromRGB(90, 235, 175))
			SpawnFloatingPopup(userState.CurrentWorldPos, string.format("+%d HP", skill.HealAmount), Color3.fromRGB(95, 245, 165))
		end

		FireCombatAudience(match, "SkillUsed", function(viewer: Player)
			local p = table.clone(payloadBase)
			p.Caster = (viewer == userState.Player) and "You" or ((viewer == enemyState.Player) and "Enemy" or userState.Betta.Name)
			p.Heal = skill.HealAmount
			return p
		end)
	elseif skill.Type == "Buff" then
		userState.BuffMultiplier = skill.BuffATK
		userState.BuffExpiresAt = now + skill.Duration
		if userState.CurrentWorldPos then
			SpawnAuraVFX(userState.CurrentWorldPos, Color3.fromRGB(255, 210, 65))
			SpawnFloatingPopup(userState.CurrentWorldPos, "ATK +25%!", Color3.fromRGB(255, 220, 90))
		end

		FireCombatAudience(match, "SkillUsed", function(viewer: Player)
			local p = table.clone(payloadBase)
			p.Caster = (viewer == userState.Player) and "You" or ((viewer == enemyState.Player) and "Enemy" or userState.Betta.Name)
			p.Buff = true
			return p
		end)
	end

	if enemyState.CurrentHP <= 0 then
		match.RoundEnding = true
	end
	BroadcastStateUpdate(match)
	return true
end

local function RunBotAI(match, botState, enemyState)
	if match.IsFinished or match.InIntermission or match.RoundEnding or not botState.IsBot then
		return
	end
	local now = os.clock()
	for _, skillKey in ipairs(botState.Betta.Skills) do
		local skill = BettaConfig.Skills[skillKey]
		if skill and (botState.Cooldowns[skillKey] or 0) <= now and botState.Energy >= skill.EnergyCost then
			if skill.Type == "Heal" and botState.CurrentHP > botState.MaxHP * 0.75 then
				continue
			end
			ExecuteSkill(match, botState, enemyState, skillKey)
			break
		end
	end
end

local function ResolveRoundWinner(p1, p2): (any, any, string)
	if p1.CurrentHP <= 0 and p2.CurrentHP > 0 then
		return p2, p1, "KO"
	elseif p2.CurrentHP <= 0 and p1.CurrentHP > 0 then
		return p1, p2, "KO"
	end
	local r1 = p1.CurrentHP / math.max(1, p1.MaxHP)
	local r2 = p2.CurrentHP / math.max(1, p2.MaxHP)
	if r1 > r2 then
		return p1, p2, "Decision"
	elseif r2 > r1 then
		return p2, p1, "Decision"
	elseif p1.CurrentHP >= p2.CurrentHP then
		return p1, p2, "Decision"
	else
		return p2, p1, "Decision"
	end
end

local function StartMatchFromStadiumSlots(isBotMatch: boolean, isExhibition: boolean, spectators: { Player }?, rawMatchConfig)
	local redSlot = Stadium.Red
	local blueSlot = Stadium.Blue
	if not redSlot or not blueSlot then
		Stadium.IsBusy = false
		return
	end

	local cfg = SanitizeMatchConfig(rawMatchConfig)
	ApplyArenaTheme(cfg.ArenaTheme)
	Stadium.IsBusy = true
	local p1 = CreateFighterState(redSlot, "Red")
	local p2 = CreateFighterState(blueSlot, "Blue")

	local match = {
		Id = tostring(os.clock()),
		IsBotMatch = isBotMatch,
		IsExhibition = isExhibition,
		IsFinished = false,
		TotalRounds = cfg.TotalRounds,
		RoundSeconds = cfg.RoundSeconds,
		ArenaTheme = cfg.ArenaTheme,
		WinsNeeded = math.ceil(cfg.TotalRounds / 2),
		CurrentRound = 1,
		RedWins = 0,
		BlueWins = 0,
		TimeLeft = cfg.RoundSeconds,
		FightStarted = false,
		InIntermission = false,
		RoundEnding = false,
		P1 = p1,
		P2 = p2,
		Spectators = spectators or {},
	}

	Stadium.ActiveMatch = match
	if p1.Player then
		ActiveMatches[p1.Player.UserId] = match
	end
	if p2.Player then
		ActiveMatches[p2.Player.UserId] = match
	end

	task.spawn(function()
		local countdownSec = BettaConfig.Constants.CountdownSeconds or 5
		for count = countdownSec, 1, -1 do
			if match.IsFinished then
				return
			end
			if (p1.Player and not p1.Player.Parent) or (p2.Player and not p2.Player.Parent) then
				FinishMatch(match, (p1.Player and not p1.Player.Parent) and p2 or p1, (p1.Player and not p1.Player.Parent) and p1 or p2, "ผู้เล่นออกจากเกม")
				return
			end
			SetScoreboard(
				string.format("ปล่อยปลาครบ 2 ทีมแล้ว! (%d ยก x %dวิ): %s VS %s", match.TotalRounds, match.RoundSeconds, p1.Betta.Name, p2.Betta.Name),
				string.format("นับถอยหลังเริ่มต่อสู้ใน %d วินาที...", count)
			)
			FireCombatAudience(match, "Countdown", function()
				return {
					Count = count,
					MaxCount = countdownSec,
					RedName = p1.Betta.Name,
					BlueName = p2.Betta.Name,
					TotalRounds = match.TotalRounds,
					RoundSeconds = match.RoundSeconds,
				}
			end)
			task.wait(1)
		end

		if match.IsFinished then
			return
		end
		match.FightStarted = true

		FireCombatAudience(match, "MatchStart", function(viewer: Player)
			local isP2 = (p2.Player == viewer)
			local you = isP2 and p2 or p1
			local enemy = isP2 and p1 or p2
			return {
				You = SerializeFighter(you),
				Enemy = SerializeFighter(enemy),
				IsBotMatch = isBotMatch,
				IsSpectator = isExhibition or (viewer ~= p1.Player and viewer ~= p2.Player),
				TotalRounds = match.TotalRounds,
				RoundSeconds = match.RoundSeconds,
				WinsNeeded = match.WinsNeeded,
				CurrentRound = 1,
				RedWins = 0,
				BlueWins = 0,
				YouSide = you.Side,
				EnemySide = enemy.Side,
			}
		end)

		local intermissionSeconds = BettaConfig.Constants.IntermissionSeconds or 4

		for roundNum = 1, match.TotalRounds do
			if match.IsFinished then
				break
			end

			match.CurrentRound = roundNum
			match.TimeLeft = match.RoundSeconds
			match.InIntermission = false
			match.RoundEnding = false

			if roundNum > 1 then
				for _, fighter in ipairs({ p1, p2 }) do
					local healAmount = math.max(1, math.round(fighter.MaxHP * 0.35))
					fighter.CurrentHP = math.min(fighter.MaxHP, fighter.CurrentHP + healAmount)
					fighter.Energy = math.min(100, (fighter.StartEnergy or 25) + 5)
					fighter.Cooldowns = {}
					fighter.BuffExpiresAt = 0
					fighter.BuffMultiplier = 1.0
					if fighter.CurrentWorldPos then
						SpawnAuraVFX(fighter.CurrentWorldPos, Color3.fromRGB(85, 225, 165))
					end
				end
			end

			SetDividerOpen(true)
			BroadcastStateUpdate(match)

			while match.TimeLeft > 0 and not match.IsFinished and not match.RoundEnding do
				task.wait(1)
				if match.IsFinished or match.RoundEnding then
					break
				end

				if (p1.Player and not p1.Player.Parent) or (p2.Player and not p2.Player.Parent) then
					FinishMatch(match, (p1.Player and not p1.Player.Parent) and p2 or p1, (p1.Player and not p1.Player.Parent) and p1 or p2, "ผู้เล่นออกจากเกม")
					return
				end

				match.TimeLeft = math.max(0, match.TimeLeft - 1)

				p1.Energy = math.min(100, p1.Energy + math.floor(p1.SPD * 0.8 * (p1.EnMult or 1.0)))
				p2.Energy = math.min(100, p2.Energy + math.floor(p2.SPD * 0.8 * (p2.EnMult or 1.0)))

				local first = (p1.SPD >= p2.SPD) and p1 or p2
				local second = (first == p1) and p2 or p1

				local dmg1, crit1 = CalculateDamage(first, second, 1.0)
				second.CurrentHP = math.max(0, second.CurrentHP - dmg1)
				TriggerAttackAnimation(first, second, Color3.fromRGB(255, 225, 130), 2.8)
				if second.CurrentWorldPos then
					SpawnFloatingPopup(
						second.CurrentWorldPos,
						crit1 and string.format("CRIT -%d!", dmg1) or string.format("-%d", dmg1),
						crit1 and Color3.fromRGB(255, 215, 65) or Color3.fromRGB(255, 255, 255)
					)
				end

				if second.CurrentHP <= 0 then
					match.RoundEnding = true
					BroadcastStateUpdate(match)
					break
				end

				local dmg2, crit2 = CalculateDamage(second, first, 1.0)
				first.CurrentHP = math.max(0, first.CurrentHP - dmg2)
				TriggerAttackAnimation(second, first, Color3.fromRGB(255, 225, 130), 2.8)
				if first.CurrentWorldPos then
					SpawnFloatingPopup(
						first.CurrentWorldPos,
						crit2 and string.format("CRIT -%d!", dmg2) or string.format("-%d", dmg2),
						crit2 and Color3.fromRGB(255, 215, 65) or Color3.fromRGB(255, 255, 255)
					)
				end

				if first.CurrentHP <= 0 then
					match.RoundEnding = true
					BroadcastStateUpdate(match)
					break
				end

				if p1.IsBot then
					RunBotAI(match, p1, p2)
				end
				if not match.IsFinished and not match.RoundEnding and p2.IsBot then
					RunBotAI(match, p2, p1)
				end

				if not match.IsFinished then
					BroadcastStateUpdate(match)
				end
			end

			if match.IsFinished then
				break
			end

			local roundWinner, roundLoser, winType = ResolveRoundWinner(p1, p2)
			if roundWinner.Side == "Red" then
				match.RedWins += 1
			else
				match.BlueWins += 1
			end

			BroadcastStateUpdate(match)

			FireCombatAudience(match, "RoundEnd", function()
				return {
					Round = roundNum,
					TotalRounds = match.TotalRounds,
					WinnerSide = roundWinner.Side,
					WinnerName = roundWinner.Betta.Name,
					WinType = winType,
					RedWins = match.RedWins,
					BlueWins = match.BlueWins,
					WinsNeeded = match.WinsNeeded,
				}
			end)

			if match.RedWins >= match.WinsNeeded or match.BlueWins >= match.WinsNeeded or roundNum >= match.TotalRounds then
				local overallWinner, overallLoser
				if match.RedWins > match.BlueWins then
					overallWinner, overallLoser = p1, p2
				elseif match.BlueWins > match.RedWins then
					overallWinner, overallLoser = p2, p1
				else
					overallWinner, overallLoser = roundWinner, roundLoser
				end
				local reasonText = (winType == "KO") and "ชนะน็อกเอาต์!" or "ชนะคะแนนพลังชีวิต!"
				FinishMatch(match, overallWinner, overallLoser, reasonText)
				break
			end

			-- Intermission between rounds: close center divider & rest briefly
			match.InIntermission = true
			SetDividerOpen(false)
			for sec = intermissionSeconds, 1, -1 do
				if match.IsFinished then
					break
				end
				if (p1.Player and not p1.Player.Parent) or (p2.Player and not p2.Player.Parent) then
					FinishMatch(match, (p1.Player and not p1.Player.Parent) and p2 or p1, (p1.Player and not p1.Player.Parent) and p1 or p2, "ผู้เล่นออกจากเกม")
					return
				end
				SetScoreboard(
					string.format("พักยก! %s ชนะยก %d (%s)", roundWinner.Betta.Name, roundNum, (winType == "KO") and "น็อกเอาต์" or "คะแนน"),
					string.format("ยก %d/%d เริ่มใน %d วินาที (+35%% HP)", roundNum + 1, match.TotalRounds, sec)
				)
				FireCombatAudience(match, "Intermission", function()
					return {
						NextRound = roundNum + 1,
						TotalRounds = match.TotalRounds,
						SecondsLeft = sec,
						RedWins = match.RedWins,
						BlueWins = match.BlueWins,
						LastRoundWinner = roundWinner.Betta.Name,
						LastRoundSide = roundWinner.Side,
						WinType = winType,
					}
				end)
				task.wait(1)
			end
		end
	end)
end

local function PlaceFishInCorner(side: string, slotData)
	if not Stadium.Water or not Stadium.Model then
		return
	end
	local fishModel = BettaModelBuilder.CreateFishModel(slotData.Betta, 2.0, true)
	fishModel.Name = "StadiumFish_" .. side
	local waterCF = Stadium.Water.CFrame
	local xOff = (side == "Red") and -4.3 or 4.3
	local pos = waterCF:PointToWorldSpace(Vector3.new(xOff, 0, 0))
	local look = waterCF:PointToWorldSpace(Vector3.new(0, 0, 0))
	fishModel:PivotTo(CFrame.lookAt(pos, look))
	fishModel.Parent = Stadium.Model
	slotData.Model = fishModel
	if side == "Red" then
		Stadium.Red = slotData
	else
		Stadium.Blue = slotData
	end
	RefreshStagingScoreboard()
end

local function ClearCorner(side: string)
	local slot = (side == "Red") and Stadium.Red or Stadium.Blue
	if slot and slot.Model then
		slot.Model:Destroy()
	end
	if side == "Red" then
		Stadium.Red = nil
	else
		Stadium.Blue = nil
	end
	RefreshStagingScoreboard()
end

local function StartHeartbeatLoop()
	if Stadium.SwimConn then
		Stadium.SwimConn:Disconnect()
	end

	local t = 0
	Stadium.SwimConn = RunService.Heartbeat:Connect(function(dt)
		t += dt
		if not Stadium.Water then
			return
		end
		local waterCF = Stadium.Water.CFrame
		local now = os.clock()

		if Stadium.ActiveMatch and Stadium.ActiveMatch.FightStarted then
			local m = Stadium.ActiveMatch
			for _, f in ipairs({ m.P1, m.P2 }) do
				local other = (f == m.P1) and m.P2 or m.P1
				if f.Model and f.Model.PrimaryPart then
					local swayX = math.sin(t * 2.2 + f.SwimSeed) * 1.1
					local swayY = math.sin(t * 2.8 + f.SwimSeed) * 0.8
					local swayZ = math.cos(t * 1.9 + f.SwimSeed) * 2.2
					local baseWorld = waterCF:PointToWorldSpace(f.HomeOffset + Vector3.new(swayX, swayY, swayZ))

					if Stadium.VictorySpin == f then
						local lapPos = waterCF:PointToWorldSpace(Vector3.new(math.cos(t * 4) * 3.0, math.sin(t * 5) * 0.5, math.sin(t * 4) * 2.2))
						local nextLap = waterCF:PointToWorldSpace(Vector3.new(math.cos((t + 0.08) * 4) * 3.0, math.sin((t + 0.08) * 5) * 0.5, math.sin((t + 0.08) * 4) * 2.2))
						f.Model:PivotTo(CFrame.lookAt(lapPos, nextLap))
						f.CurrentWorldPos = lapPos
					else
						local targetPos = baseWorld
						if f.DashUntil > now and f.DashTargetPos then
							local dashRatio = math.sin(((f.DashUntil - now) / 0.24) * math.pi)
							targetPos = baseWorld:Lerp(f.DashTargetPos, math.clamp(dashRatio * 0.72, 0, 0.75))
						elseif f.RecoilUntil > now then
							local pushDir = (f.Side == "Red") and Vector3.new(-1.0, 0.25, 0) or Vector3.new(1.0, 0.25, 0)
							targetPos = baseWorld + pushDir
						end

						local faceTarget = other.CurrentWorldPos or waterCF.Position
						if (faceTarget - targetPos).Magnitude > 0.1 then
							f.Model:PivotTo(CFrame.lookAt(targetPos, faceTarget))
						end
						f.CurrentWorldPos = targetPos
					end
				end
			end
		else
			for _, side in ipairs({ "Red", "Blue" }) do
				local slot = (side == "Red") and Stadium.Red or Stadium.Blue
				if slot and slot.Model and slot.Model.PrimaryPart then
					local xBase = (side == "Red") and -4.3 or 4.3
					local seed = (side == "Red") and 0 or 1.8
					local pos = waterCF:PointToWorldSpace(Vector3.new(xBase + math.sin(t * 1.4 + seed) * 0.6, math.sin(t * 2.0 + seed) * 0.45, math.cos(t * 1.2 + seed) * 1.4))
					local look = waterCF:PointToWorldSpace(Vector3.new(0, math.sin(t * 2.0 + seed) * 0.3, 0))
					slot.Model:PivotTo(CFrame.lookAt(pos, look))
				end
			end
		end
	end)
end

function CombatManager.Initialize(callbacksOrFn, onArenaPromptLegacy)
	if typeof(callbacksOrFn) == "table" then
		OnProfileUpdatedCallback = callbacksOrFn.OnProfileUpdated
		OnCornerPromptCallback = callbacksOrFn.OnCornerPrompt
		OnVictoryCelebrationCallback = callbacksOrFn.OnVictoryCelebration
	else
		OnProfileUpdatedCallback = callbacksOrFn
		OnCornerPromptCallback = onArenaPromptLegacy
		OnVictoryCelebrationCallback = nil
	end
	BuildStadium()
	StartHeartbeatLoop()
end

function CombatManager.IsInMatch(player: Player): boolean
	return ActiveMatches[player.UserId] ~= nil
end

local function ResolveArenaCandidate(profile)
	if not profile or not profile.Bettas then
		return nil, "ไม่พบข้อมูลปลากัด"
	end
	local candidateId = (profile.CarriedBettaId and profile.Bettas[profile.CarriedBettaId]) and profile.CarriedBettaId or profile.EquippedBettaId
	local betta = candidateId and profile.Bettas[candidateId]
	if not betta then
		return nil, "กรุณาเลือกปลากัดหรือตักปลาใส่โหลก่อนลงสนาม"
	end
	local loc = DataManager.GetBettaLocation(profile, candidateId)
	if loc == "Breeding" then
		return nil, betta.Name .. " อยู่ในตู้เพาะพันธุ์! กรุณาเลือกปลาตัวอื่นในฟาร์ม"
	elseif loc == "Arena" then
		return nil, betta.Name .. " กำลังอยู่ในสนามประลอง"
	end
	return betta, nil
end

local function CommitBettaToArena(player: Player, profile, betta)
	profile.ArenaBettaId = betta.Id
	if profile.CarriedBettaId == betta.Id then
		profile.CarriedBettaId = nil
	end
	DataManager.SyncClient(player)
	if OnProfileUpdatedCallback then
		OnProfileUpdatedCallback(player, profile)
	end
end

local function WithdrawCornerSlot(side: string)
	local slot = (side == "Red") and Stadium.Red or Stadium.Blue
	if slot and slot.Player and slot.Player.Parent then
		local profile = DataManager.GetProfile(slot.Player)
		if profile then
			profile.ArenaBettaId = nil
			if slot.Betta and slot.Betta.Id and profile.Bettas[slot.Betta.Id] then
				profile.CarriedBettaId = slot.Betta.Id
			end
			DataManager.SyncClient(slot.Player)
			if OnProfileUpdatedCallback then
				OnProfileUpdatedCallback(slot.Player, profile)
			end
		end
	end
	ClearCorner(side)
end

local function SummonAiToOppositeCorner(player: Player, chosenSide: string, otherSide: string, betta, matchConfig)
	Stadium.IsBusy = true
	local clientIndex = (otherSide == "Blue") and 1 or 2
	local clientInfo = TestClientManager.GetClientInfo(clientIndex)
	local padPos = (otherSide == "Blue") and BLUE_PAD_POS or RED_PAD_POS
	NotifyPlayer(player, string.format("ปล่อย %s ลงมุม%sแล้ว! %s กำลังเดินมาท้าดวล...", betta.Name, (chosenSide == "Red") and "แดง" or "น้ำเงิน", clientInfo.Name), false)

	TestClientManager.WalkToPosition(clientIndex, padPos, STADIUM_CENTER, "กำลังเดินไปปล่อยปลาลงสนาม!", function()
		if (chosenSide == "Red" and not Stadium.Red) or (chosenSide == "Blue" and not Stadium.Blue) then
			Stadium.IsBusy = false
			TestClientManager.ReturnHome(clientIndex)
			return
		end
		local rivalBetta = TestClientManager.CreateRivalBetta(clientIndex, betta.Level)
		PlaceFishInCorner(otherSide, {
			Type = "Bot",
			ClientIndex = clientIndex,
			OwnerName = clientInfo.Name,
			Betta = rivalBetta,
		})
		TestClientManager.SetSpeech(clientIndex, "ปล่อยปลาครบ 2 ทีมแล้ว ลุยกันเลย!")
		StartMatchFromStadiumSlots(true, false, nil, matchConfig)
	end)
end

function CombatManager.EnterCorner(player: Player, side: string, summonAiIfEmpty: boolean?, matchConfig): (boolean, string?)
	if ActiveMatches[player.UserId] or Stadium.IsBusy then
		return false, "สนามกำลังทำการแข่งขันอยู่ กรุณารอสักครู่"
	end

	local profile = DataManager.GetProfile(player)
	if not profile then
		return false, "ไม่พบข้อมูลผู้เล่น"
	end

	local chosenSide = (side == "Blue") and "Blue" or "Red"
	local otherSide = (chosenSide == "Red") and "Blue" or "Red"

	local currentInChosen = (chosenSide == "Red") and Stadium.Red or Stadium.Blue
	if currentInChosen and currentInChosen.Player == player then
		WithdrawCornerSlot(chosenSide)
		return true, "นำปลากัดกลับขึ้นโหลพกพาแล้ว"
	end
	if currentInChosen then
		return false, "มุมนี้มีนักสู้จองอยู่แล้ว!"
	end

	local currentInOther = (otherSide == "Red") and Stadium.Red or Stadium.Blue
	if currentInOther and currentInOther.Player == player then
		WithdrawCornerSlot(otherSide)
	end

	local betta, errMsg = ResolveArenaCandidate(profile)
	if not betta then
		return false, errMsg
	end

	CommitBettaToArena(player, profile, betta)
	PlaceFishInCorner(chosenSide, {
		Type = "Player",
		Player = player,
		OwnerName = player.DisplayName,
		Betta = betta,
		MatchConfig = matchConfig,
	})

	local otherSlot = (otherSide == "Red") and Stadium.Red or Stadium.Blue
	if otherSlot then
		local hasBot = (otherSlot.Type == "Bot")
		StartMatchFromStadiumSlots(hasBot, false, nil, matchConfig or otherSlot.MatchConfig)
		return true, "ปล่อยปลาครบ 2 ทีมแล้ว! กำลังเริ่มนับถอยหลัง 5 วินาที..."
	end

	if summonAiIfEmpty then
		SummonAiToOppositeCorner(player, chosenSide, otherSide, betta, matchConfig)
		return true
	end

	return true, string.format("ปล่อย %s ลงมุม%sแล้ว! รอทีมตรงข้ามปล่อยปลาเพื่อเริ่มนับถอยหลัง 5 วิ (หรือกด B เรียก AI)", betta.Name, (chosenSide == "Red") and "แดง" or "น้ำเงิน")
end

function CombatManager.StartDuel(player1: Player, player2: Player, matchConfig): (boolean, string?)
	if ActiveMatches[player1.UserId] or ActiveMatches[player2.UserId] or Stadium.IsBusy then
		return false, "สนามกำลังอยู่ในการแข่งขัน"
	end

	local p1Profile = DataManager.GetProfile(player1)
	local p2Profile = DataManager.GetProfile(player2)
	if not p1Profile or not p2Profile then
		return false, "ไม่พบข้อมูลผู้เล่น"
	end

	local betta1, err1 = ResolveArenaCandidate(p1Profile)
	if not betta1 then
		return false, player1.DisplayName .. ": " .. (err1 or "ไม่มีปลากัด")
	end
	local betta2, err2 = ResolveArenaCandidate(p2Profile)
	if not betta2 then
		return false, player2.DisplayName .. ": " .. (err2 or "ไม่มีปลากัด")
	end

	WithdrawCornerSlot("Red")
	WithdrawCornerSlot("Blue")
	CommitBettaToArena(player1, p1Profile, betta1)
	CommitBettaToArena(player2, p2Profile, betta2)

	PlaceFishInCorner("Red", {
		Type = "Player",
		Player = player1,
		OwnerName = player1.DisplayName,
		Betta = betta1,
	})
	PlaceFishInCorner("Blue", {
		Type = "Player",
		Player = player2,
		OwnerName = player2.DisplayName,
		Betta = betta2,
	})
	StartMatchFromStadiumSlots(false, false, nil, matchConfig)
	return true
end

function CombatManager.StartBotDuel(player: Player, matchConfig): (boolean, string?)
	if ActiveMatches[player.UserId] or Stadium.IsBusy then
		return false, "สนามกำลังทำการแข่งขันอยู่ กรุณารอสักครู่"
	end
	if Stadium.Red and Stadium.Red.Player == player and not Stadium.Blue then
		SummonAiToOppositeCorner(player, "Red", "Blue", Stadium.Red.Betta, matchConfig)
		return true, nil
	elseif Stadium.Blue and Stadium.Blue.Player == player and not Stadium.Red then
		SummonAiToOppositeCorner(player, "Blue", "Red", Stadium.Blue.Betta, matchConfig)
		return true, nil
	elseif Stadium.Red and not Stadium.Blue then
		return CombatManager.EnterCorner(player, "Blue", true, matchConfig)
	else
		return CombatManager.EnterCorner(player, "Red", true, matchConfig)
	end
end

function CombatManager.StartExhibitionMatch(requester: Player, matchConfig): (boolean, string?)
	if Stadium.IsBusy or Stadium.Red or Stadium.Blue then
		return false, "สนามกำลังไม่ว่าง กรุณารอจบแมตช์ก่อน"
	end

	Stadium.IsBusy = true
	NotifyPlayer(requester, "กำลังเรียก AI Test Client ทั้ง 2 คนเดินลงสนามเพื่อแสดงการต่อสู้!", false)

	local arrivedCount = 0
	local function onOneArrived(side: string, clientIndex: number)
		local info = TestClientManager.GetClientInfo(clientIndex)
		local rivalBetta = TestClientManager.CreateRivalBetta(clientIndex, 4)
		PlaceFishInCorner(side, {
			Type = "Bot",
			ClientIndex = clientIndex,
			OwnerName = info.Name,
			Betta = rivalBetta,
		})
		TestClientManager.SetSpeech(clientIndex, "พร้อมลุยเต็มที่!")
		arrivedCount += 1
		if arrivedCount == 2 then
			StartMatchFromStadiumSlots(true, true, { requester }, matchConfig)
		end
	end

	TestClientManager.WalkToPosition(2, RED_PAD_POS, STADIUM_CENTER, "เจ๊แดงกำลังเดินไปมุมแดง!", function()
		onOneArrived("Red", 2)
	end)
	TestClientManager.WalkToPosition(1, BLUE_PAD_POS, STADIUM_CENTER, "สมชายกำลังเดินไปมุมน้ำเงิน!", function()
		onOneArrived("Blue", 1)
	end)
	return true
end

function CombatManager.UseSkill(player: Player, skillKey: string)
	local match = ActiveMatches[player.UserId]
	if not match or match.IsFinished or not match.FightStarted then
		return
	end

	local userState = (match.P1.Player == player) and match.P1 or match.P2
	local enemyState = (userState == match.P1) and match.P2 or match.P1
	ExecuteSkill(match, userState, enemyState, skillKey)
end

function CombatManager.WithdrawPlayerFromStaging(player: Player): (boolean, string?)
	if not player or ActiveMatches[player.UserId] or Stadium.IsBusy then
		return false, nil
	end
	if Stadium.Red and Stadium.Red.Player == player then
		WithdrawCornerSlot("Red")
		return true, "เรียกปลากัดกลับจากมุมแดงใส่โหลพกพาแล้ว"
	elseif Stadium.Blue and Stadium.Blue.Player == player then
		WithdrawCornerSlot("Blue")
		return true, "เรียกปลากัดกลับจากมุมน้ำเงินใส่โหลพกพาแล้ว"
	end
	return false, nil
end

function CombatManager.HandlePlayerRemoving(player: Player)
	if Stadium.Red and Stadium.Red.Player == player and not Stadium.ActiveMatch then
		WithdrawCornerSlot("Red")
	end
	if Stadium.Blue and Stadium.Blue.Player == player and not Stadium.ActiveMatch then
		WithdrawCornerSlot("Blue")
	end

	local match = ActiveMatches[player.UserId]
	if not match or match.IsFinished then
		ActiveMatches[player.UserId] = nil
		return
	end

	local loser = (match.P1.Player == player) and match.P1 or match.P2
	local winner = (loser == match.P1) and match.P2 or match.P1
	FinishMatch(match, winner, loser, "คู่แข่งออกจากเกม")
end

return CombatManager
