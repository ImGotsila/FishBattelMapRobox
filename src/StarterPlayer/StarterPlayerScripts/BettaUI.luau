-- StarterPlayerScripts/BettaUI (ModuleScript)
-- Kid-friendly, high-legibility Thai Village UI + 6 Realistic 3D-Fish Minigames:
-- 1) Large, clear Thai labels (12-18px), Thai rarity badges, color-coded care bars, and step-by-step kid helper bar
-- 2) Decluttered right map/currency panel (arena match settings tucked into a neat toggleable drawer)
-- 3) Chunky, colorful tactile Bottom Action Dock
-- 4) Live Skill Energy & Cooldown tracking on Battle HUD
-- 5) All 6 Minigames upgraded with underwater scenery and REAL animated 3D Betta Fish & 3D Paddy Crabs!

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer
local SharedFolder = ReplicatedStorage:WaitForChild("Shared")
local BettaConfig = require(SharedFolder:WaitForChild("BettaConfig"))
local BettaModelBuilder = require(SharedFolder:WaitForChild("BettaModelBuilder"))
local UIAssetMap = require(SharedFolder:WaitForChild("UIAssetMap"))

local BettaUI = {}
local Callbacks = {}
local CurrentProfile = nil
local CurrentTab = "Inventory"
local ShopFilter = "All"
local IsModalOpen = false
local IsDetailOpen = false
local IsWheelOpen = false
local WheelSpinning = false
local LastMenuOpen = false
local InCombat = false
local IsRightPanelCollapsed = false
local IsRulesOpen = false
local IsHelperHidden = false
local IsEmoteOpen = false
local IsGachaOpen = false
local IsMatchResultOpen = false
local SelectedSkillNodeKey = "FeedMaster"
local QuestSubTab = "Quests"
local ActiveEmoteKeyUI = nil
local RedeemPending = false
local LastTypedPromoCode = ""
local PromoFeedbackMsg = ""
local PromoFeedbackColor = nil
local LastCoinsVal = nil
local LastPointsVal = nil

local CurrentMatchConfig = {
	TotalRounds = BettaConfig.Constants.DefaultRounds or 3,
	RoundSeconds = BettaConfig.Constants.DefaultRoundSeconds or 30,
	ArenaTheme = "Standard",
}

local BreedParent1Id = nil
local BreedParent2Id = nil
local GiftSelectedBettaId = nil
local PendingSellBettaId = nil
local HeroViewportSig = nil
local LeaderboardEntries = {}

local CombatYouEnergy = 25
local CombatSkillCooldowns = {}
local CombatIsSpectator = false

local ScreenGui
local HeroCard
local RightPanel
local RightBodyHolder
local RulesDrawer
local BottomDock
local HelperBanner
local HelperLabel
local BattleHUD
local CenterBanner
local ToastFrame
local ToastLabel
local ModalBackdrop
local ModalFrame
local ModalScroll
local ShopFilterBar
local FarmSummaryBar
local MinigameBackdrop
local DetailBackdrop
local WheelBackdrop
local GachaBackdrop
local MatchResultBackdrop
local EmotePopup
local ModalRibbonLabel = nil
local DailyBadgeDot = nil
local DailyTimerLabel = nil
local EmoteSlotStrokes = {}
local GachaSpinAngle = 0
local GachaSunburstRef = nil
local GachaPreviewFish = nil
local SkillUpgradeBusy = false

local HeroRefs = {}
local HeroViewportFish = nil
local HeroViewport = nil
local DetailViewportModel = nil
local CurrencyLabels = {}
local ModalCoinsLbl = nil
local ModalPointsLbl = nil
local RoundChips = {}
local TimeChips = {}
local ThemeChips = {}
local ShopFilterButtons = {}
local DockRefs = {}
local BattleRefs = {}
local SkillButtons = {}
local TabButtons = {}
local WheelSlots = {}
local WheelStatusLbl = nil
local WheelSpinBtn = nil
local ModalViewportModels = {}
local ResponsiveScales = {}
local BreedModalTimerLabel = nil
local BreedModalProgressFill = nil

local MinigameConns = {}
local MinigameModels = {}
local MinigameActive = false

local SHOP_SPECIES_COLORS = {
	Plakat = { R = 235, G = 52, B = 72 },
	Halfmoon = { R = 48, G = 162, B = 248 },
	Crowntail = { R = 64, G = 218, B = 152 },
	DumboEar = { R = 178, G = 124, B = 236 },
	Koi = { R = 248, G = 108, B = 48 },
	Giant = { R = 98, G = 116, B = 238 },
	DoubleTail = { R = 238, G = 88, B = 198 },
	KoiGalaxy = { R = 178, G = 72, B = 248 },
	DragonScale = { R = 255, G = 202, B = 52 },
}

local TAB_TITLES = {
	Inventory = "คลังปลาของฉัน",
	Care = "อาหาร & ยาบำรุง",
	Minigames = "มินิเกมหมู่บ้าน",
	Breeding = "เพาะพันธุ์ปลากัด",
	ShopGacha = "ร้านค้า & กาชา",
	SkillTree = "ผังพรสวรรค์สกิล",
	Farm = "อัปเกรดฟาร์ม",
	QuestsTrade = "ภารกิจ & อันดับ",
	DailyRewards = "รางวัลเช็กชื่อ 7 วัน",
	FishIndex = "สมุดสายพันธุ์ปลากัด",
	SettingsCodes = "ตั้งค่า & แลกโค้ด",
}

local GLASS_BG = Color3.fromRGB(14, 22, 38)
local GLASS_CARD = Color3.fromRGB(24, 38, 64)
local GLASS_SOFT = Color3.fromRGB(36, 54, 88)
local BORDER_SOFT = Color3.fromRGB(88, 122, 176)
local TEXT_PRIMARY = Color3.fromRGB(246, 250, 255)
local TEXT_MUTED = Color3.fromRGB(184, 206, 238)
local GOLD_ACCENT = Color3.fromRGB(252, 204, 72)

function BettaUI.IsAnyMenuOpen(): boolean
	return IsModalOpen or MinigameActive or IsDetailOpen or IsWheelOpen or IsGachaOpen or IsMatchResultOpen
end

local function SyncMenuMouseState()
	local open = BettaUI.IsAnyMenuOpen()
	if open then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
	end
	if open ~= LastMenuOpen then
		LastMenuOpen = open
		if Callbacks.OnMenuStateChanged then
			Callbacks.OnMenuStateChanged(open)
		end
	end
end

local function GetRarityColor(rarityKey: string?): (Color3, string)
	local key = rarityKey or "Common"
	local info = BettaConfig.Rarities and BettaConfig.Rarities[key]
	if info and info.ColorRGB then
		return Color3.fromRGB(info.ColorRGB[1], info.ColorRGB[2], info.ColorRGB[3]), (info.ThaiName or info.Name or key)
	end
	return Color3.fromRGB(175, 185, 200), "ธรรมดา"
end

local function GetLocationClient(profile, bettaId: string?): string
	if not profile or not bettaId then
		return "Tank"
	end
	if profile.ArenaBettaId == bettaId then
		return "Arena"
	end
	local b = profile.Breeding
	if b and (b.Status == "Breeding" or b.Status == "Ready") and (b.Parent1Id == bettaId or b.Parent2Id == bettaId) then
		return "Breeding"
	end
	if profile.CarriedBettaId == bettaId then
		return "Jar"
	end
	return "Tank"
end

local function GetLocationDisplay(loc: string): (string, Color3)
	if loc == "Jar" then
		return "ถือในโหล", Color3.fromRGB(248, 188, 62)
	elseif loc == "Breeding" then
		return "กำลังผสมพันธุ์", Color3.fromRGB(242, 122, 172)
	elseif loc == "Arena" then
		return "ในสนามแข่ง", Color3.fromRGB(238, 78, 88)
	end
	return "อยู่ในฟาร์ม", Color3.fromRGB(64, 204, 132)
end

local function AddCorner(inst: Instance, radius: number)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius)
	c.Parent = inst
	return c
end

local function AddStroke(inst: Instance, color: Color3, thickness: number?, trans: number?)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thickness or 1.4
	s.Transparency = trans or 0.18
	s.Parent = inst
	return s
end

local function AddGradient(inst: Instance, cTop: Color3, cBottom: Color3, rot: number?)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(cTop, cBottom)
	g.Rotation = rot or 90
	g.Parent = inst
	return g
end

local function BindHoverTween(btn: GuiButton, baseColor: Color3, hoverColor: Color3)
	btn.MouseEnter:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundColor3 = hoverColor }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { BackgroundColor3 = baseColor }):Play()
	end)
end

local function CreateLabel(parent: Instance, size: UDim2, pos: UDim2, text: string, textSize: number, color: Color3?, bold: boolean?, alignX)
	local lbl = Instance.new("TextLabel")
	lbl.Size = size
	lbl.Position = pos
	lbl.BackgroundTransparency = 1
	lbl.Font = bold and Enum.Font.GothamBold or Enum.Font.GothamMedium
	lbl.TextSize = textSize
	lbl.TextColor3 = color or TEXT_PRIMARY
	lbl.Text = text
	lbl.TextXAlignment = alignX or Enum.TextXAlignment.Left
	lbl.TextYAlignment = Enum.TextYAlignment.Center
	lbl.TextTruncate = Enum.TextTruncate.AtEnd
	lbl.Parent = parent
	return lbl
end

local function CreateButton(parent: Instance, size: UDim2, pos: UDim2, text: string, bgColor: Color3, textColor: Color3?, textSize: number?, radius: number?)
	local btn = Instance.new("TextButton")
	btn.Size = size
	btn.Position = pos
	btn.BackgroundColor3 = bgColor
	btn.AutoButtonColor = false
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = textSize or 13
	btn.TextColor3 = textColor or Color3.fromRGB(255, 255, 255)
	btn.Text = text
	btn.BorderSizePixel = 0
	btn.ClipsDescendants = true
	btn.Parent = parent
	AddCorner(btn, radius or 10)

	-- Cartoony Simulator glossy top highlight strip
	local gloss = Instance.new("Frame")
	gloss.Name = "CartoonyGloss"
	gloss.Size = UDim2.new(1, 0, 0.42, 0)
	gloss.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	gloss.BackgroundTransparency = 0.88
	gloss.BorderSizePixel = 0
	gloss.Active = false
	gloss.Parent = btn
	AddCorner(gloss, radius or 10)

	local h, s, v = bgColor:ToHSV()
	BindHoverTween(btn, bgColor, Color3.fromHSV(h, math.max(0, s * 0.88), math.min(1, v * 1.15)))
	return btn
end

-- Premium Health Bar style multi-layer bar (with delayed damage-trail layer + glossy highlight!)
local function CreateBar(parent: Instance, size: UDim2, pos: UDim2, fillColor: Color3, labelText: string?, fontSize: number?)
	local bg = Instance.new("Frame")
	bg.Size = size
	bg.Position = pos
	bg.BackgroundColor3 = Color3.fromRGB(12, 18, 34)
	bg.BorderSizePixel = 0
	bg.ClipsDescendants = true
	bg.Parent = parent
	AddCorner(bg, 8)
	AddStroke(bg, Color3.fromRGB(64, 92, 138), 1.2, 0.35)

	local trailFill = Instance.new("Frame")
	trailFill.Name = "DamageTrail"
	trailFill.Size = UDim2.fromScale(1, 1)
	trailFill.BackgroundColor3 = Color3.fromRGB(255, 232, 168)
	trailFill.BackgroundTransparency = 0.30
	trailFill.BorderSizePixel = 0
	trailFill.ZIndex = 2
	trailFill.Parent = bg
	AddCorner(trailFill, 8)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = fillColor
	fill.BorderSizePixel = 0
	fill.ZIndex = 3
	fill.Parent = bg
	AddCorner(fill, 8)

	local shine = Instance.new("Frame")
	shine.Name = "PremiumShine"
	shine.Size = UDim2.new(1, 0, 0.44, 0)
	shine.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	shine.BackgroundTransparency = 0.78
	shine.BorderSizePixel = 0
	shine.ZIndex = 4
	shine.Parent = fill
	AddCorner(shine, 8)

	local textLbl = nil
	if labelText then
		textLbl = CreateLabel(bg, UDim2.new(1, -8, 1, 0), UDim2.fromOffset(4, 0), labelText, fontSize or 12, Color3.fromRGB(255, 255, 255), true, Enum.TextXAlignment.Center)
		textLbl.TextStrokeTransparency = 0.38
		textLbl.ZIndex = 5
	end
	return bg, fill, textLbl, trailFill
end

-- =====================================================================
-- 50-ASSET GRAPHIC HELPERS (Page 3 & Page 9 Official Layering Specs)
-- =====================================================================

local function CreateAssetImage(parent: Instance, size: UDim2, pos: UDim2, assetKey: string, scaleType: Enum.ScaleType?, zIndex: number?)
	local img = Instance.new("ImageLabel")
	img.Name = assetKey
	img.Size = size
	img.Position = pos
	img.BackgroundTransparency = 1
	img.BorderSizePixel = 0
	img.ScaleType = scaleType or Enum.ScaleType.Fit
	if zIndex then
		img.ZIndex = zIndex
	end
	img.Parent = parent
	UIAssetMap.ApplyImage(img, assetKey)
	return img
end

local function CreateAssetButton(parent: Instance, size: UDim2, pos: UDim2, text: string, assetKey: string, textColor: Color3?, textSize: number?, zIndex: number?, useSlice: boolean?)
	local btn = Instance.new("ImageButton")
	btn.Name = "AssetBtn_" .. assetKey
	btn.Size = size
	btn.Position = pos
	btn.BackgroundTransparency = 1
	btn.BorderSizePixel = 0
	btn.AutoButtonColor = false
	btn.ClipsDescendants = true
	btn.ScaleType = useSlice and Enum.ScaleType.Slice or Enum.ScaleType.Stretch
	if useSlice then
		btn.SliceCenter = Rect.new(16, 16, 496, 240)
	end
	if zIndex then
		btn.ZIndex = zIndex
	end
	btn.Parent = parent
	UIAssetMap.ApplyImage(btn, assetKey)

	local lbl = CreateLabel(btn, UDim2.new(1, -12, 0.86, 0), UDim2.fromOffset(6, 1), text, textSize or 13, textColor or Color3.fromRGB(255, 255, 255), true, Enum.TextXAlignment.Center)
	lbl.TextStrokeTransparency = 0.32
	if zIndex then
		lbl.ZIndex = zIndex + 1
	end

	btn.MouseEnter:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { ImageColor3 = Color3.fromRGB(255, 255, 255) }):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.14, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { ImageColor3 = Color3.fromRGB(242, 245, 252) }):Play()
	end)
	btn.ImageColor3 = Color3.fromRGB(242, 245, 252)
	return btn, lbl
end

-- Page 9 Exact 1024x256 (4:1) Metallic Meter:
-- Back-to-Front: Dark Track (x216,y80,750x104) -> Fill (Anchor 0,0) -> healthbar_frame -> Heart/Bolt (x129,y130,156x156) -> TextLabel (x591,y132)
local function CreateMetallicMeter(parent: Instance, size: UDim2, pos: UDim2, isEnergy: boolean, fillColor: Color3, labelText: string?, fontSize: number?)
	local holder = Instance.new("Frame")
	holder.Name = isEnergy and "MetallicENMeter" or "MetallicHPMeter"
	holder.Size = size
	holder.Position = pos
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.Parent = parent

	local track = Instance.new("Frame")
	track.Name = "DarkTrack"
	track.Position = UDim2.fromScale(216 / 1024, 80 / 256)
	track.Size = UDim2.fromScale(750 / 1024, 104 / 256)
	track.BackgroundColor3 = Color3.fromRGB(16, 22, 38)
	track.BorderSizePixel = 0
	track.ClipsDescendants = true
	track.ZIndex = 2
	track.Parent = holder
	AddCorner(track, 6)

	local trailFill = Instance.new("Frame")
	trailFill.Name = "DamageTrail"
	trailFill.AnchorPoint = Vector2.new(0, 0)
	trailFill.Position = UDim2.fromScale(0, 0)
	trailFill.Size = UDim2.fromScale(1, 1)
	trailFill.BackgroundColor3 = Color3.fromRGB(255, 232, 168)
	trailFill.BackgroundTransparency = 0.30
	trailFill.BorderSizePixel = 0
	trailFill.ZIndex = 3
	trailFill.Parent = track

	local fill = Instance.new("Frame")
	fill.Name = "ColorFill"
	fill.AnchorPoint = Vector2.new(0, 0)
	fill.Position = UDim2.fromScale(0, 0)
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = fillColor
	fill.BorderSizePixel = 0
	fill.ZIndex = 4
	fill.Parent = track

	local topShine = Instance.new("Frame")
	topShine.Size = UDim2.fromScale(1, 0.42)
	topShine.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	topShine.BackgroundTransparency = 0.80
	topShine.BorderSizePixel = 0
	topShine.ZIndex = 5
	topShine.Parent = fill

	local metalFrame = CreateAssetImage(holder, UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), "healthbar_frame", Enum.ScaleType.Stretch, 6)
	metalFrame.Name = "MetalFrame"

	local socketIcon = CreateAssetImage(
		holder,
		UDim2.fromScale(156 / 1024, 156 / 256),
		UDim2.fromScale(129 / 1024, 130 / 256),
		isEnergy and "icon_energy_bolt" or "icon_heart_3d",
		Enum.ScaleType.Fit,
		7
	)
	socketIcon.AnchorPoint = Vector2.new(0.5, 0.5)

	local textLbl = nil
	if labelText then
		textLbl = CreateLabel(holder, UDim2.fromScale(0.70, 0.44), UDim2.fromScale(591 / 1024, 132 / 256), labelText, fontSize or 12, Color3.fromRGB(255, 255, 255), true, Enum.TextXAlignment.Center)
		textLbl.AnchorPoint = Vector2.new(0.5, 0.5)
		textLbl.TextStrokeTransparency = 0.25
		textLbl.ZIndex = 8
	end

	return holder, fill, textLbl, trailFill
end

local function AddModalBlocker(parent: Instance, onOutsideClick)
	local blocker = Instance.new("TextButton")
	blocker.Name = "ModalClickBlocker"
	blocker.Size = UDim2.fromScale(1, 1)
	blocker.BackgroundTransparency = 1
	blocker.Text = ""
	blocker.AutoButtonColor = false
	blocker.Modal = true
	blocker.Active = true
	blocker.Selectable = false
	blocker.ZIndex = 1
	blocker.Parent = parent
	if onOutsideClick then
		blocker.MouseButton1Click:Connect(onOutsideClick)
	end
	return blocker
end

local function AttachResponsiveScale(inst: Instance)
	local sc = Instance.new("UIScale")
	sc.Name = "ResponsiveScale"
	sc.Scale = 1
	sc.Parent = inst
	table.insert(ResponsiveScales, sc)
	return sc
end

local function UpdateResponsiveScales()
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	local vp = cam.ViewportSize
	if vp.X <= 0 or vp.Y <= 0 then
		return
	end
	local s = math.clamp(math.min(vp.X / 1200, vp.Y / 680), 0.72, 1.0)
	for _, sc in ipairs(ResponsiveScales) do
		if sc and sc.Parent then
			sc.Scale = s
		end
	end
end

local function ClearModalViewportCache()
	for _, model in ipairs(ModalViewportModels) do
		if model and model.Parent then
			model:Destroy()
		end
	end
	table.clear(ModalViewportModels)
end

local function PopulateViewport(vp: ViewportFrame, bettaData, scale: number, yawDeg: number?, trackForCleanup: boolean?, customCamCF: CFrame?)
	for _, ch in ipairs(vp:GetChildren()) do
		if ch:IsA("Model") or ch:IsA("Camera") then
			ch:Destroy()
		end
	end

	local cam = Instance.new("Camera")
	cam.FieldOfView = 38
	cam.CFrame = customCamCF or CFrame.lookAt(Vector3.new(2.8, 0.7, 2.2), Vector3.new(0, 0, 0.15))
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Ambient = Color3.fromRGB(185, 205, 230)
	vp.LightColor = Color3.fromRGB(255, 248, 232)
	vp.LightDirection = Vector3.new(-1, -1.2, -0.8)

	local fish = BettaModelBuilder.CreateFishModel(bettaData, scale or 0.95, true)
	fish:PivotTo(CFrame.Angles(0, math.rad(yawDeg or 120), 0))
	fish.Parent = vp
	if trackForCleanup then
		table.insert(ModalViewportModels, fish)
	end
	return fish
end

local function PopulateItemViewport(vp: ViewportFrame, itemKey: string, trackForCleanup: boolean?)
	for _, ch in ipairs(vp:GetChildren()) do
		if ch:IsA("Model") or ch:IsA("Camera") then
			ch:Destroy()
		end
	end

	local cam = Instance.new("Camera")
	cam.FieldOfView = 36
	cam.CFrame = CFrame.lookAt(Vector3.new(2.35, 1.35, 2.35), Vector3.new(0, -0.05, 0))
	cam.Parent = vp
	vp.CurrentCamera = cam
	vp.Ambient = Color3.fromRGB(190, 210, 235)
	vp.LightColor = Color3.fromRGB(255, 248, 232)

	local itemModel = BettaModelBuilder.CreateItemModel(itemKey)
	itemModel:PivotTo(CFrame.Angles(0, math.rad(15), 0))
	itemModel.Parent = vp
	if trackForCleanup then
		table.insert(ModalViewportModels, itemModel)
	end
	return itemModel
end

local function CleanupProductDetailVisuals()
	IsDetailOpen = false
	DetailViewportModel = nil
	if DetailBackdrop then
		DetailBackdrop:ClearAllChildren()
		DetailBackdrop.Visible = false
	end
end

local function CloseProductDetail()
	CleanupProductDetailVisuals()
	SyncMenuMouseState()
end

local function OpenProductDetail(spec)
	if not DetailBackdrop then
		return
	end
	CleanupProductDetailVisuals()
	IsDetailOpen = true
	DetailBackdrop.Visible = true
	AddModalBlocker(DetailBackdrop, CloseProductDetail)

	local box = Instance.new("Frame")
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.5)
	box.Size = UDim2.fromOffset(550, 384)
	box.BackgroundColor3 = GLASS_BG
	box.BackgroundTransparency = 0.03
	box.BorderSizePixel = 0
	box.Active = true
	box.ZIndex = 2
	box.Parent = DetailBackdrop
	AttachResponsiveScale(box)
	UpdateResponsiveScales()
	AddCorner(box, 18)
	AddStroke(box, spec.AccentColor or GOLD_ACCENT, 1.8, 0.12)
	AddGradient(box, Color3.fromRGB(24, 38, 66), Color3.fromRGB(12, 18, 32), 90)

	local closeBtn = CreateButton(box, UDim2.fromOffset(36, 32), UDim2.new(1, -48, 0, 12), "X", Color3.fromRGB(206, 58, 70), nil, 15, 9)
	closeBtn.MouseButton1Click:Connect(CloseProductDetail)

	local vpFrame = Instance.new("Frame")
	vpFrame.Position = UDim2.fromOffset(18, 18)
	vpFrame.Size = UDim2.fromOffset(192, 192)
	vpFrame.BackgroundColor3 = Color3.fromRGB(12, 22, 42)
	vpFrame.BorderSizePixel = 0
	vpFrame.Parent = box
	AddCorner(vpFrame, 14)
	AddStroke(vpFrame, spec.AccentColor or BORDER_SOFT, 1.4, 0.25)

	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundTransparency = 1
	vp.Parent = vpFrame
	if spec.FishData then
		DetailViewportModel = PopulateViewport(vp, spec.FishData, 1.05, 115, false)
	else
		DetailViewportModel = PopulateItemViewport(vp, spec.ItemKey or "Pellet", false)
	end

	local catBadge = CreateLabel(box, UDim2.fromOffset(124, 22), UDim2.fromOffset(224, 18), spec.CategoryText or "สินค้า", 11, Color3.fromRGB(16, 20, 28), true, Enum.TextXAlignment.Center)
	catBadge.BackgroundTransparency = 0
	catBadge.BackgroundColor3 = spec.AccentColor or GOLD_ACCENT
	AddCorner(catBadge, 7)

	if spec.StockText then
		local stLbl = CreateLabel(box, UDim2.fromOffset(145, 22), UDim2.fromOffset(354, 18), spec.StockText, 12, Color3.fromRGB(145, 240, 188), true)
		stLbl.TextXAlignment = Enum.TextXAlignment.Left
	end

	CreateLabel(box, UDim2.fromOffset(304, 28), UDim2.fromOffset(224, 46), spec.Title or "", 17, TEXT_PRIMARY, true)

	local descLbl = Instance.new("TextLabel")
	descLbl.Size = UDim2.fromOffset(304, 58)
	descLbl.Position = UDim2.fromOffset(224, 76)
	descLbl.BackgroundTransparency = 1
	descLbl.Font = Enum.Font.GothamMedium
	descLbl.TextSize = 13
	descLbl.TextColor3 = TEXT_MUTED
	descLbl.TextWrapped = true
	descLbl.TextXAlignment = Enum.TextXAlignment.Left
	descLbl.TextYAlignment = Enum.TextYAlignment.Top
	descLbl.Text = spec.Description or ""
	descLbl.Parent = box

	local detailChip = CreateLabel(box, UDim2.fromOffset(304, 38), UDim2.fromOffset(224, 138), spec.StatsText or "", 12, Color3.fromRGB(165, 228, 255), true)
	detailChip.TextWrapped = true

	CreateLabel(box, UDim2.fromOffset(304, 28), UDim2.fromOffset(224, 182), spec.PriceText or "", 17, GOLD_ACCENT, true)

	local actionArea = Instance.new("Frame")
	actionArea.Position = UDim2.fromOffset(18, 228)
	actionArea.Size = UDim2.new(1, -36, 0, 138)
	actionArea.BackgroundColor3 = GLASS_CARD
	actionArea.BorderSizePixel = 0
	actionArea.Parent = box
	AddCorner(actionArea, 14)
	AddStroke(actionArea, BORDER_SOFT, 1.2, 0.25)

	if spec.Kind == "FoodItem" then
		CreateLabel(actionArea, UDim2.new(1, -24, 0, 24), UDim2.fromOffset(14, 12), "เลือกจำนวนที่ต้องการซื้อเข้ากระเป๋า:", 13, TEXT_PRIMARY, true)
		local p = spec.UnitPrice or 10
		local b1 = CreateButton(actionArea, UDim2.fromOffset(154, 58), UDim2.fromOffset(14, 50), string.format("ซื้อ 1 ชิ้น\n(%d เหรียญ)", p), Color3.fromRGB(48, 168, 102), nil, 13, 11)
		local b5 = CreateButton(actionArea, UDim2.fromOffset(154, 58), UDim2.fromOffset(180, 50), string.format("ซื้อ 5 ชิ้น\n(%d เหรียญ)", p * 5), Color3.fromRGB(46, 142, 206), nil, 13, 11)
		local b10 = CreateButton(actionArea, UDim2.fromOffset(154, 58), UDim2.fromOffset(346, 50), string.format("ซื้อ 10 ชิ้น\n(%d เหรียญ)", p * 10), Color3.fromRGB(232, 148, 42), Color3.fromRGB(18, 20, 28), 13, 11)
		b1.MouseButton1Click:Connect(function()
			if Callbacks.OnBuyItem then Callbacks.OnBuyItem(spec.ItemKey, 1) end
			CloseProductDetail()
		end)
		b5.MouseButton1Click:Connect(function()
			if Callbacks.OnBuyItem then Callbacks.OnBuyItem(spec.ItemKey, 5) end
			CloseProductDetail()
		end)
		b10.MouseButton1Click:Connect(function()
			if Callbacks.OnBuyItem then Callbacks.OnBuyItem(spec.ItemKey, 10) end
			CloseProductDetail()
		end)
	elseif spec.Kind == "Fish" then
		CreateLabel(actionArea, UDim2.new(1, -24, 0, 22), UDim2.fromOffset(14, 10), "ตั้งชื่อเล่นให้ปลากัดของคุณ (เว้นว่างได้):", 12, TEXT_MUTED, true)
		local nameInput = Instance.new("TextBox")
		nameInput.Position = UDim2.fromOffset(14, 36)
		nameInput.Size = UDim2.new(1, -28, 0, 34)
		nameInput.BackgroundColor3 = GLASS_BG
		nameInput.TextColor3 = TEXT_PRIMARY
		nameInput.PlaceholderColor3 = TEXT_MUTED
		nameInput.PlaceholderText = "เช่น เจ้าทองคำ, เจ้าน้ำฟ้า..."
		nameInput.Text = ""
		nameInput.Font = Enum.Font.GothamMedium
		nameInput.TextSize = 13
		nameInput.Parent = actionArea
		AddCorner(nameInput, 9)
		AddStroke(nameInput, BORDER_SOFT, 1, 0.3)

		local buyFishBtn = CreateButton(actionArea, UDim2.new(1, -28, 0, 46), UDim2.fromOffset(14, 80), string.format("รับเลี้ยงปลากัดตัวนี้ (%d เหรียญ)", spec.UnitPrice or 100), Color3.fromRGB(234, 154, 42), Color3.fromRGB(18, 20, 26), 14, 11)
		buyFishBtn.MouseButton1Click:Connect(function()
			if Callbacks.OnBuy then Callbacks.OnBuy(spec.SpeciesKey, nameInput.Text) end
			CloseProductDetail()
		end)
	elseif spec.Kind == "Gacha" then
		CreateLabel(actionArea, UDim2.new(1, -24, 0, 24), UDim2.fromOffset(14, 12), "ลุ้นปลากัดหายากสูงสุดระดับ เทพเจ้า (Mythic)!", 13, Color3.fromRGB(205, 224, 255), true)
		local pCost = BettaConfig.Constants.GachaCostPoints or 100
		local cCost = BettaConfig.Constants.GachaCostCoins or 300
		local bPts = CreateButton(actionArea, UDim2.fromOffset(236, 56), UDim2.fromOffset(14, 52), string.format("สุ่มด้วย %d แต้ม", pCost), Color3.fromRGB(146, 76, 238), nil, 14, 11)
		local bCoins = CreateButton(actionArea, UDim2.fromOffset(236, 56), UDim2.fromOffset(264, 52), string.format("สุ่มด้วย %d เหรียญ", cCost), Color3.fromRGB(234, 154, 42), Color3.fromRGB(18, 20, 26), 14, 11)
		bPts.MouseButton1Click:Connect(function()
			if Callbacks.OnRollGacha then Callbacks.OnRollGacha("Points") end
			CloseProductDetail()
		end)
		bCoins.MouseButton1Click:Connect(function()
			if Callbacks.OnRollGacha then Callbacks.OnRollGacha("Coins") end
			CloseProductDetail()
		end)
	elseif spec.Kind == "FarmUpgrade" then
		CreateLabel(actionArea, UDim2.new(1, -24, 0, 24), UDim2.fromOffset(14, 14), spec.Owned and "ติดตั้งในฟาร์มส่วนตัวของคุณเรียบร้อยแล้ว!" or "พร้อมอัปเกรดฟาร์มส่วนตัวของคุณทันที:", 13, TEXT_PRIMARY, true)
		local btn = CreateButton(actionArea, UDim2.new(1, -28, 0, 52), UDim2.fromOffset(14, 56), spec.Owned and "ติดตั้งแล้ว" or spec.BuyBtnText, spec.Owned and Color3.fromRGB(48, 158, 96) or Color3.fromRGB(58, 132, 238), nil, 14, 11)
		btn.MouseButton1Click:Connect(function()
			if not spec.Owned and Callbacks.OnBuyFarmUpgrade then
				Callbacks.OnBuyFarmUpgrade(spec.UpgradeKey)
			end
			CloseProductDetail()
		end)
	elseif spec.Kind == "Trail" then
		CreateLabel(actionArea, UDim2.new(1, -24, 0, 24), UDim2.fromOffset(14, 14), spec.Owned and "คุณเป็นเจ้าของเส้นแสงนี้แล้ว กดสวมใส่หรือถอดได้ตลอดเวลา!" or "ปลดล็อกเส้นแสงออร่าวิ่งไวติดตัวละครถาวร:", 13, TEXT_PRIMARY, true)
		local btn = CreateButton(actionArea, UDim2.new(1, -28, 0, 52), UDim2.fromOffset(14, 56), spec.BuyBtnText, spec.Equipped and Color3.fromRGB(196, 68, 78) or Color3.fromRGB(138, 72, 238), nil, 14, 11)
		btn.MouseButton1Click:Connect(function()
			if Callbacks.OnEquipTrail then
				Callbacks.OnEquipTrail(spec.TrailKey)
			end
			CloseProductDetail()
		end)
	end
	SyncMenuMouseState()
end

local function CleanupWheelVisuals()
	IsWheelOpen = false
	WheelSpinning = false
	WheelStatusLbl = nil
	WheelSpinBtn = nil
	table.clear(WheelSlots)
	if WheelBackdrop then
		WheelBackdrop:ClearAllChildren()
		WheelBackdrop.Visible = false
	end
end

local function CloseLuckyWheel(forceClose: boolean?): boolean
	if WheelSpinning and not forceClose then
		return false
	end
	CleanupWheelVisuals()
	SyncMenuMouseState()
	return true
end

function BettaUI.OpenLuckyWheel()
	if not ScreenGui or not WheelBackdrop then
		return
	end
	CleanupWheelVisuals()
	IsWheelOpen = true
	WheelBackdrop.Visible = true
	AddModalBlocker(WheelBackdrop, function()
		if not WheelSpinning then
			CloseLuckyWheel()
		end
	end)

	local box = Instance.new("Frame")
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.5)
	box.Size = UDim2.fromOffset(630, 476)
	box.BackgroundColor3 = GLASS_BG
	box.BackgroundTransparency = 0.03
	box.BorderSizePixel = 0
	box.Active = true
	box.ZIndex = 2
	box.Parent = WheelBackdrop
	AttachResponsiveScale(box)
	UpdateResponsiveScales()
	AddCorner(box, 18)
	AddStroke(box, GOLD_ACCENT, 2.0, 0.1)
	AddGradient(box, Color3.fromRGB(26, 38, 68), Color3.fromRGB(12, 16, 28), 90)

	CreateLabel(box, UDim2.fromOffset(420, 28), UDim2.fromOffset(20, 14), "วงล้อนำโชคงานวัดหมู่บ้านปลากัด", 19, GOLD_ACCENT, true)
	CreateLabel(box, UDim2.fromOffset(480, 18), UDim2.fromOffset(20, 42), "หมุนฟรีทุก 20 วินาที (หรือ 100 เหรียญ) — ลุ้นแจ็คพอต +3,000 เหรียญ!", 12, TEXT_MUTED, false)
	local closeBtn = CreateButton(box, UDim2.fromOffset(36, 32), UDim2.new(1, -48, 0, 14), "X", Color3.fromRGB(206, 58, 70), nil, 15, 9)
	closeBtn.MouseButton1Click:Connect(function()
		CloseLuckyWheel()
	end)

	local ringFrame = Instance.new("Frame")
	ringFrame.Position = UDim2.fromOffset(20, 72)
	ringFrame.Size = UDim2.fromOffset(590, 342)
	ringFrame.BackgroundTransparency = 1
	ringFrame.Parent = box

	local gridCoords = {
		{ 1, 1 }, { 2, 1 }, { 3, 1 },
		{ 3, 2 },
		{ 3, 3 }, { 2, 3 }, { 1, 3 },
		{ 1, 2 },
	}
	local wheelIconKeys = { "GoldenPellet", "GachaEgg", "GoldenPellet", "PreMatchFormula", "VitaminDrop", "CritElixir", "SkillScroll", "GachaEgg" }
	local prizes = BettaConfig.LuckyWheelPrizes or {}
	for idx = 1, 8 do
		local prize = prizes[idx] or { ShortLabel = "รางวัล #" .. idx, ColorRGB = { 70, 130, 220 } }
		local gc = gridCoords[idx]
		local x = (gc[1] - 1) * 200
		local y = (gc[2] - 1) * 116
		local rgb = prize.ColorRGB or { 70, 130, 220 }
		local col = Color3.fromRGB(rgb[1], rgb[2], rgb[3])

		local tile = Instance.new("Frame")
		tile.Position = UDim2.fromOffset(x, y)
		tile.Size = UDim2.fromOffset(190, 106)
		tile.BackgroundColor3 = GLASS_CARD
		tile.BorderSizePixel = 0
		tile.Parent = ringFrame
		AddCorner(tile, 14)
		local st = AddStroke(tile, col, 1.8, 0.2)
		AddGradient(tile, Color3.fromRGB(30, 44, 74), Color3.fromRGB(16, 24, 40), 90)

		local vp = Instance.new("ViewportFrame")
		vp.Size = UDim2.fromOffset(64, 64)
		vp.Position = UDim2.fromOffset(8, 28)
		vp.BackgroundColor3 = Color3.fromRGB(10, 18, 34)
		vp.BorderSizePixel = 0
		vp.Parent = tile
		AddCorner(vp, 10)
		if idx == 8 then
			PopulateViewport(vp, { Name = "JackpotBetta", Species = "KoiGalaxy", Color = { R = 255, G = 205, B = 60 } }, 0.9, 118, false)
		else
			PopulateItemViewport(vp, prize.ItemKey or wheelIconKeys[idx] or "GoldenPellet", false)
		end

		local tag = CreateLabel(tile, UDim2.fromOffset(64, 18), UDim2.fromOffset(8, 6), "ช่อง " .. tostring(idx), 10, Color3.fromRGB(14, 18, 26), true, Enum.TextXAlignment.Center)
		tag.BackgroundTransparency = 0
		tag.BackgroundColor3 = col
		AddCorner(tag, 6)

		local txt = CreateLabel(tile, UDim2.fromOffset(104, 64), UDim2.fromOffset(78, 30), prize.ShortLabel or prize.Label or "", 14, TEXT_PRIMARY, true, Enum.TextXAlignment.Center)
		txt.TextWrapped = true

		WheelSlots[idx] = { Frame = tile, Stroke = st, BaseColor = col }
	end

	WheelSpinBtn = CreateButton(ringFrame, UDim2.fromOffset(190, 106), UDim2.fromOffset(200, 116), "กดหมุนเลย!\n(ฟรี / 100 เหรียญ)", GOLD_ACCENT, Color3.fromRGB(16, 20, 28), 16, 16)
	AddStroke(WheelSpinBtn, Color3.fromRGB(255, 244, 195), 2.5, 0.1)
	WheelSpinBtn.MouseButton1Click:Connect(function()
		if WheelSpinning then
			return
		end
		WheelSpinBtn.Text = "กำลังหมุน..."
		if WheelStatusLbl then
			WheelStatusLbl.Text = "กำลังลุ้นรางวัล..."
		end
		if Callbacks.OnSpinLuckyWheel then
			Callbacks.OnSpinLuckyWheel()
		end
		task.delay(1.8, function()
			if not WheelSpinning and WheelSpinBtn and WheelSpinBtn.Parent then
				WheelSpinBtn.Text = "กดหมุนเลย!\n(ฟรี / 100 เหรียญ)"
			end
		end)
	end)

	WheelStatusLbl = CreateLabel(box, UDim2.new(1, -40, 0, 36), UDim2.fromOffset(20, 424), "กดปุ่มสีทองตรงกลางเพื่อหมุนวงล้อเสี่ยงโชค!", 14, Color3.fromRGB(152, 242, 198), true, Enum.TextXAlignment.Center)
	SyncMenuMouseState()
end

function BettaUI.OnLuckyWheelResult(data)
	if not data then
		return
	end
	local targetIdx = math.clamp(tonumber(data.PrizeIndex) or 1, 1, 8)
	if not IsWheelOpen or #WheelSlots < 8 then
		BettaUI.ShowToast(data.RewardMsg or data.Label or "ได้รับรางวัลวงล้อแล้ว!", false)
		return
	end

	WheelSpinning = true
	if WheelSpinBtn then
		WheelSpinBtn.Text = "ลุ้นๆๆ..."
	end
	if WheelStatusLbl then
		WheelStatusLbl.Text = "วงล้อกำลังหมุน... จะหยุดที่ช่องไหนนะ!"
		WheelStatusLbl.TextColor3 = GOLD_ACCENT
	end

	task.spawn(function()
		local totalSteps = 24 + targetIdx
		for step = 1, totalSteps do
			if not IsWheelOpen or #WheelSlots < 8 then
				WheelSpinning = false
				return
			end
			local curIdx = ((step - 1) % 8) + 1
			for i = 1, 8 do
				local slot = WheelSlots[i]
				if slot then
					if i == curIdx then
						slot.Frame.BackgroundColor3 = Color3.fromRGB(74, 58, 22)
						slot.Stroke.Color = Color3.fromRGB(255, 236, 122)
						slot.Stroke.Thickness = 3.5
					else
						slot.Frame.BackgroundColor3 = GLASS_CARD
						slot.Stroke.Color = slot.BaseColor
						slot.Stroke.Thickness = 1.8
					end
				end
			end
			local progress = step / totalSteps
			local waitDt = 0.035 + (progress * progress * progress) * 0.28
			task.wait(waitDt)
		end

		WheelSpinning = false
		if IsWheelOpen then
			if WheelSpinBtn and WheelSpinBtn.Parent then
				WheelSpinBtn.Text = "หมุนอีกครั้ง!"
			end
			if WheelStatusLbl and WheelStatusLbl.Parent then
				WheelStatusLbl.Text = "ไชโย! " .. tostring(data.RewardMsg or data.Label or "")
				WheelStatusLbl.TextColor3 = Color3.fromRGB(98, 248, 168)
			end
		end
		BettaUI.ShowToast(data.RewardMsg or data.Label or "ได้รับรางวัล!", false)
	end)
end

-- =====================================================================
-- 6 REALISTIC 3D-FISH MINIGAMES
-- =====================================================================

local function CleanupTrainingMinigameVisuals()
	MinigameActive = false
	pcall(function()
		ContextActionService:UnbindAction("BettaMinigameInputSink")
	end)
	for _, conn in ipairs(MinigameConns) do
		if conn then
			conn:Disconnect()
		end
	end
	table.clear(MinigameConns)
	for _, m in ipairs(MinigameModels) do
		if m and m.Parent then
			m:Destroy()
		end
	end
	table.clear(MinigameModels)
	if MinigameBackdrop then
		MinigameBackdrop:ClearAllChildren()
		MinigameBackdrop.Visible = false
	end
end

local function CloseTrainingMinigame()
	CleanupTrainingMinigameVisuals()
	SyncMenuMouseState()
end

local function DecorateUnderwaterPlayfield(playfield: Frame, isPondTopView: boolean?)
	if isPondTopView then
		AddGradient(playfield, Color3.fromRGB(24, 108, 128), Color3.fromRGB(14, 62, 82), 90)
		for i = 1, 4 do
			local ripple = Instance.new("Frame")
			ripple.AnchorPoint = Vector2.new(0.5, 0.5)
			ripple.Position = UDim2.fromScale(0.18 * i + 0.08, (i % 2 == 0) and 0.34 or 0.68)
			ripple.Size = UDim2.fromOffset(96 + i * 18, 96 + i * 18)
			ripple.BackgroundTransparency = 1
			ripple.ZIndex = 1
			ripple.Parent = playfield
			local rc = Instance.new("UICorner")
			rc.CornerRadius = UDim.new(1, 0)
			rc.Parent = ripple
			AddStroke(ripple, Color3.fromRGB(140, 232, 248), 1.2, 0.75)
		end
	else
		AddGradient(playfield, Color3.fromRGB(22, 84, 146), Color3.fromRGB(10, 36, 72), 90)
		-- Sunbeams from water surface
		for i = 1, 3 do
			local ray = Instance.new("Frame")
			ray.Position = UDim2.fromOffset(70 + (i - 1) * 200, -20)
			ray.Size = UDim2.fromOffset(64, 240)
			ray.Rotation = -16
			ray.BackgroundColor3 = Color3.fromRGB(175, 235, 255)
			ray.BackgroundTransparency = 0.90
			ray.BorderSizePixel = 0
			ray.ZIndex = 1
			ray.Parent = playfield
		end
		-- Sandy aquarium gravel bed
		local sand = Instance.new("Frame")
		sand.Position = UDim2.new(0, 0, 1, -28)
		sand.Size = UDim2.new(1, 0, 0, 28)
		sand.BackgroundColor3 = Color3.fromRGB(194, 174, 126)
		sand.BorderSizePixel = 0
		sand.ZIndex = 1
		sand.Parent = playfield
		AddGradient(sand, Color3.fromRGB(214, 194, 144), Color3.fromRGB(154, 134, 92), 90)

		-- Decorative swaying aquatic leaves along bottom corners
		for _, xPos in ipairs({ 22, 46, 578, 604 }) do
			local stem = Instance.new("Frame")
			stem.AnchorPoint = Vector2.new(0.5, 1)
			stem.Position = UDim2.new(0, xPos, 1, -18)
			stem.Size = UDim2.fromOffset(14, 58 + (xPos % 24))
			stem.Rotation = (xPos < 300) and 8 or -8
			stem.BackgroundColor3 = Color3.fromRGB(54, 178, 98)
			stem.BackgroundTransparency = 0.15
			stem.BorderSizePixel = 0
			stem.ZIndex = 1
			stem.Parent = playfield
			AddCorner(stem, 8)
		end
	end
end

local function SpawnPlayfieldFloatingText(playfield: Frame, x: number, y: number, txt: string, col: Color3)
	local lbl = CreateLabel(playfield, UDim2.fromOffset(140, 28), UDim2.fromOffset(x - 70, y - 14), txt, 16, col, true, Enum.TextXAlignment.Center)
	lbl.TextStrokeTransparency = 0.25
	lbl.ZIndex = 12
	TweenService:Create(lbl, TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.fromOffset(x - 70, y - 46),
		TextTransparency = 1,
		TextStrokeTransparency = 1,
	}):Play()
	task.delay(0.58, function()
		if lbl and lbl.Parent then
			lbl:Destroy()
		end
	end)
end

local function SpawnPlayfieldSplashRing(playfield: Frame, x: number, y: number, col: Color3, endSize: number?)
	local ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromOffset(x, y)
	ring.Size = UDim2.fromOffset(18, 18)
	ring.BackgroundTransparency = 1
	ring.ZIndex = 10
	ring.Parent = playfield
	local rc = Instance.new("UICorner")
	rc.CornerRadius = UDim.new(1, 0)
	rc.Parent = ring
	local st = AddStroke(ring, col, 2.6, 0.05)

	local targetSz = endSize or 78
	TweenService:Create(ring, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Size = UDim2.fromOffset(targetSz, targetSz),
	}):Play()
	TweenService:Create(st, TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Transparency = 1,
	}):Play()
	task.delay(0.42, function()
		if ring and ring.Parent then
			ring:Destroy()
		end
	end)
end

local function Create3DFishInViewport(parent: Instance, size: UDim2, pos: UDim2, fishData, camCF: CFrame, fishScale: number?)
	local vp = Instance.new("ViewportFrame")
	vp.Size = size
	vp.Position = pos
	vp.BackgroundTransparency = 1
	vp.Active = false
	vp.ZIndex = 5
	vp.Ambient = Color3.fromRGB(195, 218, 242)
	vp.LightColor = Color3.fromRGB(255, 250, 236)
	vp.LightDirection = Vector3.new(-0.8, -1.2, -0.8)
	vp.Parent = parent

	local cam = Instance.new("Camera")
	cam.FieldOfView = 36
	cam.CFrame = camCF
	cam.Parent = vp
	vp.CurrentCamera = cam

	local fishModel = BettaModelBuilder.CreateFishModel(fishData, fishScale or 1.0, true)
	fishModel.Parent = vp
	table.insert(MinigameModels, fishModel)
	return vp, fishModel
end

function BettaUI.OpenTrainingMinigame(rawMode: string?)
	if rawMode == "LuckyWheel" then
		BettaUI.OpenLuckyWheel()
		return
	end
	if not ScreenGui or not MinigameBackdrop then
		return
	end
	CleanupTrainingMinigameVisuals()
	MinigameActive = true

	local onSpaceAction = nil
	local onLaneDelta = nil
	pcall(function()
		ContextActionService:BindActionAtPriority("BettaMinigameInputSink", function(_, inputState, inputObj)
			if inputState == Enum.UserInputState.Begin and MinigameActive then
				local kc = inputObj.KeyCode
				if kc == Enum.KeyCode.Space and onSpaceAction then
					onSpaceAction()
				elseif (kc == Enum.KeyCode.W or kc == Enum.KeyCode.Up) and onLaneDelta then
					onLaneDelta(-1)
				elseif (kc == Enum.KeyCode.S or kc == Enum.KeyCode.Down) and onLaneDelta then
					onLaneDelta(1)
				end
			end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value + 500, Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D, Enum.KeyCode.Up, Enum.KeyCode.Down, Enum.KeyCode.Space)
	end)

	local validModes = { Mirror = true, Current = true, Shield = true, NetCatch = true, MemoryPearl = true }
	local mode = validModes[rawMode] and rawMode or "Mirror"
	local cfg = BettaConfig.TrainingGames and BettaConfig.TrainingGames[mode]

	local equipped = CurrentProfile and CurrentProfile.Bettas and CurrentProfile.Bettas[CurrentProfile.EquippedBettaId]
	local heroFishData = equipped or {
		Name = "เจ้าแดงเพลิง",
		Species = "Halfmoon",
		Color = { R = 238, G = 58, B = 78 },
	}

	MinigameBackdrop.Visible = true
	AddModalBlocker(MinigameBackdrop, nil)

	local box = Instance.new("Frame")
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.5)
	box.Size = UDim2.fromOffset(680, 468)
	box.BackgroundColor3 = GLASS_BG
	box.BackgroundTransparency = 0.02
	box.BorderSizePixel = 0
	box.Active = true
	box.ZIndex = 2
	box.Parent = MinigameBackdrop
	AttachResponsiveScale(box)
	UpdateResponsiveScales()
	AddCorner(box, 18)
	AddStroke(box, GOLD_ACCENT, 1.8, 0.12)
	AddGradient(box, Color3.fromRGB(22, 36, 62), Color3.fromRGB(10, 16, 28), 90)

	local closeBtn = CreateButton(box, UDim2.fromOffset(36, 32), UDim2.new(1, -48, 0, 14), "X", Color3.fromRGB(206, 58, 70), nil, 15, 9)
	closeBtn.MouseButton1Click:Connect(CloseTrainingMinigame)

	local headerVp = Instance.new("ViewportFrame")
	headerVp.Size = UDim2.fromOffset(62, 62)
	headerVp.Position = UDim2.fromOffset(18, 12)
	headerVp.BackgroundColor3 = Color3.fromRGB(12, 22, 42)
	headerVp.BorderSizePixel = 0
	headerVp.Parent = box
	AddCorner(headerVp, 12)
	AddStroke(headerVp, Color3.fromRGB(84, 154, 238), 1.2, 0.25)
	PopulateViewport(headerVp, heroFishData, 0.95, 118, false)

	CreateLabel(box, UDim2.new(1, -150, 0, 26), UDim2.fromOffset(92, 12), cfg and cfg.Title or "มินิเกมปลากัด", 17, GOLD_ACCENT, true)
	CreateLabel(box, UDim2.new(1, -150, 0, 20), UDim2.fromOffset(92, 40), cfg and cfg.Description or "", 12, TEXT_MUTED, false)

	local statusLbl = CreateLabel(box, UDim2.new(1, -36, 0, 26), UDim2.fromOffset(18, 80), "เตรียมพร้อมลุยเลย!", 14, Color3.fromRGB(132, 236, 255), true, Enum.TextXAlignment.Center)
	statusLbl.BackgroundTransparency = 0.35
	statusLbl.BackgroundColor3 = Color3.fromRGB(16, 28, 52)
	AddCorner(statusLbl, 8)

	local playfield = Instance.new("Frame")
	playfield.Position = UDim2.fromOffset(18, 114)
	playfield.Size = UDim2.fromOffset(644, 296)
	playfield.BackgroundColor3 = Color3.fromRGB(14, 48, 86)
	playfield.BorderSizePixel = 0
	playfield.ClipsDescendants = true
	playfield.Parent = box
	AddCorner(playfield, 14)
	AddStroke(playfield, Color3.fromRGB(92, 178, 245), 1.6, 0.18)

	CreateLabel(box, UDim2.new(1, -36, 0, 24), UDim2.fromOffset(18, 424), string.format("รางวัล: %s", cfg and cfg.RewardSummary or ""), 13, Color3.fromRGB(152, 244, 188), true, Enum.TextXAlignment.Center)

	local function finishGame(tier: string)
		if not MinigameActive then
			return
		end
		CloseTrainingMinigame()
		if Callbacks.OnTrainBetta then
			Callbacks.OnTrainBetta(mode, tier)
		end
	end

	-- -----------------------------------------------------------------
	-- MODE 1: MIRROR FLARE & STRIKE (Real 3D Betta vs 3D Mirror Reflection!)
	-- -----------------------------------------------------------------
	if mode == "Mirror" then
		DecorateUnderwaterPlayfield(playfield, false)

		-- Silver Underwater Mirror Frame on the right
		local mirrorFrame = Instance.new("Frame")
		mirrorFrame.Position = UDim2.fromOffset(396, 14)
		mirrorFrame.Size = UDim2.fromOffset(214, 158)
		mirrorFrame.BackgroundColor3 = Color3.fromRGB(178, 224, 248)
		mirrorFrame.BackgroundTransparency = 0.25
		mirrorFrame.BorderSizePixel = 0
		mirrorFrame.ZIndex = 3
		mirrorFrame.Parent = playfield
		AddCorner(mirrorFrame, 14)
		AddStroke(mirrorFrame, Color3.fromRGB(228, 244, 255), 3.2, 0.05)
		AddGradient(mirrorFrame, Color3.fromRGB(215, 242, 255), Color3.fromRGB(110, 175, 220), 45)
		CreateLabel(mirrorFrame, UDim2.new(1, -12, 0, 18), UDim2.fromOffset(6, 4), "กระจกเงาฝึกพองครีบ", 11, Color3.fromRGB(18, 38, 64), true, Enum.TextXAlignment.Center)

		-- Player's REAL 3D Betta on the Left facing Right (+X -> Yaw -90)
		local sideCam = CFrame.lookAt(Vector3.new(0, 0.25, 3.3), Vector3.new(0, 0.05, 0))
		local playerVp, playerFish = Create3DFishInViewport(playfield, UDim2.fromOffset(230, 165), UDim2.fromOffset(48, 10), heroFishData, sideCam, 1.15)
		-- Reflection 3D Betta inside the Mirror facing Left (-X -> Yaw +90)
		local _, mirrorFish = Create3DFishInViewport(mirrorFrame, UDim2.fromOffset(198, 140), UDim2.fromOffset(8, 14), heroFishData, sideCam, 1.08)

		-- Timing Gauge Bar
		local track = Instance.new("Frame")
		track.Size = UDim2.fromOffset(556, 34)
		track.Position = UDim2.fromOffset(44, 184)
		track.BackgroundColor3 = Color3.fromRGB(18, 28, 48)
		track.BorderSizePixel = 0
		track.ZIndex = 6
		track.Parent = playfield
		AddCorner(track, 12)
		AddStroke(track, Color3.fromRGB(112, 168, 238), 1.5, 0.15)

		local greatZone = Instance.new("Frame")
		greatZone.Size = UDim2.fromScale(0.44, 1)
		greatZone.Position = UDim2.fromScale(0.28, 0)
		greatZone.BackgroundColor3 = Color3.fromRGB(52, 188, 112)
		greatZone.BorderSizePixel = 0
		greatZone.Parent = track
		AddCorner(greatZone, 10)

		local perfectZone = Instance.new("Frame")
		perfectZone.Size = UDim2.fromScale(0.18, 1)
		perfectZone.Position = UDim2.fromScale(0.41, 0)
		perfectZone.BackgroundColor3 = GOLD_ACCENT
		perfectZone.BorderSizePixel = 0
		perfectZone.Parent = track
		AddCorner(perfectZone, 8)
		CreateLabel(perfectZone, UDim2.fromScale(1, 1), UDim2.new(), "จุดทอง!", 11, Color3.fromRGB(22, 24, 32), true, Enum.TextXAlignment.Center)

		local cursor = Instance.new("Frame")
		cursor.AnchorPoint = Vector2.new(0.5, 0.5)
		cursor.Size = UDim2.fromOffset(14, 44)
		cursor.Position = UDim2.fromScale(0.1, 0.5)
		cursor.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		cursor.BorderSizePixel = 0
		cursor.ZIndex = 8
		cursor.Parent = track
		AddCorner(cursor, 6)
		AddStroke(cursor, Color3.fromRGB(16, 24, 42), 2, 0)

		local strikeBtn = CreateButton(playfield, UDim2.fromOffset(264, 48), UDim2.fromOffset(190, 232), "พุ่งกัดกระจก! [กด SPACE]", Color3.fromRGB(234, 92, 48), nil, 16, 12)
		strikeBtn.ZIndex = 7
		AddStroke(strikeBtn, Color3.fromRGB(255, 218, 148), 1.6, 0.2)

		local posX = 0.08
		local dir = 1
		local speed = 1.25
		local strikes = 0
		local points = 0
		local locked = false
		local swimT = 0
		local lungeTimer = 0

		local function doStrike()
			if not MinigameActive or locked then
				return
			end
			strikes += 1
			lungeTimer = 0.28

			if posX >= 0.40 and posX <= 0.60 then
				points += 2
				SpawnPlayfieldSplashRing(playfield, 384, 92, GOLD_ACCENT, 108)
				SpawnPlayfieldFloatingText(playfield, 340, 68, "พุ่งกัดแม่นมาก! +2", GOLD_ACCENT)
			elseif posX >= 0.27 and posX <= 0.73 then
				points += 1
				SpawnPlayfieldSplashRing(playfield, 384, 92, Color3.fromRGB(78, 238, 148), 86)
				SpawnPlayfieldFloatingText(playfield, 340, 68, "ดีมาก! +1", Color3.fromRGB(98, 245, 162))
			else
				SpawnPlayfieldFloatingText(playfield, 340, 68, "ว่ายเลยเป้า! +0", Color3.fromRGB(255, 138, 138))
			end
			statusLbl.Text = string.format("แต้มพองครีบ: %d / 10   ·   พุ่งกัดครั้งที่ %d / 5", points, strikes)

			if strikes >= 5 then
				locked = true
				local tier = (points >= 7) and "Perfect" or ((points >= 4) and "Great" or "Good")
				task.delay(0.55, function()
					finishGame(tier)
				end)
			else
				speed = math.min(1.95, speed + 0.12)
			end
		end

		strikeBtn.MouseButton1Click:Connect(doStrike)
		onSpaceAction = doStrike
		statusLbl.Text = "กดปุ่มสีส้มหรือปุ่ม [SPACE] ตอนขีดสีขาววิ่งเข้าแถบสีทอง! (0 / 5 ครั้ง)"

		table.insert(MinigameConns, RunService.RenderStepped:Connect(function(dt)
			if not MinigameActive then
				return
			end
			swimT += dt
			if lungeTimer > 0 then
				lungeTimer = math.max(0, lungeTimer - dt)
			end
			local lungePush = math.sin((lungeTimer / 0.28) * math.pi) * 98
			playerVp.Position = UDim2.fromOffset(48 + lungePush, 10 + math.sin(swimT * 4.5) * 5)

			local wiggle = math.sin(swimT * 8) * 9
			local flarePitch = (lungeTimer > 0) and 10 or (math.sin(swimT * 3) * 4)
			if playerFish and playerFish.Parent then
				playerFish:PivotTo(CFrame.Angles(math.rad(flarePitch), math.rad(-90 + wiggle), 0))
			end
			if mirrorFish and mirrorFish.Parent then
				mirrorFish:PivotTo(CFrame.Angles(math.rad(flarePitch), math.rad(90 - wiggle), 0))
			end

			if not locked then
				posX += dir * speed * dt
				if posX >= 0.96 then
					posX = 0.96
					dir = -1
				elseif posX <= 0.04 then
					posX = 0.04
					dir = 1
				end
				cursor.Position = UDim2.fromScale(posX, 0.5)
			end
		end))

	-- -----------------------------------------------------------------
	-- MODE 2: RIVER CURRENT SWIM (Real 3D Swimming Betta dodging rocks & collecting rings!)
	-- -----------------------------------------------------------------
	elseif mode == "Current" then
		DecorateUnderwaterPlayfield(playfield, false)

		local laneY = { 52, 146, 238 }
		local curLane = 2
		local score = 0
		local timeLeft = 11.0
		local swimT = 0
		local currentVisualY = laneY[curLane]

		-- 3 clickable water lanes
		for lIdx = 1, 3 do
			local laneBtn = Instance.new("TextButton")
			laneBtn.Size = UDim2.new(1, -20, 0, 84)
			laneBtn.Position = UDim2.fromOffset(10, 10 + (lIdx - 1) * 92)
			laneBtn.BackgroundColor3 = Color3.fromRGB(24, 68, 118)
			laneBtn.BackgroundTransparency = 0.62
			laneBtn.Text = ""
			laneBtn.BorderSizePixel = 0
			laneBtn.ZIndex = 2
			laneBtn.Parent = playfield
			AddCorner(laneBtn, 12)
			AddStroke(laneBtn, Color3.fromRGB(115, 195, 255), 1, 0.68)
			laneBtn.MouseButton1Click:Connect(function()
				curLane = lIdx
			end)
		end

		-- Animated water stream streaks
		local streaks = {}
		for sIdx = 1, 8 do
			local st = Instance.new("Frame")
			st.Size = UDim2.fromOffset(54 + (sIdx % 3) * 24, 3)
			st.Position = UDim2.fromOffset((sIdx - 1) * 86, 26 + (sIdx * 33) % 240)
			st.BackgroundColor3 = Color3.fromRGB(185, 238, 255)
			st.BackgroundTransparency = 0.65
			st.BorderSizePixel = 0
			st.ZIndex = 2
			st.Parent = playfield
			AddCorner(st, 2)
			table.insert(streaks, { Frame = st, X = (sIdx - 1) * 86, Y = 26 + (sIdx * 33) % 240, Spd = 290 + (sIdx % 3) * 55 })
		end

		-- REAL 3D Betta Fish Swimmer!
		local sideCam = CFrame.lookAt(Vector3.new(0, 0.35, 3.2), Vector3.new(0, 0, 0))
		local swimmerVp, swimmerFish = Create3DFishInViewport(playfield, UDim2.fromOffset(118, 86), UDim2.fromOffset(88, currentVisualY), heroFishData, sideCam, 1.15)
		swimmerVp.AnchorPoint = Vector2.new(0.5, 0.5)
		swimmerVp.ZIndex = 7

		local upBtn = CreateButton(playfield, UDim2.fromOffset(92, 34), UDim2.new(1, -202, 1, -40), "ว่ายขึ้น [W]", Color3.fromRGB(46, 138, 232), nil, 12, 9)
		local downBtn = CreateButton(playfield, UDim2.fromOffset(92, 34), UDim2.new(1, -102, 1, -40), "ว่ายลง [S]", Color3.fromRGB(46, 138, 232), nil, 12, 9)
		upBtn.ZIndex = 9
		downBtn.ZIndex = 9
		upBtn.MouseButton1Click:Connect(function() curLane = math.max(1, curLane - 1) end)
		downBtn.MouseButton1Click:Connect(function() curLane = math.min(3, curLane + 1) end)
		onLaneDelta = function(delta: number)
			curLane = math.clamp(curLane + delta, 1, 3)
		end

		local obstacles = {}
		local spawnAcc = 0.2

		table.insert(MinigameConns, RunService.RenderStepped:Connect(function(dt)
			if not MinigameActive then
				return
			end
			swimT += dt
			timeLeft = math.max(0, timeLeft - dt)
			statusLbl.Text = string.format("คลิกเลนน้ำหรือกด [W]/[S] เก็บห่วงทอง หลบก้อนหิน!  ·  คะแนน: %d  ·  เหลือ %.1f วิ", score, timeLeft)

			-- Animate water stream lines
			for _, st in ipairs(streaks) do
				st.X -= st.Spd * dt
				if st.X < -90 then
					st.X = 660
				end
				st.Frame.Position = UDim2.fromOffset(st.X, st.Y)
			end

			-- Smooth 3D fish lane transition + realistic pitch & tail-beat wave
			local targetY = laneY[curLane]
			local dy = targetY - currentVisualY
			currentVisualY += dy * math.clamp(dt * 14, 0, 1)
			swimmerVp.Position = UDim2.fromOffset(92, currentVisualY)
			if swimmerFish and swimmerFish.Parent then
				local swimYaw = -90 + math.sin(swimT * 12) * 11
				local climbPitch = math.clamp(-dy * 0.35, -24, 24)
				swimmerFish:PivotTo(CFrame.Angles(math.rad(climbPitch), math.rad(swimYaw), 0))
			end

			spawnAcc += dt
			if spawnAcc >= 0.64 then
				spawnAcc = 0
				local lane = math.random(1, 3)
				local isRing = (math.random() < 0.65)
				local objFrame = Instance.new("Frame")
				objFrame.AnchorPoint = Vector2.new(0.5, 0.5)
				objFrame.Position = UDim2.fromOffset(664, laneY[lane])
				objFrame.ZIndex = 6
				objFrame.Parent = playfield

				if isRing then
					objFrame.Size = UDim2.fromOffset(44, 44)
					objFrame.BackgroundColor3 = Color3.fromRGB(255, 224, 92)
					objFrame.BackgroundTransparency = 0.72
					local rc = Instance.new("UICorner")
					rc.CornerRadius = UDim.new(1, 0)
					rc.Parent = objFrame
					AddStroke(objFrame, GOLD_ACCENT, 4.2, 0)
					CreateLabel(objFrame, UDim2.fromScale(1, 1), UDim2.new(), "+1", 13, Color3.fromRGB(255, 248, 196), true, Enum.TextXAlignment.Center)
				else
					-- Sculpted mossy river boulder
					objFrame.Size = UDim2.fromOffset(48, 40)
					objFrame.BackgroundColor3 = Color3.fromRGB(98, 104, 112)
					AddCorner(objFrame, 14)
					AddStroke(objFrame, Color3.fromRGB(54, 58, 66), 2.2, 0.1)
					AddGradient(objFrame, Color3.fromRGB(138, 146, 152), Color3.fromRGB(62, 66, 74), 90)
					local moss = Instance.new("Frame")
					moss.Size = UDim2.new(0.76, 0, 0, 10)
					moss.Position = UDim2.fromOffset(6, 3)
					moss.BackgroundColor3 = Color3.fromRGB(68, 158, 78)
					moss.BorderSizePixel = 0
					moss.Parent = objFrame
					AddCorner(moss, 5)
				end

				table.insert(obstacles, { Frame = objFrame, X = 664, Lane = lane, IsRing = isRing, Hit = false })
			end

			for i = #obstacles, 1, -1 do
				local ob = obstacles[i]
				ob.X -= 265 * dt
				ob.Frame.Position = UDim2.fromOffset(ob.X, laneY[ob.Lane])
				if not ob.Hit and ob.Lane == curLane and math.abs(ob.X - 92) < 42 then
					ob.Hit = true
					if ob.IsRing then
						score += 1
						SpawnPlayfieldSplashRing(playfield, 98, laneY[ob.Lane], GOLD_ACCENT, 68)
						SpawnPlayfieldFloatingText(playfield, 110, laneY[ob.Lane] - 10, "+1 ห่วงทอง!", GOLD_ACCENT)
					else
						score = math.max(0, score - 1)
						SpawnPlayfieldSplashRing(playfield, 98, laneY[ob.Lane], Color3.fromRGB(242, 78, 78), 68)
						SpawnPlayfieldFloatingText(playfield, 110, laneY[ob.Lane] - 10, "ชนหิน -1!", Color3.fromRGB(255, 128, 128))
					end
					ob.Frame:Destroy()
					table.remove(obstacles, i)
				elseif ob.X < -40 then
					ob.Frame:Destroy()
					table.remove(obstacles, i)
				end
			end

			if timeLeft <= 0 then
				local tier = (score >= 6) and "Perfect" or ((score >= 3) and "Great" or "Good")
				finishGame(tier)
			end
		end))

	-- -----------------------------------------------------------------
	-- MODE 3: WILD LOTUS POND CATCH (Real 3D Swimming Bettas + Real 3D Paddy Crabs!)
	-- -----------------------------------------------------------------
	elseif mode == "NetCatch" then
		DecorateUnderwaterPlayfield(playfield, true)

		-- Lush floating Lily Pads & Pink Lotus Blooms
		for idx, padSpec in ipairs({
			{ X = 96, Y = 58, Sz = 64, HasFlower = true },
			{ X = 322, Y = 232, Sz = 74, HasFlower = true },
			{ X = 548, Y = 72, Sz = 60, HasFlower = false },
			{ X = 186, Y = 246, Sz = 52, HasFlower = false },
			{ X = 496, Y = 238, Sz = 58, HasFlower = true },
		}) do
			local lily = Instance.new("Frame")
			lily.AnchorPoint = Vector2.new(0.5, 0.5)
			lily.Position = UDim2.fromOffset(padSpec.X, padSpec.Y)
			lily.Size = UDim2.fromOffset(padSpec.Sz, padSpec.Sz)
			lily.BackgroundColor3 = Color3.fromRGB(52, 152, 74)
			lily.BackgroundTransparency = 0.20
			lily.BorderSizePixel = 0
			lily.ZIndex = 2
			lily.Parent = playfield
			local lc = Instance.new("UICorner")
			lc.CornerRadius = UDim.new(1, 0)
			lc.Parent = lily
			AddStroke(lily, Color3.fromRGB(88, 198, 102), 1.6, 0.35)

			if padSpec.HasFlower then
				local bloom = Instance.new("Frame")
				bloom.AnchorPoint = Vector2.new(0.5, 0.5)
				bloom.Position = UDim2.fromScale(0.5, 0.5)
				bloom.Size = UDim2.fromOffset(22, 22)
				bloom.BackgroundColor3 = (idx % 2 == 1) and Color3.fromRGB(252, 146, 188) or Color3.fromRGB(255, 238, 245)
				bloom.BorderSizePixel = 0
				bloom.ZIndex = 3
				bloom.Parent = lily
				local bc = Instance.new("UICorner")
				bc.CornerRadius = UDim.new(1, 0)
				bc.Parent = bloom
			end
		end

		local wildSpeciesPool = {
			{ Species = "Plakat", Color = { R = 232, G = 58, B = 78 } },
			{ Species = "Halfmoon", Color = { R = 52, G = 172, B = 248 } },
			{ Species = "Crowntail", Color = { R = 72, G = 214, B = 152 } },
			{ Species = "Koi", Color = { R = 246, G = 118, B = 48 } },
		}

		local score = 0
		local timeLeft = 13.0
		local swimmers = {}
		local spawnAcc = 0.35
		local pondT = 0
		local pondCam = CFrame.lookAt(Vector3.new(0, 2.3, 2.5), Vector3.new(0, 0, 0))

		table.insert(MinigameConns, RunService.RenderStepped:Connect(function(dt)
			if not MinigameActive then
				return
			end
			pondT += dt
			timeLeft = math.max(0, timeLeft - dt)
			statusLbl.Text = string.format("คลิกช้อนตัวปลากัดจริงในสระบัว! (ปลาทอง +3, ระวังปูแดง -1)  ·  คะแนน: %d  ·  เหลือ %.1f วิ", score, timeLeft)

			spawnAcc += dt
			if spawnAcc >= 0.56 and #swimmers < 8 then
				spawnAcc = 0
				local fromLeft = (math.random() < 0.5)
				local startX = fromLeft and -46 or 690
				local dir = fromLeft and 1 or -1
				local baseY = math.random(46, 246)
				local roll = math.random()

				local kind, spd, delta, badgeTxt, badgeCol
				local creatureModel
				if roll < 0.24 then
					kind, spd, delta, badgeTxt, badgeCol = "Gold", 225, 3, "ปลาทอง +3", GOLD_ACCENT
					creatureModel = BettaModelBuilder.CreateFishModel({
						Name = "GoldenBetta",
						Species = "KoiGalaxy",
						Color = { R = 255, G = 206, B = 52 },
					}, 1.15, true)
				elseif roll < 0.42 then
					kind, spd, delta, badgeTxt, badgeCol = "Crab", 185, -1, "ปูนา -1", Color3.fromRGB(232, 62, 68)
					creatureModel = BettaModelBuilder.CreatePaddyCrabModel(1.15)
				else
					kind, spd, delta, badgeTxt, badgeCol = "Wild", 168 + math.random(0, 35), 1, "+1", Color3.fromRGB(64, 214, 158)
					local pick = wildSpeciesPool[math.random(1, #wildSpeciesPool)]
					creatureModel = BettaModelBuilder.CreateFishModel({
						Name = "WildBetta",
						Species = pick.Species,
						Color = pick.Color,
					}, 1.12, true)
				end
				table.insert(MinigameModels, creatureModel)

				local hitBtn = Instance.new("TextButton")
				hitBtn.AnchorPoint = Vector2.new(0.5, 0.5)
				hitBtn.Position = UDim2.fromOffset(startX, baseY)
				hitBtn.Size = UDim2.fromOffset(96, 72)
				hitBtn.BackgroundTransparency = (kind == "Gold") and 0.78 or 1
				hitBtn.BackgroundColor3 = GOLD_ACCENT
				hitBtn.Text = ""
				hitBtn.BorderSizePixel = 0
				hitBtn.ZIndex = 6
				hitBtn.Parent = playfield
				if kind == "Gold" then
					local gc = Instance.new("UICorner")
					gc.CornerRadius = UDim.new(1, 0)
					gc.Parent = hitBtn
					AddStroke(hitBtn, GOLD_ACCENT, 2, 0.25)
				end

				local vp = Instance.new("ViewportFrame")
				vp.Size = UDim2.fromScale(1, 1)
				vp.BackgroundTransparency = 1
				vp.Active = false
				vp.Ambient = Color3.fromRGB(200, 224, 245)
				vp.LightColor = Color3.fromRGB(255, 250, 232)
				vp.Parent = hitBtn
				local cam = Instance.new("Camera")
				cam.FieldOfView = 36
				cam.CFrame = pondCam
				cam.Parent = vp
				vp.CurrentCamera = cam
				creatureModel.Parent = vp

				local tag = CreateLabel(hitBtn, UDim2.fromOffset(66, 16), UDim2.new(0.5, -33, 1, -15), badgeTxt, 10, (kind == "Crab") and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(14, 20, 28), true, Enum.TextXAlignment.Center)
				tag.BackgroundTransparency = 0.15
				tag.BackgroundColor3 = badgeCol
				AddCorner(tag, 6)

				local entry = {
					Btn = hitBtn,
					Model = creatureModel,
					Kind = kind,
					X = startX,
					BaseY = baseY,
					Dir = dir,
					Spd = spd,
					Delta = delta,
					Seed = math.random() * 6.28,
					Hit = false,
				}
				table.insert(swimmers, entry)

				hitBtn.MouseButton1Click:Connect(function()
					if not entry.Hit and MinigameActive then
						entry.Hit = true
						score = math.max(0, score + entry.Delta)
						local curPos = hitBtn.Position
						local px = curPos.X.Offset
						local py = curPos.Y.Offset
						if entry.Kind == "Gold" then
							SpawnPlayfieldSplashRing(playfield, px, py, GOLD_ACCENT, 92)
							SpawnPlayfieldFloatingText(playfield, px, py, "ช้อนได้ปลาทอง! +3", GOLD_ACCENT)
						elseif entry.Kind == "Crab" then
							SpawnPlayfieldSplashRing(playfield, px, py, Color3.fromRGB(238, 68, 68), 80)
							SpawnPlayfieldFloatingText(playfield, px, py, "โอ๊ย! ปูนาหนีบ -1", Color3.fromRGB(255, 128, 128))
						else
							SpawnPlayfieldSplashRing(playfield, px, py, Color3.fromRGB(115, 245, 205), 76)
							SpawnPlayfieldFloatingText(playfield, px, py, "ช้อนสำเร็จ! +1", Color3.fromRGB(132, 248, 192))
						end
						if creatureModel and creatureModel.Parent then
							creatureModel:Destroy()
						end
						hitBtn:Destroy()
					end
				end)
			end

			for i = #swimmers, 1, -1 do
				local sw = swimmers[i]
				if sw.Hit or not sw.Btn.Parent then
					table.remove(swimmers, i)
				else
					sw.X += sw.Dir * sw.Spd * dt
					local waveY = sw.BaseY + math.sin(pondT * 3.8 + sw.Seed) * 14
					sw.Btn.Position = UDim2.fromOffset(sw.X, waveY)

					if sw.Model and sw.Model.Parent then
						if sw.Kind == "Crab" then
							local scuttle = math.sin(pondT * 14 + sw.Seed) * 10
							sw.Model:PivotTo(CFrame.Angles(0, math.rad(scuttle), math.rad(math.sin(pondT * 10) * 6)))
						else
							-- Face swimming direction (-90 for right, +90 for left) with lively tail beat
							local baseYaw = (sw.Dir > 0) and -90 or 90
							local wiggle = math.sin(pondT * 12 + sw.Seed) * 13
							sw.Model:PivotTo(CFrame.Angles(0, math.rad(baseYaw + wiggle), 0))
						end
					end

					if sw.X < -70 or sw.X > 714 then
						if sw.Model and sw.Model.Parent then
							sw.Model:Destroy()
						end
						sw.Btn:Destroy()
						table.remove(swimmers, i)
					end
				end
			end

			if timeLeft <= 0 then
				local tier = (score >= 12) and "Perfect" or ((score >= 6) and "Great" or "Good")
				finishGame(tier)
			end
		end))

	-- -----------------------------------------------------------------
	-- MODE 4: MEMORY PEARL MATCH (12 Pearl Cards revealing Real Rotating 3D Betta Species!)
	-- -----------------------------------------------------------------
	elseif mode == "MemoryPearl" then
		DecorateUnderwaterPlayfield(playfield, false)

		local pairsData = {
			{ Key = "Plakat", Name = "ปลากัดหม้อ", Col = Color3.fromRGB(224, 62, 76), RGB = { R = 235, G = 52, B = 72 } },
			{ Key = "Halfmoon", Name = "ฮาล์ฟมูน", Col = Color3.fromRGB(52, 152, 242), RGB = { R = 48, G = 162, B = 248 } },
			{ Key = "Crowntail", Name = "คราวน์เทล", Col = Color3.fromRGB(238, 128, 44), RGB = { R = 245, G = 132, B = 42 } },
			{ Key = "Koi", Name = "ลายคาร์พ", Col = Color3.fromRGB(52, 188, 132), RGB = { R = 248, G = 108, B = 48 } },
			{ Key = "Giant", Name = "ปลากัดยักษ์", Col = Color3.fromRGB(74, 118, 212), RGB = { R = 74, G = 112, B = 212 } },
			{ Key = "KoiGalaxy", Name = "กาแล็กซี่", Col = Color3.fromRGB(168, 72, 238), RGB = { R = 182, G = 74, B = 248 } },
		}
		local deck = {}
		for _, pd in ipairs(pairsData) do
			table.insert(deck, pd)
			table.insert(deck, pd)
		end
		for i = #deck, 2, -1 do
			local j = math.random(1, i)
			deck[i], deck[j] = deck[j], deck[i]
		end

		local timeLeft = 42.0
		local moves = 0
		local matchedPairs = 0
		local firstCard = nil
		local flipLock = false
		local cards = {}
		local cardSpinAngle = 0
		local cardCam = CFrame.lookAt(Vector3.new(2.7, 0.65, 2.1), Vector3.new(0, 0, 0.1))

		for idx, item in ipairs(deck) do
			local colIdx = (idx - 1) % 4
			local rowIdx = math.floor((idx - 1) / 4)
			local btn = Instance.new("TextButton")
			btn.Position = UDim2.fromOffset(14 + colIdx * 156, 12 + rowIdx * 92)
			btn.Size = UDim2.fromOffset(148, 84)
			btn.BackgroundColor3 = Color3.fromRGB(24, 44, 78)
			btn.AutoButtonColor = false
			btn.Text = ""
			btn.BorderSizePixel = 0
			btn.ZIndex = 5
			btn.Parent = playfield
			AddCorner(btn, 12)
			local st = AddStroke(btn, Color3.fromRGB(112, 168, 238), 1.8, 0.15)

			local backFace = CreateLabel(btn, UDim2.fromScale(1, 1), UDim2.new(), "เปลือกมุก ?\n(คลิกเปิดดูปลา)", 12, Color3.fromRGB(195, 228, 255), true, Enum.TextXAlignment.Center)
			backFace.ZIndex = 6

			local vp, fishModel = Create3DFishInViewport(btn, UDim2.new(1, -8, 0, 60), UDim2.fromOffset(4, 2), {
				Name = item.Key,
				Species = item.Key,
				Color = item.RGB,
			}, cardCam, 0.98)
			vp.Visible = false
			vp.ZIndex = 6

			local frontLabel = CreateLabel(btn, UDim2.new(1, -8, 0, 20), UDim2.fromOffset(4, 62), item.Name, 12, Color3.fromRGB(255, 255, 255), true, Enum.TextXAlignment.Center)
			frontLabel.Visible = false
			frontLabel.ZIndex = 7

			local cardObj = {
				Btn = btn,
				Stroke = st,
				BackFace = backFace,
				Vp = vp,
				Fish = fishModel,
				FrontLabel = frontLabel,
				Data = item,
				Matched = false,
				Flipped = false,
			}
			table.insert(cards, cardObj)

			local function setCardFaceUp(faceUp: boolean)
				cardObj.Flipped = faceUp
				backFace.Visible = not faceUp
				vp.Visible = faceUp
				frontLabel.Visible = faceUp
				btn.BackgroundColor3 = faceUp and Color3.fromRGB(16, 32, 58) or Color3.fromRGB(24, 44, 78)
				st.Color = faceUp and item.Col or Color3.fromRGB(112, 168, 238)
				st.Thickness = faceUp and 2.5 or 1.8
			end

			btn.MouseButton1Click:Connect(function()
				if not MinigameActive or flipLock or cardObj.Matched or cardObj.Flipped then
					return
				end
				setCardFaceUp(true)

				if not firstCard then
					firstCard = cardObj
				else
					moves += 1
					local prev = firstCard
					firstCard = nil
					if prev.Data.Key == cardObj.Data.Key then
						prev.Matched = true
						cardObj.Matched = true
						prev.Stroke.Color = GOLD_ACCENT
						cardObj.Stroke.Color = GOLD_ACCENT
						prev.Btn.BackgroundColor3 = Color3.fromRGB(28, 52, 46)
						cardObj.Btn.BackgroundColor3 = Color3.fromRGB(28, 52, 46)
						matchedPairs += 1
						if matchedPairs >= 6 then
							flipLock = true
							task.delay(0.45, function()
								local tier = (moves <= 10) and "Perfect" or ((moves <= 14) and "Great" or "Good")
								finishGame(tier)
							end)
						end
					else
						flipLock = true
						task.delay(0.65, function()
							if prev.Btn.Parent then
								prev.Flipped = false
								prev.BackFace.Visible = true
								prev.Vp.Visible = false
								prev.FrontLabel.Visible = false
								prev.Btn.BackgroundColor3 = Color3.fromRGB(24, 44, 78)
								prev.Stroke.Color = Color3.fromRGB(112, 168, 238)
								prev.Stroke.Thickness = 1.8
							end
							if cardObj.Btn.Parent then
								setCardFaceUp(false)
							end
							flipLock = false
						end)
					end
				end
			end)
		end

		table.insert(MinigameConns, RunService.RenderStepped:Connect(function(dt)
			if not MinigameActive then
				return
			end
			cardSpinAngle = (cardSpinAngle + dt * 52) % 360
			for _, c in ipairs(cards) do
				if c.Flipped and c.Fish and c.Fish.Parent then
					c.Fish:PivotTo(CFrame.Angles(0, math.rad(115 + cardSpinAngle), 0))
				end
			end
			timeLeft = math.max(0, timeLeft - dt)
			statusLbl.Text = string.format("คลิกเปิดการ์ดจับคู่ปลากัด 3 มิติ: ได้ %d / 6 คู่  ·  เปิดไป %d ครั้ง  ·  เหลือ %.1f วิ", matchedPairs, moves, timeLeft)
			if timeLeft <= 0 then
				local tier = (matchedPairs >= 4) and "Great" or "Good"
				finishGame(tier)
			end
		end))

	-- -----------------------------------------------------------------
	-- MODE 5: BUBBLE SHIELD (Real 3D Betta blowing shimmering bubbles upward!)
	-- -----------------------------------------------------------------
	else
		DecorateUnderwaterPlayfield(playfield, false)

		local sideCam = CFrame.lookAt(Vector3.new(0, 0.3, 3.2), Vector3.new(0, 0.05, 0))
		local blowerVp, blowerFish = Create3DFishInViewport(playfield, UDim2.fromOffset(168, 118), UDim2.fromOffset(322, 232), heroFishData, sideCam, 1.15)
		blowerVp.AnchorPoint = Vector2.new(0.5, 0.5)
		blowerVp.ZIndex = 5

		local score = 0
		local timeLeft = 11.0
		local bubbles = {}
		local spawnAcc = 0.35
		local animT = 0
		local faceDir = -90

		table.insert(MinigameConns, RunService.RenderStepped:Connect(function(dt)
			if not MinigameActive then
				return
			end
			animT += dt
			timeLeft = math.max(0, timeLeft - dt)
			statusLbl.Text = string.format("คลิกฟองอากาศที่ปลากัดพ่นขึ้นมาก่อนลอยหาย!  ·  แต้มฟอง: %d  ·  เหลือ %.1f วิ", score, timeLeft)

			if blowerFish and blowerFish.Parent then
				local gentleBob = math.sin(animT * 5) * 6
				blowerVp.Position = UDim2.fromOffset(322 + math.sin(animT * 2.2) * 34, 234 + gentleBob)
				blowerFish:PivotTo(CFrame.Angles(math.rad(-14), math.rad(faceDir + math.sin(animT * 9) * 10), 0))
			end

			spawnAcc += dt
			if spawnAcc >= 0.50 then
				spawnAcc = 0
				local targetX = math.random(64, 580)
				faceDir = (targetX >= 322) and -90 or 90
				local startY = 210
				local isGold = (math.random() < 0.28)

				local bBtn = Instance.new("TextButton")
				bBtn.AnchorPoint = Vector2.new(0.5, 0.5)
				bBtn.Position = UDim2.fromOffset(targetX, startY)
				bBtn.Size = UDim2.fromOffset(60, 60)
				bBtn.BackgroundColor3 = isGold and Color3.fromRGB(255, 218, 92) or Color3.fromRGB(115, 224, 255)
				bBtn.BackgroundTransparency = 0.28
				bBtn.Font = Enum.Font.GothamBold
				bBtn.TextSize = 14
				bBtn.TextColor3 = Color3.fromRGB(14, 24, 42)
				bBtn.Text = isGold and "+2" or "+1"
				bBtn.BorderSizePixel = 0
				bBtn.ZIndex = 7
				bBtn.Parent = playfield
				local c = Instance.new("UICorner")
				c.CornerRadius = UDim.new(1, 0)
				c.Parent = bBtn
				AddStroke(bBtn, isGold and GOLD_ACCENT or Color3.fromRGB(224, 248, 255), 2.2, 0.1)

				-- Glossy bubble highlight dot
				local shine = Instance.new("Frame")
				shine.Size = UDim2.fromOffset(14, 10)
				shine.Position = UDim2.fromOffset(12, 10)
				shine.Rotation = -25
				shine.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
				shine.BackgroundTransparency = 0.25
				shine.BorderSizePixel = 0
				shine.Parent = bBtn
				local sc = Instance.new("UICorner")
				sc.CornerRadius = UDim.new(1, 0)
				sc.Parent = shine

				local entry = { Btn = bBtn, BaseX = targetX, Y = startY, Seed = math.random() * 6.28, IsGold = isGold, Popped = false }
				table.insert(bubbles, entry)
				bBtn.MouseButton1Click:Connect(function()
					if not entry.Popped and MinigameActive then
						entry.Popped = true
						local pts = isGold and 2 or 1
						score += pts
						local curX = bBtn.Position.X.Offset
						local curY = bBtn.Position.Y.Offset
						SpawnPlayfieldSplashRing(playfield, curX, curY, isGold and GOLD_ACCENT or Color3.fromRGB(142, 236, 255), 72)
						SpawnPlayfieldFloatingText(playfield, curX, curY, isGold and "ฟองทอง +2!" or "+1!", isGold and GOLD_ACCENT or Color3.fromRGB(165, 248, 255))
						bBtn:Destroy()
					end
				end)
			end

			for i = #bubbles, 1, -1 do
				local b = bubbles[i]
				if b.Popped or not b.Btn.Parent then
					table.remove(bubbles, i)
				else
					b.Y -= 96 * dt
					local wobbleX = b.BaseX + math.sin(animT * 5 + b.Seed) * 14
					b.Btn.Position = UDim2.fromOffset(wobbleX, b.Y)
					if b.Y < 20 then
						b.Btn:Destroy()
						table.remove(bubbles, i)
					end
				end
			end

			if timeLeft <= 0 then
				local tier = (score >= 10) and "Perfect" or ((score >= 6) and "Great" or "Good")
				finishGame(tier)
			end
		end))
	end
	SyncMenuMouseState()
end

-- =====================================================================
-- DYNAMIC BREEDING & KID HELPER UPDATES
-- =====================================================================

local function UpdateKidHelperText()
	if not HelperLabel or not CurrentProfile then
		return
	end
	local b = CurrentProfile.Breeding
	local equipped = CurrentProfile.Bettas and CurrentProfile.Bettas[CurrentProfile.EquippedBettaId]
	local hunger = equipped and equipped.Care and math.floor(equipped.Care.Hunger or 90) or 90
	local clean = equipped and equipped.Care and math.floor(equipped.Care.Cleanliness or 95) or 95

	if b and b.Status == "Ready" then
		HelperLabel.Text = "ลูกปลากัดฟักแล้ว! กดปุ่มสีเขียว [รับลูกปลา!] ด้านล่างได้เลย!"
		HelperLabel.TextColor3 = Color3.fromRGB(118, 252, 172)
	elseif CurrentProfile.CarriedBettaId then
		HelperLabel.Text = "กำลังถือปลาในโหล! เดินไปกด [E] มุมแดง/น้ำเงินที่สนามแข่ง หรือกด [ดวล AI] ได้เลย!"
		HelperLabel.TextColor3 = GOLD_ACCENT
	elseif hunger < 40 then
		HelperLabel.Text = "ปลากัดเริ่มหิวแล้ว! กดปุ่มสีเขียว [ให้อาหาร] ด้านล่างเพื่อป้อนอาหารนะ"
		HelperLabel.TextColor3 = Color3.fromRGB(255, 198, 118)
	elseif clean < 45 then
		HelperLabel.Text = "น้ำในโหลเริ่มขุ่นแล้ว! กดปุ่มสีฟ้า [เปลี่ยนน้ำ] ด้านล่างให้น้ำใสสะอาดนะ"
		HelperLabel.TextColor3 = Color3.fromRGB(132, 224, 255)
	else
		HelperLabel.Text = "วิธีเล่นง่ายๆ: กด [มินิเกม] ฝึกปลาให้เก่ง · กด [ตักปลา] พาไปลงสนามแข่ง · กดปุ่มขวาบนเพื่อวาร์ป!"
		HelperLabel.TextColor3 = Color3.fromRGB(218, 238, 255)
	end
end

local function UpdateDynamicBreedingUI()
	if not CurrentProfile then
		return
	end
	local b = CurrentProfile.Breeding
	local breedBtn = DockRefs.BreedCard
	if breedBtn then
		if b and b.Status == "Ready" then
			breedBtn.Title.Text = "รับลูกปลา!"
			breedBtn.Sub.Text = "ฟักแล้ว!"
			breedBtn.Btn.BackgroundColor3 = Color3.fromRGB(38, 168, 98)
			breedBtn.Bar.BackgroundColor3 = Color3.fromRGB(108, 255, 168)
		elseif b and b.Status == "Breeding" then
			local rem = math.max(0, (b.HatchAt or 0) - os.time())
			breedBtn.Title.Text = "กำลังฟัก"
			breedBtn.Sub.Text = string.format("รอ %d วิ", rem)
			breedBtn.Btn.BackgroundColor3 = Color3.fromRGB(118, 48, 102)
			breedBtn.Bar.BackgroundColor3 = Color3.fromRGB(248, 138, 184)
		else
			breedBtn.Title.Text = "ผสมพันธุ์"
			breedBtn.Sub.Text = "เพาะลูกปลา"
			breedBtn.Btn.BackgroundColor3 = Color3.fromRGB(112, 46, 98)
			breedBtn.Bar.BackgroundColor3 = Color3.fromRGB(242, 138, 178)
		end
	end

	if BreedModalTimerLabel and BreedModalTimerLabel.Parent and b and b.Status == "Breeding" then
		local dur = math.max(1, (b.HatchAt or 0) - (b.StartedAt or 0))
		local rem = math.max(0, (b.HatchAt or 0) - os.time())
		local pct = math.clamp(1 - (rem / dur), 0, 1)
		BreedModalTimerLabel.Text = string.format("กำลังฟักไข่ในตู้เพาะพันธุ์... เหลืออีก %d วินาที", rem)
		if BreedModalProgressFill and BreedModalProgressFill.Parent then
			BreedModalProgressFill.Size = UDim2.fromScale(pct, 1)
		end
	end

	local dl = CurrentProfile.DailyLogin or { CurrentDay = 1, NextClaimAt = 0 }
	local remDaily = math.max(0, (dl.NextClaimAt or 0) - os.time())
	if DailyBadgeDot then
		DailyBadgeDot.Visible = (remDaily <= 0)
	end
	if DailyTimerLabel and DailyTimerLabel.Parent then
		if remDaily <= 0 then
			DailyTimerLabel.Text = "พร้อมรับรางวัลประจำวันนี้แล้ว! แตะปุ่มรับรางวัลได้เลย"
			DailyTimerLabel.TextColor3 = Color3.fromRGB(112, 248, 168)
		else
			local hh = math.floor(remDaily / 3600)
			local mm = math.floor((remDaily % 3600) / 60)
			local ss = remDaily % 60
			DailyTimerLabel.Text = string.format("เวลารับวันถัดไป: %02d:%02d:%02d", hh, mm, ss)
			DailyTimerLabel.TextColor3 = Color3.fromRGB(165, 224, 255)
		end
	end
	UpdateKidHelperText()
end

local function RenderHeaderAndPanel()
	if not CurrentProfile then
		return
	end

	-- Clean up deleted breeding selections if a fish was sold/gifted
	if BreedParent1Id and (not CurrentProfile.Bettas or not CurrentProfile.Bettas[BreedParent1Id]) then
		BreedParent1Id = nil
	end
	if BreedParent2Id and (not CurrentProfile.Bettas or not CurrentProfile.Bettas[BreedParent2Id]) then
		BreedParent2Id = nil
	end

	local newCoins = CurrentProfile.Coins or 0
	local newPoints = CurrentProfile.Points or 0
	CurrencyLabels.Coins.Text = string.format("%d", newCoins)
	CurrencyLabels.Points.Text = string.format("%d", newPoints)
	if LastCoinsVal ~= nil and newCoins ~= LastCoinsVal and CurrencyLabels.CoinPill then
		CurrencyLabels.CoinPill.Size = UDim2.fromOffset(148, 30)
		TweenService:Create(CurrencyLabels.CoinPill, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(138, 26) }):Play()
	end
	if LastPointsVal ~= nil and newPoints ~= LastPointsVal and CurrencyLabels.PointPill then
		CurrencyLabels.PointPill.Size = UDim2.fromOffset(148, 28)
		TweenService:Create(CurrencyLabels.PointPill, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(138, 24) }):Play()
	end
	LastCoinsVal = newCoins
	LastPointsVal = newPoints
	if ModalCoinsLbl then
		ModalCoinsLbl.Text = string.format("%d", CurrentProfile.Coins or 0)
	end
	if ModalPointsLbl then
		ModalPointsLbl.Text = string.format("%d", CurrentProfile.Points or 0)
	end
	if HelperBanner and not InCombat then
		local showHelp = (not CurrentProfile.Settings) or (CurrentProfile.Settings.ShowHelper ~= false)
		HelperBanner.Visible = showHelp and (not IsHelperHidden)
	end

	local stats = CurrentProfile.Stats or { Wins = 0, Losses = 0, RankPoints = 1000, Streak = 0 }
	local rp = stats.RankPoints or 1000
	CurrencyLabels.Rank.Text = string.format("ยศ: %s (%d RP · ชนะ %d)", BettaConfig.GetRankTitle(rp), rp, stats.Wins or 0)

	local items = CurrentProfile.Items or {}
	if DockRefs.FeedCard then
		local pelletCount = math.max(0, math.floor(tonumber(items.Pellet) or 0))
		DockRefs.FeedCard.Sub.Text = string.format("× %d ชิ้น", pelletCount)
	end

	local bettaCount = 0
	for _ in pairs(CurrentProfile.Bettas or {}) do
		bettaCount += 1
	end
	local maxCap = 20
	local flvl = (CurrentProfile.FarmUpgrades and CurrentProfile.FarmUpgrades.TankLevel) or 1
	if flvl >= 3 then maxCap = 35 elseif flvl == 2 then maxCap = 25 end
	if DockRefs.FarmCard then
		DockRefs.FarmCard.Sub.Text = string.format("มี %d/%d ตัว", bettaCount, maxCap)
	end

	local carriedId = CurrentProfile.CarriedBettaId
	local carriedBetta = carriedId and CurrentProfile.Bettas and CurrentProfile.Bettas[carriedId]
	local stagedBetta = CurrentProfile.ArenaBettaId and CurrentProfile.Bettas and CurrentProfile.Bettas[CurrentProfile.ArenaBettaId]
	if DockRefs.JarCard then
		if stagedBetta and not InCombat then
			DockRefs.JarCard.Title.Text = "เรียกกลับ"
			DockRefs.JarCard.Sub.Text = "จากสนาม"
			DockRefs.JarCard.Btn.BackgroundColor3 = Color3.fromRGB(186, 96, 36)
			DockRefs.JarCard.Bar.BackgroundColor3 = GOLD_ACCENT
		elseif carriedBetta then
			DockRefs.JarCard.Title.Text = "ใส่กลับโหล"
			DockRefs.JarCard.Sub.Text = carriedBetta.Name
			DockRefs.JarCard.Btn.BackgroundColor3 = Color3.fromRGB(40, 146, 98)
			DockRefs.JarCard.Bar.BackgroundColor3 = GOLD_ACCENT
		else
			DockRefs.JarCard.Title.Text = "ตักปลา"
			DockRefs.JarCard.Sub.Text = "ใส่โหลพกพา"
			DockRefs.JarCard.Btn.BackgroundColor3 = Color3.fromRGB(32, 102, 168)
			DockRefs.JarCard.Bar.BackgroundColor3 = Color3.fromRGB(84, 206, 255)
		end
	end

	local equipped = CurrentProfile.Bettas and CurrentProfile.Bettas[CurrentProfile.EquippedBettaId]
	if equipped then
		local spec = BettaConfig.Species[equipped.Species]
		local rarityColor, rarityThaiName = GetRarityColor(equipped.Rarity)
		local loc = GetLocationClient(CurrentProfile, equipped.Id)
		local locText, locCol = GetLocationDisplay(loc)
		local passiveInfo = equipped.Passive and BettaConfig.Passives and BettaConfig.Passives[equipped.Passive]

		HeroRefs.TopAccent.BackgroundColor3 = rarityColor
		HeroRefs.CardStroke.Color = rarityColor
		HeroRefs.LevelBadge.Text = string.format("Lv.%d", equipped.Level)
		HeroRefs.Name.Text = equipped.Name
		HeroRefs.Rarity.Text = rarityThaiName
		HeroRefs.Rarity.BackgroundColor3 = rarityColor
		HeroRefs.Location.Text = locText
		HeroRefs.Location.BackgroundColor3 = locCol

		local ageStage = BettaConfig.GetAgeStage(equipped.Care and equipped.Care.Age)
		HeroRefs.PassiveLine.Text = string.format(
			"%s (%s) · %s",
			spec and spec.Name or equipped.Species,
			ageStage,
			passiveInfo and (passiveInfo.Name .. " (" .. passiveInfo.Description .. ")") or ""
		)

		HeroRefs.StatChips.HP.Text = "เลือด " .. tostring(equipped.Stats.HP)
		HeroRefs.StatChips.ATK.Text = "กัด " .. tostring(equipped.Stats.ATK)
		HeroRefs.StatChips.DEF.Text = "เกราะ " .. tostring(equipped.Stats.DEF)
		HeroRefs.StatChips.SPD.Text = "เร็ว " .. tostring(equipped.Stats.SPD)
		HeroRefs.StatChips.CRIT.Text = string.format("คริ %d%%", math.round((equipped.Stats.CRIT or 0.1) * 100))

		local need = BettaConfig.GetExpNeeded(equipped.Level)
		local expPct = math.clamp((equipped.Exp or 0) / math.max(1, need), 0, 1)
		HeroRefs.ExpFill.Size = UDim2.fromScale(expPct, 1)
		HeroRefs.ExpText.Text = string.format("EXP %d / %d", equipped.Exp or 0, need)

		local hunger = math.clamp(math.floor(equipped.Care.Hunger or 0), 0, 100)
		local mood = math.clamp(math.floor(equipped.Care.Mood or 0), 0, 100)
		local clean = math.clamp(math.floor(equipped.Care.Cleanliness or 95), 0, 100)

		HeroRefs.HungerFill.Size = UDim2.fromScale(hunger / 100, 1)
		HeroRefs.HungerFill.BackgroundColor3 = (hunger < 35) and Color3.fromRGB(238, 74, 74) or Color3.fromRGB(54, 204, 118)
		HeroRefs.HungerText.Text = string.format("อิ่ม %d%%", hunger)

		HeroRefs.MoodFill.Size = UDim2.fromScale(mood / 100, 1)
		HeroRefs.MoodFill.BackgroundColor3 = (mood < 35) and Color3.fromRGB(238, 74, 74) or Color3.fromRGB(244, 162, 54)
		HeroRefs.MoodText.Text = string.format("อารมณ์ %d%%", mood)

		HeroRefs.CleanFill.Size = UDim2.fromScale(clean / 100, 1)
		HeroRefs.CleanFill.BackgroundColor3 = (clean < 40) and Color3.fromRGB(162, 186, 78) or Color3.fromRGB(58, 184, 244)
		HeroRefs.CleanText.Text = string.format("น้ำใส %d%%", clean)

		if DockRefs.CleanCard then
			DockRefs.CleanCard.Sub.Text = string.format("น้ำใส %d%%", clean)
		end

		local c = equipped.Color or {}
		local sig = string.format("%s_%s_%s_%d_%d_%d_%d", tostring(equipped.Id), tostring(equipped.Species), tostring(equipped.Pattern or ""), c.R or 0, c.G or 0, c.B or 0, (equipped.Care and equipped.Care.Age) or 1)
		if sig ~= HeroViewportSig or not HeroViewportFish or not HeroViewportFish.Parent then
			HeroViewportSig = sig
			HeroViewportFish = PopulateViewport(HeroViewport, equipped, 0.98, 115, false)
		end
	end

	UpdateDynamicBreedingUI()
end

local function RefreshMatchConfigChips()
	for rVal, btn in pairs(RoundChips) do
		local active = (CurrentMatchConfig.TotalRounds == rVal)
		btn.BackgroundColor3 = active and GOLD_ACCENT or GLASS_SOFT
		btn.TextColor3 = active and Color3.fromRGB(18, 20, 28) or TEXT_PRIMARY
	end
	for tVal, btn in pairs(TimeChips) do
		local active = (CurrentMatchConfig.RoundSeconds == tVal)
		btn.BackgroundColor3 = active and Color3.fromRGB(64, 172, 255) or GLASS_SOFT
		btn.TextColor3 = active and Color3.fromRGB(16, 20, 28) or TEXT_PRIMARY
	end
	for thKey, btn in pairs(ThemeChips) do
		local active = (CurrentMatchConfig.ArenaTheme == thKey)
		btn.BackgroundColor3 = active and Color3.fromRGB(178, 102, 255) or GLASS_SOFT
		btn.TextColor3 = active and Color3.fromRGB(255, 255, 255) or TEXT_MUTED
	end
	if DockRefs.BotCard then
		DockRefs.BotCard.Sub.Text = string.format("%dยก · %dวิ", CurrentMatchConfig.TotalRounds, CurrentMatchConfig.RoundSeconds)
	end
	if DockRefs.RulesToggleBtn then
		DockRefs.RulesToggleBtn.Text = string.format("กติกาแข่ง (%dยก/%dวิ)", CurrentMatchConfig.TotalRounds, CurrentMatchConfig.RoundSeconds)
	end
end

local function BuildShopProductCard(parent: Instance, cfg)
	local card = Instance.new("Frame")
	card.BackgroundColor3 = GLASS_CARD
	card.BorderSizePixel = 0
	card.LayoutOrder = cfg.Order or 1
	card.Parent = parent
	AddCorner(card, 14)
	AddStroke(card, cfg.AccentColor or BORDER_SOFT, 1.4, 0.20)
	AddGradient(card, Color3.fromRGB(28, 42, 70), Color3.fromRGB(16, 24, 42), 90)

	local topBadge = CreateLabel(card, UDim2.fromOffset(96, 20), UDim2.fromOffset(8, 8), cfg.BadgeText or "สินค้า", 10, Color3.fromRGB(14, 18, 26), true, Enum.TextXAlignment.Center)
	topBadge.BackgroundTransparency = 0
	topBadge.BackgroundColor3 = cfg.AccentColor or GOLD_ACCENT
	AddCorner(topBadge, 6)

	if cfg.RightTag and cfg.RightTag ~= "" then
		CreateLabel(card, UDim2.fromOffset(110, 20), UDim2.new(1, -118, 0, 8), cfg.RightTag, 11, Color3.fromRGB(152, 242, 188), true, Enum.TextXAlignment.Right)
	end

	local picBtn = Instance.new("TextButton")
	picBtn.Position = UDim2.fromOffset(8, 32)
	picBtn.Size = UDim2.new(1, -16, 0, 90)
	picBtn.BackgroundColor3 = Color3.fromRGB(12, 20, 38)
	picBtn.Text = ""
	picBtn.AutoButtonColor = true
	picBtn.BorderSizePixel = 0
	picBtn.Parent = card
	AddCorner(picBtn, 11)
	AddStroke(picBtn, Color3.fromRGB(58, 86, 132), 1, 0.35)

	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.fromScale(1, 1)
	vp.BackgroundTransparency = 1
	vp.Active = false
	vp.Parent = picBtn
	if cfg.FishData then
		PopulateViewport(vp, cfg.FishData, 1.0, 118, true)
	else
		PopulateItemViewport(vp, cfg.ItemKey or "Pellet", true)
	end

	CreateLabel(card, UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 126), cfg.Title or "", 13, TEXT_PRIMARY, true)
	CreateLabel(card, UDim2.new(1, -16, 0, 16), UDim2.fromOffset(8, 147), cfg.SubTitle or "", 11, TEXT_MUTED, false)

	local priceRow = Instance.new("Frame")
	priceRow.Size = UDim2.new(1, -16, 0, 20)
	priceRow.Position = UDim2.fromOffset(8, 166)
	priceRow.BackgroundTransparency = 1
	priceRow.Parent = card
	CreateAssetImage(priceRow, UDim2.fromOffset(18, 18), UDim2.fromOffset(0, 1), cfg.UseStarIcon and "icon_star_gem" or "icon_coin_gold", Enum.ScaleType.Fit)
	CreateLabel(priceRow, UDim2.new(1, -24, 1, 0), UDim2.fromOffset(22, 0), cfg.PriceText or "", 13, GOLD_ACCENT, true)

	local detailBtn = CreateAssetButton(card, UDim2.fromOffset(104, 36), UDim2.fromOffset(8, 191), "รายละเอียด", "btn_blue", Color3.fromRGB(255, 255, 255), 11)
	local buyAssetKey = cfg.BuyBtnAsset or (cfg.IsEquippedOrRed and "btn_red" or (cfg.IsGoldBtn and "btn_gold" or "btn_green"))
	local buyTxtCol = (buyAssetKey == "btn_gold") and Color3.fromRGB(32, 20, 6) or Color3.fromRGB(255, 255, 255)
	local buyBtn = CreateAssetButton(card, UDim2.fromOffset(132, 36), UDim2.new(1, -140, 0, 191), cfg.BuyBtnText or "ซื้อเลย", buyAssetKey, buyTxtCol, 12)

	local openDetailFn = function()
		if cfg.DetailSpec then
			OpenProductDetail(cfg.DetailSpec)
		end
	end
	picBtn.MouseButton1Click:Connect(openDetailFn)
	detailBtn.MouseButton1Click:Connect(openDetailFn)
	buyBtn.MouseButton1Click:Connect(function()
		if cfg.OnQuickBuy then
			cfg.OnQuickBuy()
		end
	end)
end

local function RebuildModalContent(preserveScroll: boolean?)
	if not ModalScroll then
		return
	end
	local savedY = preserveScroll and ModalScroll.CanvasPosition.Y or 0
	ClearModalViewportCache()
	BreedModalTimerLabel = nil
	BreedModalProgressFill = nil
	DailyTimerLabel = nil
	for _, ch in ipairs(ModalScroll:GetChildren()) do
		ch:Destroy()
	end
	if ModalRibbonLabel then
		ModalRibbonLabel.Text = TAB_TITLES[CurrentTab] or "สมุดหมู่บ้านปลากัด"
	end
	for tabName, btn in pairs(TabButtons) do
		local active = (tabName == CurrentTab)
		btn.BackgroundColor3 = active and Color3.fromRGB(54, 138, 245) or GLASS_SOFT
		btn.TextColor3 = active and Color3.fromRGB(255, 255, 255) or TEXT_MUTED
	end

	local isShop = (CurrentTab == "ShopGacha")
	local isFarm = (CurrentTab == "Farm")
	local isMinigames = (CurrentTab == "Minigames")
	local isCustomCanvas = (CurrentTab == "SkillTree" or CurrentTab == "DailyRewards" or CurrentTab == "SettingsCodes" or CurrentTab == "FishIndex")
	if ShopFilterBar then ShopFilterBar.Visible = isShop end
	if FarmSummaryBar then FarmSummaryBar.Visible = isFarm end

	if isShop then
		ModalScroll.Position = UDim2.fromOffset(18, 132)
		ModalScroll.Size = UDim2.new(1, -36, 1, -144)
		for fKey, fBtn in pairs(ShopFilterButtons) do
			local active = (fKey == ShopFilter)
			fBtn.BackgroundColor3 = active and GOLD_ACCENT or GLASS_SOFT
			fBtn.TextColor3 = active and Color3.fromRGB(18, 20, 28) or TEXT_PRIMARY
		end
	elseif isFarm then
		ModalScroll.Position = UDim2.fromOffset(18, 152)
		ModalScroll.Size = UDim2.new(1, -36, 1, -164)
	else
		ModalScroll.Position = UDim2.fromOffset(18, 94)
		ModalScroll.Size = UDim2.new(1, -36, 1, -106)
	end

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 4)
	pad.PaddingRight = UDim.new(0, 8)
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 18)
	pad.Parent = ModalScroll

	if isShop or isFarm or isMinigames then
		local activeLayout = Instance.new("UIGridLayout")
		activeLayout.CellSize = UDim2.fromOffset(264, 238)
		activeLayout.CellPadding = UDim2.fromOffset(12, 12)
		activeLayout.SortOrder = Enum.SortOrder.LayoutOrder
		activeLayout.Parent = ModalScroll
	elseif not isCustomCanvas then
		local activeLayout = Instance.new("UIListLayout")
		activeLayout.Padding = UDim.new(0, 9)
		activeLayout.Parent = ModalScroll
	end

	if not CurrentProfile then
		return
	end

	if CurrentTab == "Inventory" then
		local list = {}
		for _, betta in pairs(CurrentProfile.Bettas) do
			table.insert(list, betta)
		end
		table.sort(list, function(a, b)
			if a.Id == CurrentProfile.EquippedBettaId then return true end
			if b.Id == CurrentProfile.EquippedBettaId then return false end
			if a.Level ~= b.Level then return a.Level > b.Level end
			return a.Name < b.Name
		end)

		for _, betta in ipairs(list) do
			local isEquipped = (betta.Id == CurrentProfile.EquippedBettaId)
			local spec = BettaConfig.Species[betta.Species]
			local rColor, rName = GetRarityColor(betta.Rarity)
			local loc = GetLocationClient(CurrentProfile, betta.Id)
			local locText, locCol = GetLocationDisplay(loc)
			local passiveInfo = betta.Passive and BettaConfig.Passives and BettaConfig.Passives[betta.Passive]
			local ageStage = BettaConfig.GetAgeStage(betta.Care and betta.Care.Age)

			local card = Instance.new("Frame")
			card.Size = UDim2.new(1, -8, 0, 112)
			card.BackgroundColor3 = isEquipped and Color3.fromRGB(28, 48, 82) or GLASS_CARD
			card.BorderSizePixel = 0
			card.Parent = ModalScroll
			AddCorner(card, 14)
			AddStroke(card, isEquipped and GOLD_ACCENT or rColor, isEquipped and 2.0 or 1.3, 0.18)

			local vp = Instance.new("ViewportFrame")
			vp.Size = UDim2.fromOffset(88, 88)
			vp.Position = UDim2.fromOffset(12, 12)
			vp.BackgroundColor3 = Color3.fromRGB(10, 18, 34)
			vp.BorderSizePixel = 0
			vp.Parent = card
			AddCorner(vp, 11)
			PopulateViewport(vp, betta, 0.94, 118, true)

			local badge = CreateLabel(card, UDim2.fromOffset(84, 20), UDim2.fromOffset(110, 10), rName, 11, Color3.fromRGB(14, 18, 26), true, Enum.TextXAlignment.Center)
			badge.BackgroundTransparency = 0
			badge.BackgroundColor3 = rColor
			AddCorner(badge, 6)

			local locBadge = CreateLabel(card, UDim2.fromOffset(98, 20), UDim2.fromOffset(200, 10), locText, 11, Color3.fromRGB(12, 18, 26), true, Enum.TextXAlignment.Center)
			locBadge.BackgroundTransparency = 0
			locBadge.BackgroundColor3 = locCol
			AddCorner(locBadge, 6)

			-- Generous width so Thai fish names never truncate early!
			CreateLabel(card, UDim2.new(1, -555, 0, 24), UDim2.fromOffset(306, 8), string.format("%s  (Lv.%d)", betta.Name, betta.Level), 15, TEXT_PRIMARY, true)
			CreateLabel(card, UDim2.new(1, -355, 0, 18), UDim2.fromOffset(110, 36), string.format("%s (%s) · %s", spec and spec.Name or betta.Species, ageStage, passiveInfo and passiveInfo.Name or ""), 12, TEXT_MUTED, false)
			CreateLabel(card, UDim2.new(1, -355, 0, 18), UDim2.fromOffset(110, 58), string.format("เลือด %d · กัด %d · เกราะ %d · เร็ว %d · คริ %d%%", betta.Stats.HP, betta.Stats.ATK, betta.Stats.DEF, betta.Stats.SPD, math.round((betta.Stats.CRIT or 0.1) * 100)), 12, Color3.fromRGB(165, 228, 255), true)
			CreateLabel(card, UDim2.new(1, -355, 0, 18), UDim2.fromOffset(110, 80), string.format("อิ่ม %d%%  |  อารมณ์ %d%%  |  น้ำใส %d%%", math.floor(betta.Care.Hunger or 0), math.floor(betta.Care.Mood or 0), math.floor(betta.Care.Cleanliness or 95)), 12, Color3.fromRGB(145, 238, 178), false)

			local jarActionText = (loc == "Jar") and "ใส่กลับโหล" or "ตักใส่โหล"
			local jarBtn = CreateButton(card, UDim2.fromOffset(112, 34), UDim2.new(1, -238, 0, 14), jarActionText, (loc == "Jar") and Color3.fromRGB(42, 166, 118) or Color3.fromRGB(48, 142, 218), nil, 12, 9)
			jarBtn.MouseButton1Click:Connect(function()
				if Callbacks.OnScoopOrReturn then Callbacks.OnScoopOrReturn(betta.Id) end
			end)

			local eqBtn = CreateButton(card, UDim2.fromOffset(112, 34), UDim2.new(1, -120, 0, 14), isEquipped and "ตัวหลักอยู่" or "ตั้งตัวหลัก", isEquipped and Color3.fromRGB(46, 156, 92) or Color3.fromRGB(68, 112, 218), nil, 12, 9)
			eqBtn.MouseButton1Click:Connect(function()
				if not isEquipped and Callbacks.OnEquip then Callbacks.OnEquip(betta.Id) end
			end)

			local mult = (BettaConfig.Rarities[betta.Rarity] and BettaConfig.Rarities[betta.Rarity].StatMult) or 1.0
			local sellPrice = math.round((80 + (betta.Level or 1) * 35) * mult)
			local confirmSell = (PendingSellBettaId == betta.Id)
			local sellText = confirmSell and string.format("กดยืนยันขาย? (+%d เหรียญ)", sellPrice) or string.format("ขายปลากัด (+%d เหรียญ)", sellPrice)
			local sellBtn = CreateButton(card, UDim2.fromOffset(230, 34), UDim2.new(1, -238, 0, 58), sellText, confirmSell and Color3.fromRGB(228, 58, 62) or Color3.fromRGB(158, 56, 68), nil, 12, 9)
			sellBtn.MouseButton1Click:Connect(function()
				if PendingSellBettaId == betta.Id then
					PendingSellBettaId = nil
					if Callbacks.OnSellBetta then Callbacks.OnSellBetta(betta.Id) end
				else
					PendingSellBettaId = betta.Id
					RebuildModalContent(true)
				end
			end)
		end

	elseif CurrentTab == "Care" then
		local items = CurrentProfile.Items or {}

		local trainHeader = Instance.new("Frame")
		trainHeader.Size = UDim2.new(1, -8, 0, 72)
		trainHeader.BackgroundColor3 = Color3.fromRGB(18, 44, 72)
		trainHeader.BorderSizePixel = 0
		trainHeader.Parent = ModalScroll
		AddCorner(trainHeader, 13)
		AddStroke(trainHeader, Color3.fromRGB(72, 198, 248), 1.5, 0.15)

		local cleanVp = Instance.new("ViewportFrame")
		cleanVp.Size = UDim2.fromOffset(54, 54)
		cleanVp.Position = UDim2.fromOffset(12, 9)
		cleanVp.BackgroundColor3 = Color3.fromRGB(10, 18, 32)
		cleanVp.BorderSizePixel = 0
		cleanVp.Parent = trainHeader
		AddCorner(cleanVp, 10)
		PopulateItemViewport(cleanVp, "WaterConditioner", true)

		CreateLabel(trainHeader, UDim2.new(1, -255, 0, 24), UDim2.fromOffset(76, 12), "เปลี่ยนน้ำสะอาด & ฝึกปลากัดให้แข็งแกร่ง", 15, GOLD_ACCENT, true)
		CreateLabel(trainHeader, UDim2.new(1, -255, 0, 18), UDim2.fromOffset(76, 38), "น้ำใสช่วยให้ปลาอารมณ์ดี! กดเล่นมินิเกมด้านล่างเพื่อเพิ่มพลังให้ปลาตัวหลัก", 12, TEXT_MUTED, false)
		local cleanBtn = CreateButton(trainHeader, UDim2.fromOffset(156, 42), UDim2.new(1, -170, 0.5, -21), "เปลี่ยนน้ำ 100%", Color3.fromRGB(42, 172, 224), nil, 13, 10)
		cleanBtn.MouseButton1Click:Connect(function()
			if Callbacks.OnCleanTank then Callbacks.OnCleanTank() end
		end)

		local gameColors = {
			Mirror = Color3.fromRGB(228, 96, 52),
			Current = Color3.fromRGB(54, 142, 236),
			Shield = Color3.fromRGB(46, 182, 138),
		}
		local equipped = CurrentProfile.Bettas and CurrentProfile.Bettas[CurrentProfile.EquippedBettaId]
		for _, mKey in ipairs({ "Mirror", "Current", "Shield" }) do
			local tg = BettaConfig.TrainingGames[mKey]
			local gCard = Instance.new("Frame")
			gCard.Size = UDim2.new(1, -8, 0, 82)
			gCard.BackgroundColor3 = GLASS_CARD
			gCard.BorderSizePixel = 0
			gCard.Parent = ModalScroll
			AddCorner(gCard, 12)
			AddStroke(gCard, gameColors[mKey], 1.4, 0.18)

			local gVp = Instance.new("ViewportFrame")
			gVp.Size = UDim2.fromOffset(62, 62)
			gVp.Position = UDim2.fromOffset(12, 10)
			gVp.BackgroundColor3 = Color3.fromRGB(10, 18, 34)
			gVp.BorderSizePixel = 0
			gVp.Parent = gCard
			AddCorner(gVp, 10)
			if equipped then
				PopulateViewport(gVp, equipped, 0.94, 118, true)
			else
				PopulateItemViewport(gVp, "TrainingMirror", true)
			end

			CreateLabel(gCard, UDim2.new(1, -255, 0, 24), UDim2.fromOffset(84, 10), tg.Title, 14, Color3.fromRGB(255, 230, 138), true)
			CreateLabel(gCard, UDim2.new(1, -255, 0, 18), UDim2.fromOffset(84, 35), tg.Description, 12, TEXT_MUTED, false)
			CreateLabel(gCard, UDim2.new(1, -255, 0, 18), UDim2.fromOffset(84, 56), "รางวัล: " .. tg.RewardSummary, 12, Color3.fromRGB(145, 240, 182), true)

			local playBtn = CreateButton(gCard, UDim2.fromOffset(162, 44), UDim2.new(1, -176, 0.5, -22), "เข้าฝึกปลา!", gameColors[mKey], nil, 13, 10)
			playBtn.MouseButton1Click:Connect(function()
				BettaUI.OpenTrainingMinigame(mKey)
			end)
		end

		for _, fKey in ipairs(BettaConfig.FoodOrder) do
			local food = BettaConfig.Foods[fKey]
			local qty = items[fKey] or 0
			local card = Instance.new("Frame")
			card.Size = UDim2.new(1, -8, 0, 74)
			card.BackgroundColor3 = GLASS_CARD
			card.BorderSizePixel = 0
			card.Parent = ModalScroll
			AddCorner(card, 12)
			AddStroke(card, BORDER_SOFT, 1.1, 0.32)

			local fVp = Instance.new("ViewportFrame")
			fVp.Size = UDim2.fromOffset(56, 56)
			fVp.Position = UDim2.fromOffset(12, 9)
			fVp.BackgroundColor3 = Color3.fromRGB(10, 18, 34)
			fVp.BorderSizePixel = 0
			fVp.Parent = card
			AddCorner(fVp, 10)
			PopulateItemViewport(fVp, fKey, true)

			CreateLabel(card, UDim2.new(1, -245, 0, 24), UDim2.fromOffset(78, 12), string.format("%s  (มีอยู่: %d ชิ้น)", food.Name, qty), 14, GOLD_ACCENT, true)
			CreateLabel(card, UDim2.new(1, -245, 0, 18), UDim2.fromOffset(78, 39), food.Description or "", 12, TEXT_MUTED, false)

			local btn = CreateButton(card, UDim2.fromOffset(138, 40), UDim2.new(1, -152, 0.5, -20), (qty > 0) and "ป้อนอาหาร" or string.format("ซื้อป้อน (%d)", food.Price), (qty > 0) and Color3.fromRGB(46, 172, 102) or Color3.fromRGB(212, 142, 42), nil, 13, 10)
			btn.MouseButton1Click:Connect(function()
				if Callbacks.OnFeed then Callbacks.OnFeed(fKey) end
			end)
		end

		for _, iKey in ipairs(BettaConfig.ItemOrder) do
			local item = BettaConfig.Items[iKey]
			local qty = items[iKey] or 0
			local card = Instance.new("Frame")
			card.Size = UDim2.new(1, -8, 0, 74)
			card.BackgroundColor3 = GLASS_CARD
			card.BorderSizePixel = 0
			card.Parent = ModalScroll
			AddCorner(card, 12)
			AddStroke(card, BORDER_SOFT, 1.1, 0.32)

			local iVp = Instance.new("ViewportFrame")
			iVp.Size = UDim2.fromOffset(56, 56)
			iVp.Position = UDim2.fromOffset(12, 9)
			iVp.BackgroundColor3 = Color3.fromRGB(10, 18, 34)
			iVp.BorderSizePixel = 0
			iVp.Parent = card
			AddCorner(iVp, 10)
			PopulateItemViewport(iVp, iKey, true)

			CreateLabel(card, UDim2.new(1, -245, 0, 24), UDim2.fromOffset(78, 12), string.format("%s  (มีอยู่: %d ชิ้น)", item.Name, qty), 14, Color3.fromRGB(165, 228, 255), true)
			CreateLabel(card, UDim2.new(1, -245, 0, 18), UDim2.fromOffset(78, 39), item.Description, 12, TEXT_MUTED, false)

			local btn = CreateButton(card, UDim2.fromOffset(138, 40), UDim2.new(1, -152, 0.5, -20), (qty > 0) and "ใช้งานเลย" or string.format("ซื้อใช้ (%d)", item.Price), (qty > 0) and Color3.fromRGB(58, 136, 236) or Color3.fromRGB(212, 142, 42), nil, 13, 10)
			btn.MouseButton1Click:Connect(function()
				if Callbacks.OnUseItem then Callbacks.OnUseItem(iKey) end
			end)
		end

	elseif CurrentTab == "Breeding" then
		local b = CurrentProfile.Breeding or { Status = "Idle" }
		local statusBox = Instance.new("Frame")
		statusBox.Size = UDim2.new(1, -8, 0, 144)
		statusBox.BackgroundColor3 = Color3.fromRGB(28, 30, 58)
		statusBox.BorderSizePixel = 0
		statusBox.Parent = ModalScroll
		AddCorner(statusBox, 14)
		AddStroke(statusBox, Color3.fromRGB(242, 138, 178), 1.6, 0.15)

		if b.Status == "Breeding" or b.Status == "Ready" then
			local p1 = b.Parent1Id and CurrentProfile.Bettas[b.Parent1Id]
			local p2 = b.Parent2Id and CurrentProfile.Bettas[b.Parent2Id]
			CreateLabel(statusBox, UDim2.new(1, -220, 0, 26), UDim2.fromOffset(16, 12), string.format("คู่ผสมพันธุ์: %s  +  %s", p1 and p1.Name or "พ่อพันธุ์", p2 and p2.Name or "แม่พันธุ์"), 15, Color3.fromRGB(255, 188, 218), true)

			if b.Status == "Ready" then
				CreateLabel(statusBox, UDim2.new(1, -220, 0, 22), UDim2.fromOffset(16, 44), "ลูกปลากัดฟักออกจากไข่แล้ว! กดปุ่มสีเขียวเพื่อรับลูกปลาเข้าฟาร์ม!", 13, Color3.fromRGB(122, 248, 172), true)
				local _, fill = CreateBar(statusBox, UDim2.new(1, -230, 0, 18), UDim2.fromOffset(16, 78), Color3.fromRGB(64, 224, 138))
				fill.Size = UDim2.fromScale(1, 1)

				local collectBtn = CreateButton(statusBox, UDim2.fromOffset(184, 52), UDim2.new(1, -198, 0, 20), "รับลูกปลากัด!", Color3.fromRGB(46, 188, 112), nil, 15, 11)
				collectBtn.MouseButton1Click:Connect(function()
					if Callbacks.OnCollectBreeding then Callbacks.OnCollectBreeding() end
				end)
			else
				local rem = math.max(0, (b.HatchAt or 0) - os.time())
				BreedModalTimerLabel = CreateLabel(statusBox, UDim2.new(1, -220, 0, 22), UDim2.fromOffset(16, 44), string.format("กำลังฟักไข่ในตู้เพาะพันธุ์... เหลืออีก %d วินาที", rem), 13, Color3.fromRGB(165, 228, 255), true)
				local _, fill = CreateBar(statusBox, UDim2.new(1, -230, 0, 18), UDim2.fromOffset(16, 78), Color3.fromRGB(242, 128, 178))
				BreedModalProgressFill = fill
				UpdateDynamicBreedingUI()
			end

			local cancelBtn = CreateButton(statusBox, UDim2.fromOffset(184, 34), UDim2.new(1, -198, 0, 86), "ยกเลิกการผสมพันธุ์", Color3.fromRGB(168, 58, 68), nil, 12, 9)
			cancelBtn.MouseButton1Click:Connect(function()
				if Callbacks.OnCancelBreeding then Callbacks.OnCancelBreeding() end
			end)
		else
			local p1 = BreedParent1Id and CurrentProfile.Bettas[BreedParent1Id]
			local p2 = BreedParent2Id and CurrentProfile.Bettas[BreedParent2Id]
			local hasHeater = CurrentProfile.FarmUpgrades and CurrentProfile.FarmUpgrades.HasHeater

			-- 2 Live 3D Parent Preview Slots!
			for idx, pSpec in ipairs({
				{ Fish = p1, X = 14, Label = "พ่อพันธุ์", EmptyTxt = "กดเลือกพ่อพันธุ์ด้านล่าง", Col = Color3.fromRGB(248, 152, 68) },
				{ Fish = p2, X = 304, Label = "แม่พันธุ์", EmptyTxt = "กดเลือกแม่พันธุ์ด้านล่าง", Col = Color3.fromRGB(68, 172, 252) },
			}) do
				local slotBox = Instance.new("Frame")
				slotBox.Position = UDim2.fromOffset(pSpec.X, 14)
				slotBox.Size = UDim2.fromOffset(278, 116)
				slotBox.BackgroundColor3 = Color3.fromRGB(18, 26, 48)
				slotBox.BorderSizePixel = 0
				slotBox.Parent = statusBox
				AddCorner(slotBox, 12)
				AddStroke(slotBox, pSpec.Col, 1.4, 0.25)

				local vp = Instance.new("ViewportFrame")
				vp.Size = UDim2.fromOffset(88, 88)
				vp.Position = UDim2.fromOffset(10, 14)
				vp.BackgroundColor3 = Color3.fromRGB(10, 16, 30)
				vp.BorderSizePixel = 0
				vp.Parent = slotBox
				AddCorner(vp, 10)
				if pSpec.Fish then
					PopulateViewport(vp, pSpec.Fish, 0.96, 118, true)
				end

				CreateLabel(slotBox, UDim2.fromOffset(162, 22), UDim2.fromOffset(106, 18), pSpec.Label, 13, pSpec.Col, true)
				CreateLabel(slotBox, UDim2.fromOffset(162, 42), UDim2.fromOffset(106, 44), pSpec.Fish and string.format("%s (Lv.%d)", pSpec.Fish.Name, pSpec.Fish.Level) or pSpec.EmptyTxt, 12, pSpec.Fish and TEXT_PRIMARY or TEXT_MUTED, pSpec.Fish ~= nil).TextWrapped = true
				local _ = idx
			end

			CreateLabel(statusBox, UDim2.fromOffset(204, 22), UDim2.new(1, -214, 0, 18), string.format("เวลาฟักไข่: %d วินาที", hasHeater and 8 or 15), 12, Color3.fromRGB(152, 240, 188), true, Enum.TextXAlignment.Center)
			local startBtn = CreateButton(statusBox, UDim2.fromOffset(204, 62), UDim2.new(1, -214, 0, 52), "เริ่มเพาะพันธุ์!\n(ใช้ 150 เหรียญ)", (p1 and p2) and Color3.fromRGB(46, 184, 112) or Color3.fromRGB(68, 82, 108), nil, 14, 12)
			startBtn.MouseButton1Click:Connect(function()
				if BreedParent1Id and BreedParent2Id and Callbacks.OnStartBreeding then
					Callbacks.OnStartBreeding(BreedParent1Id, BreedParent2Id)
				else
					BettaUI.ShowToast("เลือกพ่อพันธุ์ 1 ตัว และแม่พันธุ์ 1 ตัวจากรายการด้านล่างก่อนนะ!", true)
				end
			end)
		end

		local list = {}
		for _, betta in pairs(CurrentProfile.Bettas) do
			table.insert(list, betta)
		end
		table.sort(list, function(a, c) return a.Level > c.Level end)

		for _, betta in ipairs(list) do
			local rColor, rName = GetRarityColor(betta.Rarity)
			local isP1 = (betta.Id == BreedParent1Id)
			local isP2 = (betta.Id == BreedParent2Id)
			local row = Instance.new("Frame")
			row.Size = UDim2.new(1, -8, 0, 66)
			row.BackgroundColor3 = (isP1 or isP2) and Color3.fromRGB(32, 54, 86) or GLASS_CARD
			row.BorderSizePixel = 0
			row.Parent = ModalScroll
			AddCorner(row, 11)
			AddStroke(row, isP1 and Color3.fromRGB(255, 148, 72) or (isP2 and Color3.fromRGB(72, 178, 255) or rColor), 1.3, 0.25)

			local vp = Instance.new("ViewportFrame")
			vp.Size = UDim2.fromOffset(50, 50)
			vp.Position = UDim2.fromOffset(10, 8)
			vp.BackgroundColor3 = Color3.fromRGB(10, 18, 34)
			vp.BorderSizePixel = 0
			vp.Parent = row
			AddCorner(vp, 8)
			PopulateViewport(vp, betta, 0.9, 118, true)

			CreateLabel(row, UDim2.new(1, -320, 0, 22), UDim2.fromOffset(70, 10), string.format("[%s] %s (Lv.%d)", rName, betta.Name, betta.Level), 13, TEXT_PRIMARY, true)
			CreateLabel(row, UDim2.new(1, -320, 0, 18), UDim2.fromOffset(70, 35), string.format("เลือด %d · กัด %d · เกราะ %d · เร็ว %d", betta.Stats.HP, betta.Stats.ATK, betta.Stats.DEF, betta.Stats.SPD), 12, TEXT_MUTED, false)

			local b1 = CreateButton(row, UDim2.fromOffset(112, 38), UDim2.new(1, -238, 0.5, -19), isP1 and "พ่อพันธุ์ ✓" or "เลือกพ่อพันธุ์", isP1 and Color3.fromRGB(238, 132, 52) or GLASS_SOFT, nil, 12, 9)
			b1.MouseButton1Click:Connect(function()
				if BreedParent2Id == betta.Id then BreedParent2Id = nil end
				BreedParent1Id = isP1 and nil or betta.Id
				RebuildModalContent(true)
			end)

			local b2 = CreateButton(row, UDim2.fromOffset(112, 38), UDim2.new(1, -118, 0.5, -19), isP2 and "แม่พันธุ์ ✓" or "เลือกแม่พันธุ์", isP2 and Color3.fromRGB(58, 156, 245) or GLASS_SOFT, nil, 12, 9)
			b2.MouseButton1Click:Connect(function()
				if BreedParent1Id == betta.Id then BreedParent1Id = nil end
				BreedParent2Id = isP2 and nil or betta.Id
				RebuildModalContent(true)
			end)
		end

	elseif CurrentTab == "ShopGacha" then
		local stockMap = CurrentProfile.Items or {}
		local showFish = (ShopFilter == "All" or ShopFilter == "Fish")
		local showFood = (ShopFilter == "All" or ShopFilter == "Food")
		local showItem = (ShopFilter == "All" or ShopFilter == "Item")
		local showTrail = (ShopFilter == "All" or ShopFilter == "Trail")
		local orderIdx = 0

		if showFish then
			orderIdx += 1
			local pCost = BettaConfig.Constants.GachaCostPoints or 100
			local cCost = BettaConfig.Constants.GachaCostCoins or 300
			BuildShopProductCard(ModalScroll, {
				Order = orderIdx,
				BadgeText = "ไข่สุ่มกาชา",
				RightTag = "ลุ้นระดับเทพเจ้า",
				AccentColor = Color3.fromRGB(186, 112, 255),
				ItemKey = "GachaEgg",
				Title = "สุ่มไข่ปลากัดหายาก",
				SubTitle = "สุ่มได้ครบ 6 สายพันธุ์สุดเท่",
				PriceText = string.format("%d แต้ม / %d เหรียญ", pCost, cCost),
				BuyBtnText = "สุ่มเลย!",
				BuyBtnColor = Color3.fromRGB(142, 72, 235),
				OnQuickBuy = function()
					if Callbacks.OnRollGacha then
						local useType = ((CurrentProfile.Points or 0) >= pCost) and "Points" or "Coins"
						Callbacks.OnRollGacha(useType)
					end
				end,
				DetailSpec = {
					Kind = "Gacha",
					ItemKey = "GachaEgg",
					AccentColor = Color3.fromRGB(186, 112, 255),
					CategoryText = "ไข่สุ่มกาชา",
					StockText = string.format("แต้มดาว: %d", CurrentProfile.Points or 0),
					Title = "สุ่มไข่ปลากัดลึกลับ",
					Description = "เปิดไข่ลุ้นรับปลากัด 6 สายพันธุ์ พร้อมพลังพิเศษประจำตัว ลุ้นระดับตำนานและเทพเจ้า!",
					StatsText = "ปลากัดหม้อ · ฮาล์ฟมูน · คราวน์เทล · ลายคาร์พ · ยักษ์ · กาแล็กซี่",
					PriceText = string.format("%d แต้มดาว  หรือ  %d เหรียญ", pCost, cCost),
				},
			})

			for _, spKey in ipairs(BettaConfig.SpeciesOrder) do
				orderIdx += 1
				local spec = BettaConfig.Species[spKey]
				local rColor, rName = GetRarityColor(spec.DefaultRarity)
				local pInfo = spec.DefaultPassive and BettaConfig.Passives and BettaConfig.Passives[spec.DefaultPassive]
				local fishSample = { Name = spKey, Species = spKey, Color = SHOP_SPECIES_COLORS[spKey] or { R = 232, G = 86, B = 108 } }

				BuildShopProductCard(ModalScroll, {
					Order = orderIdx,
					BadgeText = rName,
					RightTag = pInfo and pInfo.Name or "",
					AccentColor = rColor,
					FishData = fishSample,
					Title = spec.Name,
					SubTitle = string.format("เลือด %d · กัด %d · เร็ว %d", spec.BaseStats.HP, spec.BaseStats.ATK, spec.BaseStats.SPD),
					PriceText = string.format("%d เหรียญ", spec.Price),
					BuyBtnText = "รับเลี้ยง",
					BuyBtnColor = Color3.fromRGB(232, 152, 42),
					BuyBtnTextColor = Color3.fromRGB(18, 20, 26),
					OnQuickBuy = function()
						if Callbacks.OnBuy then Callbacks.OnBuy(spKey, "") end
					end,
					DetailSpec = {
						Kind = "Fish",
						SpeciesKey = spKey,
						FishData = fishSample,
						UnitPrice = spec.Price,
						AccentColor = rColor,
						CategoryText = rName,
						StockText = pInfo and pInfo.Name or "",
						Title = spec.Name,
						Description = spec.Description,
						StatsText = string.format("เลือด %d · กัด %d · เกราะ %d · เร็ว %d | %s", spec.BaseStats.HP, spec.BaseStats.ATK, spec.BaseStats.DEF, spec.BaseStats.SPD, pInfo and pInfo.Description or ""),
						PriceText = string.format("%d เหรียญ", spec.Price),
					},
				})
			end
		end

		if showFood then
			for _, key in ipairs(BettaConfig.FoodOrder) do
				orderIdx += 1
				local f = BettaConfig.Foods[key]
				local ownedQty = stockMap[key] or 0
				BuildShopProductCard(ModalScroll, {
					Order = orderIdx,
					BadgeText = "อาหารปลา",
					RightTag = string.format("มี: %d", ownedQty),
					AccentColor = Color3.fromRGB(68, 214, 138),
					ItemKey = key,
					Title = f.Name,
					SubTitle = string.format("อิ่ม +%d · อารมณ์ +%d · EXP +%d", f.HungerRestore, f.MoodRestore, f.ExpGain),
					PriceText = string.format("%d เหรียญ", f.Price),
					BuyBtnText = "ซื้อ 1 ชิ้น",
					BuyBtnColor = Color3.fromRGB(48, 166, 98),
					OnQuickBuy = function()
						if Callbacks.OnBuyItem then Callbacks.OnBuyItem(key, 1) end
					end,
					DetailSpec = {
						Kind = "FoodItem",
						ItemKey = key,
						UnitPrice = f.Price,
						AccentColor = Color3.fromRGB(68, 214, 138),
						CategoryText = "อาหารปลากัด",
						StockText = string.format("ในกระเป๋า: %d", ownedQty),
						Title = f.Name,
						Description = f.Description or "อาหารบำรุงปลากัด",
						StatsText = string.format("อิ่ม +%d%% · อารมณ์ +%d%% · EXP +%d", f.HungerRestore, f.MoodRestore, f.ExpGain),
						PriceText = string.format("ชิ้นละ %d เหรียญ", f.Price),
					},
				})
			end
		end

		if showItem then
			for _, key in ipairs(BettaConfig.ItemOrder) do
				orderIdx += 1
				local it = BettaConfig.Items[key]
				local ownedQty = stockMap[key] or 0
				BuildShopProductCard(ModalScroll, {
					Order = orderIdx,
					BadgeText = "ของบำรุง",
					RightTag = string.format("มี: %d", ownedQty),
					AccentColor = Color3.fromRGB(78, 178, 255),
					ItemKey = key,
					Title = it.Name,
					SubTitle = it.Description,
					PriceText = string.format("%d เหรียญ", it.Price),
					BuyBtnText = "ซื้อ 1 ชิ้น",
					BuyBtnColor = Color3.fromRGB(58, 132, 236),
					OnQuickBuy = function()
						if Callbacks.OnBuyItem then Callbacks.OnBuyItem(key, 1) end
					end,
					DetailSpec = {
						Kind = "FoodItem",
						ItemKey = key,
						UnitPrice = it.Price,
						AccentColor = Color3.fromRGB(78, 178, 255),
						CategoryText = "ยาบำรุง & สกิล",
						StockText = string.format("ในกระเป๋า: %d", ownedQty),
						Title = it.Name,
						Description = it.Description,
						StatsText = string.format("EXP +%d · กดใช้ในแท็บ อาหาร & ยา", it.ExpGain or 0),
						PriceText = string.format("ชิ้นละ %d เหรียญ", it.Price),
					},
				})
			end
		end

		if showTrail then
			local ownedTrails = CurrentProfile.OwnedTrails or {}
			local eqTrail = CurrentProfile.EquippedTrail or ""
			for _, tKey in ipairs(BettaConfig.TrailOrder or {}) do
				local tr = BettaConfig.Trails and BettaConfig.Trails[tKey]
				if tr then
					orderIdx += 1
					local isOwned = (ownedTrails[tKey] == true)
					local isEq = (eqTrail == tKey)
					local accent = Color3.fromRGB(tr.Color1[1], tr.Color1[2], tr.Color1[3])
					local btnLabel = isEq and "ถอดเส้นแสง" or (isOwned and "สวมใส่เลย" or "ปลดล็อก")

					BuildShopProductCard(ModalScroll, {
						Order = orderIdx,
						BadgeText = "เส้นแสงวิ่งไว",
						RightTag = isEq and "กำลังสวมใส่" or (isOwned and "มีแล้ว" or string.format("วิ่งไว +%d", tr.SpeedBonus or 4)),
						AccentColor = accent,
						ItemKey = "Trail_" .. tKey,
						Title = tr.Name,
						SubTitle = tr.Description,
						PriceText = isOwned and "ปลดล็อกแล้ว" or string.format("%d เหรียญ", tr.Price),
						BuyBtnText = btnLabel,
						BuyBtnColor = isEq and Color3.fromRGB(186, 64, 74) or (isOwned and Color3.fromRGB(48, 166, 102) or Color3.fromRGB(142, 72, 238)),
						OnQuickBuy = function()
							if Callbacks.OnEquipTrail then Callbacks.OnEquipTrail(tKey) end
						end,
						DetailSpec = {
							Kind = "Trail",
							TrailKey = tKey,
							ItemKey = "Trail_" .. tKey,
							Owned = isOwned,
							Equipped = isEq,
							AccentColor = accent,
							CategoryText = "เส้นแสง Simulator",
							StockText = isEq and "กำลังสวมใส่อยู่" or (isOwned and "เป็นเจ้าของแล้ว" or "ยังไม่ปลดล็อก"),
							Title = tr.Name,
							Description = tr.Description,
							StatsText = string.format("เพิ่มความเร็ววิ่งในหมู่บ้าน +%d หน่วย พร้อมเอฟเฟกต์แสงออร่า!", tr.SpeedBonus or 4),
							PriceText = isOwned and "ปลดล็อกถาวรแล้ว" or string.format("ราคา %d เหรียญ", tr.Price),
							BuyBtnText = isEq and "ถอดเส้นแสงออก" or (isOwned and "สวมใส่เส้นแสงนี้" or string.format("ปลดล็อกและสวมใส่ (%d เหรียญ)", tr.Price)),
						},
					})
				end
			end
		end

	elseif CurrentTab == "SkillTree" then
		-- Official Page 2 & Page 9 Hexagon Skill Tree + Right Inspector Panel!
		local skillTreeState = CurrentProfile.SkillTree or {}
		local myStars = CurrentProfile.Points or 0

		local rootHolder = Instance.new("Frame")
		rootHolder.Size = UDim2.fromOffset(822, 434)
		rootHolder.BackgroundTransparency = 1
		rootHolder.Parent = ModalScroll

		local graphBox = Instance.new("Frame")
		graphBox.Size = UDim2.fromOffset(532, 430)
		graphBox.Position = UDim2.fromOffset(0, 0)
		graphBox.BackgroundColor3 = Color3.fromRGB(12, 22, 44)
		graphBox.BorderSizePixel = 0
		graphBox.ClipsDescendants = true
		graphBox.Parent = rootHolder
		AddCorner(graphBox, 16)
		AddStroke(graphBox, Color3.fromRGB(72, 118, 192), 1.5, 0.22)
		AddGradient(graphBox, Color3.fromRGB(20, 34, 66), Color3.fromRGB(10, 16, 32), 90)

		CreateLabel(graphBox, UDim2.new(1, -24, 0, 22), UDim2.fromOffset(14, 8), "แตะช่องหกเหลี่ยมเพื่อดูระดับและผลโบนัส (ทอง = มีสกิล · มรกต = อัปได้ทันที · โลหะ = ล็อก)", 11, TEXT_MUTED, true)

		local inspector = Instance.new("Frame")
		inspector.Size = UDim2.fromOffset(280, 430)
		inspector.Position = UDim2.fromOffset(542, 0)
		inspector.BackgroundColor3 = Color3.fromRGB(16, 28, 54)
		inspector.BorderSizePixel = 0
		inspector.Parent = rootHolder
		AddCorner(inspector, 16)
		AddStroke(inspector, GOLD_ACCENT, 1.6, 0.18)
		AddGradient(inspector, Color3.fromRGB(24, 40, 74), Color3.fromRGB(12, 20, 38), 90)

		local colCenter = { [1] = 56, [2] = 160, [3] = 268, [4] = 376, [5] = 476 }
		local rowCenter = { [1] = 104, [2] = 218, [3] = 332 }
		local slotSize = 86

		local function checkPrereqMet(nd)
			if not nd then
				return false, ""
			end
			if nd.Requires then
				local reqCfg = BettaConfig.SkillTree[nd.Requires]
				local ok = BettaConfig.GetSkillLevel(skillTreeState, nd.Requires) >= 1
				return ok, string.format("ต้องมี '%s' Lv.1", reqCfg and reqCfg.Name or nd.Requires)
			elseif nd.RequiresAny then
				local names = {}
				local anyOk = false
				for _, rk in ipairs(nd.RequiresAny) do
					local rc = BettaConfig.SkillTree[rk]
					table.insert(names, rc and rc.Name or rk)
					if BettaConfig.GetSkillLevel(skillTreeState, rk) >= 1 then
						anyOk = true
					end
				end
				return anyOk, "ต้องมี " .. table.concat(names, " หรือ ") .. " Lv.1"
			end
			return true, "จุดเริ่มต้นสายหลัก (ปลดล็อกได้ทันที)"
		end

		local function drawBeam(c1: number, r1: number, c2: number, r2: number, isLit: boolean)
			local x1, y1 = colCenter[c1], rowCenter[r1]
			local x2, y2 = colCenter[c2], rowCenter[r2]
			local dx, dy = x2 - x1, y2 - y1
			local len = math.sqrt(dx * dx + dy * dy)
			local line = Instance.new("Frame")
			line.AnchorPoint = Vector2.new(0.5, 0.5)
			line.Position = UDim2.fromOffset((x1 + x2) * 0.5, (y1 + y2) * 0.5)
			line.Size = UDim2.fromOffset(len, isLit and 6 or 4)
			line.Rotation = math.deg(math.atan2(dy, dx))
			line.BackgroundColor3 = isLit and GOLD_ACCENT or Color3.fromRGB(54, 76, 118)
			line.BorderSizePixel = 0
			line.ZIndex = 2
			line.Parent = graphBox
			AddCorner(line, 3)
		end

		-- Center Egg -> FeedMaster -> Branches -> GrandBreeder
		drawBeam(1, 2, 2, 2, true)
		drawBeam(2, 2, 3, 1, BettaConfig.GetSkillLevel(skillTreeState, "FeedMaster") >= 1)
		drawBeam(2, 2, 3, 3, BettaConfig.GetSkillLevel(skillTreeState, "FeedMaster") >= 1)
		drawBeam(3, 1, 4, 1, BettaConfig.GetSkillLevel(skillTreeState, "PondMaster") >= 1)
		drawBeam(3, 3, 4, 3, BettaConfig.GetSkillLevel(skillTreeState, "TrainerPro") >= 1)
		drawBeam(4, 1, 5, 2, BettaConfig.GetSkillLevel(skillTreeState, "ArenaFury") >= 1)
		drawBeam(4, 3, 5, 2, BettaConfig.GetSkillLevel(skillTreeState, "DragonScales") >= 1)

		local function createHexSlot(nodeKey: string, cx: number, cy: number, iconKey: string, frameKey: string, isLockedDim: boolean, captionText: string, subPillText: string)
			-- Page 9 Exact Layering: Transparent ImageButton hit-area -> 56% centered Icon -> 100% centered Hex Frame!
			local slotBtn = Instance.new("ImageButton")
			slotBtn.Name = "HexSlot_" .. nodeKey
			slotBtn.AnchorPoint = Vector2.new(0.5, 0.5)
			slotBtn.Position = UDim2.fromOffset(cx, cy)
			slotBtn.Size = UDim2.fromOffset(slotSize, slotSize)
			slotBtn.BackgroundTransparency = 1
			slotBtn.AutoButtonColor = false
			slotBtn.ZIndex = 4
			slotBtn.Parent = graphBox

			if SelectedSkillNodeKey == nodeKey then
				local selRing = Instance.new("Frame")
				selRing.AnchorPoint = Vector2.new(0.5, 0.5)
				selRing.Position = UDim2.fromScale(0.5, 0.5)
				selRing.Size = UDim2.fromOffset(slotSize + 8, slotSize + 8)
				selRing.BackgroundTransparency = 1
				selRing.ZIndex = 3
				selRing.Parent = slotBtn
				AddCorner(selRing, 48)
				AddStroke(selRing, Color3.fromRGB(255, 244, 152), 2.2, 0.15)
			end

			local innerIcon = CreateAssetImage(slotBtn, UDim2.fromScale(0.56, 0.56), UDim2.fromScale(0.5, 0.5), iconKey, Enum.ScaleType.Fit, 5)
			innerIcon.AnchorPoint = Vector2.new(0.5, 0.5)
			if isLockedDim then
				innerIcon.ImageColor3 = Color3.fromRGB(115, 125, 148)
			end

			local hexFrame = CreateAssetImage(slotBtn, UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5), frameKey, Enum.ScaleType.Fit, 6)
			hexFrame.AnchorPoint = Vector2.new(0.5, 0.5)

			local pill = CreateLabel(graphBox, UDim2.fromOffset(60, 16), UDim2.fromOffset(cx - 30, cy + 36), subPillText, 10, Color3.fromRGB(255, 248, 214), true, Enum.TextXAlignment.Center)
			pill.BackgroundTransparency = 0.15
			pill.BackgroundColor3 = Color3.fromRGB(14, 22, 38)
			pill.ZIndex = 7
			AddCorner(pill, 6)

			local cap = CreateLabel(graphBox, UDim2.fromOffset(96, 16), UDim2.fromOffset(cx - 48, cy + 53), captionText, 10, isLockedDim and TEXT_MUTED or TEXT_PRIMARY, true, Enum.TextXAlignment.Center)
			cap.ZIndex = 7

			slotBtn.Activated:Connect(function()
				SelectedSkillNodeKey = nodeKey
				RebuildModalContent(true)
			end)
		end

		-- 1) Center Golden Egg Core Node (Always Gold Frame per Page 2 rule!)
		local totalLevels = 0
		local maxTotalLevels = 0
		for _, k in ipairs(BettaConfig.SkillTreeOrder or {}) do
			local c = BettaConfig.SkillTree[k]
			totalLevels += BettaConfig.GetSkillLevel(skillTreeState, k)
			maxTotalLevels += ((c and c.MaxLevel) or 3)
		end
		createHexSlot("CenterEgg", colCenter[1], rowCenter[2], "skill_center_egg", "hex_frame_gold", false, "ไข่ทองแกนกลาง", string.format("%d/%d", totalLevels, maxTotalLevels))

		-- 2) All 6 Skill Tree Nodes
		for _, nKey in ipairs(BettaConfig.SkillTreeOrder or {}) do
			local nd = BettaConfig.SkillTree[nKey]
			if nd then
				local curLv = BettaConfig.GetSkillLevel(skillTreeState, nKey)
				local maxLv = nd.MaxLevel or 3
				local prereqOk = checkPrereqMet(nd)
				local nextCost = (curLv < maxLv) and ((nd.Costs and nd.Costs[curLv + 1]) or nd.CostPoints or 100) or 0
				local canUpgradeNow = prereqOk and (curLv < maxLv) and (myStars >= nextCost)

				-- Exact Page 2 Frame Priority:
				-- Active Emerald if immediately upgradeable -> Gold if already owned -> Locked otherwise!
				local frameAsset = "hex_frame_locked"
				local dimIcon = false
				if canUpgradeNow then
					frameAsset = "hex_frame_active"
				elseif curLv > 0 then
					frameAsset = "hex_frame_gold"
				else
					frameAsset = "hex_frame_locked"
					dimIcon = true
				end

				createHexSlot(
					nKey,
					colCenter[nd.Col] or 160,
					rowCenter[nd.Row] or 218,
					nd.IconKey or "skill_feed_master",
					frameAsset,
					dimIcon,
					nd.Name,
					string.format("Lv.%d/%d", curLv, maxLv)
				)
			end
		end

		-- 3) Populate Right-Hand Inspector Panel for SelectedSkillNodeKey
		if SelectedSkillNodeKey == "CenterEgg" or not BettaConfig.SkillTree[SelectedSkillNodeKey] then
			local bigSlot = Instance.new("Frame")
			bigSlot.AnchorPoint = Vector2.new(0.5, 0)
			bigSlot.Position = UDim2.new(0.5, 0, 0, 18)
			bigSlot.Size = UDim2.fromOffset(96, 96)
			bigSlot.BackgroundTransparency = 1
			bigSlot.Parent = inspector
			local ic = CreateAssetImage(bigSlot, UDim2.fromScale(0.56, 0.56), UDim2.fromScale(0.5, 0.5), "skill_center_egg", Enum.ScaleType.Fit, 4)
			ic.AnchorPoint = Vector2.new(0.5, 0.5)
			local fr = CreateAssetImage(bigSlot, UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5), "hex_frame_gold", Enum.ScaleType.Fit, 5)
			fr.AnchorPoint = Vector2.new(0.5, 0.5)

			CreateLabel(inspector, UDim2.new(1, -24, 0, 24), UDim2.fromOffset(12, 122), "ไข่ทองแกนกลางหมู่บ้าน", 16, GOLD_ACCENT, true, Enum.TextXAlignment.Center)
			CreateLabel(inspector, UDim2.new(1, -24, 0, 20), UDim2.fromOffset(12, 148), string.format("ความคืบหน้าผังสกิลรวม: %d / %d ระดับ", totalLevels, maxTotalLevels), 12, Color3.fromRGB(152, 232, 255), true, Enum.TextXAlignment.Center)

			local infoLbl = CreateLabel(inspector, UDim2.new(1, -28, 0, 96), UDim2.fromOffset(14, 178), "จุดกำเนิดพรสวรรค์เซียนปลากัดไทย! ใช้แต้มดาวคริสตัลจากมินิเกม ภารกิจ สมุดสายพันธุ์ และการประลอง เพื่ออัปเกรดสกิลติดตัวถาวรสูงสุดช่องละ 3 ระดับ", 12, TEXT_PRIMARY, false)
			infoLbl.TextWrapped = true
			infoLbl.TextYAlignment = Enum.TextYAlignment.Top

			local starBox = Instance.new("Frame")
			starBox.Size = UDim2.new(1, -28, 0, 38)
			starBox.Position = UDim2.fromOffset(14, 290)
			starBox.BackgroundColor3 = Color3.fromRGB(12, 22, 42)
			starBox.BorderSizePixel = 0
			starBox.Parent = inspector
			AddCorner(starBox, 10)
			AddStroke(starBox, Color3.fromRGB(88, 198, 255), 1.2, 0.25)
			CreateAssetImage(starBox, UDim2.fromOffset(24, 24), UDim2.fromOffset(10, 7), "icon_star_gem", Enum.ScaleType.Fit)
			CreateLabel(starBox, UDim2.new(1, -44, 1, 0), UDim2.fromOffset(40, 0), string.format("แต้มดาวคงเหลือ: %d แต้ม", myStars), 13, Color3.fromRGB(148, 228, 255), true)

			local goFirstBtn = CreateAssetButton(inspector, UDim2.new(1, -28, 0, 46), UDim2.fromOffset(14, 348), "ดูสกิลแรก: มือทองนักป้อน", "btn_gold", Color3.fromRGB(32, 20, 6), 13)
			goFirstBtn.Activated:Connect(function()
				SelectedSkillNodeKey = "FeedMaster"
				RebuildModalContent(true)
			end)
		else
			local nd = BettaConfig.SkillTree[SelectedSkillNodeKey]
			local curLv = BettaConfig.GetSkillLevel(skillTreeState, SelectedSkillNodeKey)
			local maxLv = nd.MaxLevel or 3
			local prereqOk, prereqTxt = checkPrereqMet(nd)
			local nextLv = math.min(maxLv, curLv + 1)
			local nextCost = (curLv < maxLv) and ((nd.Costs and nd.Costs[nextLv]) or nd.CostPoints or 100) or 0
			local canUpgradeNow = prereqOk and (curLv < maxLv) and (myStars >= nextCost)
			local frameAsset = canUpgradeNow and "hex_frame_active" or ((curLv > 0) and "hex_frame_gold" or "hex_frame_locked")

			local bigSlot = Instance.new("Frame")
			bigSlot.AnchorPoint = Vector2.new(0.5, 0)
			bigSlot.Position = UDim2.new(0.5, 0, 0, 14)
			bigSlot.Size = UDim2.fromOffset(92, 92)
			bigSlot.BackgroundTransparency = 1
			bigSlot.Parent = inspector
			local ic = CreateAssetImage(bigSlot, UDim2.fromScale(0.56, 0.56), UDim2.fromScale(0.5, 0.5), nd.IconKey or "skill_feed_master", Enum.ScaleType.Fit, 4)
			ic.AnchorPoint = Vector2.new(0.5, 0.5)
			if curLv == 0 and not canUpgradeNow then
				ic.ImageColor3 = Color3.fromRGB(125, 135, 158)
			end
			local fr = CreateAssetImage(bigSlot, UDim2.fromScale(1, 1), UDim2.fromScale(0.5, 0.5), frameAsset, Enum.ScaleType.Fit, 5)
			fr.AnchorPoint = Vector2.new(0.5, 0.5)

			CreateLabel(inspector, UDim2.new(1, -20, 0, 24), UDim2.fromOffset(10, 110), nd.Name, 16, GOLD_ACCENT, true, Enum.TextXAlignment.Center)
			CreateLabel(inspector, UDim2.new(1, -20, 0, 18), UDim2.fromOffset(10, 134), string.format("ระดับปัจจุบัน: Lv.%d / %d (เพดานสูงสุด %d)", curLv, maxLv, maxLv), 12, Color3.fromRGB(152, 232, 255), true, Enum.TextXAlignment.Center)

			local descLbl = CreateLabel(inspector, UDim2.new(1, -24, 0, 42), UDim2.fromOffset(12, 158), nd.Description, 11, TEXT_MUTED, false)
			descLbl.TextWrapped = true
			descLbl.TextYAlignment = Enum.TextYAlignment.Top

			local curEffectTxt = (curLv > 0 and nd.BonusLabels and nd.BonusLabels[curLv]) and ("ผลปัจจุบัน: " .. nd.BonusLabels[curLv]) or "ผลปัจจุบัน: ยังไม่ได้ปลดล็อก (Lv.0)"
			local nextEffectTxt = (curLv < maxLv and nd.BonusLabels and nd.BonusLabels[nextLv]) and ("ระดับถัดไป (Lv." .. nextLv .. "): " .. nd.BonusLabels[nextLv]) or "อัปเกรดเต็มเพดานสูงสุดแล้ว!"

			CreateLabel(inspector, UDim2.new(1, -24, 0, 20), UDim2.fromOffset(12, 206), curEffectTxt, 12, (curLv > 0) and Color3.fromRGB(112, 248, 168) or TEXT_MUTED, true)
			CreateLabel(inspector, UDim2.new(1, -24, 0, 20), UDim2.fromOffset(12, 228), nextEffectTxt, 12, GOLD_ACCENT, true)
			CreateLabel(inspector, UDim2.new(1, -24, 0, 20), UDim2.fromOffset(12, 252), "เงื่อนไข: " .. prereqTxt, 11, prereqOk and Color3.fromRGB(152, 236, 192) or Color3.fromRGB(255, 162, 162), false)

			local costBox = Instance.new("Frame")
			costBox.Size = UDim2.new(1, -24, 0, 36)
			costBox.Position = UDim2.fromOffset(12, 282)
			costBox.BackgroundColor3 = Color3.fromRGB(12, 20, 38)
			costBox.BorderSizePixel = 0
			costBox.Parent = inspector
			AddCorner(costBox, 9)
			AddStroke(costBox, Color3.fromRGB(88, 198, 255), 1.2, 0.3)
			CreateAssetImage(costBox, UDim2.fromOffset(22, 22), UDim2.fromOffset(10, 7), "icon_star_gem", Enum.ScaleType.Fit)
			local costMsg = (curLv >= maxLv) and "สำเร็จครบทุกระดับแล้ว!"
				or ((myStars >= nextCost) and string.format("ใช้ %d แต้มดาว (มี %d)", nextCost, myStars) or string.format("ใช้ %d แต้มดาว (ขาดอีก %d)", nextCost, nextCost - myStars))
			CreateLabel(costBox, UDim2.new(1, -40, 1, 0), UDim2.fromOffset(36, 0), costMsg, 12, Color3.fromRGB(165, 232, 255), true)

			local btnText = (curLv >= maxLv) and "เต็มระดับสูงสุด ✓"
				or (canUpgradeNow and string.format("ยืนยันอัปเกรด Lv.%d", nextLv) or (not prereqOk and "ยังไม่ผ่านเงื่อนไข" or "แต้มดาวไม่พอ"))
			local btnAsset = (curLv >= maxLv) and "btn_gold" or (canUpgradeNow and "btn_green" or "btn_blue")
			local btnTxtCol = (btnAsset == "btn_gold") and Color3.fromRGB(32, 20, 6) or Color3.fromRGB(255, 255, 255)
			local upgBtn, upgLbl = CreateAssetButton(inspector, UDim2.new(1, -24, 0, 48), UDim2.fromOffset(12, 332), btnText, btnAsset, btnTxtCol, 13)
			upgBtn.Activated:Connect(function()
				if SkillUpgradeBusy or curLv >= maxLv then
					return
				end
				if not prereqOk or myStars < nextCost then
					BettaUI.ShowToast(not prereqOk and prereqTxt or string.format("แต้มดาวไม่พอ! ขาดอีก %d แต้ม", nextCost - myStars), true)
					return
				end
				SkillUpgradeBusy = true
				upgLbl.Text = "กำลังอัปเกรด..."
				if Callbacks.OnUnlockSkillNode then
					Callbacks.OnUnlockSkillNode(SelectedSkillNodeKey)
				end
				task.delay(0.45, function()
					SkillUpgradeBusy = false
				end)
			end)
		end

	elseif CurrentTab == "Farm" then
		local u = CurrentProfile.FarmUpgrades or { TankLevel = 1, HasFilter = false, HasPlants = false, HasAutoFeeder = false, HasHeater = false, Theme = "Teak" }
		local slotsCount = (u.TankLevel >= 3) and 10 or ((u.TankLevel == 2) and 8 or 6)
		local activeBonuses = {}
		if u.HasFilter then table.insert(activeBonuses, "เครื่องกรองน้ำใส") end
		if u.HasPlants then table.insert(activeBonuses, "ไม้น้ำ +15% EXP") end
		if u.HasAutoFeeder then table.insert(activeBonuses, "เครื่องให้อาหาร") end
		if u.HasHeater then table.insert(activeBonuses, "โคมไฟอุ่นน้ำ") end
		local bonusText = (#activeBonuses > 0) and table.concat(activeBonuses, " · ") or "ยังไม่มีอุปกรณ์เสริม"

		if FarmSummaryBar then
			local tLbl = FarmSummaryBar:FindFirstChild("TitleLbl")
			local sLbl = FarmSummaryBar:FindFirstChild("SubLbl")
			if tLbl then tLbl.Text = string.format("ฟาร์มส่วนตัวของคุณ: ระดับ %d (เปิดโหลเลี้ยง %d / 10 ใบ)", u.TankLevel or 1, slotsCount) end
			if sLbl then sLbl.Text = "อุปกรณ์ที่ติดตั้งแล้ว: " .. bonusText end
		end

		local orderIdx = 0
		local orderList = BettaConfig.FarmUpgradeOrder or { "TankLevel2", "TankLevel3", "WaterFilter", "AquaticPlants", "AutoFeeder", "HeaterLamp" }
		for _, upgKey in ipairs(orderList) do
			local cfg = BettaConfig.FarmUpgrades[upgKey]
			if cfg then
				orderIdx += 1
				local owned = (upgKey == "TankLevel2" and (u.TankLevel or 1) >= 2)
					or (upgKey == "TankLevel3" and (u.TankLevel or 1) >= 3)
					or (upgKey == "WaterFilter" and u.HasFilter)
					or (upgKey == "AquaticPlants" and u.HasPlants)
					or (upgKey == "AutoFeeder" and u.HasAutoFeeder)
					or (upgKey == "HeaterLamp" and u.HasHeater)

				BuildShopProductCard(ModalScroll, {
					Order = orderIdx,
					BadgeText = "อัปเกรดฟาร์ม",
					RightTag = owned and "ติดตั้งแล้ว" or "พร้อมอัปเกรด",
					AccentColor = owned and Color3.fromRGB(72, 214, 138) or GOLD_ACCENT,
					ItemKey = upgKey,
					Title = cfg.Name,
					SubTitle = cfg.Description,
					PriceText = owned and "ติดตั้งเรียบร้อย" or string.format("%d เหรียญ", cfg.Price),
					BuyBtnText = owned and "ติดตั้งแล้ว" or "อัปเกรดเลย",
					BuyBtnColor = owned and Color3.fromRGB(48, 152, 92) or Color3.fromRGB(58, 132, 236),
					OnQuickBuy = function()
						if not owned and Callbacks.OnBuyFarmUpgrade then Callbacks.OnBuyFarmUpgrade(upgKey) end
					end,
					DetailSpec = {
						Kind = "FarmUpgrade",
						UpgradeKey = upgKey,
						ItemKey = upgKey,
						Owned = owned,
						AccentColor = owned and Color3.fromRGB(72, 214, 138) or GOLD_ACCENT,
						CategoryText = "อัปเกรดฟาร์ม",
						StockText = owned and "ติดตั้งแล้ว" or "ยังไม่ได้ติดตั้ง",
						Title = cfg.Name,
						Description = cfg.Description,
						StatsText = "ติดตั้งอัตโนมัติในฟาร์มส่วนตัวของคุณทันที",
						PriceText = owned and "เป็นเจ้าของแล้ว" or string.format("ราคา %d เหรียญ", cfg.Price),
						BuyBtnText = string.format("ซื้อและติดตั้ง (%d เหรียญ)", cfg.Price),
					},
				})
			end
		end

		for _, thKey in ipairs({ "Teak", "Neon", "Zen" }) do
			orderIdx += 1
			local th = BettaConfig.FarmThemes[thKey]
			local active = (u.Theme == thKey)
			BuildShopProductCard(ModalScroll, {
				Order = orderIdx,
				BadgeText = "สีธีมฟาร์ม",
				RightTag = active and "ใช้อยู่" or "",
				AccentColor = active and GOLD_ACCENT or Color3.fromRGB(172, 112, 255),
				ItemKey = "Theme_" .. thKey,
				Title = th.Name,
				SubTitle = "ตกแต่งสีพื้นไม้และขอบรั้วฟาร์มส่วนตัว",
				PriceText = (th.Price == 0) and "ฟรี" or string.format("%d เหรียญ", th.Price),
				BuyBtnText = active and "ใช้อยู่" or ((th.Price == 0) and "เปลี่ยนฟรี" or "เปลี่ยนสีธีม"),
				BuyBtnColor = active and Color3.fromRGB(48, 152, 92) or Color3.fromRGB(132, 78, 212),
				OnQuickBuy = function()
					if not active and Callbacks.OnBuyFarmUpgrade then Callbacks.OnBuyFarmUpgrade("Theme_" .. thKey) end
				end,
				DetailSpec = {
					Kind = "FarmUpgrade",
					UpgradeKey = "Theme_" .. thKey,
					ItemKey = "Theme_" .. thKey,
					Owned = active,
					AccentColor = Color3.fromRGB(172, 112, 255),
					CategoryText = "สีธีมฟาร์ม",
					StockText = active and "กำลังใช้งาน" or "พร้อมเปลี่ยน",
					Title = "ธีมฟาร์ม: " .. th.Name,
					Description = "ตกแต่งฟาร์มปลากัดส่วนตัวของคุณให้สวยงามโดดเด่นในหมู่บ้าน",
					StatsText = "แสดงผลในฟาร์มทันที",
					PriceText = (th.Price == 0) and "ฟรี" or string.format("ราคา %d เหรียญ", th.Price),
					BuyBtnText = (th.Price == 0) and "เปลี่ยนธีมฟรี" or string.format("เปลี่ยนธีม (%d เหรียญ)", th.Price),
				},
			})
		end

	elseif CurrentTab == "Minigames" then
		local equipped = CurrentProfile.Bettas and CurrentProfile.Bettas[CurrentProfile.EquippedBettaId]
		local orderList = BettaConfig.MinigameOrder or { "Mirror", "Current", "Shield", "NetCatch", "MemoryPearl", "LuckyWheel" }
		for idx, mKey in ipairs(orderList) do
			local tg = BettaConfig.TrainingGames and BettaConfig.TrainingGames[mKey]
			if tg then
				local rgb = tg.AccentRGB or { 80, 160, 240 }
				local accentCol = Color3.fromRGB(rgb[1], rgb[2], rgb[3])

				local card = Instance.new("Frame")
				card.BackgroundColor3 = GLASS_CARD
				card.BorderSizePixel = 0
				card.LayoutOrder = idx
				card.Parent = ModalScroll
				AddCorner(card, 14)
				AddStroke(card, accentCol, 1.4, 0.18)
				AddGradient(card, Color3.fromRGB(28, 42, 70), Color3.fromRGB(16, 24, 42), 90)

				local badge = CreateLabel(card, UDim2.fromOffset(92, 20), UDim2.fromOffset(8, 8), tg.Badge or "มินิเกม", 10, Color3.fromRGB(14, 18, 26), true, Enum.TextXAlignment.Center)
				badge.BackgroundTransparency = 0
				badge.BackgroundColor3 = accentCol
				AddCorner(badge, 6)

				local vpBox = Instance.new("Frame")
				vpBox.Position = UDim2.fromOffset(8, 32)
				vpBox.Size = UDim2.new(1, -16, 0, 86)
				vpBox.BackgroundColor3 = Color3.fromRGB(12, 24, 48)
				vpBox.BorderSizePixel = 0
				vpBox.Parent = card
				AddCorner(vpBox, 11)
				AddStroke(vpBox, Color3.fromRGB(64, 102, 158), 1, 0.35)

				local vp = Instance.new("ViewportFrame")
				vp.Size = UDim2.fromScale(1, 1)
				vp.BackgroundTransparency = 1
				vp.Active = false
				vp.Parent = vpBox
				if mKey == "LuckyWheel" then
					PopulateItemViewport(vp, "GachaEgg", true)
				elseif mKey == "NetCatch" then
					PopulateViewport(vp, { Name = "GoldenWild", Species = "KoiGalaxy", Color = { R = 255, G = 204, B = 58 } }, 1.0, 118, true)
				else
					PopulateViewport(vp, equipped or { Name = "Preview", Species = "Halfmoon", Color = { R = 52, G = 168, B = 248 } }, 1.0, 118, true)
				end

				CreateLabel(card, UDim2.new(1, -16, 0, 22), UDim2.fromOffset(8, 122), tg.Title or mKey, 13, TEXT_PRIMARY, true)
				CreateLabel(card, UDim2.new(1, -16, 0, 16), UDim2.fromOffset(8, 144), tg.Description or "", 11, TEXT_MUTED, false)
				CreateLabel(card, UDim2.new(1, -16, 0, 18), UDim2.fromOffset(8, 164), tg.RewardSummary or "", 11, GOLD_ACCENT, true)

				local playBtn = CreateButton(card, UDim2.new(1, -16, 0, 38), UDim2.fromOffset(8, 190), (mKey == "LuckyWheel") and "หมุนวงล้อนำโชค!" or "เล่นมินิเกมนี้!", accentCol, (mKey == "LuckyWheel") and Color3.fromRGB(18, 20, 28) or Color3.fromRGB(255, 255, 255), 13, 10)
				playBtn.MouseButton1Click:Connect(function()
					if mKey == "LuckyWheel" then
						BettaUI.OpenLuckyWheel()
					else
						BettaUI.OpenTrainingMinigame(mKey)
					end
				end)
			end
		end

	elseif CurrentTab == "DailyRewards" then
		-- Page 7 Official 7-Day Daily Login Rewards Screen (Days 1-6 ui_daily_giftbox + Day 7 ui_day7_chest)
		local dl = CurrentProfile.DailyLogin or { CurrentDay = 1, NextClaimAt = 0, TotalClaimed = 0 }
		local curDay = math.clamp(dl.CurrentDay or 1, 1, 7)
		local canClaimToday = (os.time() >= (dl.NextClaimAt or 0))

		local root = Instance.new("Frame")
		root.Size = UDim2.fromOffset(824, 434)
		root.BackgroundTransparency = 1
		root.Parent = ModalScroll

		local topBar = Instance.new("Frame")
		topBar.Size = UDim2.fromOffset(822, 48)
		topBar.BackgroundColor3 = Color3.fromRGB(16, 28, 54)
		topBar.BorderSizePixel = 0
		topBar.Parent = root
		AddCorner(topBar, 12)
		AddStroke(topBar, GOLD_ACCENT, 1.4, 0.22)
		CreateLabel(topBar, UDim2.fromOffset(420, 24), UDim2.fromOffset(16, 12), string.format("เช็กชื่อรับรางวัลรายวัน 7 วัน (สะสมรับแล้ว %d ครั้ง)", dl.TotalClaimed or 0), 14, GOLD_ACCENT, true)
		DailyTimerLabel = CreateLabel(topBar, UDim2.fromOffset(370, 24), UDim2.new(1, -384, 0, 12), "", 12, Color3.fromRGB(112, 248, 168), true, Enum.TextXAlignment.Right)
		UpdateDynamicBreedingUI()

		-- Days 1-6 Grid (3 cols x 2 rows)
		local rewards = BettaConfig.DailyRewards or {}
		for d = 1, 6 do
			local rCfg = rewards[d]
			if rCfg then
				local col = (d - 1) % 3
				local row = math.floor((d - 1) / 3)
				local isPast = (d < curDay)
				local isCurrent = (d == curDay)
				local claimable = isCurrent and canClaimToday

				local card = Instance.new("Frame")
				card.Size = UDim2.fromOffset(166, 182)
				card.Position = UDim2.fromOffset(col * 176, 58 + row * 190)
				card.BackgroundColor3 = claimable and Color3.fromRGB(24, 46, 78) or (isPast and Color3.fromRGB(16, 30, 44) or GLASS_CARD)
				card.BorderSizePixel = 0
				card.Parent = root
				AddCorner(card, 14)
				AddStroke(card, claimable and GOLD_ACCENT or (isPast and Color3.fromRGB(72, 208, 142) or BORDER_SOFT), claimable and 2.2 or 1.3, 0.18)

				local statusTxt = isPast and "รับแล้ว ✓" or (claimable and "รับได้!" or (isCurrent and "รอเวลา" or "ยังไม่ถึงวัน"))
				local statusCol = isPast and Color3.fromRGB(72, 214, 142) or (claimable and GOLD_ACCENT or Color3.fromRGB(64, 88, 128))
				local badge = CreateLabel(card, UDim2.fromOffset(78, 18), UDim2.new(1, -86, 0, 7), statusTxt, 10, (claimable or isPast) and Color3.fromRGB(16, 20, 28) or TEXT_PRIMARY, true, Enum.TextXAlignment.Center)
				badge.BackgroundTransparency = 0
				badge.BackgroundColor3 = statusCol
				AddCorner(badge, 6)

				CreateLabel(card, UDim2.fromOffset(68, 18), UDim2.fromOffset(10, 7), rCfg.Title, 12, GOLD_ACCENT, true)

				local giftImg = CreateAssetImage(card, UDim2.fromOffset(68, 68), UDim2.new(0.5, 0, 0, 28), "ui_daily_giftbox", Enum.ScaleType.Fit)
				giftImg.AnchorPoint = Vector2.new(0.5, 0)
				if not isCurrent and not isPast then
					giftImg.ImageColor3 = Color3.fromRGB(168, 182, 210)
				end

				CreateLabel(card, UDim2.new(1, -12, 0, 18), UDim2.fromOffset(6, 98), rCfg.RewardName, 12, TEXT_PRIMARY, true, Enum.TextXAlignment.Center)
				CreateLabel(card, UDim2.new(1, -12, 0, 16), UDim2.fromOffset(6, 116), rCfg.AmountText, 11, GOLD_ACCENT, true, Enum.TextXAlignment.Center)

				if claimable then
					local cBtn, cLbl = CreateAssetButton(card, UDim2.new(1, -20, 0, 34), UDim2.fromOffset(10, 138), "กดรับของ!", "btn_green", Color3.fromRGB(255, 255, 255), 12)
					local clicked = false
					cBtn.Activated:Connect(function()
						if clicked then return end
						clicked = true
						cLbl.Text = "กำลังรับ..."
						if Callbacks.OnClaimDailyReward then
							Callbacks.OnClaimDailyReward()
						end
					end)
				else
					CreateLabel(card, UDim2.new(1, -16, 0, 26), UDim2.fromOffset(8, 142), isPast and "เช็กชื่อสำเร็จแล้ว" or "ล็อกอินต่อเนื่องเพื่อรับ", 10, TEXT_MUTED, false, Enum.TextXAlignment.Center)
				end
			end
		end

		-- Day 7 Grand Chest Showcase Card (ui_day7_chest + btn_gold!)
		local d7 = rewards[7] or { Title = "วันที่ 7 พิเศษ!", RewardName = "ไข่ปลากัดหายาก", AmountText = "สุ่มปลากัด Rare+ ฟรี!" }
		local d7Ready = (curDay == 7) and canClaimToday
		local d7Card = Instance.new("Frame")
		d7Card.Size = UDim2.fromOffset(292, 372)
		d7Card.Position = UDim2.fromOffset(530, 58)
		d7Card.BackgroundColor3 = Color3.fromRGB(28, 36, 68)
		d7Card.BorderSizePixel = 0
		d7Card.Parent = root
		AddCorner(d7Card, 16)
		AddStroke(d7Card, GOLD_ACCENT, 2.2, 0.1)
		AddGradient(d7Card, Color3.fromRGB(44, 54, 96), Color3.fromRGB(18, 24, 46), 90)

		CreateLabel(d7Card, UDim2.new(1, -20, 0, 26), UDim2.fromOffset(10, 12), "รางวัลใหญ่ประจำวันที่ 7!", 16, GOLD_ACCENT, true, Enum.TextXAlignment.Center)
		CreateLabel(d7Card, UDim2.new(1, -20, 0, 18), UDim2.fromOffset(10, 38), d7Ready and "สถานะ: รับได้ทันที!" or string.format("ความคืบหน้า: วันที่ %d / 7", curDay), 12, d7Ready and Color3.fromRGB(112, 248, 168) or Color3.fromRGB(165, 224, 255), true, Enum.TextXAlignment.Center)

		local chestImg = CreateAssetImage(d7Card, UDim2.fromOffset(146, 146), UDim2.new(0.5, 0, 0, 66), "ui_day7_chest", Enum.ScaleType.Fit)
		chestImg.AnchorPoint = Vector2.new(0.5, 0)

		CreateLabel(d7Card, UDim2.new(1, -24, 0, 24), UDim2.fromOffset(12, 220), "ไข่ปลากัดหายาก + 1,500 เหรียญ", 15, Color3.fromRGB(255, 236, 138), true, Enum.TextXAlignment.Center)
		local subD7 = CreateLabel(d7Card, UDim2.new(1, -28, 0, 42), UDim2.fromOffset(14, 246), "การันตีสุ่มปลากัดระดับ หายาก (Rare) ขึ้นไป จนถึง มังกรทองเทพเจ้า พร้อมฉากเปิดไข่สุดอลังการ!", 11, TEXT_PRIMARY, false, Enum.TextXAlignment.Center)
		subD7.TextWrapped = true

		local d7BtnTxt = d7Ready and "เปิดหีบรับไข่หายาก!" or string.format("สะสมให้ครบวันที่ 7 (%d/7)", curDay)
		local d7Btn, d7Lbl = CreateAssetButton(d7Card, UDim2.new(1, -32, 0, 50), UDim2.fromOffset(16, 304), d7BtnTxt, d7Ready and "btn_gold" or "btn_blue", d7Ready and Color3.fromRGB(32, 20, 6) or Color3.fromRGB(255, 255, 255), 13)
		local d7Clicked = false
		d7Btn.Activated:Connect(function()
			if not d7Ready then
				BettaUI.ShowToast(string.format("เช็กชื่อให้ครบ 7 วันเพื่อเปิดหีบรางวัลใหญ่นะ! (ตอนนี้วันที่ %d/7)", curDay), true)
				return
			end
			if d7Clicked then return end
			d7Clicked = true
			d7Lbl.Text = "กำลังเปิดหีบ..."
			if Callbacks.OnClaimDailyReward then
				Callbacks.OnClaimDailyReward()
			end
		end)

	elseif CurrentTab == "FishIndex" then
		-- Page 7 Official Betta Index / Species Collection Book (Dark silhouette for undiscovered, Star Gem milestones!)
		local discovered = CurrentProfile.DiscoveredSpecies or {}
		local claimedIdx = CurrentProfile.ClaimedIndexRewards or {}
		local order = BettaConfig.SpeciesOrder or {}
		local foundCount = 0
		for _, spKey in ipairs(order) do
			if discovered[spKey] then
				foundCount += 1
			end
		end

		local gridRows = math.max(2, math.ceil(#order / 4))
		local gridHeight = gridRows * 218
		local root = Instance.new("Frame")
		root.Size = UDim2.fromOffset(824, 68 + gridHeight)
		root.BackgroundTransparency = 1
		root.Parent = ModalScroll

		local headerBar = Instance.new("Frame")
		headerBar.Size = UDim2.fromOffset(822, 52)
		headerBar.BackgroundColor3 = Color3.fromRGB(16, 28, 54)
		headerBar.BorderSizePixel = 0
		headerBar.Parent = root
		AddCorner(headerBar, 12)
		AddStroke(headerBar, Color3.fromRGB(88, 198, 255), 1.4, 0.22)
		CreateAssetImage(headerBar, UDim2.fromOffset(38, 38), UDim2.fromOffset(10, 7), "nav_fish_book", Enum.ScaleType.Fit)
		CreateLabel(headerBar, UDim2.fromOffset(360, 22), UDim2.fromOffset(56, 6), string.format("สมุดสะสมสายพันธุ์ปลากัด: ค้นพบแล้ว %d / %d สายพันธุ์", foundCount, #order), 14, GOLD_ACCENT, true)
		CreateLabel(headerBar, UDim2.fromOffset(380, 18), UDim2.fromOffset(56, 28), "ค้นพบสายพันธุ์ใหม่จากการสุ่มไข่ เพาะพันธุ์ หรือร้านค้า เพื่อรับแต้มดาวคริสตัลฟรี!", 11, TEXT_MUTED, false)
		local _, progFill = CreateBar(headerBar, UDim2.fromOffset(220, 16), UDim2.new(1, -236, 0.5, -8), Color3.fromRGB(64, 218, 148), string.format("%d%%", math.round((foundCount / math.max(1, #order)) * 100)), 11)
		progFill.Size = UDim2.fromScale(math.clamp(foundCount / math.max(1, #order), 0, 1), 1)

		local gridHolder = Instance.new("Frame")
		gridHolder.Position = UDim2.fromOffset(0, 62)
		gridHolder.Size = UDim2.fromOffset(822, gridHeight)
		gridHolder.BackgroundTransparency = 1
		gridHolder.Parent = root

		local gLayout = Instance.new("UIGridLayout")
		gLayout.CellSize = UDim2.fromOffset(196, 206)
		gLayout.CellPadding = UDim2.fromOffset(12, 12)
		gLayout.SortOrder = Enum.SortOrder.LayoutOrder
		gLayout.Parent = gridHolder

		for idx, spKey in ipairs(order) do
			local spec = BettaConfig.Species[spKey]
			if spec then
				local isFound = (discovered[spKey] == true)
				local isClaimed = (claimedIdx[spKey] == true)
				local rColor, rName = GetRarityColor(spec.DefaultRarity)
				local rewardStars = spec.IndexReward or 60

				local card = Instance.new("Frame")
				card.LayoutOrder = idx
				card.BackgroundColor3 = isFound and GLASS_CARD or Color3.fromRGB(14, 20, 34)
				card.BorderSizePixel = 0
				card.Parent = gridHolder
				AddCorner(card, 14)
				AddStroke(card, isFound and rColor or Color3.fromRGB(52, 64, 92), 1.5, 0.18)

				local rBadge = CreateLabel(card, UDim2.fromOffset(78, 18), UDim2.fromOffset(8, 8), rName, 10, Color3.fromRGB(14, 18, 26), true, Enum.TextXAlignment.Center)
				rBadge.BackgroundTransparency = 0
				rBadge.BackgroundColor3 = isFound and rColor or Color3.fromRGB(92, 104, 128)
				AddCorner(rBadge, 6)

				CreateLabel(card, UDim2.fromOffset(92, 18), UDim2.new(1, -100, 0, 8), isFound and "ค้นพบแล้ว" or "ยังไม่พบ", 10, isFound and Color3.fromRGB(118, 248, 172) or TEXT_MUTED, true, Enum.TextXAlignment.Right)

				local vpBox = Instance.new("Frame")
				vpBox.Size = UDim2.new(1, -16, 0, 82)
				vpBox.Position = UDim2.fromOffset(8, 30)
				vpBox.BackgroundColor3 = Color3.fromRGB(10, 16, 30)
				vpBox.BorderSizePixel = 0
				vpBox.Parent = card
				AddCorner(vpBox, 10)

				local vp = Instance.new("ViewportFrame")
				vp.Size = UDim2.fromScale(1, 1)
				vp.BackgroundTransparency = 1
				vp.Parent = vpBox
				local sigCol = spec.SignatureColor or SHOP_SPECIES_COLORS[spKey] or { R = 220, G = 70, B = 90 }
				PopulateViewport(vp, { Name = spKey, Species = spKey, Color = sigCol }, 0.98, 118, isFound)
				if not isFound then
					-- Dark shadow silhouette for undiscovered species (Page 7 rule!)
					vp.Ambient = Color3.fromRGB(0, 0, 0)
					vp.LightColor = Color3.fromRGB(0, 0, 0)
					vp.ImageColor3 = Color3.fromRGB(18, 26, 44)
				end

				CreateLabel(card, UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 116), isFound and spec.Name or "??? สายพันธุ์ปริศนา", 12, isFound and TEXT_PRIMARY or TEXT_MUTED, true)
				CreateLabel(card, UDim2.new(1, -16, 0, 16), UDim2.fromOffset(8, 136), isFound and string.format("HP %d · กัด %d · เร็ว %d", spec.BaseStats.HP, spec.BaseStats.ATK, spec.BaseStats.SPD) or "สุ่มไข่หรือผสมพันธุ์เพื่อปลดล็อก", 10, TEXT_MUTED, false)

				if isFound and not isClaimed then
					local claimRow = Instance.new("Frame")
					claimRow.Size = UDim2.new(1, -16, 0, 38)
					claimRow.Position = UDim2.fromOffset(8, 158)
					claimRow.BackgroundTransparency = 1
					claimRow.Parent = card
					local cBtn, cLbl = CreateAssetButton(claimRow, UDim2.fromScale(1, 1), UDim2.new(), string.format("รับ +%d แต้มดาว", rewardStars), "btn_gold", Color3.fromRGB(32, 20, 6), 12)
					CreateAssetImage(cBtn, UDim2.fromOffset(20, 20), UDim2.fromOffset(8, 9), "icon_star_gem", Enum.ScaleType.Fit, 5)
					local busy = false
					cBtn.Activated:Connect(function()
						if busy then return end
						busy = true
						cLbl.Text = "กำลังรับ..."
						if Callbacks.OnClaimIndexReward then
							Callbacks.OnClaimIndexReward(spKey)
						end
					end)
				else
					local statusLbl = CreateLabel(card, UDim2.new(1, -16, 0, 32), UDim2.fromOffset(8, 162), isClaimed and string.format("รับโบนัส +%d แต้มดาวแล้ว ✓", rewardStars) or string.format("รางวัลค้นพบ: +%d แต้มดาว", rewardStars), 11, isClaimed and Color3.fromRGB(98, 236, 162) or Color3.fromRGB(148, 218, 255), true, Enum.TextXAlignment.Center)
					statusLbl.BackgroundTransparency = 0.25
					statusLbl.BackgroundColor3 = Color3.fromRGB(12, 20, 38)
					AddCorner(statusLbl, 8)
				end
			end
		end

	elseif CurrentTab == "SettingsCodes" then
		-- Page 8 Official Audio/Graphics Settings & Promo Code Redemption Screen
		local st = CurrentProfile.Settings or { SoundVolume = 80, LowFX = false, ShowHelper = true }
		local curVol = math.clamp(math.floor(tonumber(st.SoundVolume) or 80), 0, 100)
		local lowFX = (st.LowFX == true)
		local showHelp = (st.ShowHelper ~= false)

		local root = Instance.new("Frame")
		root.Size = UDim2.fromOffset(824, 434)
		root.BackgroundTransparency = 1
		root.Parent = ModalScroll

		-- Left Panel: Audio & Mobile FX Settings
		local setCard = Instance.new("Frame")
		setCard.Size = UDim2.fromOffset(404, 428)
		setCard.Position = UDim2.fromOffset(0, 0)
		setCard.BackgroundColor3 = Color3.fromRGB(16, 28, 54)
		setCard.BorderSizePixel = 0
		setCard.Parent = root
		AddCorner(setCard, 16)
		AddStroke(setCard, BORDER_SOFT, 1.5, 0.2)

		CreateAssetImage(setCard, UDim2.fromOffset(36, 36), UDim2.fromOffset(14, 12), "nav_settings_gear", Enum.ScaleType.Fit)
		CreateLabel(setCard, UDim2.new(1, -68, 0, 24), UDim2.fromOffset(58, 14), "ตั้งค่าเสียงและเอฟเฟกต์กราฟิก", 15, GOLD_ACCENT, true)
		CreateLabel(setCard, UDim2.new(1, -68, 0, 16), UDim2.fromOffset(58, 36), "เปลี่ยนผลทันทีและบันทึกติดโปรไฟล์อัตโนมัติ", 11, TEXT_MUTED, false)

		CreateLabel(setCard, UDim2.new(1, -32, 0, 22), UDim2.fromOffset(16, 70), string.format("ระดับเสียงในเกม: %d%%", curVol), 13, TEXT_PRIMARY, true)
		local _, volFill = CreateBar(setCard, UDim2.new(1, -32, 0, 16), UDim2.fromOffset(16, 96), Color3.fromRGB(64, 192, 255))
		volFill.Size = UDim2.fromScale(curVol / 100, 1)

		for idx, vPct in ipairs({ 0, 25, 50, 75, 100 }) do
			local active = (curVol == vPct)
			local vBtn = CreateButton(setCard, UDim2.fromOffset(68, 32), UDim2.fromOffset(16 + (idx - 1) * 76, 120), string.format("%d%%", vPct), active and GOLD_ACCENT or GLASS_SOFT, active and Color3.fromRGB(18, 20, 28) or TEXT_PRIMARY, 12, 8)
			vBtn.MouseButton1Click:Connect(function()
				local nextSettings = { SoundVolume = vPct, LowFX = lowFX, ShowHelper = showHelp }
				if CurrentProfile then CurrentProfile.Settings = nextSettings end
				if Callbacks.OnSaveSettings then Callbacks.OnSaveSettings(nextSettings) end
				RebuildModalContent(true)
			end)
		end

		CreateLabel(setCard, UDim2.new(1, -32, 0, 22), UDim2.fromOffset(16, 174), "ลดแสงหมุนและอนุภาค (ลื่นไหลสำหรับมือถือ)", 13, TEXT_PRIMARY, true)
		CreateLabel(setCard, UDim2.new(1, -32, 0, 18), UDim2.fromOffset(16, 196), lowFX and "สถานะ: เปิดโหมดประหยัดกราฟิกอยู่" or "สถานะ: แสดงเอฟเฟกต์แสงและอนุภาคเต็มรูปแบบ", 11, TEXT_MUTED, false)
		local fxBtn = CreateAssetButton(setCard, UDim2.new(1, -32, 0, 44), UDim2.fromOffset(16, 220), lowFX and "เปิดโหมดลื่นไหลอยู่ (กดเพื่อปิด)" or "เปิดโหมดประหยัดเอฟเฟกต์มือถือ", lowFX and "btn_green" or "btn_blue", Color3.fromRGB(255, 255, 255), 12)
		fxBtn.Activated:Connect(function()
			local nextSettings = { SoundVolume = curVol, LowFX = not lowFX, ShowHelper = showHelp }
			if CurrentProfile then CurrentProfile.Settings = nextSettings end
			if Callbacks.OnSaveSettings then Callbacks.OnSaveSettings(nextSettings) end
			RebuildModalContent(true)
		end)

		CreateLabel(setCard, UDim2.new(1, -32, 0, 22), UDim2.fromOffset(16, 284), "แถบคำแนะนำวิธีเล่นเหนือเมนูด้านล่าง", 13, TEXT_PRIMARY, true)
		local helpBtn = CreateAssetButton(setCard, UDim2.new(1, -32, 0, 44), UDim2.fromOffset(16, 312), showHelp and "กำลังแสดงคำแนะนำ (กดเพื่อซ่อน)" or "ซ่อนคำแนะนำอยู่ (กดเพื่อแสดง)", showHelp and "btn_green" or "btn_blue", Color3.fromRGB(255, 255, 255), 12)
		helpBtn.Activated:Connect(function()
			IsHelperHidden = false
			local nextSettings = { SoundVolume = curVol, LowFX = lowFX, ShowHelper = not showHelp }
			if CurrentProfile then CurrentProfile.Settings = nextSettings end
			if Callbacks.OnSaveSettings then Callbacks.OnSaveSettings(nextSettings) end
			RenderHeaderAndPanel()
			RebuildModalContent(true)
		end)

		-- Right Panel: Promo Code Redemption (icon_promo_ticket + TextBox + btn_gold!)
		local codeCard = Instance.new("Frame")
		codeCard.Size = UDim2.fromOffset(408, 428)
		codeCard.Position = UDim2.fromOffset(416, 0)
		codeCard.BackgroundColor3 = Color3.fromRGB(16, 28, 54)
		codeCard.BorderSizePixel = 0
		codeCard.Parent = root
		AddCorner(codeCard, 16)
		AddStroke(codeCard, GOLD_ACCENT, 1.5, 0.2)

		CreateAssetImage(codeCard, UDim2.fromOffset(48, 48), UDim2.fromOffset(14, 10), "icon_promo_ticket", Enum.ScaleType.Fit)
		CreateLabel(codeCard, UDim2.new(1, -76, 0, 24), UDim2.fromOffset(68, 14), "แลกโค้ดของขวัญหมู่บ้าน", 15, GOLD_ACCENT, true)
		CreateLabel(codeCard, UDim2.new(1, -76, 0, 18), UDim2.fromOffset(68, 36), "กรอกรหัสคูปองเพื่อรับเหรียญ แต้มดาว และอาหารฟรี!", 11, TEXT_MUTED, false)

		local inputRow = Instance.new("Frame")
		inputRow.Size = UDim2.new(1, -32, 0, 48)
		inputRow.Position = UDim2.fromOffset(16, 82)
		inputRow.BackgroundColor3 = Color3.fromRGB(10, 18, 34)
		inputRow.BorderSizePixel = 0
		inputRow.Parent = codeCard
		AddCorner(inputRow, 12)
		AddStroke(inputRow, Color3.fromRGB(88, 152, 238), 1.4, 0.2)

		CreateAssetImage(inputRow, UDim2.fromOffset(32, 32), UDim2.fromOffset(10, 8), "icon_promo_ticket", Enum.ScaleType.Fit)

		local codeBox = Instance.new("TextBox")
		codeBox.Name = "PromoCodeInput"
		codeBox.Size = UDim2.new(1, -54, 1, -8)
		codeBox.Position = UDim2.fromOffset(48, 4)
		codeBox.BackgroundTransparency = 1
		codeBox.ClearTextOnFocus = false
		codeBox.Font = Enum.Font.GothamBold
		codeBox.TextSize = 14
		codeBox.TextColor3 = Color3.fromRGB(255, 248, 214)
		codeBox.PlaceholderColor3 = Color3.fromRGB(122, 146, 182)
		codeBox.PlaceholderText = "พิมพ์โค้ดที่นี่ เช่น BETTAVILLAGE"
		codeBox.Text = LastTypedPromoCode
		codeBox.TextXAlignment = Enum.TextXAlignment.Left
		codeBox.Parent = inputRow

		codeBox:GetPropertyChangedSignal("Text"):Connect(function()
			LastTypedPromoCode = codeBox.Text
		end)

		local redeemBtnTxt = RedeemPending and "กำลังตรวจสอบ..." or "แลกโค้ดรับของขวัญ!"
		local redeemBtn, redeemLbl = CreateAssetButton(codeCard, UDim2.new(1, -32, 0, 48), UDim2.fromOffset(16, 142), redeemBtnTxt, RedeemPending and "btn_blue" or "btn_gold", RedeemPending and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(32, 20, 6), 14)

		local feedbackBox = Instance.new("Frame")
		feedbackBox.Size = UDim2.new(1, -32, 0, 68)
		feedbackBox.Position = UDim2.fromOffset(16, 204)
		feedbackBox.BackgroundColor3 = Color3.fromRGB(12, 20, 38)
		feedbackBox.BorderSizePixel = 0
		feedbackBox.Parent = codeCard
		AddCorner(feedbackBox, 11)
		AddStroke(feedbackBox, PromoFeedbackColor or BORDER_SOFT, 1.2, 0.25)

		local fbLbl = CreateLabel(
			feedbackBox,
			UDim2.new(1, -20, 1, -12),
			UDim2.fromOffset(10, 6),
			(PromoFeedbackMsg ~= "") and PromoFeedbackMsg or "สถานะพร้อมแลกโค้ด — พิมพ์โค้ดด้านบนแล้วกดปุ่มสีทองได้เลย!",
			12,
			PromoFeedbackColor or TEXT_MUTED,
			true,
			Enum.TextXAlignment.Center
		)
		fbLbl.TextWrapped = true

		redeemBtn.Activated:Connect(function()
			if RedeemPending then
				return
			end
			local typed = codeBox.Text or ""
			LastTypedPromoCode = typed
			if string.gsub(typed, "%s+", "") == "" then
				PromoFeedbackMsg = "กรุณาพิมพ์รหัสโค้ดก่อนกดปุ่มแลกโค้ดนะ!"
				PromoFeedbackColor = Color3.fromRGB(255, 168, 118)
				RebuildModalContent(true)
				return
			end
			RedeemPending = true
			redeemLbl.Text = "กำลังตรวจสอบ..."
			fbLbl.Text = "กำลังตรวจสอบ..."
			fbLbl.TextColor3 = Color3.fromRGB(148, 224, 255)
			if Callbacks.OnRedeemCode then
				Callbacks.OnRedeemCode(typed)
			end
		end)

		local hintBox = Instance.new("Frame")
		hintBox.Size = UDim2.new(1, -32, 0, 122)
		hintBox.Position = UDim2.fromOffset(16, 288)
		hintBox.BackgroundColor3 = Color3.fromRGB(14, 24, 46)
		hintBox.BorderSizePixel = 0
		hintBox.Parent = codeCard
		AddCorner(hintBox, 12)
		CreateLabel(hintBox, UDim2.new(1, -20, 0, 22), UDim2.fromOffset(10, 8), "โค้ดฉลองเปิดหมู่บ้าน (แตะเพื่อกรอกอัตโนมัติ):", 12, GOLD_ACCENT, true)
		for idx, sampleCode in ipairs({ "BETTAVILLAGE", "THAI2026", "SUPERFISH", "GOLDENJAR" }) do
			local cx = ((idx - 1) % 2) * 182 + 10
			local cy = math.floor((idx - 1) / 2) * 40 + 36
			local used = CurrentProfile.RedeemedCodes and CurrentProfile.RedeemedCodes[sampleCode]
			local chip = CreateButton(hintBox, UDim2.fromOffset(174, 32), UDim2.fromOffset(cx, cy), used and (sampleCode .. " ✓") or sampleCode, used and Color3.fromRGB(36, 76, 58) or GLASS_SOFT, used and Color3.fromRGB(132, 238, 178) or TEXT_PRIMARY, 11, 8)
			chip.MouseButton1Click:Connect(function()
				LastTypedPromoCode = sampleCode
				codeBox.Text = sampleCode
			end)
		end

	elseif CurrentTab == "QuestsTrade" then
		-- Page 4 Official Quest & Leaderboard Sub-Tabs ("ภารกิจ" & "อันดับ")
		local subBar = Instance.new("Frame")
		subBar.Size = UDim2.new(1, -8, 0, 42)
		subBar.BackgroundTransparency = 1
		subBar.Parent = ModalScroll

		local qTabBtn = CreateAssetButton(subBar, UDim2.fromOffset(220, 38), UDim2.fromOffset(0, 2), "ภารกิจหมู่บ้าน", (QuestSubTab == "Quests") and "btn_gold" or "btn_blue", (QuestSubTab == "Quests") and Color3.fromRGB(32, 20, 6) or Color3.fromRGB(255, 255, 255), 13)
		local lTabBtn = CreateAssetButton(subBar, UDim2.fromOffset(220, 38), UDim2.fromOffset(232, 2), "อันดับเจ้าสังเวียน", (QuestSubTab == "Leaderboard") and "btn_gold" or "btn_blue", (QuestSubTab == "Leaderboard") and Color3.fromRGB(32, 20, 6) or Color3.fromRGB(255, 255, 255), 13)
		qTabBtn.Activated:Connect(function()
			QuestSubTab = "Quests"
			RebuildModalContent(false)
		end)
		lTabBtn.Activated:Connect(function()
			QuestSubTab = "Leaderboard"
			RebuildModalContent(false)
		end)

		if QuestSubTab == "Leaderboard" then
			local lbCard = Instance.new("Frame")
			local rowCount = math.max(1, math.min(8, #LeaderboardEntries))
			lbCard.Size = UDim2.new(1, -8, 0, 56 + rowCount * 30)
			lbCard.BackgroundColor3 = Color3.fromRGB(18, 30, 54)
			lbCard.BorderSizePixel = 0
			lbCard.Parent = ModalScroll
			AddCorner(lbCard, 13)
			AddStroke(lbCard, GOLD_ACCENT, 1.5, 0.18)

			CreateAssetImage(lbCard, UDim2.fromOffset(28, 28), UDim2.fromOffset(12, 10), "nav_quests", Enum.ScaleType.Fit)
			CreateLabel(lbCard, UDim2.new(1, -56, 0, 26), UDim2.fromOffset(46, 11), "ทำเนียบเจ้าสังเวียน · อันดับผู้เล่นสูงสุดในเซิร์ฟเวอร์", 14, GOLD_ACCENT, true)
			if #LeaderboardEntries == 0 then
				CreateLabel(lbCard, UDim2.new(1, -24, 0, 24), UDim2.fromOffset(14, 44), "กำลังโหลดอันดับผู้เล่น...", 12, TEXT_MUTED, false)
			else
				for idx = 1, rowCount do
					local ent = LeaderboardEntries[idx]
					local rankCol = (idx == 1) and GOLD_ACCENT or ((idx == 2) and Color3.fromRGB(215, 228, 246) or ((idx == 3) and Color3.fromRGB(238, 156, 88) or TEXT_PRIMARY))
					local lineTxt = string.format("#%d  %s  ·  %s  (%d RP | ชนะ %d ครั้ง)", idx, tostring(ent.DisplayName or "ผู้เล่น"), BettaConfig.GetRankTitle(ent.RankPoints), ent.RankPoints or 1000, ent.Wins or 0)
					CreateLabel(lbCard, UDim2.new(1, -28, 0, 24), UDim2.fromOffset(16, 44 + (idx - 1) * 28), lineTxt, 13, rankCol, idx <= 3)
				end
			end
		else
			local qStates = CurrentProfile.Quests or {}
			local dq = CurrentProfile.DailyQuests or {}
			local activeKeys = (typeof(dq.Active) == "table" and #dq.Active > 0) and dq.Active or BettaConfig.QuestOrder
			local claimedCount = 0
			for _, qKey in ipairs(activeKeys) do
				if qStates[qKey] and qStates[qKey].Claimed then
					claimedCount += 1
				end
			end

			local resetSecs = BettaConfig.GetSecondsUntilReset()
			local headerCard = Instance.new("Frame")
			headerCard.Size = UDim2.new(1, -8, 0, 58)
			headerCard.BackgroundColor3 = Color3.fromRGB(22, 38, 62)
			headerCard.BorderSizePixel = 0
			headerCard.Parent = ModalScroll
			AddCorner(headerCard, 12)
			AddStroke(headerCard, GOLD_ACCENT, 1.2, 0.25)
			CreateLabel(headerCard, UDim2.new(1, -24, 0, 24), UDim2.fromOffset(14, 8), string.format("ภารกิจประจำวัน · รีเซ็ตใน %d ชม. %d นาที", math.floor(resetSecs / 3600), math.floor((resetSecs % 3600) / 60)), 15, GOLD_ACCENT, true)
			CreateLabel(headerCard, UDim2.new(1, -24, 0, 18), UDim2.fromOffset(14, 34), string.format("รับรางวัลแล้ว %d/%d ข้อ · ทำโบนัสครบต่อเนื่อง %d วัน", claimedCount, #activeKeys, dq.Streak or 0), 12, TEXT_MUTED, false)

			for _, qKey in ipairs(activeKeys) do
				local qCfg = BettaConfig.Quests[qKey]
				local qSt = qStates[qKey] or { Progress = 0 }
				local prog = math.min(qCfg.Target, qSt.Progress or 0)
				local done = (prog >= qCfg.Target)
				local claimed = (qSt.Claimed == true)

				local card = Instance.new("Frame")
				card.Size = UDim2.new(1, -8, 0, 80)
				card.BackgroundColor3 = GLASS_CARD
				card.BorderSizePixel = 0
				card.Parent = ModalScroll
				AddCorner(card, 12)
				AddStroke(card, (done and not claimed) and GOLD_ACCENT or BORDER_SOFT, 1.3, 0.22)

				CreateLabel(card, UDim2.new(1, -195, 0, 22), UDim2.fromOffset(14, 8), string.format("%s (%d / %d)", qCfg.Title, prog, qCfg.Target), 14, claimed and TEXT_MUTED or TEXT_PRIMARY, true)
				CreateAssetImage(card, UDim2.fromOffset(18, 18), UDim2.fromOffset(14, 33), "icon_coin_gold", Enum.ScaleType.Fit)
				CreateLabel(card, UDim2.fromOffset(92, 18), UDim2.fromOffset(36, 33), string.format("+%d", qCfg.RewardCoins), 12, GOLD_ACCENT, true)
				CreateAssetImage(card, UDim2.fromOffset(18, 18), UDim2.fromOffset(118, 33), "icon_star_gem", Enum.ScaleType.Fit)
				CreateLabel(card, UDim2.fromOffset(110, 18), UDim2.fromOffset(140, 33), string.format("+%d แต้มดาว", qCfg.RewardPoints), 12, Color3.fromRGB(148, 226, 255), true)

				local _, pFill = CreateBar(card, UDim2.new(1, -200, 0, 12), UDim2.fromOffset(14, 58), done and Color3.fromRGB(64, 224, 138) or Color3.fromRGB(64, 152, 245))
				pFill.Size = UDim2.fromScale(math.clamp(prog / math.max(1, qCfg.Target), 0, 1), 1)

				if claimed then
					local doneLbl = CreateLabel(card, UDim2.fromOffset(148, 36), UDim2.new(1, -162, 0.5, -18), "รับรางวัลแล้ว", 12, Color3.fromRGB(110, 232, 160), true, Enum.TextXAlignment.Center)
					doneLbl.BackgroundTransparency = 0.25
					doneLbl.BackgroundColor3 = Color3.fromRGB(14, 22, 40)
					AddCorner(doneLbl, 9)
				elseif done then
					local claimBtn = CreateAssetButton(card, UDim2.fromOffset(148, 42), UDim2.new(1, -162, 0.5, -21), "รับรางวัล!", "btn_green", Color3.fromRGB(255, 255, 255), 13)
					claimBtn.Activated:Connect(function()
						if Callbacks.OnClaimQuest then Callbacks.OnClaimQuest(qKey) end
					end)
				else
					local waitLbl = CreateLabel(card, UDim2.fromOffset(148, 36), UDim2.new(1, -162, 0.5, -18), string.format("ความคืบหน้า %d/%d", prog, qCfg.Target), 11, TEXT_MUTED, true, Enum.TextXAlignment.Center)
					waitLbl.BackgroundTransparency = 0.25
					waitLbl.BackgroundColor3 = Color3.fromRGB(14, 22, 40)
					AddCorner(waitLbl, 9)
				end
			end

			do
				local dqCfg = BettaConfig.DailyQuest
				local nextStreak = (dq.Streak or 0) + 1
				local bonusCoins = dqCfg.BonusCoins + (math.min(nextStreak, dqCfg.MaxStreakBonusDays) - 1) * dqCfg.StreakBonusCoins
				local allClaimed = (claimedCount >= #activeKeys)
				local bonusClaimed = (dq.BonusClaimed == true)

				local bonusCard = Instance.new("Frame")
				bonusCard.Size = UDim2.new(1, -8, 0, 72)
				bonusCard.BackgroundColor3 = Color3.fromRGB(34, 28, 12)
				bonusCard.BorderSizePixel = 0
				bonusCard.Parent = ModalScroll
				AddCorner(bonusCard, 12)
				AddStroke(bonusCard, GOLD_ACCENT, 1.5, (allClaimed and not bonusClaimed) and 0.05 or 0.4)
				CreateAssetImage(bonusCard, UDim2.fromOffset(40, 40), UDim2.fromOffset(12, 16), "ui_daily_giftbox", Enum.ScaleType.Fit)
				CreateLabel(bonusCard, UDim2.new(1, -240, 0, 22), UDim2.fromOffset(60, 10), "โบนัสทำภารกิจครบทุกข้อ", 14, GOLD_ACCENT, true)
				CreateLabel(bonusCard, UDim2.new(1, -240, 0, 18), UDim2.fromOffset(60, 36), string.format("+%d เหรียญ, +%d แต้ม (ต่อเนื่องวันที่ %d)", bonusCoins, dqCfg.BonusPoints, nextStreak), 12, TEXT_MUTED, false)

				if bonusClaimed then
					local lbl = CreateLabel(bonusCard, UDim2.fromOffset(148, 36), UDim2.new(1, -162, 0.5, -18), "รับโบนัสแล้ว", 12, Color3.fromRGB(110, 232, 160), true, Enum.TextXAlignment.Center)
					lbl.BackgroundTransparency = 0.25
					lbl.BackgroundColor3 = Color3.fromRGB(14, 22, 40)
					AddCorner(lbl, 9)
				elseif allClaimed then
					local btn = CreateAssetButton(bonusCard, UDim2.fromOffset(148, 42), UDim2.new(1, -162, 0.5, -21), "รับโบนัส!", "btn_gold", Color3.fromRGB(32, 20, 6), 13)
					btn.Activated:Connect(function()
						if Callbacks.OnClaimDailyQuestBonus then Callbacks.OnClaimDailyQuestBonus() end
					end)
				else
					local lbl = CreateLabel(bonusCard, UDim2.fromOffset(148, 36), UDim2.new(1, -162, 0.5, -18), string.format("รับรางวัลให้ครบ %d/%d", claimedCount, #activeKeys), 11, TEXT_MUTED, true, Enum.TextXAlignment.Center)
					lbl.BackgroundTransparency = 0.25
					lbl.BackgroundColor3 = Color3.fromRGB(14, 22, 40)
					AddCorner(lbl, 9)
				end
			end

			local giftBox = Instance.new("Frame")
			giftBox.Size = UDim2.new(1, -8, 0, 64)
			giftBox.BackgroundColor3 = Color3.fromRGB(22, 38, 62)
			giftBox.BorderSizePixel = 0
			giftBox.Parent = ModalScroll
			AddCorner(giftBox, 12)
			AddStroke(giftBox, Color3.fromRGB(82, 172, 248), 1.2, 0.2)

			local targetBettaId = GiftSelectedBettaId or CurrentProfile.EquippedBettaId
			local targetBetta = targetBettaId and CurrentProfile.Bettas[targetBettaId]
			CreateLabel(giftBox, UDim2.new(1, -24, 0, 24), UDim2.fromOffset(14, 10), "ส่งปลากัดเป็นของขวัญให้เพื่อนในหมู่บ้าน", 14, Color3.fromRGB(152, 226, 255), true)
			CreateLabel(giftBox, UDim2.new(1, -24, 0, 18), UDim2.fromOffset(14, 36), "ปลากัดที่จะส่ง (ตัวหลักของคุณ): " .. (targetBetta and targetBetta.Name or "-"), 12, TEXT_MUTED, false)

			local others = 0
			for _, plr in ipairs(Players:GetPlayers()) do
				if plr ~= LocalPlayer then
					others += 1
					local row = Instance.new("Frame")
					row.Size = UDim2.new(1, -8, 0, 52)
					row.BackgroundColor3 = GLASS_CARD
					row.BorderSizePixel = 0
					row.Parent = ModalScroll
					AddCorner(row, 11)
					CreateLabel(row, UDim2.new(1, -168, 0, 22), UDim2.fromOffset(14, 15), plr.DisplayName .. " (@" .. plr.Name .. ")", 13, TEXT_PRIMARY, true)
					local sendBtn = CreateAssetButton(row, UDim2.fromOffset(142, 36), UDim2.new(1, -154, 0.5, -18), "ส่งปลาให้เพื่อน", "btn_blue", Color3.fromRGB(255, 255, 255), 12)
					sendBtn.Activated:Connect(function()
						if targetBetta and Callbacks.OnGiftBetta then
							Callbacks.OnGiftBetta(plr.UserId, targetBetta.Id)
						end
					end)
				end
			end
			if others == 0 then
				local emptyRow = Instance.new("Frame")
				emptyRow.Size = UDim2.new(1, -8, 0, 46)
				emptyRow.BackgroundColor3 = GLASS_CARD
				emptyRow.BorderSizePixel = 0
				emptyRow.Parent = ModalScroll
				AddCorner(emptyRow, 11)
				CreateLabel(emptyRow, UDim2.new(1, -24, 1, 0), UDim2.fromOffset(14, 0), "ตอนนี้ยังไม่มีเพื่อนคนอื่นในเซิร์ฟเวอร์", 12, TEXT_MUTED, false)
			end
		end
	end

	if preserveScroll and savedY > 0 then
		task.defer(function()
			if ModalScroll then
				ModalScroll.CanvasPosition = Vector2.new(0, savedY)
			end
		end)
	elseif ModalScroll then
		ModalScroll.CanvasPosition = Vector2.new(0, 0)
	end
end

local function SetModalVisible(visible: boolean, tabName: string?)
	IsModalOpen = visible
	PendingSellBettaId = nil
	if tabName then
		CurrentTab = tabName
	end
	if ModalBackdrop then
		ModalBackdrop.Visible = visible
	end
	if visible then
		RebuildModalContent(false)
	else
		ClearModalViewportCache()
		CleanupProductDetailVisuals()
	end
	SyncMenuMouseState()
end

local function CloseGachaReveal()
	IsGachaOpen = false
	GachaSunburstRef = nil
	if GachaPreviewFish and GachaPreviewFish.Parent then
		GachaPreviewFish:Destroy()
	end
	GachaPreviewFish = nil
	if GachaBackdrop then
		GachaBackdrop:ClearAllChildren()
		GachaBackdrop.Visible = false
	end
	SyncMenuMouseState()
end

local function CloseMatchResultPopup()
	IsMatchResultOpen = false
	if MatchResultBackdrop then
		MatchResultBackdrop:ClearAllChildren()
		MatchResultBackdrop.Visible = false
	end
	SyncMenuMouseState()
end

function BettaUI.CloseTopMenu(): boolean
	if IsGachaOpen then
		CloseGachaReveal()
		return true
	elseif IsMatchResultOpen then
		CloseMatchResultPopup()
		return true
	elseif IsDetailOpen then
		CloseProductDetail()
		return true
	elseif IsWheelOpen then
		if WheelSpinning then
			return true
		end
		CloseLuckyWheel()
		return true
	elseif MinigameActive then
		CloseTrainingMinigame()
		return true
	elseif IsModalOpen then
		SetModalVisible(false)
		return true
	elseif IsEmoteOpen and EmotePopup then
		IsEmoteOpen = false
		EmotePopup.Visible = false
		return true
	end
	return false
end

function BettaUI.ToggleEmoteMenu()
	if not EmotePopup or InCombat then
		return
	end
	IsEmoteOpen = not IsEmoteOpen
	EmotePopup.Visible = IsEmoteOpen
end

-- =====================================================================
-- KID-FRIENDLY MAIN HUD, VILLAGE WARP PANEL & TACTILE BOTTOM DOCK
-- =====================================================================

local function SyncRightPanelHeight()
	if not RightPanel or not RightBodyHolder then
		return
	end
	if IsRightPanelCollapsed then
		RightBodyHolder.Visible = false
		RightPanel.Size = UDim2.fromOffset(252, 80)
	else
		RightBodyHolder.Visible = true
		if RulesDrawer then
			RulesDrawer.Visible = IsRulesOpen
		end
		local bodyH = IsRulesOpen and 372 or 244
		RightBodyHolder.Size = UDim2.new(1, 0, 0, bodyH)
		RightPanel.Size = UDim2.fromOffset(252, 80 + bodyH)
	end
end

local function BuildMainHUD()
	-- Prominent brand mark using the existing illustrated betta asset and palette.
	local brand = Instance.new("Frame")
	brand.Name = "BettaVillageBrand"
	brand.Position = UDim2.fromOffset(12, 8)
	brand.Size = UDim2.fromOffset(168, 78)
	brand.BackgroundColor3 = GLASS_BG
	brand.BackgroundTransparency = 0.04
	brand.BorderSizePixel = 0
	brand.ClipsDescendants = true
	brand.Parent = ScreenGui
	AttachResponsiveScale(brand)
	AddCorner(brand, 16)
	AddStroke(brand, GOLD_ACCENT, 1.8, 0.08)
	AddGradient(brand, Color3.fromRGB(32, 48, 76), Color3.fromRGB(12, 20, 36), 90)
	CreateAssetImage(brand, UDim2.fromOffset(62, 62), UDim2.fromOffset(3, 8), "nav_fish_bag", Enum.ScaleType.Fit, 3)
	local brandName = CreateLabel(brand, UDim2.fromOffset(96, 28), UDim2.fromOffset(67, 12), "BETTA", 23, Color3.fromRGB(255, 224, 128), true)
	brandName.TextStrokeTransparency = 0.55
	CreateLabel(brand, UDim2.fromOffset(92, 16), UDim2.fromOffset(69, 38), "V I L L A G E", 10, TEXT_PRIMARY, true)
	CreateLabel(brand, UDim2.fromOffset(92, 14), UDim2.fromOffset(69, 54), "หมู่บ้านปลากัด", 9, TEXT_MUTED, false)

	-- 1. Top-Center Hero Betta Stat Card (Larger fonts, Thai badges, colorful care bars)
	HeroCard = Instance.new("Frame")
	HeroCard.Name = "HeroBettaCard"
	HeroCard.AnchorPoint = Vector2.new(0.5, 0)
	HeroCard.Position = UDim2.new(0.5, 0, 0, 8)
	HeroCard.Size = UDim2.fromOffset(616, 110)
	HeroCard.BackgroundColor3 = GLASS_BG
	HeroCard.BackgroundTransparency = 0.08
	HeroCard.BorderSizePixel = 0
	HeroCard.Active = true
	HeroCard.ClipsDescendants = true
	HeroCard.Parent = ScreenGui
	AttachResponsiveScale(HeroCard)
	AddCorner(HeroCard, 16)
	HeroRefs.CardStroke = AddStroke(HeroCard, BORDER_SOFT, 1.6, 0.18)
	AddGradient(HeroCard, Color3.fromRGB(24, 36, 62), Color3.fromRGB(11, 17, 30), 90)

	HeroRefs.TopAccent = Instance.new("Frame")
	HeroRefs.TopAccent.Size = UDim2.new(1, 0, 0, 4)
	HeroRefs.TopAccent.BackgroundColor3 = GOLD_ACCENT
	HeroRefs.TopAccent.BorderSizePixel = 0
	HeroRefs.TopAccent.Parent = HeroCard

	HeroViewport = Instance.new("ViewportFrame")
	HeroViewport.Size = UDim2.fromOffset(86, 86)
	HeroViewport.Position = UDim2.fromOffset(12, 13)
	HeroViewport.BackgroundColor3 = Color3.fromRGB(10, 18, 36)
	HeroViewport.BorderSizePixel = 0
	HeroViewport.Parent = HeroCard
	AddCorner(HeroViewport, 13)
	AddStroke(HeroViewport, Color3.fromRGB(84, 146, 224), 1.3, 0.25)

	HeroRefs.LevelBadge = CreateLabel(HeroViewport, UDim2.fromOffset(48, 19), UDim2.new(1, -50, 1, -21), "Lv.1", 12, Color3.fromRGB(14, 18, 26), true, Enum.TextXAlignment.Center)
	HeroRefs.LevelBadge.BackgroundTransparency = 0
	HeroRefs.LevelBadge.BackgroundColor3 = GOLD_ACCENT
	AddCorner(HeroRefs.LevelBadge, 6)

	HeroRefs.Rarity = CreateLabel(HeroCard, UDim2.fromOffset(82, 20), UDim2.fromOffset(108, 11), "ธรรมดา", 11, Color3.fromRGB(14, 18, 26), true, Enum.TextXAlignment.Center)
	HeroRefs.Rarity.BackgroundTransparency = 0
	HeroRefs.Rarity.BackgroundColor3 = Color3.fromRGB(175, 185, 200)
	AddCorner(HeroRefs.Rarity, 6)

	HeroRefs.Location = CreateLabel(HeroCard, UDim2.fromOffset(96, 20), UDim2.fromOffset(195, 11), "อยู่ในฟาร์ม", 11, Color3.fromRGB(12, 18, 26), true, Enum.TextXAlignment.Center)
	HeroRefs.Location.BackgroundTransparency = 0
	HeroRefs.Location.BackgroundColor3 = Color3.fromRGB(64, 204, 132)
	AddCorner(HeroRefs.Location, 6)

	HeroRefs.Name = CreateLabel(HeroCard, UDim2.fromOffset(146, 22), UDim2.fromOffset(298, 10), "กำลังโหลด...", 16, TEXT_PRIMARY, true)
	HeroRefs.PassiveLine = CreateLabel(HeroCard, UDim2.fromOffset(334, 17), UDim2.fromOffset(108, 34), "-", 11, TEXT_MUTED, false)

	HeroRefs.StatChips = {}
	local statDefs = {
		{ Key = "HP", X = 108, W = 68, Col = Color3.fromRGB(44, 138, 96) },
		{ Key = "ATK", X = 180, W = 60, Col = Color3.fromRGB(182, 58, 64) },
		{ Key = "DEF", X = 244, W = 66, Col = Color3.fromRGB(54, 112, 186) },
		{ Key = "SPD", X = 314, W = 58, Col = Color3.fromRGB(46, 152, 174) },
		{ Key = "CRIT", X = 376, W = 64, Col = Color3.fromRGB(152, 84, 194) },
	}
	for _, sd in ipairs(statDefs) do
		local chip = CreateLabel(HeroCard, UDim2.fromOffset(sd.W, 20), UDim2.fromOffset(sd.X, 55), sd.Key, 11, Color3.fromRGB(248, 252, 255), true, Enum.TextXAlignment.Center)
		chip.BackgroundTransparency = 0.15
		chip.BackgroundColor3 = sd.Col
		AddCorner(chip, 6)
		HeroRefs.StatChips[sd.Key] = chip
	end

	local _, expFill, expText = CreateBar(HeroCard, UDim2.fromOffset(332, 18), UDim2.fromOffset(108, 81), Color3.fromRGB(72, 148, 248), "EXP 0 / 50", 11)
	HeroRefs.ExpFill = expFill
	HeroRefs.ExpText = expText

	local _, hFill, hText = CreateBar(HeroCard, UDim2.fromOffset(152, 24), UDim2.fromOffset(452, 12), Color3.fromRGB(54, 204, 118), "อิ่ม 100%", 12)
	local _, mFill, mText = CreateBar(HeroCard, UDim2.fromOffset(152, 24), UDim2.fromOffset(452, 43), Color3.fromRGB(244, 162, 54), "อารมณ์ 100%", 12)
	local _, cFill, cText = CreateBar(HeroCard, UDim2.fromOffset(152, 24), UDim2.fromOffset(452, 74), Color3.fromRGB(58, 184, 244), "น้ำใส 95%", 12)
	HeroRefs.HungerFill = hFill
	HeroRefs.HungerText = hText
	HeroRefs.MoodFill = mFill
	HeroRefs.MoodText = mText
	HeroRefs.CleanFill = cFill
	HeroRefs.CleanText = cText

	-- 2. Cartoony Simulator CashGUI Currency Pills + Village Warp & Vehicle/Emote Panel
	RightPanel = Instance.new("Frame")
	RightPanel.Name = "RightControlPanel"
	RightPanel.AnchorPoint = Vector2.new(1, 0)
	RightPanel.Position = UDim2.new(1, -12, 0, 108)
	RightPanel.Size = UDim2.fromOffset(252, 324)
	RightPanel.BackgroundColor3 = GLASS_BG
	RightPanel.BackgroundTransparency = 0.08
	RightPanel.BorderSizePixel = 0
	RightPanel.Active = true
	RightPanel.ClipsDescendants = true
	RightPanel.Parent = ScreenGui
	AttachResponsiveScale(RightPanel)
	AddCorner(RightPanel, 16)
	AddStroke(RightPanel, BORDER_SOFT, 1.4, 0.2)
	AddGradient(RightPanel, Color3.fromRGB(22, 34, 58), Color3.fromRGB(11, 16, 28), 90)

	-- CashGUI-inspired Glossy Coin Pill with Real 3D Coin Icon
	local coinPill = Instance.new("Frame")
	coinPill.AnchorPoint = Vector2.new(0, 0.5)
	coinPill.Position = UDim2.fromOffset(10, 20)
	coinPill.Size = UDim2.fromOffset(138, 26)
	coinPill.BackgroundColor3 = Color3.fromRGB(18, 28, 48)
	coinPill.BorderSizePixel = 0
	coinPill.Parent = RightPanel
	AddCorner(coinPill, 13)
	AddStroke(coinPill, GOLD_ACCENT, 1.5, 0.15)
	CurrencyLabels.CoinPill = coinPill

	CreateAssetImage(coinPill, UDim2.fromOffset(24, 24), UDim2.fromOffset(2, 1), "icon_coin_gold", Enum.ScaleType.Fit)
	CurrencyLabels.Coins = CreateLabel(coinPill, UDim2.new(1, -32, 1, 0), UDim2.fromOffset(30, 0), "0", 14, GOLD_ACCENT, true)

	-- Star-Points Pill with Real Crystal Star Icon
	local pointPill = Instance.new("Frame")
	pointPill.AnchorPoint = Vector2.new(0, 0.5)
	pointPill.Position = UDim2.fromOffset(10, 48)
	pointPill.Size = UDim2.fromOffset(138, 24)
	pointPill.BackgroundColor3 = Color3.fromRGB(18, 28, 48)
	pointPill.BorderSizePixel = 0
	pointPill.Parent = RightPanel
	AddCorner(pointPill, 12)
	AddStroke(pointPill, Color3.fromRGB(88, 198, 255), 1.4, 0.2)
	CurrencyLabels.PointPill = pointPill

	CreateAssetImage(pointPill, UDim2.fromOffset(22, 22), UDim2.fromOffset(2, 1), "icon_star_gem", Enum.ScaleType.Fit)
	CurrencyLabels.Points = CreateLabel(pointPill, UDim2.new(1, -28, 1, 0), UDim2.fromOffset(28, 0), "0", 13, Color3.fromRGB(148, 226, 255), true)

	CurrencyLabels.Rank = CreateLabel(RightPanel, UDim2.fromOffset(228, 16), UDim2.fromOffset(12, 62), "ยศ: มือใหม่", 11, Color3.fromRGB(185, 242, 198), true)

	local boostBtn = CreateButton(RightPanel, UDim2.fromOffset(48, 28), UDim2.fromOffset(152, 10), "+10k", Color3.fromRGB(42, 168, 112), nil, 12, 9)
	boostBtn.Visible = RunService:IsStudio()
	boostBtn.MouseButton1Click:Connect(function()
		if Callbacks.OnGrantTest then Callbacks.OnGrantTest() end
	end)

	local collapseBtn = CreateButton(RightPanel, UDim2.fromOffset(38, 28), UDim2.fromOffset(204, 10), "ย่อ", GLASS_SOFT, TEXT_PRIMARY, 11, 9)
	AddStroke(collapseBtn, BORDER_SOFT, 1, 0.3)

	RightBodyHolder = Instance.new("Frame")
	RightBodyHolder.Position = UDim2.fromOffset(0, 80)
	RightBodyHolder.Size = UDim2.new(1, 0, 0, 244)
	RightBodyHolder.BackgroundTransparency = 1
	RightBodyHolder.Parent = RightPanel

	collapseBtn.MouseButton1Click:Connect(function()
		IsRightPanelCollapsed = not IsRightPanelCollapsed
		collapseBtn.Text = IsRightPanelCollapsed and "เปิด" or "ย่อ"
		SyncRightPanelHeight()
	end)

	CreateLabel(RightBodyHolder, UDim2.fromOffset(228, 18), UDim2.fromOffset(12, 2), "แผนที่วาร์ปหมู่บ้าน", 11, GOLD_ACCENT, true)
	local warps = {
		{ Key = "Farm", Icon = "nav_farm", Label = "ฟาร์ม", Accent = Color3.fromRGB(104, 224, 150) },
		{ Key = "Stadium", Icon = "nav_duel", Label = "สนามแข่ง", Accent = Color3.fromRGB(255, 126, 132) },
		{ Key = "Market", Icon = "nav_shop", Label = "ร้านค้า", Accent = Color3.fromRGB(108, 184, 255) },
		{ Key = "Houses", Icon = "nav_breeding", Label = "บ้านพัก", Accent = Color3.fromRGB(104, 224, 150) },
		{ Key = "Ponds", Icon = "nav_fish_bag", Label = "บ่อตกปลา", Accent = Color3.fromRGB(88, 218, 226) },
		{ Key = "Minigames", Icon = "nav_minigames", Label = "มินิเกม", Accent = GOLD_ACCENT },
	}
	for idx, w in ipairs(warps) do
		local colIdx = (idx - 1) % 2
		local rowIdx = math.floor((idx - 1) / 2)
		local btn = Instance.new("ImageButton")
		btn.Name = "Warp_" .. w.Key
		btn.Size = UDim2.fromOffset(111, 42)
		btn.Position = UDim2.fromOffset(12 + colIdx * 117, 14 + rowIdx * 47)
		btn.BackgroundColor3 = GLASS_CARD
		btn.BackgroundTransparency = 0.04
		btn.BorderSizePixel = 0
		btn.AutoButtonColor = false
		btn.Image = ""
		btn.ClipsDescendants = true
		btn.Parent = RightBodyHolder
		AddCorner(btn, 11)
		AddStroke(btn, w.Accent, 1.3, 0.18)
		AddGradient(btn, Color3.fromRGB(38, 56, 86), Color3.fromRGB(20, 32, 54), 90)
		BindHoverTween(btn, GLASS_CARD, Color3.fromRGB(42, 62, 94))
		CreateAssetImage(btn, UDim2.fromOffset(34, 34), UDim2.fromOffset(4, 4), w.Icon, Enum.ScaleType.Fit, 3)
		local warpLabel = CreateLabel(btn, UDim2.new(1, -42, 1, 0), UDim2.fromOffset(39, 0), w.Label, 11, TEXT_PRIMARY, true, Enum.TextXAlignment.Left)
		warpLabel.ZIndex = 4
		btn.MouseButton1Click:Connect(function()
			if Callbacks.OnTeleport then Callbacks.OnTeleport(w.Key) end
		end)
	end

	-- Sport Cruiser Spawner & UIverse Emote Menu Icon ImageButtons!
	local function makeRightIconBtn(pos: UDim2, size: UDim2, iconKey: string, labelTxt: string, bgCol: Color3, onClick)
		local b = Instance.new("ImageButton")
		b.Position = pos
		b.Size = size
		b.BackgroundColor3 = bgCol
		b.AutoButtonColor = false
		b.BorderSizePixel = 0
		b.Image = ""
		b.Parent = RightBodyHolder
		AddCorner(b, 9)
		AddStroke(b, Color3.fromRGB(255, 255, 255), 1, 0.78)
		local h, s, v = bgCol:ToHSV()
		BindHoverTween(b, bgCol, Color3.fromHSV(h, math.max(0, s * 0.88), math.min(1, v * 1.15)))
		CreateAssetImage(b, UDim2.fromOffset(26, 26), UDim2.fromOffset(4, 4), iconKey, Enum.ScaleType.Fit)
		CreateLabel(b, UDim2.new(1, -34, 1, 0), UDim2.fromOffset(32, 0), labelTxt, 11, Color3.fromRGB(255, 255, 255), true)
		b.Activated:Connect(onClick)
		return b
	end

	makeRightIconBtn(UDim2.fromOffset(12, 158), UDim2.fromOffset(111, 34), "nav_car", "เสกรถ [V]", Color3.fromRGB(186, 62, 46), function()
		if Callbacks.OnSpawnVehicle then Callbacks.OnSpawnVehicle() end
	end)

	makeRightIconBtn(UDim2.fromOffset(129, 158), UDim2.fromOffset(111, 34), "nav_emote", "ท่าเต้น [G]", Color3.fromRGB(142, 58, 198), function()
		BettaUI.ToggleEmoteMenu()
	end)

	-- Top-Left Simulator Quick Feature Dock (7-Day Rewards, Betta Index, Farm Upgrade, Quests, Settings & Codes)
	local leftBar = Instance.new("Frame")
	leftBar.Name = "LeftSimulatorIconColumn"
	leftBar.Position = UDim2.fromOffset(12, 108)
	leftBar.Size = UDim2.fromOffset(162, 262)
	leftBar.BackgroundTransparency = 1
	leftBar.Parent = ScreenGui
	AttachResponsiveScale(leftBar)

	local leftGrid = Instance.new("UIGridLayout")
	leftGrid.CellSize = UDim2.fromOffset(74, 78)
	leftGrid.CellPadding = UDim2.fromOffset(8, 8)
	leftGrid.SortOrder = Enum.SortOrder.LayoutOrder
	leftGrid.Parent = leftBar

	local function toggleSingleModalTab(tabKey: string)
		if IsModalOpen and CurrentTab == tabKey then
			SetModalVisible(false)
		else
			SetModalVisible(true, tabKey)
		end
	end

	local leftEntries = {
		{ Key = "DailyRewards", Icon = "ui_daily_giftbox", Label = "รางวัล 7 วัน", Accent = GOLD_ACCENT, HasBadge = true },
		{ Key = "FishIndex", Icon = "nav_fish_book", Label = "สมุดปลา", Accent = Color3.fromRGB(82, 204, 255) },
		{ Key = "Farm", Icon = "nav_farm", Label = "อัปฟาร์ม", Accent = Color3.fromRGB(98, 226, 142) },
		{ Key = "QuestsTrade", Icon = "nav_quests", Label = "ภารกิจ", Accent = Color3.fromRGB(255, 178, 72) },
		{ Key = "SettingsCodes", Icon = "nav_settings_gear", Label = "ตั้งค่า/โค้ด", Accent = Color3.fromRGB(168, 198, 245) },
	}
	for idx, ent in ipairs(leftEntries) do
		local tile = Instance.new("ImageButton")
		tile.Name = "SideNav_" .. ent.Key
		tile.LayoutOrder = idx
		tile.BackgroundColor3 = Color3.fromRGB(18, 30, 56)
		tile.BackgroundTransparency = 0.10
		tile.AutoButtonColor = false
		tile.BorderSizePixel = 0
		tile.Image = ""
		tile.Parent = leftBar
		AddCorner(tile, 14)
		AddStroke(tile, ent.Accent, 1.5, 0.22)
		BindHoverTween(tile, Color3.fromRGB(18, 30, 56), Color3.fromRGB(30, 48, 86))

		local ic = CreateAssetImage(tile, UDim2.fromOffset(46, 46), UDim2.new(0.5, 0, 0, 5), ent.Icon, Enum.ScaleType.Fit)
		ic.AnchorPoint = Vector2.new(0.5, 0)
		CreateLabel(tile, UDim2.new(1, -6, 0, 18), UDim2.fromOffset(3, 55), ent.Label, 10, TEXT_PRIMARY, true, Enum.TextXAlignment.Center)

		if ent.HasBadge then
			DailyBadgeDot = Instance.new("Frame")
			DailyBadgeDot.Size = UDim2.fromOffset(14, 14)
			DailyBadgeDot.Position = UDim2.new(1, -16, 0, 4)
			DailyBadgeDot.BackgroundColor3 = Color3.fromRGB(248, 58, 68)
			DailyBadgeDot.BorderSizePixel = 0
			DailyBadgeDot.Parent = tile
			AddCorner(DailyBadgeDot, 7)
			AddStroke(DailyBadgeDot, Color3.fromRGB(255, 255, 255), 1.4, 0)
		end

		tile.Activated:Connect(function()
			toggleSingleModalTab(ent.Key)
		end)
	end

	local camQuick = CreateButton(RightBodyHolder, UDim2.fromOffset(111, 34), UDim2.fromOffset(12, 198), "กล้องเวที [C]", GLASS_SOFT, TEXT_PRIMARY, 11, 9)
	AddStroke(camQuick, BORDER_SOFT, 1, 0.35)
	DockRefs.QuickCamBtn = camQuick
	camQuick.MouseButton1Click:Connect(function()
		if Callbacks.OnToggleCamera then Callbacks.OnToggleCamera() end
	end)

	local rulesToggle = CreateButton(RightBodyHolder, UDim2.fromOffset(111, 34), UDim2.fromOffset(129, 198), "กติกาแข่ง", Color3.fromRGB(52, 86, 142), TEXT_PRIMARY, 11, 9)
	AddStroke(rulesToggle, BORDER_SOFT, 1, 0.35)
	DockRefs.RulesToggleBtn = rulesToggle

	-- Collapsible Arena Match Rules Drawer
	RulesDrawer = Instance.new("Frame")
	RulesDrawer.Position = UDim2.fromOffset(10, 238)
	RulesDrawer.Size = UDim2.fromOffset(232, 134)
	RulesDrawer.BackgroundColor3 = Color3.fromRGB(16, 26, 46)
	RulesDrawer.BorderSizePixel = 0
	RulesDrawer.Visible = false
	RulesDrawer.Parent = RightBodyHolder
	AddCorner(RulesDrawer, 11)
	AddStroke(RulesDrawer, BORDER_SOFT, 1, 0.35)

	rulesToggle.MouseButton1Click:Connect(function()
		IsRulesOpen = not IsRulesOpen
		SyncRightPanelHeight()
	end)

	for i, rVal in ipairs(BettaConfig.Constants.RoundChoices or { 1, 3, 5 }) do
		local chip = CreateButton(RulesDrawer, UDim2.fromOffset(68, 26), UDim2.fromOffset(8 + (i - 1) * 72, 8), string.format("%d ยก", rVal), GLASS_SOFT, TEXT_PRIMARY, 11, 7)
		RoundChips[rVal] = chip
		chip.MouseButton1Click:Connect(function()
			if Callbacks.OnMatchConfigChanged then Callbacks.OnMatchConfigChanged(rVal, nil, nil) end
		end)
	end

	for i, tVal in ipairs(BettaConfig.Constants.RoundTimeChoices or { 15, 30, 45, 60 }) do
		local chip = CreateButton(RulesDrawer, UDim2.fromOffset(50, 26), UDim2.fromOffset(8 + (i - 1) * 54, 40), string.format("%dวิ", tVal), GLASS_SOFT, TEXT_PRIMARY, 11, 7)
		TimeChips[tVal] = chip
		chip.MouseButton1Click:Connect(function()
			if Callbacks.OnMatchConfigChanged then Callbacks.OnMatchConfigChanged(nil, tVal, nil) end
		end)
	end

	for i, thKey in ipairs(BettaConfig.ArenaThemeOrder or { "Standard", "Canal", "Neon", "Champion" }) do
		local th = BettaConfig.ArenaThemes[thKey]
		local chip = CreateButton(RulesDrawer, UDim2.fromOffset(103, 24), UDim2.fromOffset(8 + ((i - 1) % 2) * 108, 72 + math.floor((i - 1) / 2) * 28), th and th.Name or thKey, GLASS_SOFT, TEXT_MUTED, 11, 7)
		ThemeChips[thKey] = chip
		chip.MouseButton1Click:Connect(function()
			if Callbacks.OnMatchConfigChanged then Callbacks.OnMatchConfigChanged(nil, nil, thKey) end
		end)
	end

	SyncRightPanelHeight()

	-- 3. Friendly Step-by-Step Kid Helper Hint Bar above Bottom Dock
	HelperBanner = Instance.new("Frame")
	HelperBanner.Name = "KidHelperBanner"
	HelperBanner.AnchorPoint = Vector2.new(0.5, 1)
	HelperBanner.Position = UDim2.new(0.5, 0, 1, -142)
	HelperBanner.Size = UDim2.fromOffset(640, 28)
	HelperBanner.BackgroundColor3 = Color3.fromRGB(16, 28, 50)
	HelperBanner.BackgroundTransparency = 0.14
	HelperBanner.BorderSizePixel = 0
	HelperBanner.Parent = ScreenGui
	AttachResponsiveScale(HelperBanner)
	AddCorner(HelperBanner, 14)
	AddStroke(HelperBanner, Color3.fromRGB(88, 158, 238), 1.2, 0.3)

	HelperLabel = CreateLabel(HelperBanner, UDim2.new(1, -44, 1, 0), UDim2.fromOffset(14, 0), "วิธีเล่นง่ายๆ: กด [มินิเกม] ฝึกปลาให้เก่ง · กด [ตักปลา] พาไปลงสนามแข่ง!", 12, Color3.fromRGB(218, 238, 255), true, Enum.TextXAlignment.Center)
	local hideHelpBtn = CreateButton(HelperBanner, UDim2.fromOffset(22, 20), UDim2.new(1, -26, 0.5, -10), "x", GLASS_SOFT, TEXT_MUTED, 11, 10)
	hideHelpBtn.MouseButton1Click:Connect(function()
		IsHelperHidden = true
		HelperBanner.Visible = false
	end)

	-- 4. Chunky, Colorful Kid-Friendly Bottom Action Dock (756px total width)
	BottomDock = Instance.new("Frame")
	BottomDock.Name = "BottomActionCapsules"
	BottomDock.AnchorPoint = Vector2.new(0.5, 1)
	BottomDock.Position = UDim2.new(0.5, 0, 1, -8)
	BottomDock.Size = UDim2.fromOffset(946, 108)
	BottomDock.BackgroundTransparency = 1
	BottomDock.Parent = ScreenGui
	AttachResponsiveScale(BottomDock)

	local dockLayout = Instance.new("UIListLayout")
	dockLayout.FillDirection = Enum.FillDirection.Horizontal
	dockLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	dockLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	dockLayout.Padding = UDim.new(0, 10)
	dockLayout.Parent = BottomDock

	local function createCapsule(width: number, headerText: string, borderCol: Color3)
		local cap = Instance.new("Frame")
		cap.Size = UDim2.fromOffset(width, 104)
		cap.BackgroundColor3 = GLASS_BG
		cap.BackgroundTransparency = 0.08
		cap.BorderSizePixel = 0
		cap.Active = true
		cap.Parent = BottomDock
		AddCorner(cap, 16)
		AddStroke(cap, borderCol, 1.5, 0.20)
		AddGradient(cap, Color3.fromRGB(24, 36, 62), Color3.fromRGB(10, 16, 28), 90)

		CreateLabel(cap, UDim2.new(1, -12, 0, 16), UDim2.fromOffset(6, 3), headerText, 11, TEXT_MUTED, true, Enum.TextXAlignment.Center)

		local row = Instance.new("Frame")
		row.Position = UDim2.fromOffset(6, 20)
		row.Size = UDim2.new(1, -12, 0, 78)
		row.BackgroundTransparency = 1
		row.Parent = cap
		local rl = Instance.new("UIListLayout")
		rl.FillDirection = Enum.FillDirection.Horizontal
		rl.HorizontalAlignment = Enum.HorizontalAlignment.Center
		rl.VerticalAlignment = Enum.VerticalAlignment.Center
		rl.Padding = UDim.new(0, 6)
		rl.Parent = row
		return row
	end

	local function addMiniCard(rowParent: Instance, width: number, bgCol: Color3, barCol: Color3, hotkey: string?, titleText: string, subText: string, iconKey: string?, onClick)
		local h, s, v = bgCol:ToHSV()
		local hoverCol = Color3.fromHSV(h, math.max(0, s * 0.88), math.min(1, v * 1.18))

		local btn = Instance.new("ImageButton")
		btn.Size = UDim2.fromOffset(width, 76)
		btn.BackgroundColor3 = bgCol
		btn.AutoButtonColor = false
		btn.Image = ""
		btn.BorderSizePixel = 0
		btn.ClipsDescendants = true
		btn.Parent = rowParent
		AddCorner(btn, 12)
		AddStroke(btn, barCol, 1.3, 0.35)
		BindHoverTween(btn, bgCol, hoverCol)

		local topBar = Instance.new("Frame")
		topBar.Position = UDim2.fromOffset(8, 0)
		topBar.Size = UDim2.new(1, -16, 0, 3)
		topBar.BackgroundColor3 = barCol
		topBar.BorderSizePixel = 0
		topBar.Parent = btn
		AddCorner(topBar, 2)

		if iconKey and iconKey ~= "" then
			local ic = CreateAssetImage(btn, UDim2.fromOffset(42, 40), UDim2.new(0.5, -21, 0, 2), iconKey, Enum.ScaleType.Fit, 3)
			ic.Name = "NavIcon"
		end

		if hotkey and hotkey ~= "" then
			local hk = CreateLabel(btn, UDim2.fromOffset(18, 14), UDim2.new(1, -21, 0, 4), hotkey, 9, Color3.fromRGB(245, 250, 255), true, Enum.TextXAlignment.Center)
			hk.BackgroundTransparency = 0.20
			hk.BackgroundColor3 = Color3.fromRGB(10, 16, 28)
			hk.ZIndex = 4
			AddCorner(hk, 4)
		end

		local titleLbl = CreateLabel(btn, UDim2.new(1, -8, 0, 16), UDim2.fromOffset(4, 42), titleText, 10, Color3.fromRGB(255, 255, 255), true, Enum.TextXAlignment.Center)
		local subLbl = CreateLabel(btn, UDim2.new(1, -10, 0, 14), UDim2.fromOffset(5, 59), subText, 9, Color3.fromRGB(230, 243, 255), true, Enum.TextXAlignment.Center)
		subLbl.BackgroundColor3 = Color3.fromRGB(10, 22, 38)
		subLbl.BackgroundTransparency = 0.20
		AddCorner(subLbl, 7)

		btn.Activated:Connect(onClick)
		return { Btn = btn, Bar = topBar, Title = titleLbl, Sub = subLbl }
	end

	local function toggleDockTab(tabKey: string)
		if IsModalOpen and CurrentTab == tabKey then
			SetModalVisible(false)
		else
			SetModalVisible(true, tabKey)
		end
	end

	-- Capsule 1: ดูแลปลากัด (268px — with official nav_feed, nav_clean, nav_scoop icons!)
	local cap1 = createCapsule(268, "ดูแลปลากัด", Color3.fromRGB(72, 208, 168))
	DockRefs.FeedCard = addMiniCard(cap1, 82, Color3.fromRGB(30, 108, 68), Color3.fromRGB(78, 236, 144), "F", "ให้อาหาร", "มี 50 ชิ้น", "nav_feed", function()
		if Callbacks.OnFeed then Callbacks.OnFeed("Pellet") end
	end)
	DockRefs.CleanCard = addMiniCard(cap1, 80, Color3.fromRGB(28, 98, 144), Color3.fromRGB(84, 214, 255), nil, "เปลี่ยนน้ำ", "น้ำใส 95%", "nav_clean", function()
		if Callbacks.OnCleanTank then Callbacks.OnCleanTank() end
	end)
	DockRefs.JarCard = addMiniCard(cap1, 82, Color3.fromRGB(32, 102, 168), Color3.fromRGB(84, 206, 255), "J", "ตักปลา", "ใส่โหลพกพา", "nav_scoop", function()
		if Callbacks.OnScoopOrReturn then Callbacks.OnScoopOrReturn() end
	end)

	-- Capsule 2: เมนูหลัก (426px — official nav_fish_bag, nav_shop, nav_minigames, nav_skilltree, nav_breeding!)
	BottomDock.Size = UDim2.fromOffset(946, 108)
	local cap2 = createCapsule(426, "คลังปลา · ร้านค้า · ผสมพันธุ์", GOLD_ACCENT)
	DockRefs.FarmCard = addMiniCard(cap2, 77, Color3.fromRGB(40, 84, 168), Color3.fromRGB(112, 178, 255), nil, "ปลาฉัน", "มี 5/20 ตัว", "nav_fish_bag", function()
		toggleDockTab("Inventory")
	end)
	addMiniCard(cap2, 73, Color3.fromRGB(182, 112, 28), GOLD_ACCENT, nil, "ร้านค้า", "แสงวิ่งไว", "nav_shop", function()
		ShopFilter = "All"
		toggleDockTab("ShopGacha")
	end)
	addMiniCard(cap2, 75, Color3.fromRGB(32, 128, 118), Color3.fromRGB(72, 240, 204), nil, "มินิเกม", "เล่น 6 เกม", "nav_minigames", function()
		toggleDockTab("Minigames")
	end)
	addMiniCard(cap2, 75, Color3.fromRGB(128, 72, 224), Color3.fromRGB(204, 152, 255), nil, "ผังสกิล", "อัปพลัง", "nav_skilltree", function()
		toggleDockTab("SkillTree")
	end)
	DockRefs.BreedCard = addMiniCard(cap2, 77, Color3.fromRGB(112, 46, 98), Color3.fromRGB(242, 138, 178), nil, "เพาะพันธุ์", "เพาะลูกปลา", "nav_breeding", function()
		toggleDockTab("Breeding")
	end)

	-- Capsule 3: ลงสนามแข่ง (232px — official nav_duel icon!)
	local cap3 = createCapsule(232, "โหมดแข่งขัน", Color3.fromRGB(240, 92, 102))
	DockRefs.BotCard = addMiniCard(cap3, 70, Color3.fromRGB(88, 52, 164), Color3.fromRGB(182, 126, 255), "B", "ดวล AI", "3ยก · 30วิ", "nav_duel", function()
		if Callbacks.OnRequestDuel then Callbacks.OnRequestDuel("Bot") end
	end)
	DockRefs.PvPCard = addMiniCard(cap3, 70, Color3.fromRGB(168, 78, 32), Color3.fromRGB(255, 178, 72), "M", "แข่งเพื่อน", "จับคู่ PvP", "nav_duel", function()
		if Callbacks.OnRequestDuel then Callbacks.OnRequestDuel("PvP") end
	end)
	addMiniCard(cap3, 68, Color3.fromRGB(122, 48, 118), Color3.fromRGB(240, 118, 214), nil, "ชม AI", "ดูแข่ง", nil, function()
		if Callbacks.OnStartExhibition then Callbacks.OnStartExhibition() end
	end)

	RefreshMatchConfigChips()
end

-- =====================================================================
-- BATTLE HUD WITH LIVE ENERGY & COOLDOWN BUTTON FEEDBACK
-- =====================================================================

local function RefreshBattleSkillButtons()
	if CombatIsSpectator then
		return
	end
	for idx = 1, 2 do
		local btn = SkillButtons[idx]
		if btn and btn.Visible then
			local skKey = btn:GetAttribute("SkillKey")
			local skInfo = skKey and BettaConfig.Skills[skKey]
			if skInfo then
				local cdLeft = CombatSkillCooldowns[skKey] or 0
				local cost = skInfo.EnergyCost or 30
				if cdLeft > 0.05 then
					btn.BackgroundColor3 = Color3.fromRGB(48, 58, 78)
					btn.TextColor3 = Color3.fromRGB(185, 200, 224)
					btn.Text = string.format("[%d] %s (รอ %.1fวิ)", idx, skInfo.Name, cdLeft)
				elseif CombatYouEnergy < cost then
					btn.BackgroundColor3 = Color3.fromRGB(44, 68, 104)
					btn.TextColor3 = Color3.fromRGB(190, 215, 248)
					btn.Text = string.format("[%d] %s (พลัง %d/%d)", idx, skInfo.Name, math.floor(CombatYouEnergy), cost)
				else
					btn.BackgroundColor3 = (idx == 1) and Color3.fromRGB(44, 158, 242) or Color3.fromRGB(228, 134, 42)
					btn.TextColor3 = Color3.fromRGB(255, 255, 255)
					btn.Text = string.format("พร้อมใช้! [%d] %s", idx, skInfo.Name)
				end
			end
		end
	end
end

function BettaUI.TriggerCombatSkill(slotIndex: number)
	if not InCombat or CombatIsSpectator then
		return
	end
	local btn = SkillButtons[slotIndex]
	if not btn or not btn.Visible then
		return
	end
	local skKey = btn:GetAttribute("SkillKey")
	local skInfo = skKey and BettaConfig.Skills[skKey]
	if not skKey or not skInfo then
		return
	end
	local cdLeft = CombatSkillCooldowns[skKey] or 0
	if cdLeft > 0.05 then
		BettaUI.ShowToast(string.format("สกิลกำลังพัก รออีก %.1f วินาทีนะ!", cdLeft), true)
		return
	end
	if CombatYouEnergy < (skInfo.EnergyCost or 30) then
		BettaUI.ShowToast(string.format("พลัง EN ยังไม่พอ (%d/%d) รอชาร์จอีกนิดนะ!", math.floor(CombatYouEnergy), skInfo.EnergyCost or 30), true)
		return
	end
	if Callbacks.OnUseSkill then
		Callbacks.OnUseSkill(skKey)
	end
end

local function BuildBattleHUD()
	BattleHUD = Instance.new("Frame")
	BattleHUD.Name = "BattleHUD"
	BattleHUD.Size = UDim2.fromScale(1, 1)
	BattleHUD.BackgroundTransparency = 1
	BattleHUD.Visible = false
	BattleHUD.Parent = ScreenGui

	local header = Instance.new("Frame")
	header.AnchorPoint = Vector2.new(0.5, 0)
	header.Position = UDim2.new(0.5, 0, 0, 6)
	header.Size = UDim2.fromOffset(728, 136)
	header.BackgroundColor3 = GLASS_BG
	header.BackgroundTransparency = 0.12
	header.BorderSizePixel = 0
	header.Active = true
	header.Parent = BattleHUD
	AttachResponsiveScale(header)
	AddCorner(header, 18)
	AddStroke(header, GOLD_ACCENT, 1.6, 0.18)
	AddGradient(header, Color3.fromRGB(24, 36, 62), Color3.fromRGB(10, 16, 28), 90)

	BattleRefs.YouName = CreateLabel(header, UDim2.fromOffset(198, 20), UDim2.fromOffset(16, 6), "ปลาของคุณ", 14, Color3.fromRGB(140, 245, 185), true)
	BattleRefs.YouPipsHolder = Instance.new("Frame")
	BattleRefs.YouPipsHolder.Size = UDim2.fromOffset(84, 16)
	BattleRefs.YouPipsHolder.Position = UDim2.fromOffset(212, 8)
	BattleRefs.YouPipsHolder.BackgroundTransparency = 1
	BattleRefs.YouPipsHolder.Parent = header
	local yPipLayout = Instance.new("UIListLayout")
	yPipLayout.FillDirection = Enum.FillDirection.Horizontal
	yPipLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	yPipLayout.Padding = UDim.new(0, 5)
	yPipLayout.Parent = BattleRefs.YouPipsHolder

	-- Page 9 Exact 4:1 Metallic HP & EN Meters! (256x64 & 232x58)
	local _, yHpFill, yHpText, yHpTrail = CreateMetallicMeter(header, UDim2.fromOffset(276, 69), UDim2.fromOffset(12, 22), false, Color3.fromRGB(238, 68, 88), "100 / 100", 12)
	local _, yEnFill, yEnText, yEnTrail = CreateMetallicMeter(header, UDim2.fromOffset(244, 61), UDim2.fromOffset(12, 76), true, Color3.fromRGB(46, 168, 252), "25 / 100", 11)
	yEnTrail.Visible = false
	BattleRefs.YouHpFill = yHpFill
	BattleRefs.YouHpTrail = yHpTrail
	BattleRefs.YouHpText = yHpText
	BattleRefs.YouEnFill = yEnFill
	BattleRefs.YouEnText = yEnText

	local clockBox = Instance.new("Frame")
	clockBox.AnchorPoint = Vector2.new(0.5, 0)
	clockBox.Position = UDim2.new(0.5, 0, 0, 24)
	clockBox.Size = UDim2.fromOffset(124, 88)
	clockBox.BackgroundColor3 = GLASS_SOFT
	clockBox.BorderSizePixel = 0
	clockBox.Parent = header
	AddCorner(clockBox, 14)
	AddStroke(clockBox, GOLD_ACCENT, 1.5, 0.20)

	BattleRefs.RoundLabel = CreateLabel(clockBox, UDim2.fromScale(1, 0.40), UDim2.fromOffset(0, 6), "ยก 1 / 3", 13, GOLD_ACCENT, true, Enum.TextXAlignment.Center)
	BattleRefs.TimerLabel = CreateLabel(clockBox, UDim2.fromScale(1, 0.56), UDim2.fromScale(0, 0.40), "00:30", 22, TEXT_PRIMARY, true, Enum.TextXAlignment.Center)

	BattleRefs.EnemyName = CreateLabel(header, UDim2.fromOffset(198, 20), UDim2.new(1, -214, 0, 6), "คู่ต่อสู้", 14, Color3.fromRGB(255, 168, 178), true, Enum.TextXAlignment.Right)
	BattleRefs.EnemyPipsHolder = Instance.new("Frame")
	BattleRefs.EnemyPipsHolder.Size = UDim2.fromOffset(84, 16)
	BattleRefs.EnemyPipsHolder.Position = UDim2.new(1, -298, 0, 8)
	BattleRefs.EnemyPipsHolder.BackgroundTransparency = 1
	BattleRefs.EnemyPipsHolder.Parent = header
	local ePipLayout = Instance.new("UIListLayout")
	ePipLayout.FillDirection = Enum.FillDirection.Horizontal
	ePipLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	ePipLayout.Padding = UDim.new(0, 5)
	ePipLayout.Parent = BattleRefs.EnemyPipsHolder

	local _, eHpFill, eHpText, eHpTrail = CreateMetallicMeter(header, UDim2.fromOffset(276, 69), UDim2.new(1, -288, 0, 22), false, Color3.fromRGB(238, 68, 88), "100 / 100", 12)
	local _, eEnFill, eEnText, eEnTrail = CreateMetallicMeter(header, UDim2.new(0, 244, 0, 61), UDim2.new(1, -256, 0, 76), true, Color3.fromRGB(46, 168, 252), "25 / 100", 11)
	eEnTrail.Visible = false
	BattleRefs.EnemyHpFill = eHpFill
	BattleRefs.EnemyHpTrail = eHpTrail
	BattleRefs.EnemyHpText = eHpText
	BattleRefs.EnemyEnFill = eEnFill
	BattleRefs.EnemyEnText = eEnText

	local skillBar = Instance.new("Frame")
	skillBar.AnchorPoint = Vector2.new(0.5, 1)
	skillBar.Position = UDim2.new(0.5, 0, 1, -12)
	skillBar.Size = UDim2.fromOffset(640, 68)
	skillBar.BackgroundColor3 = GLASS_BG
	skillBar.BackgroundTransparency = 0.08
	skillBar.BorderSizePixel = 0
	skillBar.Active = true
	skillBar.Parent = BattleHUD
	AttachResponsiveScale(skillBar)
	AddCorner(skillBar, 16)
	AddStroke(skillBar, BORDER_SOFT, 1.4, 0.2)
	AddGradient(skillBar, Color3.fromRGB(24, 36, 62), Color3.fromRGB(11, 17, 30), 90)

	local sLayout = Instance.new("UIListLayout")
	sLayout.FillDirection = Enum.FillDirection.Horizontal
	sLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	sLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	sLayout.Padding = UDim.new(0, 10)
	sLayout.Parent = skillBar

	for idx = 1, 2 do
		local btn = CreateButton(skillBar, UDim2.fromOffset(234, 48), UDim2.new(), "[สกิล " .. idx .. "]", Color3.fromRGB(58, 132, 236), nil, 13, 11)
		AddStroke(btn, Color3.fromRGB(156, 220, 255), 1.2, 0.28)
		SkillButtons[idx] = btn
		btn.MouseButton1Click:Connect(function()
			BettaUI.TriggerCombatSkill(idx)
		end)
	end

	BattleRefs.CamToggleBtn = CreateButton(skillBar, UDim2.fromOffset(128, 48), UDim2.new(), "กล้องเวที [C]", GLASS_SOFT, TEXT_PRIMARY, 12, 11)
	AddStroke(BattleRefs.CamToggleBtn, BORDER_SOFT, 1, 0.3)
	BattleRefs.CamToggleBtn.MouseButton1Click:Connect(function()
		if Callbacks.OnToggleCamera then Callbacks.OnToggleCamera() end
	end)

	CenterBanner = Instance.new("Frame")
	CenterBanner.AnchorPoint = Vector2.new(0.5, 0)
	CenterBanner.Position = UDim2.new(0.5, 0, 0, 150)
	CenterBanner.Size = UDim2.fromOffset(510, 92)
	CenterBanner.BackgroundColor3 = GLASS_BG
	CenterBanner.BackgroundTransparency = 0.06
	CenterBanner.BorderSizePixel = 0
	CenterBanner.Active = true
	CenterBanner.Visible = false
	CenterBanner.Parent = ScreenGui
	AttachResponsiveScale(CenterBanner)
	AddCorner(CenterBanner, 16)
	AddStroke(CenterBanner, GOLD_ACCENT, 2.0, 0.1)
	AddGradient(CenterBanner, Color3.fromRGB(24, 36, 62), Color3.fromRGB(11, 17, 30), 90)

	BattleRefs.BannerTitle = CreateLabel(CenterBanner, UDim2.new(1, -24, 0, 32), UDim2.fromOffset(12, 10), "", 19, GOLD_ACCENT, true, Enum.TextXAlignment.Center)
	BattleRefs.BannerSub = CreateLabel(CenterBanner, UDim2.new(1, -24, 0, 22), UDim2.fromOffset(12, 43), "", 13, TEXT_PRIMARY, false, Enum.TextXAlignment.Center)
	local bannerBarBg, bannerBarFill = CreateBar(CenterBanner, UDim2.new(1, -40, 0, 10), UDim2.fromOffset(20, 71), GOLD_ACCENT)
	BattleRefs.BannerBarBg = bannerBarBg
	BattleRefs.BannerBarFill = bannerBarFill
	bannerBarBg.Visible = false

	-- Reuse the cartoon fish models as compact round-status portraits.
	BattleRefs.YouPortrait = Instance.new("ViewportFrame")
	BattleRefs.YouPortrait.Name = "YouFishPortrait"
	BattleRefs.YouPortrait.Size = UDim2.fromOffset(54, 54)
	BattleRefs.YouPortrait.Position = UDim2.fromOffset(10, 18)
	BattleRefs.YouPortrait.BackgroundColor3 = Color3.fromRGB(36, 126, 176)
	BattleRefs.YouPortrait.BackgroundTransparency = 0.08
	BattleRefs.YouPortrait.Visible = false
	BattleRefs.YouPortrait.ZIndex = 2
	BattleRefs.YouPortrait.Parent = CenterBanner
	AddCorner(BattleRefs.YouPortrait, 16)
	AddStroke(BattleRefs.YouPortrait, Color3.fromRGB(116, 220, 255), 1.6, 0.05)

	BattleRefs.EnemyPortrait = Instance.new("ViewportFrame")
	BattleRefs.EnemyPortrait.Name = "EnemyFishPortrait"
	BattleRefs.EnemyPortrait.Size = UDim2.fromOffset(54, 54)
	BattleRefs.EnemyPortrait.Position = UDim2.new(1, -64, 0, 18)
	BattleRefs.EnemyPortrait.BackgroundColor3 = Color3.fromRGB(184, 76, 94)
	BattleRefs.EnemyPortrait.BackgroundTransparency = 0.08
	BattleRefs.EnemyPortrait.Visible = false
	BattleRefs.EnemyPortrait.ZIndex = 2
	BattleRefs.EnemyPortrait.Parent = CenterBanner
	AddCorner(BattleRefs.EnemyPortrait, 16)
	AddStroke(BattleRefs.EnemyPortrait, Color3.fromRGB(255, 164, 176), 1.6, 0.05)
end

local function RenderWinPips(holder: Frame, wins: number, needed: number, activeColor: Color3)
	for _, ch in ipairs(holder:GetChildren()) do
		if ch:IsA("Frame") then
			ch:Destroy()
		end
	end
	for i = 1, math.max(1, needed) do
		local pip = Instance.new("Frame")
		pip.Size = UDim2.fromOffset(13, 13)
		pip.BackgroundColor3 = (i <= wins) and activeColor or Color3.fromRGB(36, 48, 72)
		pip.BorderSizePixel = 0
		pip.Parent = holder
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(1, 0)
		c.Parent = pip
	end
end

local function BuildModalAndToast()
	ModalBackdrop = Instance.new("Frame")
	ModalBackdrop.Position = UDim2.fromOffset(0, -64)
	ModalBackdrop.Size = UDim2.new(1, 0, 1, 64)
	ModalBackdrop.BackgroundColor3 = Color3.fromRGB(4, 8, 16)
	ModalBackdrop.BackgroundTransparency = 0.40
	ModalBackdrop.Active = true
	ModalBackdrop.Visible = false
	ModalBackdrop.ZIndex = 20
	ModalBackdrop.Parent = ScreenGui
	AddModalBlocker(ModalBackdrop, function()
		SetModalVisible(false)
	end)

	ModalFrame = Instance.new("Frame")
	ModalFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	ModalFrame.Position = UDim2.new(0.5, 0, 0.5, 10)
	ModalFrame.Size = UDim2.fromOffset(880, 560)
	ModalFrame.BackgroundTransparency = 1
	ModalFrame.BorderSizePixel = 0
	ModalFrame.Active = true
	ModalFrame.ZIndex = 2
	ModalFrame.Parent = ModalBackdrop
	AttachResponsiveScale(ModalFrame)

	-- Page 3 Bottom Layer: window_bg_pattern.png
	local winBg = CreateAssetImage(ModalFrame, UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), "window_bg_pattern", Enum.ScaleType.Stretch, 1)
	winBg.Name = "WindowBgPattern"

	-- Page 3 Header Ribbon: header_ribbon_gold.png centered on top border with dynamic title!
	local ribbonImg = CreateAssetImage(ModalFrame, UDim2.fromOffset(368, 80), UDim2.new(0.5, 0, 0, -18), "header_ribbon_gold", Enum.ScaleType.Fit, 5)
	ribbonImg.AnchorPoint = Vector2.new(0.5, 0)
	ModalRibbonLabel = CreateLabel(ribbonImg, UDim2.new(0.76, 0, 0.50, 0), UDim2.fromScale(0.12, 0.19), "คลังปลาของฉัน", 17, Color3.fromRGB(48, 24, 4), true, Enum.TextXAlignment.Center)
	ModalRibbonLabel.ZIndex = 6

	-- Currency Badges inside Modal Header with real icon_coin_gold & icon_star_gem
	local mCoinBox = Instance.new("Frame")
	mCoinBox.Size = UDim2.fromOffset(152, 28)
	mCoinBox.Position = UDim2.fromOffset(22, 14)
	mCoinBox.BackgroundColor3 = Color3.fromRGB(16, 26, 48)
	mCoinBox.BorderSizePixel = 0
	mCoinBox.ZIndex = 4
	mCoinBox.Parent = ModalFrame
	AddCorner(mCoinBox, 14)
	AddStroke(mCoinBox, GOLD_ACCENT, 1.3, 0.25)
	CreateAssetImage(mCoinBox, UDim2.fromOffset(22, 22), UDim2.fromOffset(4, 3), "icon_coin_gold", Enum.ScaleType.Fit, 5)
	ModalCoinsLbl = CreateLabel(mCoinBox, UDim2.new(1, -32, 1, 0), UDim2.fromOffset(30, 0), "0", 13, GOLD_ACCENT, true)
	ModalCoinsLbl.ZIndex = 5

	local mStarBox = Instance.new("Frame")
	mStarBox.Size = UDim2.fromOffset(142, 28)
	mStarBox.Position = UDim2.new(1, -214, 0, 14)
	mStarBox.BackgroundColor3 = Color3.fromRGB(16, 26, 48)
	mStarBox.BorderSizePixel = 0
	mStarBox.ZIndex = 4
	mStarBox.Parent = ModalFrame
	AddCorner(mStarBox, 14)
	AddStroke(mStarBox, Color3.fromRGB(92, 198, 255), 1.3, 0.25)
	CreateAssetImage(mStarBox, UDim2.fromOffset(22, 22), UDim2.fromOffset(4, 3), "icon_star_gem", Enum.ScaleType.Fit, 5)
	ModalPointsLbl = CreateLabel(mStarBox, UDim2.new(1, -32, 1, 0), UDim2.fromOffset(30, 0), "0", 13, Color3.fromRGB(148, 226, 255), true)
	ModalPointsLbl.ZIndex = 5

	local closeBtn = CreateAssetButton(ModalFrame, UDim2.fromOffset(52, 34), UDim2.new(1, -66, 0, 11), "ปิด", "btn_red", Color3.fromRGB(255, 255, 255), 13, 6)
	closeBtn.Activated:Connect(function()
		SetModalVisible(false)
	end)

	local tabs = {
		{ Key = "Inventory", Label = "ปลาฉัน" },
		{ Key = "ShopGacha", Label = "ร้านค้า" },
		{ Key = "SkillTree", Label = "ผังสกิล" },
		{ Key = "Minigames", Label = "มินิเกม" },
		{ Key = "Breeding", Label = "เพาะพันธุ์" },
		{ Key = "Farm", Label = "อัปฟาร์ม" },
		{ Key = "DailyRewards", Label = "รางวัล 7 วัน" },
		{ Key = "FishIndex", Label = "สมุดปลา" },
		{ Key = "QuestsTrade", Label = "ภารกิจ" },
		{ Key = "SettingsCodes", Label = "ตั้งค่า/โค้ด" },
	}
	for i, t in ipairs(tabs) do
		local tb = CreateButton(ModalFrame, UDim2.fromOffset(80, 32), UDim2.fromOffset(20 + (i - 1) * 84, 54), t.Label, GLASS_SOFT, TEXT_MUTED, 11, 9)
		tb.ZIndex = 4
		TabButtons[t.Key] = tb
		tb.MouseButton1Click:Connect(function()
			CurrentTab = t.Key
			PendingSellBettaId = nil
			RebuildModalContent(false)
		end)
	end

	ShopFilterBar = Instance.new("Frame")
	ShopFilterBar.Size = UDim2.new(1, -36, 0, 32)
	ShopFilterBar.Position = UDim2.fromOffset(18, 92)
	ShopFilterBar.BackgroundTransparency = 1
	ShopFilterBar.Visible = false
	ShopFilterBar.Parent = ModalFrame

	local filters = {
		{ Key = "All", Label = "ทั้งหมด" },
		{ Key = "Fish", Label = "ปลากัด & ไข่" },
		{ Key = "Food", Label = "อาหารปลา (6)" },
		{ Key = "Item", Label = "ยา & สกิล (6)" },
		{ Key = "Trail", Label = "เส้นแสงวิ่งไว (6)" },
	}
	for i, f in ipairs(filters) do
		local fb = CreateButton(ShopFilterBar, UDim2.fromOffset(162, 30), UDim2.fromOffset((i - 1) * 168, 1), f.Label, GLASS_SOFT, TEXT_PRIMARY, 12, 9)
		ShopFilterButtons[f.Key] = fb
		fb.MouseButton1Click:Connect(function()
			ShopFilter = f.Key
			RebuildModalContent(false)
		end)
	end

	FarmSummaryBar = Instance.new("Frame")
	FarmSummaryBar.Size = UDim2.new(1, -36, 0, 52)
	FarmSummaryBar.Position = UDim2.fromOffset(18, 92)
	FarmSummaryBar.BackgroundColor3 = Color3.fromRGB(20, 40, 66)
	FarmSummaryBar.BorderSizePixel = 0
	FarmSummaryBar.Visible = false
	FarmSummaryBar.Parent = ModalFrame
	AddCorner(FarmSummaryBar, 11)
	AddStroke(FarmSummaryBar, GOLD_ACCENT, 1.3, 0.25)
	local fTitle = CreateLabel(FarmSummaryBar, UDim2.new(1, -24, 0, 22), UDim2.fromOffset(12, 6), "สถานะฟาร์มส่วนตัว", 14, GOLD_ACCENT, true)
	fTitle.Name = "TitleLbl"
	local fSub = CreateLabel(FarmSummaryBar, UDim2.new(1, -24, 0, 18), UDim2.fromOffset(12, 28), "-", 12, Color3.fromRGB(165, 228, 255), false)
	fSub.Name = "SubLbl"

	ModalScroll = Instance.new("ScrollingFrame")
	ModalScroll.Size = UDim2.new(1, -36, 1, -106)
	ModalScroll.Position = UDim2.fromOffset(18, 94)
	ModalScroll.CanvasSize = UDim2.fromOffset(0, 0)
	ModalScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	ModalScroll.BackgroundTransparency = 1
	ModalScroll.BorderSizePixel = 0
	ModalScroll.ScrollBarThickness = 7
	ModalScroll.Parent = ModalFrame

	MinigameBackdrop = Instance.new("Frame")
	MinigameBackdrop.Position = UDim2.fromOffset(0, -64)
	MinigameBackdrop.Size = UDim2.new(1, 0, 1, 64)
	MinigameBackdrop.BackgroundColor3 = Color3.fromRGB(4, 8, 16)
	MinigameBackdrop.BackgroundTransparency = 0.34
	MinigameBackdrop.Active = true
	MinigameBackdrop.Visible = false
	MinigameBackdrop.ZIndex = 34
	MinigameBackdrop.Parent = ScreenGui

	DetailBackdrop = Instance.new("Frame")
	DetailBackdrop.Position = UDim2.fromOffset(0, -64)
	DetailBackdrop.Size = UDim2.new(1, 0, 1, 64)
	DetailBackdrop.BackgroundColor3 = Color3.fromRGB(4, 8, 16)
	DetailBackdrop.BackgroundTransparency = 0.32
	DetailBackdrop.Active = true
	DetailBackdrop.Visible = false
	DetailBackdrop.ZIndex = 36
	DetailBackdrop.Parent = ScreenGui

	WheelBackdrop = Instance.new("Frame")
	WheelBackdrop.Position = UDim2.fromOffset(0, -64)
	WheelBackdrop.Size = UDim2.new(1, 0, 1, 64)
	WheelBackdrop.BackgroundColor3 = Color3.fromRGB(4, 8, 16)
	WheelBackdrop.BackgroundTransparency = 0.34
	WheelBackdrop.Active = true
	WheelBackdrop.Visible = false
	WheelBackdrop.ZIndex = 35
	WheelBackdrop.Parent = ScreenGui

	ToastFrame = Instance.new("Frame")
	ToastFrame.AnchorPoint = Vector2.new(0.5, 0)
	ToastFrame.Position = UDim2.new(0.5, 0, 0, 150)
	ToastFrame.Size = UDim2.fromOffset(440, 42)
	ToastFrame.BackgroundColor3 = GLASS_BG
	ToastFrame.BackgroundTransparency = 0.06
	ToastFrame.Visible = false
	ToastFrame.ZIndex = 40
	ToastFrame.Parent = ScreenGui
	AttachResponsiveScale(ToastFrame)
	AddCorner(ToastFrame, 12)
	AddStroke(ToastFrame, Color3.fromRGB(68, 218, 142), 1.6, 0.1)
	AddGradient(ToastFrame, Color3.fromRGB(24, 36, 62), Color3.fromRGB(11, 17, 30), 90)
	ToastLabel = CreateLabel(ToastFrame, UDim2.new(1, -20, 1, 0), UDim2.fromOffset(10, 0), "", 14, TEXT_PRIMARY, true, Enum.TextXAlignment.Center)

	-- Page 6 Official 6-Emote Menu Popup with Character Pose ImageButtons!
	EmotePopup = Instance.new("Frame")
	EmotePopup.Name = "EmoteMenuPopup"
	EmotePopup.AnchorPoint = Vector2.new(1, 1)
	EmotePopup.Position = UDim2.new(1, -14, 1, -104)
	EmotePopup.Size = UDim2.fromOffset(312, 286)
	EmotePopup.BackgroundTransparency = 1
	EmotePopup.BorderSizePixel = 0
	EmotePopup.Visible = false
	EmotePopup.ZIndex = 30
	EmotePopup.Parent = ScreenGui
	AttachResponsiveScale(EmotePopup)

	CreateAssetImage(EmotePopup, UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), "window_bg_pattern", Enum.ScaleType.Stretch, 30)

	CreateLabel(EmotePopup, UDim2.fromOffset(228, 24), UDim2.fromOffset(16, 10), "เมนูท่าทาง 6 ท่า [G]", 14, GOLD_ACCENT, true).ZIndex = 32
	local closeEmoteBtn = CreateAssetButton(EmotePopup, UDim2.fromOffset(44, 26), UDim2.new(1, -56, 0, 9), "ปิด", "btn_red", Color3.fromRGB(255, 255, 255), 11, 32)
	closeEmoteBtn.Activated:Connect(function()
		IsEmoteOpen = false
		EmotePopup.Visible = false
	end)

	table.clear(EmoteSlotStrokes)
	for idx, em in ipairs(BettaConfig.Emotes or {}) do
		local col = (idx - 1) % 3
		local row = math.floor((idx - 1) / 3)
		local slot = Instance.new("ImageButton")
		slot.Name = "EmoteBtn_" .. em.Key
		slot.Size = UDim2.fromOffset(88, 92)
		slot.Position = UDim2.fromOffset(16 + col * 96, 42 + row * 98)
		slot.BackgroundColor3 = Color3.fromRGB(18, 30, 56)
		slot.BackgroundTransparency = 0.12
		slot.AutoButtonColor = false
		slot.BorderSizePixel = 0
		slot.Image = ""
		slot.ZIndex = 32
		slot.Parent = EmotePopup
		AddCorner(slot, 12)
		local st = AddStroke(slot, BORDER_SOFT, 1.5, 0.25)
		EmoteSlotStrokes[em.Key] = { Frame = slot, Stroke = st }

		local poseImg = CreateAssetImage(slot, UDim2.fromOffset(58, 58), UDim2.new(0.5, 0, 0, 5), em.AssetKey or "emote_wave", Enum.ScaleType.Fit, 33)
		poseImg.AnchorPoint = Vector2.new(0.5, 0)
		local nLbl = CreateLabel(slot, UDim2.new(1, -6, 0, 18), UDim2.fromOffset(3, 68), em.Name, 11, TEXT_PRIMARY, true, Enum.TextXAlignment.Center)
		nLbl.ZIndex = 33

		slot.Activated:Connect(function()
			if Callbacks.OnPlayEmote then
				Callbacks.OnPlayEmote(em.Key)
			end
		end)
	end

	local stopEmoteBtn = CreateAssetButton(EmotePopup, UDim2.new(1, -32, 0, 34), UDim2.fromOffset(16, 240), "หยุดท่าทาง", "btn_blue", Color3.fromRGB(255, 255, 255), 12, 32)
	stopEmoteBtn.Activated:Connect(function()
		if Callbacks.OnPlayEmote then
			Callbacks.OnPlayEmote("Stop")
		end
	end)

	GachaBackdrop = Instance.new("Frame")
	GachaBackdrop.Position = UDim2.fromOffset(0, -64)
	GachaBackdrop.Size = UDim2.new(1, 0, 1, 64)
	GachaBackdrop.BackgroundColor3 = Color3.fromRGB(4, 8, 16)
	GachaBackdrop.BackgroundTransparency = 0.22
	GachaBackdrop.Active = true
	GachaBackdrop.Visible = false
	GachaBackdrop.ZIndex = 38
	GachaBackdrop.Parent = ScreenGui

	MatchResultBackdrop = Instance.new("Frame")
	MatchResultBackdrop.Position = UDim2.fromOffset(0, -64)
	MatchResultBackdrop.Size = UDim2.new(1, 0, 1, 64)
	MatchResultBackdrop.BackgroundColor3 = Color3.fromRGB(4, 8, 16)
	MatchResultBackdrop.BackgroundTransparency = 0.28
	MatchResultBackdrop.Active = true
	MatchResultBackdrop.Visible = false
	MatchResultBackdrop.ZIndex = 37
	MatchResultBackdrop.Parent = ScreenGui
end

function BettaUI.SetActiveEmoteKey(activeKey: string?)
	ActiveEmoteKeyUI = activeKey
	for k, ref in pairs(EmoteSlotStrokes) do
		local isPlaying = (k == activeKey)
		if ref.Stroke then
			ref.Stroke.Color = isPlaying and GOLD_ACCENT or BORDER_SOFT
			ref.Stroke.Thickness = isPlaying and 2.6 or 1.5
			ref.Stroke.Transparency = isPlaying and 0 or 0.25
		end
		if ref.Frame then
			ref.Frame.BackgroundColor3 = isPlaying and Color3.fromRGB(36, 58, 96) or Color3.fromRGB(18, 30, 56)
		end
	end
end

local function ShowBanner(titleText: string, subText: string, borderColor: Color3?, autoHideSeconds: number?, barPct: number?)
	if not CenterBanner then
		return
	end
	BattleRefs.BannerTitle.Text = titleText
	BattleRefs.BannerSub.Text = subText or ""
	BattleRefs.BannerTitle.TextColor3 = borderColor or GOLD_ACCENT
	if InCombat then
		CenterBanner.AnchorPoint = Vector2.new(0, 0)
		CenterBanner.Position = UDim2.fromOffset(12, 150)
		CenterBanner.Size = UDim2.fromOffset(420, 92)
		BattleRefs.YouPortrait.Visible = true
		BattleRefs.EnemyPortrait.Visible = true
		BattleRefs.BannerTitle.Position = UDim2.fromOffset(66, 10)
		BattleRefs.BannerTitle.Size = UDim2.new(1, -132, 0, 32)
		BattleRefs.BannerTitle.TextSize = 15
		BattleRefs.BannerSub.Position = UDim2.fromOffset(66, 43)
		BattleRefs.BannerSub.Size = UDim2.new(1, -132, 0, 22)
		BattleRefs.BannerSub.TextSize = 11
		BattleRefs.BannerBarBg.Position = UDim2.fromOffset(68, 71)
		BattleRefs.BannerBarBg.Size = UDim2.new(1, -136, 0, 10)
	else
		CenterBanner.AnchorPoint = Vector2.new(0.5, 0)
		CenterBanner.Position = UDim2.new(0.5, 0, 0, 150)
		CenterBanner.Size = UDim2.fromOffset(510, 92)
		BattleRefs.YouPortrait.Visible = false
		BattleRefs.EnemyPortrait.Visible = false
		BattleRefs.BannerTitle.Position = UDim2.fromOffset(12, 10)
		BattleRefs.BannerTitle.Size = UDim2.new(1, -24, 0, 32)
		BattleRefs.BannerTitle.TextSize = 19
		BattleRefs.BannerSub.Position = UDim2.fromOffset(12, 43)
		BattleRefs.BannerSub.Size = UDim2.new(1, -24, 0, 22)
		BattleRefs.BannerSub.TextSize = 13
		BattleRefs.BannerBarBg.Position = UDim2.fromOffset(20, 71)
		BattleRefs.BannerBarBg.Size = UDim2.new(1, -40, 0, 10)
	end
	local stroke = CenterBanner:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = borderColor or GOLD_ACCENT
	end
	if barPct then
		BattleRefs.BannerBarBg.Visible = true
		BattleRefs.BannerBarFill.Size = UDim2.fromScale(math.clamp(barPct, 0, 1), 1)
		BattleRefs.BannerBarFill.BackgroundColor3 = borderColor or GOLD_ACCENT
	else
		BattleRefs.BannerBarBg.Visible = false
	end
	CenterBanner.Visible = true
	if autoHideSeconds and autoHideSeconds > 0 then
		local capturedTitle = titleText
		task.delay(autoHideSeconds, function()
			if CenterBanner and BattleRefs.BannerTitle.Text == capturedTitle then
				CenterBanner.Visible = false
			end
		end)
	end
end

local function FormatClock(sec: number?): string
	local s = math.max(0, math.floor(sec or 0))
	local m = math.floor(s / 60)
	local rem = s % 60
	return string.format("%02d:%02d", m, rem)
end

function BettaUI.Init(callbacks)
	Callbacks = callbacks or {}
	local playerGui = LocalPlayer:WaitForChild("PlayerGui")

	local old = playerGui:FindFirstChild("BettaGameGui")
	if old then
		old:Destroy()
	end

	ScreenGui = Instance.new("ScreenGui")
	ScreenGui.Name = "BettaGameGui"
	ScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	ScreenGui.ResetOnSpawn = false
	ScreenGui.IgnoreGuiInset = false
	ScreenGui.Parent = playerGui

	BuildMainHUD()
	BuildBattleHUD()
	BuildModalAndToast()
	UpdateResponsiveScales()

	local vpConn = nil
	local function bindCameraViewport()
		if vpConn then
			vpConn:Disconnect()
			vpConn = nil
		end
		local cam = Workspace.CurrentCamera
		if cam then
			vpConn = cam:GetPropertyChangedSignal("ViewportSize"):Connect(UpdateResponsiveScales)
		end
		UpdateResponsiveScales()
	end
	bindCameraViewport()
	Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCameraViewport)

	local angle = 0
	local lastSecCheck = 0
	RunService.RenderStepped:Connect(function(dt)
		if IsModalOpen or MinigameActive or IsDetailOpen or IsWheelOpen then
			if UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default then
				UserInputService.MouseBehavior = Enum.MouseBehavior.Default
			end
			if not UserInputService.MouseIconEnabled then
				UserInputService.MouseIconEnabled = true
			end
		end
		angle = (angle + dt * 28) % 360
		if HeroViewportFish and HeroViewportFish.Parent then
			HeroViewportFish:PivotTo(CFrame.Angles(0, math.rad(115 + angle), 0))
		end
		if DetailViewportModel and DetailViewportModel.Parent then
			DetailViewportModel:PivotTo(CFrame.Angles(0, math.rad(angle * 1.3), 0))
		end
		if GachaPreviewFish and GachaPreviewFish.Parent then
			GachaPreviewFish:PivotTo(CFrame.Angles(0, math.rad(115 + angle * 1.4), 0))
		end
		if GachaSunburstRef and GachaSunburstRef.Parent then
			local lowFX = CurrentProfile and CurrentProfile.Settings and CurrentProfile.Settings.LowFX
			if not lowFX then
				GachaSpinAngle = (GachaSpinAngle + dt * 36) % 360
				GachaSunburstRef.Rotation = GachaSpinAngle
			end
		end

		if InCombat then
			local changed = false
			for sk, cd in pairs(CombatSkillCooldowns) do
				if cd > 0 then
					CombatSkillCooldowns[sk] = math.max(0, cd - dt)
					changed = true
				end
			end
			if changed then
				RefreshBattleSkillButtons()
			end
		end

		local nowC = os.clock()
		if (nowC - lastSecCheck) >= 0.5 then
			lastSecCheck = nowC
			UpdateDynamicBreedingUI()
		end
	end)
end

function BettaUI.UpdateProfile(profile)
	CurrentProfile = profile
	RenderHeaderAndPanel()
	if IsModalOpen then
		RebuildModalContent(true)
	end
end

function BettaUI.UpdateLeaderboard(entries)
	LeaderboardEntries = (typeof(entries) == "table") and entries or {}
	if IsModalOpen and CurrentTab == "QuestsTrade" then
		RebuildModalContent(true)
	end
end

function BettaUI.SetMatchConfig(cfg)
	if typeof(cfg) == "table" then
		CurrentMatchConfig.TotalRounds = cfg.TotalRounds or CurrentMatchConfig.TotalRounds
		CurrentMatchConfig.RoundSeconds = cfg.RoundSeconds or CurrentMatchConfig.RoundSeconds
		CurrentMatchConfig.ArenaTheme = cfg.ArenaTheme or CurrentMatchConfig.ArenaTheme
	end
	RefreshMatchConfigChips()
end

function BettaUI.OpenModal(tabName: string?)
	local resolved = tabName or "ShopGacha"
	if resolved == "Shop" then
		resolved = "ShopGacha"
		ShopFilter = "All"
	elseif resolved == "Items" then
		resolved = "ShopGacha"
		ShopFilter = "Item"
	elseif resolved == "GachaBreed" then
		resolved = "Breeding"
	end
	SetModalVisible(true, resolved)
end

function BettaUI.SetCameraButtonState(isArenaCam: boolean)
	local label = isArenaCam and "ออกมุมกล้อง [C]" or "กล้องเวที [C]"
	local bg = isArenaCam and Color3.fromRGB(228, 152, 42) or GLASS_SOFT
	if DockRefs.QuickCamBtn then
		DockRefs.QuickCamBtn.Text = label
		DockRefs.QuickCamBtn.BackgroundColor3 = bg
	end
	if BattleRefs.CamToggleBtn then
		BattleRefs.CamToggleBtn.Text = label
		BattleRefs.CamToggleBtn.BackgroundColor3 = bg
	end
end

function BettaUI.SetQueueState(isQueued: boolean)
	if DockRefs.PvPCard then
		DockRefs.PvPCard.Title.Text = isQueued and "กำลังรอเพื่อน..." or "แข่งเพื่อน"
		DockRefs.PvPCard.Sub.Text = isQueued and "กดเพื่อยกเลิก" or "จับคู่ PvP"
		DockRefs.PvPCard.Btn.BackgroundColor3 = isQueued and Color3.fromRGB(224, 156, 36) or Color3.fromRGB(168, 78, 32)
	end
end

local ToastToken = 0
function BettaUI.ShowToast(message: string, isError: boolean?)
	if not ToastFrame then
		return
	end
	ToastToken += 1
	local myToken = ToastToken
	ToastLabel.Text = message
	if InCombat then
		ToastFrame.AnchorPoint = Vector2.new(1, 0)
		ToastFrame.Position = UDim2.new(1, -12, 0, 150)
		ToastFrame.Size = UDim2.fromOffset(340, 42)
		ToastLabel.TextSize = 12
	else
		ToastFrame.AnchorPoint = Vector2.new(0.5, 0)
		ToastFrame.Position = UDim2.new(0.5, 0, 0, 150)
		ToastFrame.Size = UDim2.fromOffset(440, 42)
		ToastLabel.TextSize = 14
	end
	ToastLabel.TextColor3 = isError and Color3.fromRGB(255, 172, 172) or Color3.fromRGB(220, 255, 236)
	local stroke = ToastFrame:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = isError and Color3.fromRGB(242, 74, 80) or Color3.fromRGB(68, 218, 142)
	end
	ToastFrame.Visible = true
	task.delay(3.5, function()
		if ToastToken == myToken and ToastFrame then
			ToastFrame.Visible = false
		end
	end)
end

function BettaUI.OnCountdown(data)
	CloseGachaReveal()
	CloseMatchResultPopup()
	SetModalVisible(false)
	CloseTrainingMinigame()
	CloseProductDetail()
	CloseLuckyWheel(true)
	local maxCount = math.max(1, data.MaxCount or 5)
	local count = data.Count or 5
	ShowBanner(
		string.format("เตรียมสู้! เริ่มในอีก  %d  วินาที", count),
		string.format("%s  ปะทะ  %s  (%d ยก · ยกละ %d วิ)", data.RedName or "มุมแดง", data.BlueName or "มุมน้ำเงิน", data.TotalRounds or 1, data.RoundSeconds or 30),
		GOLD_ACCENT,
		nil,
		count / maxCount
	)
end

function BettaUI.OnMatchStart(data)
	InCombat = true
	CombatIsSpectator = (data.IsSpectator == true)
	CombatYouEnergy = (data.You and data.You.Energy) or 25
	table.clear(CombatSkillCooldowns)

	CloseGachaReveal()
	CloseMatchResultPopup()
	SetModalVisible(false)
	CloseTrainingMinigame()
	CloseProductDetail()
	CloseLuckyWheel(true)
	if HeroCard then HeroCard.Visible = false end
	if BottomDock then BottomDock.Visible = false end
	if HelperBanner then HelperBanner.Visible = false end
	if RightPanel then RightPanel.Visible = false end
	if CenterBanner then CenterBanner.Visible = false end
	if ToastFrame then ToastFrame.Visible = false end
	if BattleHUD then BattleHUD.Visible = true end
	if data.You and data.You.Betta then
		PopulateViewport(BattleRefs.YouPortrait, data.You.Betta, 0.58, 105)
	end
	if data.Enemy and data.Enemy.Betta then
		PopulateViewport(BattleRefs.EnemyPortrait, data.Enemy.Betta, 0.58, -105)
	end

	BattleRefs.YouName.Text = string.format("%s (Lv.%d)", data.You.Betta.Name, data.You.Betta.Level)
	BattleRefs.EnemyName.Text = string.format("%s (Lv.%d)", data.Enemy.Betta.Name, data.Enemy.Betta.Level)
	BattleRefs.RoundLabel.Text = string.format("ยก %d / %d", data.CurrentRound or 1, data.TotalRounds or 1)
	BattleRefs.TimerLabel.Text = FormatClock(data.RoundSeconds or 30)
	RenderWinPips(BattleRefs.YouPipsHolder, 0, data.WinsNeeded or 1, Color3.fromRGB(72, 224, 132))
	RenderWinPips(BattleRefs.EnemyPipsHolder, 0, data.WinsNeeded or 1, Color3.fromRGB(238, 78, 88))

	for i = 1, 2 do
		local btn = SkillButtons[i]
		local skKey = data.You.Betta.Skills and data.You.Betta.Skills[i]
		local skInfo = skKey and BettaConfig.Skills[skKey]
		if btn and skInfo and not CombatIsSpectator then
			btn.Visible = true
			btn:SetAttribute("SkillKey", skKey)
			CombatSkillCooldowns[skKey] = 0
		elseif btn then
			btn.Visible = false
		end
	end
	RefreshBattleSkillButtons()
end

function BettaUI.OnStateUpdate(data)
	if not BattleHUD or not BattleHUD.Visible then
		return
	end
	if CenterBanner and CenterBanner.Visible then
		CenterBanner.Visible = false
	end
	local yHp = math.max(0, math.floor(data.YouHP or 0))
	local yMax = math.max(1, math.floor(data.YouMaxHP or 100))
	local eHp = math.max(0, math.floor(data.EnemyHP or 0))
	local eMax = math.max(1, math.floor(data.EnemyMaxHP or 100))
	CombatYouEnergy = data.YouEN or 0

	if typeof(data.YouCooldowns) == "table" then
		for sk, cd in pairs(data.YouCooldowns) do
			CombatSkillCooldowns[sk] = tonumber(cd) or 0
		end
	end

	local yPct = math.clamp(yHp / yMax, 0, 1)
	local ePct = math.clamp(eHp / eMax, 0, 1)

	BattleRefs.YouHpFill.Size = UDim2.fromScale(yPct, 1)
	if BattleRefs.YouHpTrail then
		TweenService:Create(BattleRefs.YouHpTrail, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromScale(yPct, 1) }):Play()
	end
	BattleRefs.YouHpText.Text = string.format("เลือด %d / %d", yHp, yMax)
	BattleRefs.YouEnFill.Size = UDim2.fromScale(math.clamp(CombatYouEnergy / 100, 0, 1), 1)
	BattleRefs.YouEnText.Text = string.format("พลังสกิล %d / 100", math.floor(CombatYouEnergy))

	BattleRefs.EnemyHpFill.Size = UDim2.fromScale(ePct, 1)
	if BattleRefs.EnemyHpTrail then
		TweenService:Create(BattleRefs.EnemyHpTrail, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromScale(ePct, 1) }):Play()
	end
	BattleRefs.EnemyHpText.Text = string.format("เลือด %d / %d", eHp, eMax)
	BattleRefs.EnemyEnFill.Size = UDim2.fromScale(math.clamp((data.EnemyEN or 0) / 100, 0, 1), 1)
	BattleRefs.EnemyEnText.Text = string.format("พลังสกิล %d / 100", math.floor(data.EnemyEN or 0))

	BattleRefs.RoundLabel.Text = string.format("ยก %d / %d", data.CurrentRound or 1, data.TotalRounds or 1)
	BattleRefs.TimerLabel.Text = FormatClock(data.TimeLeft or 0)
	RenderWinPips(BattleRefs.YouPipsHolder, data.YouWins or 0, data.WinsNeeded or 1, Color3.fromRGB(72, 224, 132))
	RenderWinPips(BattleRefs.EnemyPipsHolder, data.EnemyWins or 0, data.WinsNeeded or 1, Color3.fromRGB(238, 78, 88))
	RefreshBattleSkillButtons()
end

function BettaUI.OnSkillUsed(data)
	if data then
		if data.Caster == "You" and data.SkillKey and data.Cooldown then
			CombatSkillCooldowns[data.SkillKey] = tonumber(data.Cooldown) or 3
			RefreshBattleSkillButtons()
		end
		if data.Skill then
			BettaUI.ShowToast(string.format("%s ใช้ท่า %s!", (data.Caster == "You") and "ปลาของคุณ" or tostring(data.Caster), data.Skill), false)
		end
	end
end

function BettaUI.OnRoundEnd(data)
	if not data then
		return
	end
	local wt = (data.WinType == "KO") and "น็อกเอาต์!" or "ชนะคะแนนพลังชีวิต"
	ShowBanner(
		string.format("จบยก %d: %s ชนะ! (%s)", data.Round or 1, data.WinnerName or "ผู้ชนะ", wt),
		string.format("คะแนนรวม มุมแดง %d - %d มุมน้ำเงิน", data.RedWins or 0, data.BlueWins or 0),
		Color3.fromRGB(92, 232, 168),
		1.6
	)
end

function BettaUI.OnIntermission(data)
	if not data then
		return
	end
	table.clear(CombatSkillCooldowns)
	RefreshBattleSkillButtons()
	BattleRefs.TimerLabel.Text = string.format("พัก %ds", data.SecondsLeft or 0)
	ShowBanner(
		string.format("พักยก! เริ่มยก %d/%d ใน %d วินาที", data.NextRound or 2, data.TotalRounds or 3, data.SecondsLeft or 1),
		"ปลากัดพักเหนื่อย ฟื้นฟูเลือด +35% และรีเซ็ตสกิลพร้อมใช้!",
		Color3.fromRGB(92, 194, 255),
		nil
	)
end

function BettaUI.OnRedeemCodeResult(payload)
	RedeemPending = false
	if typeof(payload) ~= "table" then
		return
	end
	PromoFeedbackMsg = tostring(payload.Message or "")
	if payload.Ok then
		LastTypedPromoCode = ""
		PromoFeedbackColor = Color3.fromRGB(108, 248, 168)
		BettaUI.ShowToast(PromoFeedbackMsg, false)
	elseif payload.Status == "Expired" then
		PromoFeedbackColor = Color3.fromRGB(255, 186, 88)
	elseif payload.Status == "Used" then
		PromoFeedbackColor = Color3.fromRGB(165, 214, 255)
	else
		-- Invalid code: preserve typed code so player can edit it! (Page 8 rule)
		PromoFeedbackColor = Color3.fromRGB(255, 138, 138)
	end
	if IsModalOpen and CurrentTab == "SettingsCodes" then
		RebuildModalContent(true)
	end
end

function BettaUI.OnGachaReveal(payload)
	if typeof(payload) ~= "table" or typeof(payload.Fish) ~= "table" or not GachaBackdrop then
		return
	end
	CloseProductDetail()
	CloseGachaReveal()

	local fish = payload.Fish
	local rColor, rThai = GetRarityColor(fish.Rarity)
	local spec = BettaConfig.Species[fish.Species]

	IsGachaOpen = true
	GachaBackdrop.Visible = true
	SyncMenuMouseState()

	AddModalBlocker(GachaBackdrop, nil)

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(540, 446)
	panel.BackgroundTransparency = 1
	panel.ZIndex = 2
	panel.Parent = GachaBackdrop
	AttachResponsiveScale(panel)

	CreateAssetImage(panel, UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), "window_bg_pattern", Enum.ScaleType.Stretch, 2)

	local ribbon = CreateAssetImage(panel, UDim2.fromOffset(336, 74), UDim2.new(0.5, 0, 0, -16), "header_ribbon_gold", Enum.ScaleType.Fit, 5)
	ribbon.AnchorPoint = Vector2.new(0.5, 0)
	local ribLbl = CreateLabel(ribbon, UDim2.new(0.76, 0, 0.50, 0), UDim2.fromScale(0.12, 0.19), "เปิดไข่ปลากัดลึกลับ!", 16, Color3.fromRGB(48, 24, 4), true, Enum.TextXAlignment.Center)
	ribLbl.ZIndex = 6

	-- Sunburst glow behind revealed fish (Page 7: fx_sunburst_glow)
	local sunburst = CreateAssetImage(panel, UDim2.fromOffset(276, 276), UDim2.fromScale(0.5, 0.44), "fx_sunburst_glow", Enum.ScaleType.Fit, 3)
	sunburst.AnchorPoint = Vector2.new(0.5, 0.5)
	sunburst.ImageColor3 = rColor
	sunburst.Visible = false
	GachaSunburstRef = sunburst

	-- 3D Revealed Fish Viewport
	local vp = Instance.new("ViewportFrame")
	vp.AnchorPoint = Vector2.new(0.5, 0.5)
	vp.Position = UDim2.fromScale(0.5, 0.44)
	vp.Size = UDim2.fromOffset(220, 190)
	vp.BackgroundTransparency = 1
	vp.Visible = false
	vp.ZIndex = 5
	vp.Parent = panel
	GachaPreviewFish = PopulateViewport(vp, fish, 1.08, 115, false)

	-- Whole & Cracked Eggs sharing the EXACT SAME AnchorPoint & Position (Page 7 rule!)
	local eggWhole = CreateAssetImage(panel, UDim2.fromOffset(184, 184), UDim2.fromScale(0.5, 0.44), "gacha_egg_whole", Enum.ScaleType.Fit, 6)
	eggWhole.AnchorPoint = Vector2.new(0.5, 0.5)

	local eggCracked = CreateAssetImage(panel, UDim2.fromOffset(196, 196), UDim2.fromScale(0.5, 0.44), "gacha_egg_cracked", Enum.ScaleType.Fit, 6)
	eggCracked.AnchorPoint = Vector2.new(0.5, 0.5)
	eggCracked.Visible = false

	local rarityPill = CreateLabel(panel, UDim2.fromOffset(136, 24), UDim2.new(0.5, -68, 0, 290), "ระดับ: " .. rThai, 13, Color3.fromRGB(16, 20, 28), true, Enum.TextXAlignment.Center)
	rarityPill.BackgroundTransparency = 0
	rarityPill.BackgroundColor3 = rColor
	rarityPill.Visible = false
	rarityPill.ZIndex = 6
	AddCorner(rarityPill, 8)

	local nameLbl = CreateLabel(panel, UDim2.new(1, -40, 0, 28), UDim2.fromOffset(20, 320), "กำลังฟักไข่...", 18, GOLD_ACCENT, true, Enum.TextXAlignment.Center)
	nameLbl.ZIndex = 6
	local statLbl = CreateLabel(panel, UDim2.new(1, -40, 0, 20), UDim2.fromOffset(20, 348), "ลุ้นรับปลากัดสายพันธุ์พิเศษ!", 12, TEXT_PRIMARY, false, Enum.TextXAlignment.Center)
	statLbl.ZIndex = 6

	local revealed = false
	local skipBtn, _ = CreateAssetButton(panel, UDim2.fromOffset(156, 44), UDim2.new(0.5, -78, 1, -62), "ข้ามแอนิเมชัน", "btn_blue", Color3.fromRGB(255, 255, 255), 13, 7)
	local okBtn, _ = CreateAssetButton(panel, UDim2.fromOffset(196, 46), UDim2.new(0.5, -98, 1, -64), "รับเข้าคลัง!", "btn_green", Color3.fromRGB(255, 255, 255), 14, 7)
	okBtn.Visible = false

	local function showFinalFish()
		if revealed or not panel.Parent then
			return
		end
		revealed = true
		eggWhole.Visible = false
		eggCracked.Visible = false
		sunburst.Visible = true
		vp.Visible = true
		rarityPill.Visible = true
		ribLbl.Text = "ยินดีด้วย! ได้ปลาตัวใหม่"
		nameLbl.Text = fish.Name
		nameLbl.TextColor3 = rColor
		statLbl.Text = string.format(
			"%s · HP %d · กัด %d · เกราะ %d · เร็ว %d",
			spec and spec.Name or fish.Species,
			fish.Stats and fish.Stats.HP or 100,
			fish.Stats and fish.Stats.ATK or 15,
			fish.Stats and fish.Stats.DEF or 10,
			fish.Stats and fish.Stats.SPD or 14
		)
		skipBtn.Visible = false
		okBtn.Visible = true
	end

	skipBtn.Activated:Connect(showFinalFish)
	okBtn.Activated:Connect(function()
		CloseGachaReveal()
	end)

	task.spawn(function()
		-- Stage 1: Gentle egg wobble
		for i = 1, 6 do
			if revealed or not eggWhole.Parent then return end
			eggWhole.Rotation = (i % 2 == 1) and -11 or 11
			task.wait(0.11)
		end
		if revealed or not eggCracked.Parent then return end
		eggWhole.Visible = false
		eggCracked.Visible = true
		eggCracked.Size = UDim2.fromOffset(216, 216)
		TweenService:Create(eggCracked, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(196, 196) }):Play()
		nameLbl.Text = "เปลือกไข่แตกร้าวแล้ว...!"
		task.wait(0.45)
		if revealed or not eggCracked.Parent then return end
		TweenService:Create(eggCracked, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { ImageTransparency = 1 }):Play()
		task.wait(0.24)
		showFinalFish()
	end)
end

function BettaUI.OnMatchEnd(data)
	InCombat = false
	CombatIsSpectator = false
	table.clear(CombatSkillCooldowns)
	ToastToken += 1
	if ToastFrame then
		ToastFrame.Visible = false
	end

	if data.IsSpectator then
		ShowBanner(
			string.format("แชมป์สังเวียน: %s!", data.WinnerName or ""),
			data.Reason or "จบการแข่งขัน",
			GOLD_ACCENT,
			2.6
		)
		task.delay(2.6, function()
			if not InCombat then
				if BattleHUD then BattleHUD.Visible = false end
				if CenterBanner then CenterBanner.Visible = false end
				if HeroCard then HeroCard.Visible = true end
				if BottomDock then BottomDock.Visible = true end
				RenderHeaderAndPanel()
				if RightPanel then RightPanel.Visible = true end
			end
		end)
		return
	end

	-- Restore main HUD underneath and display official Page 8 Victory Trophy / Defeat Flag Popup!
	if BattleHUD then BattleHUD.Visible = false end
	if CenterBanner then CenterBanner.Visible = false end
	if HeroCard then HeroCard.Visible = true end
	if BottomDock then BottomDock.Visible = true end
	RenderHeaderAndPanel()
	if RightPanel then RightPanel.Visible = true end

	if not MatchResultBackdrop then
		return
	end
	CloseMatchResultPopup()
	IsMatchResultOpen = true
	MatchResultBackdrop.Visible = true
	SyncMenuMouseState()

	AddModalBlocker(MatchResultBackdrop, nil)

	local won = (data.Won == true)
	local card = Instance.new("Frame")
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(516, 412)
	card.BackgroundTransparency = 1
	card.ZIndex = 2
	card.Parent = MatchResultBackdrop
	AttachResponsiveScale(card)

	CreateAssetImage(card, UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), "window_bg_pattern", Enum.ScaleType.Stretch, 2)

	local ribbon = CreateAssetImage(card, UDim2.fromOffset(332, 72), UDim2.new(0.5, 0, 0, -16), "header_ribbon_gold", Enum.ScaleType.Fit, 5)
	ribbon.AnchorPoint = Vector2.new(0.5, 0)
	local rLbl = CreateLabel(ribbon, UDim2.new(0.76, 0, 0.50, 0), UDim2.fromScale(0.12, 0.19), won and "ชนะสังเวียน!" or "ลองใหม่อีกครั้ง!", 16, Color3.fromRGB(48, 24, 4), true, Enum.TextXAlignment.Center)
	rLbl.ZIndex = 6

	local emblem = CreateAssetImage(card, UDim2.fromOffset(138, 138), UDim2.new(0.5, 0, 0, 56), won and "banner_victory_trophy" or "banner_defeat_flag", Enum.ScaleType.Fit, 5)
	emblem.AnchorPoint = Vector2.new(0.5, 0)

	local headline = CreateLabel(
		card,
		UDim2.new(1, -36, 0, 26),
		UDim2.fromOffset(18, 200),
		won and string.format("แชมป์สังเวียน: %s!", data.WinnerName or "") or string.format("พ่ายแพ้ให้กับ %s", data.WinnerName or ""),
		17,
		won and GOLD_ACCENT or Color3.fromRGB(255, 168, 168),
		true,
		Enum.TextXAlignment.Center
	)
	headline.ZIndex = 5

	local reasonLbl = CreateLabel(card, UDim2.new(1, -40, 0, 22), UDim2.fromOffset(20, 228), data.Reason or "จบการแข่งขัน", 12, TEXT_MUTED, false, Enum.TextXAlignment.Center)
	reasonLbl.ZIndex = 5

	local rewardRow = Instance.new("Frame")
	rewardRow.AnchorPoint = Vector2.new(0.5, 0)
	rewardRow.Position = UDim2.new(0.5, 0, 0, 260)
	rewardRow.Size = UDim2.fromOffset(420, 52)
	rewardRow.BackgroundColor3 = Color3.fromRGB(12, 22, 42)
	rewardRow.BorderSizePixel = 0
	rewardRow.ZIndex = 5
	rewardRow.Parent = card
	AddCorner(rewardRow, 12)
	AddStroke(rewardRow, won and GOLD_ACCENT or BORDER_SOFT, 1.4, 0.2)

	if won then
		CreateAssetImage(rewardRow, UDim2.fromOffset(28, 28), UDim2.fromOffset(24, 12), "icon_coin_gold", Enum.ScaleType.Fit, 6)
		CreateLabel(rewardRow, UDim2.fromOffset(110, 28), UDim2.fromOffset(58, 12), string.format("+%d เหรียญ", data.RewardCoins or 0), 14, GOLD_ACCENT, true).ZIndex = 6
		CreateAssetImage(rewardRow, UDim2.fromOffset(26, 26), UDim2.fromOffset(178, 13), "icon_star_gem", Enum.ScaleType.Fit, 6)
		CreateLabel(rewardRow, UDim2.fromOffset(110, 28), UDim2.fromOffset(210, 12), string.format("+%d แต้ม", data.RewardPoints or 0), 14, Color3.fromRGB(148, 226, 255), true).ZIndex = 6
		CreateLabel(rewardRow, UDim2.fromOffset(96, 28), UDim2.fromOffset(316, 12), string.format("+%d EXP", data.RewardExp or 0), 13, Color3.fromRGB(118, 248, 172), true).ZIndex = 6

		-- Page 8 Coin Bounce Burst after showing reward totals!
		local lowFX = CurrentProfile and CurrentProfile.Settings and CurrentProfile.Settings.LowFX
		if not lowFX then
			task.delay(0.18, function()
				if not card.Parent then return end
				for i = 1, 8 do
					local cImg = CreateAssetImage(card, UDim2.fromOffset(28, 28), UDim2.new(0.5, 0, 0, 274), "icon_coin_gold", Enum.ScaleType.Fit, 9)
					cImg.AnchorPoint = Vector2.new(0.5, 0.5)
					local targetX = (i - 4.5) * 44
					local peakY = 128 + math.random(-24, 16)
					TweenService:Create(cImg, TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
						Position = UDim2.new(0.5, targetX, 0, peakY),
					}):Play()
					task.delay(0.44, function()
						if cImg.Parent then
							local fade = TweenService:Create(cImg, TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
								Position = UDim2.new(0.5, targetX, 0, peakY + 42),
								ImageTransparency = 1,
							})
							fade:Play()
							fade.Completed:Connect(function()
								if cImg.Parent then cImg:Destroy() end
							end)
						end
					end)
				end
			end)
		end
	else
		CreateLabel(
			rewardRow,
			UDim2.new(1, -24, 1, 0),
			UDim2.fromOffset(12, 0),
			string.format("ได้รับ +%d EXP ปลอบใจ · ลองฝึกสเตตัสและอัปผังสกิลแล้วมาท้าดวลใหม่นะ!", data.RewardExp or 0),
			12,
			Color3.fromRGB(195, 224, 255),
			true,
			Enum.TextXAlignment.Center
		).ZIndex = 6
	end

	local backBtn = CreateAssetButton(card, UDim2.fromOffset(196, 48), UDim2.fromOffset(48, 336), "กลับ", won and "btn_green" or "btn_blue", Color3.fromRGB(255, 255, 255), 14, 7)
	local rematchBtn = CreateAssetButton(card, UDim2.fromOffset(210, 48), UDim2.fromOffset(260, 336), "แข่งอีกครั้ง", won and "btn_gold" or "btn_green", won and Color3.fromRGB(32, 20, 6) or Color3.fromRGB(255, 255, 255), 14, 7)

	backBtn.Activated:Connect(function()
		CloseMatchResultPopup()
	end)
	rematchBtn.Activated:Connect(function()
		CloseMatchResultPopup()
		local mode = (data.IsBotMatch == false) and "PvP" or "Bot"
		if Callbacks.OnRequestDuel then
			Callbacks.OnRequestDuel(mode)
		end
	end)
end

return BettaUI
