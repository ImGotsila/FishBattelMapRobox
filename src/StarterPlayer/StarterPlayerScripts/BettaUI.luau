-- StarterPlayerScripts/BettaUI (ModuleScript)
-- Kid-friendly 3D Shopping-App UI (3-column product grid + 3D thumbnails + Product Detail Popup),
-- compact 3-capsule Bottom Dock (no overflow), 3 Skill-Matched Training Mini-Games, and 5s Stadium Countdown HUD.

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

local ScreenGui
local HeroCard
local RightPanel
local RightBodyHolder
local BottomDock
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
local MinigameActive = false

local SHOP_SPECIES_COLORS = {
	Plakat = { R = 235, G = 52, B = 72 },
	Halfmoon = { R = 48, G = 162, B = 248 },
	Crowntail = { R = 245, G = 132, B = 42 },
	Koi = { R = 248, G = 108, B = 48 },
	Giant = { R = 64, G = 96, B = 188 },
	KoiGalaxy = { R = 178, G = 72, B = 248 },
}

function BettaUI.IsAnyMenuOpen(): boolean
	return IsModalOpen or MinigameActive or IsDetailOpen or IsWheelOpen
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

local GLASS_BG = Color3.fromRGB(11, 16, 28)
local GLASS_CARD = Color3.fromRGB(22, 32, 54)
local GLASS_SOFT = Color3.fromRGB(32, 46, 76)
local BORDER_SOFT = Color3.fromRGB(76, 102, 148)
local TEXT_PRIMARY = Color3.fromRGB(240, 246, 255)
local TEXT_MUTED = Color3.fromRGB(168, 186, 218)
local GOLD_ACCENT = Color3.fromRGB(248, 198, 72)

local function GetRarityColor(rarityKey: string?): (Color3, string)
	local key = rarityKey or "Common"
	local info = BettaConfig.Rarities and BettaConfig.Rarities[key]
	if info and info.ColorRGB then
		return Color3.fromRGB(info.ColorRGB[1], info.ColorRGB[2], info.ColorRGB[3]), info.Name or key
	end
	return Color3.fromRGB(175, 185, 200), "Common"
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
		return "ในโหลพกพา", Color3.fromRGB(248, 188, 62)
	elseif loc == "Breeding" then
		return "กำลังผสมพันธุ์", Color3.fromRGB(242, 122, 172)
	elseif loc == "Arena" then
		return "กำลังประลอง", Color3.fromRGB(238, 78, 88)
	end
	return "ในฟาร์ม", Color3.fromRGB(64, 196, 132)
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
	s.Thickness = thickness or 1.2
	s.Transparency = trans or 0.22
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
	btn.TextSize = textSize or 12
	btn.TextColor3 = textColor or Color3.fromRGB(255, 255, 255)
	btn.Text = text
	btn.BorderSizePixel = 0
	btn.Parent = parent
	AddCorner(btn, radius or 9)
	local h, s, v = bgColor:ToHSV()
	BindHoverTween(btn, bgColor, Color3.fromHSV(h, math.max(0, s * 0.9), math.min(1, v * 1.14)))
	return btn
end

local function CreateBar(parent: Instance, size: UDim2, pos: UDim2, fillColor: Color3, labelText: string?)
	local bg = Instance.new("Frame")
	bg.Size = size
	bg.Position = pos
	bg.BackgroundColor3 = Color3.fromRGB(16, 24, 42)
	bg.BorderSizePixel = 0
	bg.Parent = parent
	AddCorner(bg, 6)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = fillColor
	fill.BorderSizePixel = 0
	fill.Parent = bg
	AddCorner(fill, 6)

	local textLbl = nil
	if labelText then
		textLbl = CreateLabel(bg, UDim2.new(1, -6, 1, 0), UDim2.fromOffset(3, 0), labelText, 10, Color3.fromRGB(255, 255, 255), true, Enum.TextXAlignment.Center)
	end
	return bg, fill, textLbl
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
	local s = math.clamp(math.min(vp.X / 1180, vp.Y / 660), 0.72, 1.0)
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

local function PopulateViewport(vp: ViewportFrame, bettaData, scale: number, yawDeg: number?, trackForCleanup: boolean?)
	for _, ch in ipairs(vp:GetChildren()) do
		if ch:IsA("Model") or ch:IsA("Camera") then
			ch:Destroy()
		end
	end

	local cam = Instance.new("Camera")
	cam.FieldOfView = 38
	cam.CFrame = CFrame.lookAt(Vector3.new(2.8, 0.7, 2.2), Vector3.new(0, 0, 0.15))
	cam.Parent = vp
	vp.CurrentCamera = cam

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
	box.Size = UDim2.fromOffset(530, 368)
	box.BackgroundColor3 = GLASS_BG
	box.BackgroundTransparency = 0.03
	box.BorderSizePixel = 0
	box.Active = true
	box.ZIndex = 2
	box.Parent = DetailBackdrop
	AttachResponsiveScale(box)
	UpdateResponsiveScales()
	AddCorner(box, 16)
	AddStroke(box, spec.AccentColor or GOLD_ACCENT, 1.6, 0.15)
	AddGradient(box, Color3.fromRGB(22, 34, 58), Color3.fromRGB(10, 15, 26), 90)

	local closeBtn = CreateButton(box, UDim2.fromOffset(32, 30), UDim2.new(1, -44, 0, 12), "X", Color3.fromRGB(196, 56, 68), nil, 13, 8)
	closeBtn.MouseButton1Click:Connect(CloseProductDetail)

	local vpFrame = Instance.new("Frame")
	vpFrame.Position = UDim2.fromOffset(18, 18)
	vpFrame.Size = UDim2.fromOffset(186, 186)
	vpFrame.BackgroundColor3 = Color3.fromRGB(12, 20, 38)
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

	local catBadge = CreateLabel(box, UDim2.fromOffset(120, 20), UDim2.fromOffset(218, 18), spec.CategoryText or "สินค้า", 10, Color3.fromRGB(16, 20, 28), true, Enum.TextXAlignment.Center)
	catBadge.BackgroundTransparency = 0
	catBadge.BackgroundColor3 = spec.AccentColor or GOLD_ACCENT
	AddCorner(catBadge, 6)

	if spec.StockText then
		local stLbl = CreateLabel(box, UDim2.fromOffset(120, 20), UDim2.fromOffset(344, 18), spec.StockText, 11, Color3.fromRGB(145, 238, 185), true)
		stLbl.TextXAlignment = Enum.TextXAlignment.Left
	end

	CreateLabel(box, UDim2.fromOffset(296, 26), UDim2.fromOffset(218, 44), spec.Title or "", 16, TEXT_PRIMARY, true)

	local descLbl = Instance.new("TextLabel")
	descLbl.Size = UDim2.fromOffset(296, 58)
	descLbl.Position = UDim2.fromOffset(218, 72)
	descLbl.BackgroundTransparency = 1
	descLbl.Font = Enum.Font.GothamMedium
	descLbl.TextSize = 12
	descLbl.TextColor3 = TEXT_MUTED
	descLbl.TextWrapped = true
	descLbl.TextXAlignment = Enum.TextXAlignment.Left
	descLbl.TextYAlignment = Enum.TextYAlignment.Top
	descLbl.Text = spec.Description or ""
	descLbl.Parent = box

	local detailChip = CreateLabel(box, UDim2.fromOffset(296, 36), UDim2.fromOffset(218, 134), spec.StatsText or "", 11, Color3.fromRGB(165, 225, 255), true)
	detailChip.TextWrapped = true

	CreateLabel(box, UDim2.fromOffset(296, 28), UDim2.fromOffset(218, 178), spec.PriceText or "", 16, GOLD_ACCENT, true)

	-- Bottom interactive purchase section
	local actionArea = Instance.new("Frame")
	actionArea.Position = UDim2.fromOffset(18, 220)
	actionArea.Size = UDim2.new(1, -36, 0, 130)
	actionArea.BackgroundColor3 = GLASS_CARD
	actionArea.BorderSizePixel = 0
	actionArea.Parent = box
	AddCorner(actionArea, 12)
	AddStroke(actionArea, BORDER_SOFT, 1.1, 0.3)

	if spec.Kind == "FoodItem" then
		CreateLabel(actionArea, UDim2.new(1, -24, 0, 22), UDim2.fromOffset(12, 12), "เลือกจำนวนที่ต้องการซื้อเข้ากระเป๋า:", 12, TEXT_PRIMARY, true)
		local p = spec.UnitPrice or 10
		local b1 = CreateButton(actionArea, UDim2.fromOffset(148, 52), UDim2.fromOffset(12, 48), string.format("ซื้อ x1\n(%d เหรียญ)", p), Color3.fromRGB(48, 162, 98), nil, 12, 10)
		local b5 = CreateButton(actionArea, UDim2.fromOffset(148, 52), UDim2.fromOffset(172, 48), string.format("ซื้อ x5\n(%d เหรียญ)", p * 5), Color3.fromRGB(42, 138, 198), nil, 12, 10)
		local b10 = CreateButton(actionArea, UDim2.fromOffset(148, 52), UDim2.fromOffset(332, 48), string.format("ซื้อ x10\n(%d เหรียญ)", p * 10), Color3.fromRGB(224, 142, 42), Color3.fromRGB(18, 20, 28), 12, 10)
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
		CreateLabel(actionArea, UDim2.new(1, -24, 0, 20), UDim2.fromOffset(12, 10), "ตั้งชื่อปลากัด (ไม่บังคับ):", 11, TEXT_MUTED, true)
		local nameInput = Instance.new("TextBox")
		nameInput.Position = UDim2.fromOffset(12, 34)
		nameInput.Size = UDim2.new(1, -24, 0, 32)
		nameInput.BackgroundColor3 = GLASS_BG
		nameInput.TextColor3 = TEXT_PRIMARY
		nameInput.PlaceholderColor3 = TEXT_MUTED
		nameInput.PlaceholderText = "เช่น เจ้าทองคำ (เว้นว่างใช้ชื่อสายพันธุ์)"
		nameInput.Text = ""
		nameInput.Font = Enum.Font.GothamMedium
		nameInput.TextSize = 12
		nameInput.Parent = actionArea
		AddCorner(nameInput, 8)
		AddStroke(nameInput, BORDER_SOFT, 1, 0.3)

		local buyFishBtn = CreateButton(actionArea, UDim2.new(1, -24, 0, 42), UDim2.fromOffset(12, 76), string.format("ซื้อปลากัดตัวนี้ (%d เหรียญ)", spec.UnitPrice or 100), Color3.fromRGB(228, 148, 42), Color3.fromRGB(18, 20, 26), 13, 10)
		buyFishBtn.MouseButton1Click:Connect(function()
			if Callbacks.OnBuy then Callbacks.OnBuy(spec.SpeciesKey, nameInput.Text) end
			CloseProductDetail()
		end)
	elseif spec.Kind == "Gacha" then
		CreateLabel(actionArea, UDim2.new(1, -24, 0, 22), UDim2.fromOffset(12, 12), "อัตราออก: Common 42% · Uncommon 28% · Rare 16% · Epic 9% · Legendary 4% · Mythic 1%", 10, Color3.fromRGB(196, 215, 255), true)
		local pCost = BettaConfig.Constants.GachaCostPoints or 100
		local cCost = BettaConfig.Constants.GachaCostCoins or 300
		local bPts = CreateButton(actionArea, UDim2.fromOffset(228, 52), UDim2.fromOffset(12, 50), string.format("สุ่มด้วย %d แต้ม", pCost), Color3.fromRGB(142, 72, 235), nil, 13, 10)
		local bCoins = CreateButton(actionArea, UDim2.fromOffset(228, 52), UDim2.fromOffset(252, 50), string.format("สุ่มด้วย %d เหรียญ", cCost), Color3.fromRGB(230, 152, 42), Color3.fromRGB(18, 20, 26), 13, 10)
		bPts.MouseButton1Click:Connect(function()
			if Callbacks.OnRollGacha then Callbacks.OnRollGacha("Points") end
			CloseProductDetail()
		end)
		bCoins.MouseButton1Click:Connect(function()
			if Callbacks.OnRollGacha then Callbacks.OnRollGacha("Coins") end
			CloseProductDetail()
		end)
	elseif spec.Kind == "FarmUpgrade" then
		CreateLabel(actionArea, UDim2.new(1, -24, 0, 22), UDim2.fromOffset(12, 14), spec.Owned and "คุณติดตั้งอุปกรณ์/ธีมนี้ในฟาร์มส่วนตัวแล้ว!" or "พร้อมติดตั้งในฟาร์มส่วนตัวของคุณทันที:", 12, TEXT_PRIMARY, true)
		local btn = CreateButton(actionArea, UDim2.new(1, -24, 0, 48), UDim2.fromOffset(12, 54), spec.Owned and "ติดตั้งแล้ว" or spec.BuyBtnText, spec.Owned and Color3.fromRGB(48, 152, 92) or Color3.fromRGB(58, 126, 232), nil, 13, 10)
		btn.MouseButton1Click:Connect(function()
			if not spec.Owned and Callbacks.OnBuyFarmUpgrade then
				Callbacks.OnBuyFarmUpgrade(spec.UpgradeKey)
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
	box.Size = UDim2.fromOffset(590, 446)
	box.BackgroundColor3 = GLASS_BG
	box.BackgroundTransparency = 0.03
	box.BorderSizePixel = 0
	box.Active = true
	box.ZIndex = 2
	box.Parent = WheelBackdrop
	AttachResponsiveScale(box)
	UpdateResponsiveScales()
	AddCorner(box, 16)
	AddStroke(box, GOLD_ACCENT, 1.8, 0.12)
	AddGradient(box, Color3.fromRGB(24, 34, 62), Color3.fromRGB(10, 14, 24), 90)

	CreateLabel(box, UDim2.fromOffset(360, 26), UDim2.fromOffset(18, 12), "วงล้อนำโชคหมู่บ้านปลากัด", 17, GOLD_ACCENT, true)
	CreateLabel(box, UDim2.fromOffset(420, 16), UDim2.fromOffset(18, 38), "หมุนฟรีทุก 20 วินาที หรือใช้ 100 เหรียญต่อครั้ง — ลุ้นแจ็คพอต +3,000 เหรียญ!", 11, TEXT_MUTED, false)
	local closeBtn = CreateButton(box, UDim2.fromOffset(34, 30), UDim2.new(1, -46, 0, 12), "X", Color3.fromRGB(196, 56, 68), nil, 14, 8)
	closeBtn.MouseButton1Click:Connect(function()
		CloseLuckyWheel()
	end)

	local ringFrame = Instance.new("Frame")
	ringFrame.Position = UDim2.fromOffset(18, 66)
	ringFrame.Size = UDim2.fromOffset(554, 318)
	ringFrame.BackgroundTransparency = 1
	ringFrame.Parent = box

	local gridCoords = {
		{ 1, 1 }, { 2, 1 }, { 3, 1 },
		{ 3, 2 },
		{ 3, 3 }, { 2, 3 }, { 1, 3 },
		{ 1, 2 },
	}
	local prizes = BettaConfig.LuckyWheelPrizes or {}
	for idx = 1, 8 do
		local prize = prizes[idx] or { ShortLabel = "รางวัล #" .. idx, ColorRGB = { 70, 130, 220 } }
		local gc = gridCoords[idx]
		local x = (gc[1] - 1) * 188
		local y = (gc[2] - 1) * 108
		local rgb = prize.ColorRGB or { 70, 130, 220 }
		local col = Color3.fromRGB(rgb[1], rgb[2], rgb[3])

		local tile = Instance.new("Frame")
		tile.Position = UDim2.fromOffset(x, y)
		tile.Size = UDim2.fromOffset(178, 98)
		tile.BackgroundColor3 = GLASS_CARD
		tile.BorderSizePixel = 0
		tile.Parent = ringFrame
		AddCorner(tile, 12)
		local st = AddStroke(tile, col, 1.5, 0.25)
		AddGradient(tile, Color3.fromRGB(28, 40, 68), Color3.fromRGB(14, 20, 34), 90)

		local tag = CreateLabel(tile, UDim2.fromOffset(58, 18), UDim2.fromOffset(10, 10), "ช่องที่ " .. tostring(idx), 10, Color3.fromRGB(14, 18, 26), true, Enum.TextXAlignment.Center)
		tag.BackgroundTransparency = 0
		tag.BackgroundColor3 = col
		AddCorner(tag, 6)

		local txt = CreateLabel(tile, UDim2.new(1, -18, 0, 52), UDim2.fromOffset(9, 34), prize.ShortLabel or prize.Label or "", 14, TEXT_PRIMARY, true, Enum.TextXAlignment.Center)
		txt.TextWrapped = true

		WheelSlots[idx] = { Frame = tile, Stroke = st, BaseColor = col }
	end

	-- Center Spin Hub (col 2, row 2)
	WheelSpinBtn = CreateButton(ringFrame, UDim2.fromOffset(178, 98), UDim2.fromOffset(188, 108), "หมุนวงล้อ!\n(ฟรี / 100 เหรียญ)", GOLD_ACCENT, Color3.fromRGB(16, 20, 28), 14, 14)
	AddStroke(WheelSpinBtn, Color3.fromRGB(255, 240, 185), 2, 0.15)
	WheelSpinBtn.MouseButton1Click:Connect(function()
		if WheelSpinning then
			return
		end
		WheelSpinBtn.Text = "กำลังส่งคำสั่ง..."
		if WheelStatusLbl then
			WheelStatusLbl.Text = "กำลังสุ่มรางวัลจากเซิร์ฟเวอร์..."
		end
		if Callbacks.OnSpinLuckyWheel then
			Callbacks.OnSpinLuckyWheel()
		end
		task.delay(1.8, function()
			if not WheelSpinning and WheelSpinBtn and WheelSpinBtn.Parent then
				WheelSpinBtn.Text = "หมุนวงล้อ!\n(ฟรี / 100 เหรียญ)"
			end
		end)
	end)

	WheelStatusLbl = CreateLabel(box, UDim2.new(1, -36, 0, 34), UDim2.fromOffset(18, 398), "กดปุ่ม 'หมุนวงล้อ!' ตรงกลางเพื่อเริ่มเสี่ยงโชค!", 13, Color3.fromRGB(152, 238, 198), true, Enum.TextXAlignment.Center)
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
		WheelSpinBtn.Text = "กำลังหมุน..."
	end
	if WheelStatusLbl then
		WheelStatusLbl.Text = "วงล้อกำลังหมุน... ลุ้นรางวัลใหญ่!"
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
						slot.Frame.BackgroundColor3 = Color3.fromRGB(64, 52, 24)
						slot.Stroke.Color = Color3.fromRGB(255, 232, 118)
						slot.Stroke.Thickness = 3.2
					else
						slot.Frame.BackgroundColor3 = GLASS_CARD
						slot.Stroke.Color = slot.BaseColor
						slot.Stroke.Thickness = 1.5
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
				WheelStatusLbl.Text = "ยินดีด้วย! " .. tostring(data.RewardMsg or data.Label or "")
				WheelStatusLbl.TextColor3 = Color3.fromRGB(98, 245, 168)
			end
		end
		BettaUI.ShowToast(data.RewardMsg or data.Label or "ได้รับรางวัล!", false)
	end)
end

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
	if MinigameBackdrop then
		MinigameBackdrop:ClearAllChildren()
		MinigameBackdrop.Visible = false
	end
end

local function CloseTrainingMinigame()
	CleanupTrainingMinigameVisuals()
	SyncMenuMouseState()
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

	MinigameBackdrop.Visible = true
	AddModalBlocker(MinigameBackdrop, nil)

	local box = Instance.new("Frame")
	box.AnchorPoint = Vector2.new(0.5, 0.5)
	box.Position = UDim2.fromScale(0.5, 0.5)
	box.Size = UDim2.fromOffset(576, 396)
	box.BackgroundColor3 = GLASS_BG
	box.BackgroundTransparency = 0.04
	box.BorderSizePixel = 0
	box.Active = true
	box.ZIndex = 2
	box.Parent = MinigameBackdrop
	AttachResponsiveScale(box)
	UpdateResponsiveScales()
	AddCorner(box, 16)
	AddStroke(box, GOLD_ACCENT, 1.6, 0.15)
	AddGradient(box, Color3.fromRGB(20, 32, 56), Color3.fromRGB(10, 15, 26), 90)

	local closeBtn = CreateButton(box, UDim2.fromOffset(32, 30), UDim2.new(1, -44, 0, 12), "X", Color3.fromRGB(196, 56, 68), nil, 13, 8)
	closeBtn.MouseButton1Click:Connect(CloseTrainingMinigame)

	local vp = Instance.new("ViewportFrame")
	vp.Size = UDim2.fromOffset(56, 56)
	vp.Position = UDim2.fromOffset(14, 12)
	vp.BackgroundColor3 = Color3.fromRGB(10, 18, 32)
	vp.BorderSizePixel = 0
	vp.Parent = box
	AddCorner(vp, 10)
	if equipped then
		PopulateViewport(vp, equipped, 0.9, 118, false)
	end

	CreateLabel(box, UDim2.new(1, -135, 0, 22), UDim2.fromOffset(80, 12), cfg and cfg.Title or "มินิเกมฝึกปลากัด", 14, GOLD_ACCENT, true)
	CreateLabel(box, UDim2.new(1, -135, 0, 18), UDim2.fromOffset(80, 34), cfg and cfg.Description or "", 11, TEXT_MUTED, false)
	local statusLbl = CreateLabel(box, UDim2.new(1, -28, 0, 20), UDim2.fromOffset(14, 72), "พร้อมฝึกซ้อม!", 12, Color3.fromRGB(130, 232, 255), true)

	local playfield = Instance.new("Frame")
	playfield.Position = UDim2.fromOffset(14, 98)
	playfield.Size = UDim2.fromOffset(548, 240)
	playfield.BackgroundColor3 = Color3.fromRGB(12, 22, 42)
	playfield.BorderSizePixel = 0
	playfield.ClipsDescendants = true
	playfield.Parent = box
	AddCorner(playfield, 12)
	AddStroke(playfield, BORDER_SOFT, 1.3, 0.2)
	AddGradient(playfield, Color3.fromRGB(14, 34, 62), Color3.fromRGB(10, 18, 34), 90)

	CreateLabel(box, UDim2.new(1, -28, 0, 20), UDim2.fromOffset(14, 356), string.format("สกิลที่ตรงกัน: %s  |  รางวัล: %s", cfg and cfg.SkillMatch or "", cfg and cfg.RewardSummary or ""), 11, Color3.fromRGB(152, 240, 185), true, Enum.TextXAlignment.Center)

	local function finishGame(tier: string)
		if not MinigameActive then
			return
		end
		CloseTrainingMinigame()
		if Callbacks.OnTrainBetta then
			Callbacks.OnTrainBetta(mode, tier)
		end
	end

	if mode == "Mirror" then
		local track = Instance.new("Frame")
		track.Size = UDim2.fromOffset(480, 36)
		track.Position = UDim2.fromOffset(34, 66)
		track.BackgroundColor3 = Color3.fromRGB(26, 36, 58)
		track.BorderSizePixel = 0
		track.Parent = playfield
		AddCorner(track, 10)
		AddStroke(track, BORDER_SOFT, 1.2, 0.25)

		local greatZone = Instance.new("Frame")
		greatZone.Size = UDim2.fromScale(0.44, 1)
		greatZone.Position = UDim2.fromScale(0.28, 0)
		greatZone.BackgroundColor3 = Color3.fromRGB(46, 168, 98)
		greatZone.BorderSizePixel = 0
		greatZone.Parent = track
		AddCorner(greatZone, 8)

		local perfectZone = Instance.new("Frame")
		perfectZone.Size = UDim2.fromScale(0.16, 1)
		perfectZone.Position = UDim2.fromScale(0.42, 0)
		perfectZone.BackgroundColor3 = GOLD_ACCENT
		perfectZone.BorderSizePixel = 0
		perfectZone.Parent = track
		AddCorner(perfectZone, 6)

		local cursor = Instance.new("Frame")
		cursor.AnchorPoint = Vector2.new(0.5, 0.5)
		cursor.Size = UDim2.fromOffset(12, 46)
		cursor.Position = UDim2.fromScale(0.1, 0.5)
		cursor.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		cursor.BorderSizePixel = 0
		cursor.Parent = track
		AddCorner(cursor, 5)
		AddStroke(cursor, Color3.fromRGB(24, 34, 54), 1.5, 0.1)

		local feedbackLbl = CreateLabel(playfield, UDim2.new(1, -20, 0, 28), UDim2.fromOffset(10, 120), "กดปุ่มด้านล่างหรือ [SPACE] ให้ตรงแถบสีทอง!", 14, TEXT_PRIMARY, true, Enum.TextXAlignment.Center)
		local strikeBtn = CreateButton(playfield, UDim2.fromOffset(220, 48), UDim2.fromOffset(164, 168), "พุ่งกัด! [SPACE]", Color3.fromRGB(224, 92, 48), nil, 15, 11)

		local posX = 0.08
		local dir = 1
		local speed = 1.35
		local strikes = 0
		local points = 0
		local locked = false

		local function doStrike()
			if not MinigameActive or locked then
				return
			end
			strikes += 1
			if posX >= 0.41 and posX <= 0.59 then
				points += 2
				feedbackLbl.Text = string.format("PERFECT! (+2) — ครั้งที่ %d/5", strikes)
				feedbackLbl.TextColor3 = GOLD_ACCENT
			elseif posX >= 0.27 and posX <= 0.73 then
				points += 1
				feedbackLbl.Text = string.format("GREAT! (+1) — ครั้งที่ %d/5", strikes)
				feedbackLbl.TextColor3 = Color3.fromRGB(92, 238, 152)
			else
				feedbackLbl.Text = string.format("พลาดเป้า! (+0) — ครั้งที่ %d/5", strikes)
				feedbackLbl.TextColor3 = Color3.fromRGB(255, 132, 132)
			end
			statusLbl.Text = string.format("คะแนนสะสม: %d / 10  |  จำนวนครั้ง: %d / 5", points, strikes)

			if strikes >= 5 then
				locked = true
				local tier = (points >= 7) and "Perfect" or ((points >= 4) and "Great" or "Good")
				task.delay(0.45, function()
					finishGame(tier)
				end)
			else
				speed = math.min(2.1, speed + 0.14)
			end
		end

		strikeBtn.MouseButton1Click:Connect(doStrike)
		onSpaceAction = doStrike
		table.insert(MinigameConns, RunService.RenderStepped:Connect(function(dt)
			if not MinigameActive or locked then
				return
			end
			posX += dir * speed * dt
			if posX >= 0.96 then
				posX = 0.96
				dir = -1
			elseif posX <= 0.04 then
				posX = 0.04
				dir = 1
			end
			cursor.Position = UDim2.fromScale(posX, 0.5)
		end))

	elseif mode == "Current" then
		local laneY = { 42, 118, 194 }
		local curLane = 2
		local score = 0
		local timeLeft = 10.0

		for lIdx = 1, 3 do
			local laneBtn = Instance.new("TextButton")
			laneBtn.Size = UDim2.new(1, -16, 0, 68)
			laneBtn.Position = UDim2.fromOffset(8, 10 + (lIdx - 1) * 74)
			laneBtn.BackgroundColor3 = Color3.fromRGB(18, 42, 74)
			laneBtn.BackgroundTransparency = 0.35
			laneBtn.Text = ""
			laneBtn.BorderSizePixel = 0
			laneBtn.Parent = playfield
			AddCorner(laneBtn, 9)
			AddStroke(laneBtn, Color3.fromRGB(64, 128, 196), 1, 0.55)
			laneBtn.MouseButton1Click:Connect(function()
				curLane = lIdx
			end)
		end

		local fishSprite = Instance.new("Frame")
		fishSprite.AnchorPoint = Vector2.new(0.5, 0.5)
		fishSprite.Size = UDim2.fromOffset(58, 46)
		fishSprite.Position = UDim2.fromOffset(64, laneY[curLane])
		fishSprite.BackgroundColor3 = Color3.fromRGB(34, 118, 212)
		fishSprite.BorderSizePixel = 0
		fishSprite.Parent = playfield
		AddCorner(fishSprite, 12)
		AddStroke(fishSprite, GOLD_ACCENT, 1.4, 0.2)
		CreateLabel(fishSprite, UDim2.fromScale(1, 1), UDim2.new(), "BETTA", 11, Color3.fromRGB(255, 255, 255), true, Enum.TextXAlignment.Center)

		local upBtn = CreateButton(playfield, UDim2.fromOffset(78, 28), UDim2.new(1, -172, 1, -34), "ขึ้น [W]", Color3.fromRGB(48, 132, 224), nil, 11, 7)
		local downBtn = CreateButton(playfield, UDim2.fromOffset(78, 28), UDim2.new(1, -88, 1, -34), "ลง [S]", Color3.fromRGB(48, 132, 224), nil, 11, 7)
		upBtn.MouseButton1Click:Connect(function() curLane = math.max(1, curLane - 1) end)
		downBtn.MouseButton1Click:Connect(function() curLane = math.min(3, curLane + 1) end)
		onLaneDelta = function(delta: number)
			curLane = math.clamp(curLane + delta, 1, 3)
		end

		local obstacles = {}
		local spawnAcc = 0

		table.insert(MinigameConns, RunService.RenderStepped:Connect(function(dt)
			if not MinigameActive then
				return
			end
			timeLeft = math.max(0, timeLeft - dt)
			statusLbl.Text = string.format("คลิกเลนหรือกด [W]/[S] เก็บวงแหวนทอง, หลบหินแดง | คะแนน: %d | เหลือ %.1f วิ", score, timeLeft)

			fishSprite.Position = fishSprite.Position:Lerp(UDim2.fromOffset(64, laneY[curLane]), math.clamp(dt * 16, 0, 1))

			spawnAcc += dt
			if spawnAcc >= 0.62 then
				spawnAcc = 0
				local lane = math.random(1, 3)
				local isRing = (math.random() < 0.62)
				local objFrame = Instance.new("Frame")
				objFrame.AnchorPoint = Vector2.new(0.5, 0.5)
				objFrame.Size = UDim2.fromOffset(32, 32)
				objFrame.Position = UDim2.fromOffset(536, laneY[lane])
				objFrame.BackgroundColor3 = isRing and GOLD_ACCENT or Color3.fromRGB(224, 58, 68)
				objFrame.BorderSizePixel = 0
				objFrame.Parent = playfield
				AddCorner(objFrame, isRing and 16 or 7)
				CreateLabel(objFrame, UDim2.fromScale(1, 1), UDim2.new(), isRing and "+1" or "X", 12, Color3.fromRGB(16, 20, 28), true, Enum.TextXAlignment.Center)
				table.insert(obstacles, { Frame = objFrame, X = 536, Lane = lane, IsRing = isRing, Hit = false })
			end

			for i = #obstacles, 1, -1 do
				local ob = obstacles[i]
				ob.X -= 255 * dt
				ob.Frame.Position = UDim2.fromOffset(ob.X, laneY[ob.Lane])
				if not ob.Hit and ob.Lane == curLane and math.abs(ob.X - 64) < 34 then
					ob.Hit = true
					if ob.IsRing then
						score += 1
					else
						score = math.max(0, score - 1)
					end
					ob.Frame:Destroy()
					table.remove(obstacles, i)
				elseif ob.X < -30 then
					ob.Frame:Destroy()
					table.remove(obstacles, i)
				end
			end

			if timeLeft <= 0 then
				local tier = (score >= 6) and "Perfect" or ((score >= 3) and "Great" or "Good")
				finishGame(tier)
			end
		end))

	elseif mode == "NetCatch" then
		for _, padSpec in ipairs({
			{ X = 90, Y = 54, Sz = 52 },
			{ X = 290, Y = 188, Sz = 62 },
			{ X = 468, Y = 72, Sz = 48 },
		}) do
			local lily = Instance.new("Frame")
			lily.AnchorPoint = Vector2.new(0.5, 0.5)
			lily.Position = UDim2.fromOffset(padSpec.X, padSpec.Y)
			lily.Size = UDim2.fromOffset(padSpec.Sz, padSpec.Sz)
			lily.BackgroundColor3 = Color3.fromRGB(46, 128, 72)
			lily.BackgroundTransparency = 0.45
			lily.BorderSizePixel = 0
			lily.ZIndex = 1
			lily.Parent = playfield
			local lc = Instance.new("UICorner")
			lc.CornerRadius = UDim.new(1, 0)
			lc.Parent = lily
		end

		local score = 0
		local timeLeft = 12.0
		local swimmers = {}
		local spawnAcc = 0.25

		table.insert(MinigameConns, RunService.RenderStepped:Connect(function(dt)
			if not MinigameActive then
				return
			end
			timeLeft = math.max(0, timeLeft - dt)
			statusLbl.Text = string.format("คลิกช้อนปลากัดป่า (ทอง +3, หลบปูแดง -1) | คะแนน: %d | เหลือ %.1f วิ", score, timeLeft)

			spawnAcc += dt
			if spawnAcc >= 0.48 then
				spawnAcc = 0
				local fromLeft = (math.random() < 0.5)
				local startX = fromLeft and -32 or 580
				local dir = fromLeft and 1 or -1
				local y = math.random(36, 204)
				local roll = math.random()
				local kind, labelTxt, bgCol, w, h, spd, delta
				if roll < 0.22 then
					kind, labelTxt, bgCol, w, h, spd, delta = "Gold", "+3 ทอง", GOLD_ACCENT, 58, 34, 245, 3
				elseif roll < 0.42 then
					kind, labelTxt, bgCol, w, h, spd, delta = "Crab", "ปู -1", Color3.fromRGB(218, 56, 68), 54, 34, 205, -1
				else
					kind, labelTxt, bgCol, w, h, spd, delta = "Wild", "+1 ปลา", Color3.fromRGB(56, 178, 242), 56, 34, 178, 1
				end

				local btn = Instance.new("TextButton")
				btn.AnchorPoint = Vector2.new(0.5, 0.5)
				btn.Position = UDim2.fromOffset(startX, y)
				btn.Size = UDim2.fromOffset(w, h)
				btn.BackgroundColor3 = bgCol
				btn.Font = Enum.Font.GothamBold
				btn.TextSize = 11
				btn.TextColor3 = (kind == "Crab") and Color3.fromRGB(255, 255, 255) or Color3.fromRGB(16, 20, 28)
				btn.Text = labelTxt
				btn.BorderSizePixel = 0
				btn.ZIndex = 3
				btn.Parent = playfield
				AddCorner(btn, 14)
				AddStroke(btn, Color3.fromRGB(255, 255, 255), 1.4, 0.2)

				local entry = { Btn = btn, X = startX, Y = y, Dir = dir, Spd = spd, Delta = delta, Hit = false }
				table.insert(swimmers, entry)
				btn.MouseButton1Click:Connect(function()
					if not entry.Hit and MinigameActive then
						entry.Hit = true
						score = math.max(0, score + entry.Delta)
						btn:Destroy()
					end
				end)
			end

			for i = #swimmers, 1, -1 do
				local sw = swimmers[i]
				if sw.Hit or not sw.Btn.Parent then
					table.remove(swimmers, i)
				else
					sw.X += sw.Dir * sw.Spd * dt
					sw.Btn.Position = UDim2.fromOffset(sw.X, sw.Y)
					if sw.X < -64 or sw.X > 612 then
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

	elseif mode == "MemoryPearl" then
		local pairsData = {
			{ Key = "Plakat", Name = "หม้อ", Col = Color3.fromRGB(224, 62, 76) },
			{ Key = "Halfmoon", Name = "ฮาล์ฟมูน", Col = Color3.fromRGB(52, 152, 242) },
			{ Key = "Crowntail", Name = "คราวน์", Col = Color3.fromRGB(238, 128, 44) },
			{ Key = "Koi", Name = "คาร์พ", Col = Color3.fromRGB(242, 168, 48) },
			{ Key = "Giant", Name = "ยักษ์", Col = Color3.fromRGB(74, 118, 212) },
			{ Key = "KoiGalaxy", Name = "กาแล็กซี่", Col = Color3.fromRGB(168, 72, 238) },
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

		local timeLeft = 40.0
		local moves = 0
		local matchedPairs = 0
		local firstCard = nil
		local flipLock = false
		local cards = {}

		for idx, item in ipairs(deck) do
			local colIdx = (idx - 1) % 4
			local rowIdx = math.floor((idx - 1) / 4)
			local btn = Instance.new("TextButton")
			btn.Position = UDim2.fromOffset(12 + colIdx * 133, 12 + rowIdx * 74)
			btn.Size = UDim2.fromOffset(125, 66)
			btn.BackgroundColor3 = Color3.fromRGB(26, 42, 74)
			btn.Font = Enum.Font.GothamBold
			btn.TextSize = 14
			btn.TextColor3 = Color3.fromRGB(175, 210, 255)
			btn.Text = "?"
			btn.BorderSizePixel = 0
			btn.Parent = playfield
			AddCorner(btn, 10)
			local st = AddStroke(btn, BORDER_SOFT, 1.4, 0.25)

			local cardObj = { Btn = btn, Stroke = st, Data = item, Matched = false, Flipped = false }
			table.insert(cards, cardObj)

			btn.MouseButton1Click:Connect(function()
				if not MinigameActive or flipLock or cardObj.Matched or cardObj.Flipped then
					return
				end
				cardObj.Flipped = true
				btn.BackgroundColor3 = item.Col
				btn.TextColor3 = Color3.fromRGB(255, 255, 255)
				btn.Text = item.Name
				st.Color = Color3.fromRGB(255, 255, 255)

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
						matchedPairs += 1
						if matchedPairs >= 6 then
							flipLock = true
							task.delay(0.4, function()
								local tier = (moves <= 10) and "Perfect" or ((moves <= 14) and "Great" or "Good")
								finishGame(tier)
							end)
						end
					else
						flipLock = true
						task.delay(0.55, function()
							if prev.Btn.Parent then
								prev.Flipped = false
								prev.Btn.BackgroundColor3 = Color3.fromRGB(26, 42, 74)
								prev.Btn.TextColor3 = Color3.fromRGB(175, 210, 255)
								prev.Btn.Text = "?"
								prev.Stroke.Color = BORDER_SOFT
							end
							if cardObj.Btn.Parent then
								cardObj.Flipped = false
								cardObj.Btn.BackgroundColor3 = Color3.fromRGB(26, 42, 74)
								cardObj.Btn.TextColor3 = Color3.fromRGB(175, 210, 255)
								cardObj.Btn.Text = "?"
								cardObj.Stroke.Color = BORDER_SOFT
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
			timeLeft = math.max(0, timeLeft - dt)
			statusLbl.Text = string.format("จับคู่ได้: %d / 6 คู่ | จำนวนครั้ง: %d | เหลือ %.1f วิ", matchedPairs, moves, timeLeft)
			if timeLeft <= 0 then
				local tier = (matchedPairs >= 4) and "Great" or "Good"
				finishGame(tier)
			end
		end))

	else
		local score = 0
		local timeLeft = 10.0
		local bubbles = {}
		local spawnAcc = 0.4

		table.insert(MinigameConns, RunService.RenderStepped:Connect(function(dt)
			if not MinigameActive then
				return
			end
			timeLeft = math.max(0, timeLeft - dt)
			statusLbl.Text = string.format("คลิกฟองอากาศเกราะให้แตกก่อนหาย! | เก็บได้: %d ฟอง | เหลือ %.1f วิ", score, timeLeft)

			spawnAcc += dt
			if spawnAcc >= 0.52 then
				spawnAcc = 0
				local x = math.random(50, 498)
				local y = math.random(42, 198)
				local isGold = (math.random() < 0.25)
				local bBtn = Instance.new("TextButton")
				bBtn.AnchorPoint = Vector2.new(0.5, 0.5)
				bBtn.Position = UDim2.fromOffset(x, y)
				bBtn.Size = UDim2.fromOffset(56, 56)
				bBtn.BackgroundColor3 = isGold and GOLD_ACCENT or Color3.fromRGB(64, 198, 245)
				bBtn.BackgroundTransparency = 0.15
				bBtn.Font = Enum.Font.GothamBold
				bBtn.TextSize = 13
				bBtn.TextColor3 = Color3.fromRGB(14, 20, 32)
				bBtn.Text = isGold and "+2" or "+1"
				bBtn.BorderSizePixel = 0
				bBtn.Parent = playfield
				local c = Instance.new("UICorner")
				c.CornerRadius = UDim.new(1, 0)
				c.Parent = bBtn
				AddStroke(bBtn, Color3.fromRGB(255, 255, 255), 1.6, 0.2)

				local entry = { Btn = bBtn, Life = 1.45, Popped = false }
				table.insert(bubbles, entry)
				bBtn.MouseButton1Click:Connect(function()
					if not entry.Popped and MinigameActive then
						entry.Popped = true
						score += (isGold and 2 or 1)
						bBtn:Destroy()
					end
				end)
			end

			for i = #bubbles, 1, -1 do
				local b = bubbles[i]
				if b.Popped or not b.Btn.Parent then
					table.remove(bubbles, i)
				else
					b.Life -= dt
					if b.Life <= 0 then
						b.Btn:Destroy()
						table.remove(bubbles, i)
					else
						local sz = math.round(24 + (b.Life / 1.45) * 34)
						b.Btn.Size = UDim2.fromOffset(sz, sz)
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

local function UpdateDynamicBreedingUI()
	if not CurrentProfile then
		return
	end
	local b = CurrentProfile.Breeding
	local breedBtn = DockRefs.BreedCard
	if breedBtn then
		if b and b.Status == "Ready" then
			breedBtn.Title.Text = "รับลูก!"
			breedBtn.Sub.Text = "ฟักแล้ว"
			breedBtn.Bar.BackgroundColor3 = Color3.fromRGB(64, 224, 138)
		elseif b and b.Status == "Breeding" then
			local rem = math.max(0, (b.HatchAt or 0) - os.time())
			breedBtn.Title.Text = "กำลังผสม"
			breedBtn.Sub.Text = string.format("%d วิ", rem)
			breedBtn.Bar.BackgroundColor3 = Color3.fromRGB(242, 128, 176)
		else
			breedBtn.Title.Text = "ผสมพันธุ์"
			breedBtn.Sub.Text = "พร้อม"
			breedBtn.Bar.BackgroundColor3 = Color3.fromRGB(218, 98, 158)
		end
	end

	if BreedModalTimerLabel and BreedModalTimerLabel.Parent and b and b.Status == "Breeding" then
		local dur = math.max(1, (b.HatchAt or 0) - (b.StartedAt or 0))
		local rem = math.max(0, (b.HatchAt or 0) - os.time())
		local pct = math.clamp(1 - (rem / dur), 0, 1)
		BreedModalTimerLabel.Text = string.format("กำลังผสมพันธุ์ในตู้แยก... เหลือเวลา %d วินาที", rem)
		if BreedModalProgressFill and BreedModalProgressFill.Parent then
			BreedModalProgressFill.Size = UDim2.fromScale(pct, 1)
		end
	end
end

local function RenderHeaderAndPanel()
	if not CurrentProfile then
		return
	end

	CurrencyLabels.Coins.Text = string.format("เหรียญ: %d", CurrentProfile.Coins or 0)
	CurrencyLabels.Points.Text = string.format("แต้ม: %d", CurrentProfile.Points or 0)
	if ModalCoinsLbl then
		ModalCoinsLbl.Text = string.format("เหรียญ: %d", CurrentProfile.Coins or 0)
	end
	if ModalPointsLbl then
		ModalPointsLbl.Text = string.format("แต้ม: %d", CurrentProfile.Points or 0)
	end

	local stats = CurrentProfile.Stats or { Wins = 0, Losses = 0, RankPoints = 1000, Streak = 0 }
	local rp = stats.RankPoints or 1000
	CurrencyLabels.Rank.Text = string.format("%s · %d RP (ชนะ %d)", BettaConfig.GetRankTitle(rp), rp, stats.Wins or 0)

	local items = CurrentProfile.Items or {}
	if DockRefs.FeedCard then
		DockRefs.FeedCard.Sub.Text = string.format("มี %d", items.Pellet or 0)
	end

	local bettaCount = 0
	for _ in pairs(CurrentProfile.Bettas or {}) do
		bettaCount += 1
	end
	local maxCap = 20
	local flvl = (CurrentProfile.FarmUpgrades and CurrentProfile.FarmUpgrades.TankLevel) or 1
	if flvl >= 3 then maxCap = 35 elseif flvl == 2 then maxCap = 25 end
	if DockRefs.FarmCard then
		DockRefs.FarmCard.Sub.Text = string.format("%d/%d ตัว", bettaCount, maxCap)
	end

	local carriedId = CurrentProfile.CarriedBettaId
	local carriedBetta = carriedId and CurrentProfile.Bettas and CurrentProfile.Bettas[carriedId]
	if DockRefs.JarCard then
		if carriedBetta then
			DockRefs.JarCard.Title.Text = "ใส่กลับ"
			DockRefs.JarCard.Sub.Text = carriedBetta.Name
			DockRefs.JarCard.Btn.BackgroundColor3 = Color3.fromRGB(40, 134, 96)
			DockRefs.JarCard.Bar.BackgroundColor3 = GOLD_ACCENT
		else
			DockRefs.JarCard.Title.Text = "ตักใส่โหล"
			DockRefs.JarCard.Sub.Text = "จากฟาร์ม"
			DockRefs.JarCard.Btn.BackgroundColor3 = Color3.fromRGB(28, 92, 148)
			DockRefs.JarCard.Bar.BackgroundColor3 = Color3.fromRGB(78, 198, 255)
		end
	end

	local equipped = CurrentProfile.Bettas and CurrentProfile.Bettas[CurrentProfile.EquippedBettaId]
	if equipped then
		local spec = BettaConfig.Species[equipped.Species]
		local rarityColor, rarityName = GetRarityColor(equipped.Rarity)
		local loc = GetLocationClient(CurrentProfile, equipped.Id)
		local locText, locCol = GetLocationDisplay(loc)
		local passiveInfo = equipped.Passive and BettaConfig.Passives and BettaConfig.Passives[equipped.Passive]

		HeroRefs.TopAccent.BackgroundColor3 = rarityColor
		HeroRefs.CardStroke.Color = rarityColor
		HeroRefs.LevelBadge.Text = string.format("Lv.%d", equipped.Level)
		HeroRefs.Name.Text = equipped.Name
		HeroRefs.Rarity.Text = string.upper(rarityName)
		HeroRefs.Rarity.BackgroundColor3 = rarityColor
		HeroRefs.Location.Text = locText
		HeroRefs.Location.BackgroundColor3 = locCol

		local ageStage = BettaConfig.GetAgeStage(equipped.Care and equipped.Care.Age)
		HeroRefs.PassiveLine.Text = string.format(
			"%s (%s) · %s",
			spec and spec.Name or equipped.Species,
			ageStage,
			passiveInfo and (passiveInfo.Name .. ": " .. passiveInfo.Description) or ""
		)

		HeroRefs.StatChips.HP.Text = "HP " .. tostring(equipped.Stats.HP)
		HeroRefs.StatChips.ATK.Text = "ATK " .. tostring(equipped.Stats.ATK)
		HeroRefs.StatChips.DEF.Text = "DEF " .. tostring(equipped.Stats.DEF)
		HeroRefs.StatChips.SPD.Text = "SPD " .. tostring(equipped.Stats.SPD)
		HeroRefs.StatChips.CRIT.Text = string.format("CRIT %d%%", math.round((equipped.Stats.CRIT or 0.1) * 100))

		local need = BettaConfig.GetExpNeeded(equipped.Level)
		local expPct = math.clamp((equipped.Exp or 0) / math.max(1, need), 0, 1)
		HeroRefs.ExpFill.Size = UDim2.fromScale(expPct, 1)
		HeroRefs.ExpText.Text = string.format("EXP %d / %d", equipped.Exp or 0, need)

		local hunger = math.clamp(math.floor(equipped.Care.Hunger or 0), 0, 100)
		local mood = math.clamp(math.floor(equipped.Care.Mood or 0), 0, 100)
		local clean = math.clamp(math.floor(equipped.Care.Cleanliness or 95), 0, 100)

		HeroRefs.HungerFill.Size = UDim2.fromScale(hunger / 100, 1)
		HeroRefs.HungerText.Text = string.format("อิ่ม %d%%", hunger)
		HeroRefs.MoodFill.Size = UDim2.fromScale(mood / 100, 1)
		HeroRefs.MoodText.Text = string.format("คึก %d%%", mood)
		HeroRefs.CleanFill.Size = UDim2.fromScale(clean / 100, 1)
		HeroRefs.CleanText.Text = string.format("น้ำใส %d%%", clean)

		if DockRefs.CleanCard then
			DockRefs.CleanCard.Sub.Text = string.format("ใส %d%%", clean)
		end

		local c = equipped.Color or {}
		local sig = string.format("%s_%s_%d_%d_%d_%d", tostring(equipped.Id), tostring(equipped.Species), c.R or 0, c.G or 0, c.B or 0, (equipped.Care and equipped.Care.Age) or 1)
		if sig ~= HeroViewportSig or not HeroViewportFish or not HeroViewportFish.Parent then
			HeroViewportSig = sig
			HeroViewportFish = PopulateViewport(HeroViewport, equipped, 0.96, 115, false)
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
		btn.BackgroundColor3 = active and Color3.fromRGB(64, 168, 255) or GLASS_SOFT
		btn.TextColor3 = active and Color3.fromRGB(16, 20, 28) or TEXT_PRIMARY
	end
	for thKey, btn in pairs(ThemeChips) do
		local active = (CurrentMatchConfig.ArenaTheme == thKey)
		btn.BackgroundColor3 = active and Color3.fromRGB(178, 102, 255) or GLASS_SOFT
		btn.TextColor3 = active and Color3.fromRGB(255, 255, 255) or TEXT_MUTED
	end
	if DockRefs.BotCard then
		DockRefs.BotCard.Sub.Text = string.format("%dยก %dวิ", CurrentMatchConfig.TotalRounds, CurrentMatchConfig.RoundSeconds)
	end
end

local function BuildShopProductCard(parent: Instance, cfg)
	local card = Instance.new("Frame")
	card.BackgroundColor3 = GLASS_CARD
	card.BorderSizePixel = 0
	card.LayoutOrder = cfg.Order or 1
	card.Parent = parent
	AddCorner(card, 13)
	AddStroke(card, cfg.AccentColor or BORDER_SOFT, 1.3, 0.22)
	AddGradient(card, Color3.fromRGB(26, 38, 64), Color3.fromRGB(15, 22, 38), 90)

	local topBadge = CreateLabel(card, UDim2.fromOffset(92, 18), UDim2.fromOffset(8, 8), cfg.BadgeText or "สินค้า", 9, Color3.fromRGB(14, 18, 26), true, Enum.TextXAlignment.Center)
	topBadge.BackgroundTransparency = 0
	topBadge.BackgroundColor3 = cfg.AccentColor or GOLD_ACCENT
	AddCorner(topBadge, 6)

	if cfg.RightTag and cfg.RightTag ~= "" then
		local rTag = CreateLabel(card, UDim2.fromOffset(100, 18), UDim2.new(1, -108, 0, 8), cfg.RightTag, 10, Color3.fromRGB(152, 240, 188), true, Enum.TextXAlignment.Right)
	end

	-- 3D Product Thumbnail Showcase Box (clickable to open Product Detail Popup)
	local picBtn = Instance.new("TextButton")
	picBtn.Position = UDim2.fromOffset(8, 30)
	picBtn.Size = UDim2.new(1, -16, 0, 92)
	picBtn.BackgroundColor3 = Color3.fromRGB(11, 19, 36)
	picBtn.Text = ""
	picBtn.AutoButtonColor = true
	picBtn.BorderSizePixel = 0
	picBtn.Parent = card
	AddCorner(picBtn, 10)
	AddStroke(picBtn, Color3.fromRGB(54, 78, 118), 1, 0.35)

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

	CreateLabel(card, UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 126), cfg.Title or "", 12, TEXT_PRIMARY, true)
	CreateLabel(card, UDim2.new(1, -16, 0, 16), UDim2.fromOffset(8, 146), cfg.SubTitle or "", 10, TEXT_MUTED, false)
	CreateLabel(card, UDim2.new(1, -16, 0, 18), UDim2.fromOffset(8, 166), cfg.PriceText or "", 13, GOLD_ACCENT, true)

	local detailBtn = CreateButton(card, UDim2.fromOffset(102, 32), UDim2.fromOffset(8, 192), "รายละเอียด", GLASS_SOFT, TEXT_PRIMARY, 11, 8)
	AddStroke(detailBtn, BORDER_SOFT, 1, 0.3)

	local buyBtn = CreateButton(card, UDim2.fromOffset(126, 32), UDim2.new(1, -134, 0, 192), cfg.BuyBtnText or "ซื้อเลย", cfg.BuyBtnColor or Color3.fromRGB(46, 168, 98), cfg.BuyBtnTextColor, 11, 8)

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
	for _, ch in ipairs(ModalScroll:GetChildren()) do
		ch:Destroy()
	end
	for tabName, btn in pairs(TabButtons) do
		local active = (tabName == CurrentTab)
		btn.BackgroundColor3 = active and Color3.fromRGB(58, 134, 245) or GLASS_SOFT
		btn.TextColor3 = active and Color3.fromRGB(255, 255, 255) or TEXT_MUTED
	end

	local isShop = (CurrentTab == "ShopGacha")
	local isFarm = (CurrentTab == "Farm")
	local isMinigames = (CurrentTab == "Minigames")
	if ShopFilterBar then ShopFilterBar.Visible = isShop end
	if FarmSummaryBar then FarmSummaryBar.Visible = isFarm end

	if isShop then
		ModalScroll.Position = UDim2.fromOffset(18, 126)
		ModalScroll.Size = UDim2.new(1, -36, 1, -138)
		for fKey, fBtn in pairs(ShopFilterButtons) do
			local active = (fKey == ShopFilter)
			fBtn.BackgroundColor3 = active and GOLD_ACCENT or GLASS_SOFT
			fBtn.TextColor3 = active and Color3.fromRGB(18, 20, 28) or TEXT_PRIMARY
		end
	elseif isFarm then
		ModalScroll.Position = UDim2.fromOffset(18, 146)
		ModalScroll.Size = UDim2.new(1, -36, 1, -158)
	else
		ModalScroll.Position = UDim2.fromOffset(18, 88)
		ModalScroll.Size = UDim2.new(1, -36, 1, -100)
	end

	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 4)
	pad.PaddingRight = UDim.new(0, 8)
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 18)
	pad.Parent = ModalScroll

	local activeLayout
	if isShop or isFarm or isMinigames then
		activeLayout = Instance.new("UIGridLayout")
		activeLayout.CellSize = UDim2.fromOffset(258, 236)
		activeLayout.CellPadding = UDim2.fromOffset(10, 10)
		activeLayout.SortOrder = Enum.SortOrder.LayoutOrder
		activeLayout.Parent = ModalScroll
	else
		activeLayout = Instance.new("UIListLayout")
		activeLayout.Padding = UDim.new(0, 8)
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
			card.Size = UDim2.new(1, -8, 0, 108)
			card.BackgroundColor3 = isEquipped and Color3.fromRGB(28, 44, 76) or GLASS_CARD
			card.BorderSizePixel = 0
			card.Parent = ModalScroll
			AddCorner(card, 12)
			AddStroke(card, isEquipped and GOLD_ACCENT or rColor, isEquipped and 1.8 or 1.2, 0.2)

			local vp = Instance.new("ViewportFrame")
			vp.Size = UDim2.fromOffset(86, 86)
			vp.Position = UDim2.fromOffset(10, 11)
			vp.BackgroundColor3 = Color3.fromRGB(9, 16, 30)
			vp.BorderSizePixel = 0
			vp.Parent = card
			AddCorner(vp, 10)
			PopulateViewport(vp, betta, 0.92, 118, true)

			local badge = CreateLabel(card, UDim2.fromOffset(82, 18), UDim2.fromOffset(106, 10), string.upper(rName), 10, Color3.fromRGB(14, 18, 26), true, Enum.TextXAlignment.Center)
			badge.BackgroundTransparency = 0
			badge.BackgroundColor3 = rColor
			AddCorner(badge, 6)

			local locBadge = CreateLabel(card, UDim2.fromOffset(100, 18), UDim2.fromOffset(194, 10), locText, 10, Color3.fromRGB(12, 18, 26), true, Enum.TextXAlignment.Center)
			locBadge.BackgroundTransparency = 0
			locBadge.BackgroundColor3 = locCol
			AddCorner(locBadge, 6)

			CreateLabel(card, UDim2.new(1, -550, 0, 22), UDim2.fromOffset(302, 8), string.format("%s  (Lv.%d)", betta.Name, betta.Level), 14, TEXT_PRIMARY, true)
			CreateLabel(card, UDim2.new(1, -350, 0, 18), UDim2.fromOffset(106, 34), string.format("%s (%s) · %s", spec and spec.Name or betta.Species, ageStage, passiveInfo and passiveInfo.Name or ""), 11, TEXT_MUTED, false)
			CreateLabel(card, UDim2.new(1, -350, 0, 18), UDim2.fromOffset(106, 55), string.format("HP:%d  ATK:%d  DEF:%d  SPD:%d  CRIT:%d%%", betta.Stats.HP, betta.Stats.ATK, betta.Stats.DEF, betta.Stats.SPD, math.round((betta.Stats.CRIT or 0.1) * 100)), 11, Color3.fromRGB(165, 225, 255), true)
			CreateLabel(card, UDim2.new(1, -350, 0, 16), UDim2.fromOffset(106, 77), string.format("อิ่ม:%d%% | คึก:%d%% | น้ำใส:%d%%", math.floor(betta.Care.Hunger or 0), math.floor(betta.Care.Mood or 0), math.floor(betta.Care.Cleanliness or 95)), 11, Color3.fromRGB(145, 232, 175), false)

			local jarActionText = (loc == "Jar") and "ใส่กลับโหล" or "ตักใส่โหล"
			local jarBtn = CreateButton(card, UDim2.fromOffset(108, 30), UDim2.new(1, -230, 0, 14), jarActionText, (loc == "Jar") and Color3.fromRGB(42, 162, 118) or Color3.fromRGB(48, 138, 212), nil, 11, 8)
			jarBtn.MouseButton1Click:Connect(function()
				if Callbacks.OnScoopOrReturn then Callbacks.OnScoopOrReturn(betta.Id) end
			end)

			local eqBtn = CreateButton(card, UDim2.fromOffset(108, 30), UDim2.new(1, -116, 0, 14), isEquipped and "ตัวหลัก" or "ตั้งตัวหลัก", isEquipped and Color3.fromRGB(46, 152, 88) or Color3.fromRGB(68, 108, 215), nil, 11, 8)
			eqBtn.MouseButton1Click:Connect(function()
				if not isEquipped and Callbacks.OnEquip then Callbacks.OnEquip(betta.Id) end
			end)

			local mult = (BettaConfig.Rarities[betta.Rarity] and BettaConfig.Rarities[betta.Rarity].StatMult) or 1.0
			local sellPrice = math.round((80 + (betta.Level or 1) * 35) * mult)
			local confirmSell = (PendingSellBettaId == betta.Id)
			local sellText = confirmSell and string.format("ยืนยันขาย? (+%d เหรียญ)", sellPrice) or string.format("ขายคืนตลาด (+%d เหรียญ)", sellPrice)
			local sellBtn = CreateButton(card, UDim2.fromOffset(222, 30), UDim2.new(1, -230, 0, 56), sellText, confirmSell and Color3.fromRGB(224, 58, 62) or Color3.fromRGB(158, 56, 66), nil, 11, 8)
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
		trainHeader.Size = UDim2.new(1, -8, 0, 68)
		trainHeader.BackgroundColor3 = Color3.fromRGB(18, 42, 68)
		trainHeader.BorderSizePixel = 0
		trainHeader.Parent = ModalScroll
		AddCorner(trainHeader, 12)
		AddStroke(trainHeader, Color3.fromRGB(72, 196, 245), 1.4, 0.15)

		local cleanVp = Instance.new("ViewportFrame")
		cleanVp.Size = UDim2.fromOffset(52, 52)
		cleanVp.Position = UDim2.fromOffset(10, 8)
		cleanVp.BackgroundColor3 = Color3.fromRGB(10, 18, 32)
		cleanVp.BorderSizePixel = 0
		cleanVp.Parent = trainHeader
		AddCorner(cleanVp, 9)
		PopulateItemViewport(cleanVp, "WaterConditioner", true)

		CreateLabel(trainHeader, UDim2.new(1, -250, 0, 22), UDim2.fromOffset(72, 12), "มินิเกมฝึกปลากัดตามสายสกิล & เปลี่ยนน้ำ", 14, GOLD_ACCENT, true)
		CreateLabel(trainHeader, UDim2.new(1, -250, 0, 18), UDim2.fromOffset(72, 36), "เล่นมินิเกมเพิ่มสเตตัสตรงตามสกิลต่อสู้ หรือเปลี่ยนน้ำใส 100%", 11, TEXT_MUTED, false)
		local cleanBtn = CreateButton(trainHeader, UDim2.fromOffset(152, 38), UDim2.new(1, -166, 0.5, -19), "เปลี่ยนน้ำ 100%", Color3.fromRGB(42, 168, 220), nil, 12, 9)
		cleanBtn.MouseButton1Click:Connect(function()
			if Callbacks.OnCleanTank then Callbacks.OnCleanTank() end
		end)

		local gameColors = {
			Mirror = Color3.fromRGB(224, 96, 52),
			Current = Color3.fromRGB(54, 138, 232),
			Shield = Color3.fromRGB(46, 178, 138),
		}
		local gameItemIcons = {
			Mirror = "TrainingMirror",
			Current = "AquaticPlants",
			Shield = "VitaminDrop",
		}
		for _, mKey in ipairs({ "Mirror", "Current", "Shield" }) do
			local tg = BettaConfig.TrainingGames[mKey]
			local gCard = Instance.new("Frame")
			gCard.Size = UDim2.new(1, -8, 0, 78)
			gCard.BackgroundColor3 = GLASS_CARD
			gCard.BorderSizePixel = 0
			gCard.Parent = ModalScroll
			AddCorner(gCard, 11)
			AddStroke(gCard, gameColors[mKey], 1.3, 0.2)

			local gVp = Instance.new("ViewportFrame")
			gVp.Size = UDim2.fromOffset(58, 58)
			gVp.Position = UDim2.fromOffset(10, 10)
			gVp.BackgroundColor3 = Color3.fromRGB(10, 18, 32)
			gVp.BorderSizePixel = 0
			gVp.Parent = gCard
			AddCorner(gVp, 9)
			PopulateItemViewport(gVp, gameItemIcons[mKey], true)

			CreateLabel(gCard, UDim2.new(1, -250, 0, 22), UDim2.fromOffset(78, 10), tg.Title, 13, Color3.fromRGB(255, 228, 138), true)
			CreateLabel(gCard, UDim2.new(1, -250, 0, 18), UDim2.fromOffset(78, 34), tg.Description, 11, TEXT_MUTED, false)
			CreateLabel(gCard, UDim2.new(1, -250, 0, 16), UDim2.fromOffset(78, 54), "รางวัล: " .. tg.RewardSummary, 11, Color3.fromRGB(145, 238, 182), true)

			local playBtn = CreateButton(gCard, UDim2.fromOffset(158, 42), UDim2.new(1, -172, 0.5, -21), "เล่นมินิเกมฝึก!", gameColors[mKey], nil, 12, 9)
			playBtn.MouseButton1Click:Connect(function()
				BettaUI.OpenTrainingMinigame(mKey)
			end)
		end

		for _, fKey in ipairs(BettaConfig.FoodOrder) do
			local food = BettaConfig.Foods[fKey]
			local qty = items[fKey] or 0
			local card = Instance.new("Frame")
			card.Size = UDim2.new(1, -8, 0, 72)
			card.BackgroundColor3 = GLASS_CARD
			card.BorderSizePixel = 0
			card.Parent = ModalScroll
			AddCorner(card, 11)
			AddStroke(card, BORDER_SOFT, 1, 0.35)

			local fVp = Instance.new("ViewportFrame")
			fVp.Size = UDim2.fromOffset(54, 54)
			fVp.Position = UDim2.fromOffset(10, 9)
			fVp.BackgroundColor3 = Color3.fromRGB(10, 18, 32)
			fVp.BorderSizePixel = 0
			fVp.Parent = card
			AddCorner(fVp, 9)
			PopulateItemViewport(fVp, fKey, true)

			CreateLabel(card, UDim2.new(1, -240, 0, 22), UDim2.fromOffset(74, 12), string.format("%s  (คงเหลือ: %d)", food.Name, qty), 13, GOLD_ACCENT, true)
			CreateLabel(card, UDim2.new(1, -240, 0, 18), UDim2.fromOffset(74, 38), food.Description or string.format("อิ่ม +%d | คึก +%d | EXP +%d", food.HungerRestore, food.MoodRestore, food.ExpGain), 11, TEXT_MUTED, false)

			local btn = CreateButton(card, UDim2.fromOffset(132, 36), UDim2.new(1, -146, 0.5, -18), (qty > 0) and "ป้อนอาหาร" or string.format("ซื้อ+ป้อน %d", food.Price), (qty > 0) and Color3.fromRGB(46, 168, 98) or Color3.fromRGB(205, 138, 42), nil, 12)
			btn.MouseButton1Click:Connect(function()
				if Callbacks.OnFeed then Callbacks.OnFeed(fKey) end
			end)
		end

		for _, iKey in ipairs(BettaConfig.ItemOrder) do
			local item = BettaConfig.Items[iKey]
			local qty = items[iKey] or 0
			local card = Instance.new("Frame")
			card.Size = UDim2.new(1, -8, 0, 72)
			card.BackgroundColor3 = GLASS_CARD
			card.BorderSizePixel = 0
			card.Parent = ModalScroll
			AddCorner(card, 11)
			AddStroke(card, BORDER_SOFT, 1, 0.35)

			local iVp = Instance.new("ViewportFrame")
			iVp.Size = UDim2.fromOffset(54, 54)
			iVp.Position = UDim2.fromOffset(10, 9)
			iVp.BackgroundColor3 = Color3.fromRGB(10, 18, 32)
			iVp.BorderSizePixel = 0
			iVp.Parent = card
			AddCorner(iVp, 9)
			PopulateItemViewport(iVp, iKey, true)

			CreateLabel(card, UDim2.new(1, -240, 0, 22), UDim2.fromOffset(74, 12), string.format("%s  (คงเหลือ: %d)", item.Name, qty), 13, Color3.fromRGB(165, 225, 255), true)
			CreateLabel(card, UDim2.new(1, -240, 0, 18), UDim2.fromOffset(74, 38), item.Description, 11, TEXT_MUTED, false)

			local btn = CreateButton(card, UDim2.fromOffset(132, 36), UDim2.new(1, -146, 0.5, -18), (qty > 0) and "ใช้งาน" or string.format("ซื้อ+ใช้ %d", item.Price), (qty > 0) and Color3.fromRGB(64, 132, 232) or Color3.fromRGB(205, 138, 42), nil, 12)
			btn.MouseButton1Click:Connect(function()
				if Callbacks.OnUseItem then Callbacks.OnUseItem(iKey) end
			end)
		end

	elseif CurrentTab == "Breeding" then
		local b = CurrentProfile.Breeding or { Status = "Idle" }
		local statusBox = Instance.new("Frame")
		statusBox.Size = UDim2.new(1, -8, 0, 130)
		statusBox.BackgroundColor3 = Color3.fromRGB(28, 28, 54)
		statusBox.BorderSizePixel = 0
		statusBox.Parent = ModalScroll
		AddCorner(statusBox, 12)
		AddStroke(statusBox, Color3.fromRGB(242, 138, 178), 1.5, 0.15)

		if b.Status == "Breeding" or b.Status == "Ready" then
			local p1 = b.Parent1Id and CurrentProfile.Bettas[b.Parent1Id]
			local p2 = b.Parent2Id and CurrentProfile.Bettas[b.Parent2Id]
			CreateLabel(statusBox, UDim2.new(1, -210, 0, 24), UDim2.fromOffset(14, 10), string.format("ตู้เพาะพันธุ์แยก: %s  x  %s", p1 and p1.Name or "พ่อ", p2 and p2.Name or "แม่"), 14, Color3.fromRGB(255, 182, 212), true)

			if b.Status == "Ready" then
				CreateLabel(statusBox, UDim2.new(1, -210, 0, 20), UDim2.fromOffset(14, 38), "ไข่ฟักตัวสมบูรณ์แล้ว! กดรับลูกปลากัดเพื่อย้ายพ่อ-แม่กลับโหลฟาร์ม", 12, Color3.fromRGB(122, 248, 172), true)
				local _, fill = CreateBar(statusBox, UDim2.new(1, -220, 0, 14), UDim2.fromOffset(14, 68), Color3.fromRGB(64, 224, 138))
				fill.Size = UDim2.fromScale(1, 1)

				local collectBtn = CreateButton(statusBox, UDim2.fromOffset(176, 46), UDim2.new(1, -190, 0, 18), "รับลูกปลากัด!", Color3.fromRGB(46, 184, 112), nil, 13, 10)
				collectBtn.MouseButton1Click:Connect(function()
					if Callbacks.OnCollectBreeding then Callbacks.OnCollectBreeding() end
				end)
			else
				local rem = math.max(0, (b.HatchAt or 0) - os.time())
				BreedModalTimerLabel = CreateLabel(statusBox, UDim2.new(1, -210, 0, 20), UDim2.fromOffset(14, 38), string.format("กำลังผสมพันธุ์ในตู้แยก... เหลือเวลา %d วินาที", rem), 12, Color3.fromRGB(165, 225, 255), true)
				local _, fill = CreateBar(statusBox, UDim2.new(1, -220, 0, 14), UDim2.fromOffset(14, 68), Color3.fromRGB(242, 128, 178))
				BreedModalProgressFill = fill
				UpdateDynamicBreedingUI()
			end

			local cancelBtn = CreateButton(statusBox, UDim2.fromOffset(176, 32), UDim2.new(1, -190, 0, 76), "ยกเลิกการเพาะพันธุ์", Color3.fromRGB(162, 58, 68), nil, 11, 8)
			cancelBtn.MouseButton1Click:Connect(function()
				if Callbacks.OnCancelBreeding then Callbacks.OnCancelBreeding() end
			end)
		else
			local p1 = BreedParent1Id and CurrentProfile.Bettas[BreedParent1Id]
			local p2 = BreedParent2Id and CurrentProfile.Bettas[BreedParent2Id]
			local hasHeater = CurrentProfile.FarmUpgrades and CurrentProfile.FarmUpgrades.HasHeater
			CreateLabel(statusBox, UDim2.new(1, -210, 0, 24), UDim2.fromOffset(14, 10), "ตู้เพาะพันธุ์พันธุกรรม (สืบทอดสี 40/40/20 + สกิล + Passive)", 14, Color3.fromRGB(122, 242, 182), true)
			CreateLabel(statusBox, UDim2.new(1, -210, 0, 20), UDim2.fromOffset(14, 42), "พ่อพันธุ์: " .. (p1 and p1.Name or "[เลือกจากรายการด้านล่าง]"), 12, Color3.fromRGB(255, 195, 130), true)
			CreateLabel(statusBox, UDim2.new(1, -210, 0, 20), UDim2.fromOffset(14, 68), "แม่พันธุ์: " .. (p2 and p2.Name or "[เลือกจากรายการด้านล่าง]"), 12, Color3.fromRGB(140, 210, 255), true)
			CreateLabel(statusBox, UDim2.new(1, -210, 0, 16), UDim2.fromOffset(14, 96), string.format("ใช้เวลาฟัก %d วินาทีในตู้เพาะพันธุ์แยกของฟาร์ม", hasHeater and 8 or 15), 10, TEXT_MUTED, false)

			local startBtn = CreateButton(statusBox, UDim2.fromOffset(176, 52), UDim2.new(1, -190, 0.5, -26), "เริ่มเพาะพันธุ์ (150 เหรียญ)", (p1 and p2) and Color3.fromRGB(46, 178, 112) or Color3.fromRGB(68, 82, 104), nil, 12, 10)
			startBtn.MouseButton1Click:Connect(function()
				if BreedParent1Id and BreedParent2Id and Callbacks.OnStartBreeding then
					Callbacks.OnStartBreeding(BreedParent1Id, BreedParent2Id)
				else
					BettaUI.ShowToast("กรุณาเลือกพ่อพันธุ์และแม่พันธุ์ 2 ตัวจากรายการด้านล่างก่อน", true)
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
			row.Size = UDim2.new(1, -8, 0, 56)
			row.BackgroundColor3 = (isP1 or isP2) and Color3.fromRGB(32, 52, 82) or GLASS_CARD
			row.BorderSizePixel = 0
			row.Parent = ModalScroll
			AddCorner(row, 10)
			AddStroke(row, isP1 and Color3.fromRGB(255, 145, 72) or (isP2 and Color3.fromRGB(72, 175, 255) or rColor), 1.1, 0.3)

			CreateLabel(row, UDim2.new(1, -250, 0, 20), UDim2.fromOffset(12, 8), string.format("[%s] %s (Lv.%d)", rName, betta.Name, betta.Level), 12, TEXT_PRIMARY, true)
			CreateLabel(row, UDim2.new(1, -250, 0, 16), UDim2.fromOffset(12, 30), string.format("HP:%d ATK:%d DEF:%d SPD:%d", betta.Stats.HP, betta.Stats.ATK, betta.Stats.DEF, betta.Stats.SPD), 11, TEXT_MUTED, false)

			local b1 = CreateButton(row, UDim2.fromOffset(102, 32), UDim2.new(1, -220, 0.5, -16), isP1 and "พ่อพันธุ์ (เลือก)" or "ตั้งเป็นพ่อพันธุ์", isP1 and Color3.fromRGB(235, 128, 52) or GLASS_SOFT, nil, 11)
			b1.MouseButton1Click:Connect(function()
				if BreedParent2Id == betta.Id then BreedParent2Id = nil end
				BreedParent1Id = isP1 and nil or betta.Id
				RebuildModalContent()
			end)

			local b2 = CreateButton(row, UDim2.fromOffset(102, 32), UDim2.new(1, -110, 0.5, -16), isP2 and "แม่พันธุ์ (เลือก)" or "ตั้งเป็นแม่พันธุ์", isP2 and Color3.fromRGB(58, 152, 245) or GLASS_SOFT, nil, 11)
			b2.MouseButton1Click:Connect(function()
				if BreedParent1Id == betta.Id then BreedParent1Id = nil end
				BreedParent2Id = isP2 and nil or betta.Id
				RebuildModalContent()
			end)
		end

	elseif CurrentTab == "ShopGacha" then
		-- Shopping-App 3-column Product Grid with 3D Thumbnails & Product Detail Popup
		local stockMap = CurrentProfile.Items or {}
		local showFish = (ShopFilter == "All" or ShopFilter == "Fish")
		local showFood = (ShopFilter == "All" or ShopFilter == "Food")
		local showItem = (ShopFilter == "All" or ShopFilter == "Item")
		local orderIdx = 0

		if showFish then
			orderIdx += 1
			local pCost = BettaConfig.Constants.GachaCostPoints or 100
			local cCost = BettaConfig.Constants.GachaCostCoins or 300
			BuildShopProductCard(ModalScroll, {
				Order = orderIdx,
				BadgeText = "GACHA EGG",
				RightTag = "ลุ้น MYTHIC",
				AccentColor = Color3.fromRGB(186, 112, 255),
				ItemKey = "GachaEgg",
				Title = "สุ่มไข่ปลากัดหายาก",
				SubTitle = "สุ่มได้ 6 สายพันธุ์ + Passive",
				PriceText = string.format("%d แต้ม / %d เหรียญ", pCost, cCost),
				BuyBtnText = "สุ่มกาชา!",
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
					CategoryText = "GACHA",
					StockText = string.format("แต้มของคุณ: %d", CurrentProfile.Points or 0),
					Title = "สุ่มไข่ปลากัดกาชา (Common - Mythic)",
					Description = "เปิดไข่สุ่มปลากัดครบทั้ง 6 สายพันธุ์ พร้อม Passive ประจำสายพันธุ์ และโบนัสสเตตัสสูงสุด +52% ในระดับ Mythic",
					StatsText = "สุ่มได้ Plakat, Halfmoon, Crowntail, Koi, Giant, Koi Galaxy",
					PriceText = string.format("%d แต้ม  หรือ  %d เหรียญ", pCost, cCost),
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
					BadgeText = string.upper(rName),
					RightTag = pInfo and pInfo.Name or "",
					AccentColor = rColor,
					FishData = fishSample,
					Title = spec.Name,
					SubTitle = string.format("HP:%d ATK:%d SPD:%d", spec.BaseStats.HP, spec.BaseStats.ATK, spec.BaseStats.SPD),
					PriceText = string.format("%d เหรียญ", spec.Price),
					BuyBtnText = "ซื้อเลย",
					BuyBtnColor = Color3.fromRGB(228, 148, 42),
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
						CategoryText = string.upper(rName),
						StockText = pInfo and pInfo.Name or "",
						Title = spec.Name,
						Description = spec.Description,
						StatsText = string.format("HP %d · ATK %d · DEF %d · SPD %d · CRIT %d%% | %s", spec.BaseStats.HP, spec.BaseStats.ATK, spec.BaseStats.DEF, spec.BaseStats.SPD, math.round(spec.BaseStats.CRIT * 100), pInfo and pInfo.Description or ""),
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
					AccentColor = Color3.fromRGB(68, 212, 138),
					ItemKey = key,
					Title = f.Name,
					SubTitle = string.format("อิ่ม +%d · คึก +%d · EXP +%d", f.HungerRestore, f.MoodRestore, f.ExpGain),
					PriceText = string.format("%d เหรียญ", f.Price),
					BuyBtnText = "ซื้อ x1",
					BuyBtnColor = Color3.fromRGB(48, 162, 98),
					OnQuickBuy = function()
						if Callbacks.OnBuyItem then Callbacks.OnBuyItem(key, 1) end
					end,
					DetailSpec = {
						Kind = "FoodItem",
						ItemKey = key,
						UnitPrice = f.Price,
						AccentColor = Color3.fromRGB(68, 212, 138),
						CategoryText = "อาหารปลากัด",
						StockText = string.format("มีในกระเป๋า: %d", ownedQty),
						Title = f.Name,
						Description = f.Description or "อาหารบำรุงปลากัด",
						StatsText = string.format("อิ่ม +%d%% · คึก +%d%% · EXP +%d", f.HungerRestore, f.MoodRestore, f.ExpGain),
						PriceText = string.format("ราคาชิ้นละ %d เหรียญ", f.Price),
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
					BadgeText = "ไอเทม",
					RightTag = string.format("มี: %d", ownedQty),
					AccentColor = Color3.fromRGB(78, 178, 255),
					ItemKey = key,
					Title = it.Name,
					SubTitle = it.Description,
					PriceText = string.format("%d เหรียญ", it.Price),
					BuyBtnText = "ซื้อ x1",
					BuyBtnColor = Color3.fromRGB(58, 126, 232),
					OnQuickBuy = function()
						if Callbacks.OnBuyItem then Callbacks.OnBuyItem(key, 1) end
					end,
					DetailSpec = {
						Kind = "FoodItem",
						ItemKey = key,
						UnitPrice = it.Price,
						AccentColor = Color3.fromRGB(78, 178, 255),
						CategoryText = "อุปกรณ์ & สกิล",
						StockText = string.format("มีในกระเป๋า: %d", ownedQty),
						Title = it.Name,
						Description = it.Description,
						StatsText = string.format("EXP +%d · ใช้งานจากแท็บ ดูแล & ฝึกซ้อม", it.ExpGain or 0),
						PriceText = string.format("ราคาชิ้นละ %d เหรียญ", it.Price),
					},
				})
			end
		end

	elseif CurrentTab == "Farm" then
		local u = CurrentProfile.FarmUpgrades or { TankLevel = 1, HasFilter = false, HasPlants = false, HasAutoFeeder = false, HasHeater = false, Theme = "Teak" }
		local slotsCount = (u.TankLevel >= 3) and 10 or ((u.TankLevel == 2) and 8 or 6)
		local activeBonuses = {}
		if u.HasFilter then table.insert(activeBonuses, "เครื่องกรองน้ำ") end
		if u.HasPlants then table.insert(activeBonuses, "ไม้น้ำ +15% EXP") end
		if u.HasAutoFeeder then table.insert(activeBonuses, "ออโต้ฟีด") end
		if u.HasHeater then table.insert(activeBonuses, "โคมอุ่นน้ำ 8วิ") end
		local bonusText = (#activeBonuses > 0) and table.concat(activeBonuses, " · ") or "ยังไม่มีอุปกรณ์เสริม"

		if FarmSummaryBar then
			local tLbl = FarmSummaryBar:FindFirstChild("TitleLbl")
			local sLbl = FarmSummaryBar:FindFirstChild("SubLbl")
			if tLbl then tLbl.Text = string.format("สถานะฟาร์มส่วนตัว: ระดับ %d (%d / 10 โหลเลี้ยง)", u.TankLevel or 1, slotsCount) end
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
					RightTag = owned and "ติดตั้งแล้ว" or "พร้อมซื้อ",
					AccentColor = owned and Color3.fromRGB(72, 214, 138) or GOLD_ACCENT,
					ItemKey = upgKey,
					Title = cfg.Name,
					SubTitle = cfg.Description,
					PriceText = owned and "ติดตั้งเรียบร้อย" or string.format("%d เหรียญ", cfg.Price),
					BuyBtnText = owned and "ติดตั้งแล้ว" or "ติดตั้งเลย",
					BuyBtnColor = owned and Color3.fromRGB(48, 152, 92) or Color3.fromRGB(58, 126, 232),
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
						StatsText = "แสดงผลทันทีในฟาร์มส่วนตัวของคุณ",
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
				BadgeText = "ธีมฟาร์ม",
				RightTag = active and "กำลังใช้งาน" or "",
				AccentColor = active and GOLD_ACCENT or Color3.fromRGB(172, 112, 255),
				ItemKey = "Theme_" .. thKey,
				Title = th.Name,
				SubTitle = "เปลี่ยนสีพื้นไม้และขอบทองฟาร์มส่วนตัว",
				PriceText = (th.Price == 0) and "ฟรี" or string.format("%d เหรียญ", th.Price),
				BuyBtnText = active and "ใช้อยู่" or ((th.Price == 0) and "เปลี่ยนฟรี" or "เปลี่ยนธีม"),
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
					CategoryText = "ธีมฟาร์มส่วนตัว",
					StockText = active and "กำลังใช้งาน" or "พร้อมเปลี่ยน",
					Title = "ธีมฟาร์ม: " .. th.Name,
					Description = "ตกแต่งสีพื้นและขอบรั้วของฟาร์มปลากัดส่วนตัวของคุณให้โดดเด่นไม่ซ้ำใคร",
					StatsText = "เห็นผลทันทีทั้งผู้เล่นและเพื่อนในเซิร์ฟเวอร์",
					PriceText = (th.Price == 0) and "ใช้งานฟรี" or string.format("ราคา %d เหรียญ", th.Price),
					BuyBtnText = (th.Price == 0) and "เปลี่ยนธีมฟรี" or string.format("เปลี่ยนธีม (%d เหรียญ)", th.Price),
				},
			})
		end

	elseif CurrentTab == "Minigames" then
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
				AddCorner(card, 13)
				AddStroke(card, accentCol, 1.3, 0.2)
				AddGradient(card, Color3.fromRGB(26, 38, 64), Color3.fromRGB(15, 22, 38), 90)

				local badge = CreateLabel(card, UDim2.fromOffset(88, 18), UDim2.fromOffset(8, 8), tg.Badge or "มินิเกม", 9, Color3.fromRGB(14, 18, 26), true, Enum.TextXAlignment.Center)
				badge.BackgroundTransparency = 0
				badge.BackgroundColor3 = accentCol
				AddCorner(badge, 6)

				CreateLabel(card, UDim2.fromOffset(146, 18), UDim2.new(1, -154, 0, 8), tg.SkillMatch or "", 9, Color3.fromRGB(165, 225, 255), true, Enum.TextXAlignment.Right)

				local vpBox = Instance.new("Frame")
				vpBox.Position = UDim2.fromOffset(8, 30)
				vpBox.Size = UDim2.new(1, -16, 0, 84)
				vpBox.BackgroundColor3 = Color3.fromRGB(11, 19, 36)
				vpBox.BorderSizePixel = 0
				vpBox.Parent = card
				AddCorner(vpBox, 10)
				AddStroke(vpBox, Color3.fromRGB(54, 78, 118), 1, 0.35)

				local vp = Instance.new("ViewportFrame")
				vp.Size = UDim2.fromScale(1, 1)
				vp.BackgroundTransparency = 1
				vp.Active = false
				vp.Parent = vpBox
				PopulateItemViewport(vp, tg.IconItem or "TrainingMirror", true)

				CreateLabel(card, UDim2.new(1, -16, 0, 20), UDim2.fromOffset(8, 118), tg.Title or mKey, 12, TEXT_PRIMARY, true)
				CreateLabel(card, UDim2.new(1, -16, 0, 16), UDim2.fromOffset(8, 138), tg.Description or "", 10, TEXT_MUTED, false)
				CreateLabel(card, UDim2.new(1, -16, 0, 18), UDim2.fromOffset(8, 158), tg.RewardSummary or "", 10, GOLD_ACCENT, true)

				local playBtn = CreateButton(card, UDim2.new(1, -16, 0, 36), UDim2.fromOffset(8, 188), (mKey == "LuckyWheel") and "เปิดวงล้อนำโชค!" or "เล่นเลย!", accentCol, (mKey == "LuckyWheel") and Color3.fromRGB(18, 20, 28) or Color3.fromRGB(255, 255, 255), 12, 9)
				playBtn.MouseButton1Click:Connect(function()
					if mKey == "LuckyWheel" then
						BettaUI.OpenLuckyWheel()
					else
						BettaUI.OpenTrainingMinigame(mKey)
					end
				end)
			end
		end

	elseif CurrentTab == "QuestsTrade" then
		local lbCard = Instance.new("Frame")
		local rowCount = math.max(1, math.min(5, #LeaderboardEntries))
		lbCard.Size = UDim2.new(1, -8, 0, 44 + rowCount * 24)
		lbCard.BackgroundColor3 = Color3.fromRGB(18, 28, 50)
		lbCard.BorderSizePixel = 0
		lbCard.Parent = ModalScroll
		AddCorner(lbCard, 12)
		AddStroke(lbCard, GOLD_ACCENT, 1.4, 0.18)

		CreateLabel(lbCard, UDim2.new(1, -24, 0, 22), UDim2.fromOffset(14, 8), "ทำเนียบเจ้าสังเวียน · อันดับผู้เล่นในเซิร์ฟเวอร์", 13, GOLD_ACCENT, true)
		if #LeaderboardEntries == 0 then
			CreateLabel(lbCard, UDim2.new(1, -24, 0, 20), UDim2.fromOffset(14, 34), "กำลังซิงก์อันดับผู้เล่นในเซิร์ฟเวอร์...", 11, TEXT_MUTED, false)
		else
			for idx = 1, rowCount do
				local ent = LeaderboardEntries[idx]
				local rankCol = (idx == 1) and GOLD_ACCENT or ((idx == 2) and Color3.fromRGB(210, 224, 242) or ((idx == 3) and Color3.fromRGB(235, 152, 86) or TEXT_PRIMARY))
				local lineTxt = string.format("#%d  %s  ·  %s  (%d RP | ชนะ %d | สตรีค %d)", idx, tostring(ent.DisplayName or "ผู้เล่น"), BettaConfig.GetRankTitle(ent.RankPoints), ent.RankPoints or 1000, ent.Wins or 0, ent.Streak or 0)
				CreateLabel(lbCard, UDim2.new(1, -28, 0, 20), UDim2.fromOffset(14, 32 + (idx - 1) * 24), lineTxt, 11, rankCol, idx <= 3)
			end
		end
		local qStates = CurrentProfile.Quests or {}
		for _, qKey in ipairs(BettaConfig.QuestOrder) do
			local qCfg = BettaConfig.Quests[qKey]
			local qSt = qStates[qKey] or { Progress = 0 }
			local prog = math.min(qCfg.Target, qSt.Progress or 0)
			local done = (prog >= qCfg.Target)

			local card = Instance.new("Frame")
			card.Size = UDim2.new(1, -8, 0, 72)
			card.BackgroundColor3 = GLASS_CARD
			card.BorderSizePixel = 0
			card.Parent = ModalScroll
			AddCorner(card, 11)
			AddStroke(card, done and GOLD_ACCENT or BORDER_SOFT, 1.2, 0.25)

			CreateLabel(card, UDim2.new(1, -180, 0, 20), UDim2.fromOffset(14, 10), string.format("%s (%d / %d) · ทำซ้ำได้", qCfg.Title, prog, qCfg.Target), 13, TEXT_PRIMARY, true)
			CreateLabel(card, UDim2.new(1, -180, 0, 16), UDim2.fromOffset(14, 32), string.format("รางวัล: +%d เหรียญ · +%d แต้ม", qCfg.RewardCoins, qCfg.RewardPoints), 11, GOLD_ACCENT, false)
			local _, pFill = CreateBar(card, UDim2.new(1, -185, 0, 10), UDim2.fromOffset(14, 52), done and Color3.fromRGB(64, 218, 138) or Color3.fromRGB(64, 148, 245))
			pFill.Size = UDim2.fromScale(math.clamp(prog / math.max(1, qCfg.Target), 0, 1), 1)

			local btn = CreateButton(card, UDim2.fromOffset(132, 36), UDim2.new(1, -146, 0.5, -18), done and "รับรางวัล (+ทำซ้ำ)" or "ยังไม่ครบ", done and Color3.fromRGB(46, 178, 108) or GLASS_SOFT, nil, 12)
			btn.MouseButton1Click:Connect(function()
				if done and Callbacks.OnClaimQuest then Callbacks.OnClaimQuest(qKey) end
			end)
		end

		local giftBox = Instance.new("Frame")
		giftBox.Size = UDim2.new(1, -8, 0, 62)
		giftBox.BackgroundColor3 = Color3.fromRGB(22, 36, 58)
		giftBox.BorderSizePixel = 0
		giftBox.Parent = ModalScroll
		AddCorner(giftBox, 11)
		AddStroke(giftBox, Color3.fromRGB(82, 168, 245), 1.2, 0.2)

		local targetBettaId = GiftSelectedBettaId or CurrentProfile.EquippedBettaId
		local targetBetta = targetBettaId and CurrentProfile.Bettas[targetBettaId]
		CreateLabel(giftBox, UDim2.new(1, -24, 0, 22), UDim2.fromOffset(14, 10), "ส่งของขวัญ / เทรดปลากัดให้ผู้เล่นในเซิร์ฟเวอร์", 13, Color3.fromRGB(152, 222, 255), true)
		CreateLabel(giftBox, UDim2.new(1, -24, 0, 18), UDim2.fromOffset(14, 34), "ปลาที่จะส่ง (อิงตามตัวหลักที่เลือกไว้): " .. (targetBetta and targetBetta.Name or "-"), 11, TEXT_MUTED, false)

		local others = 0
		for _, plr in ipairs(Players:GetPlayers()) do
			if plr ~= LocalPlayer then
				others += 1
				local row = Instance.new("Frame")
				row.Size = UDim2.new(1, -8, 0, 50)
				row.BackgroundColor3 = GLASS_CARD
				row.BorderSizePixel = 0
				row.Parent = ModalScroll
				AddCorner(row, 10)
				CreateLabel(row, UDim2.new(1, -160, 0, 20), UDim2.fromOffset(14, 15), plr.DisplayName .. " (@" .. plr.Name .. ")", 12, TEXT_PRIMARY, true)
				local sendBtn = CreateButton(row, UDim2.fromOffset(132, 32), UDim2.new(1, -146, 0.5, -16), "ส่งปลาตัวหลักให้", Color3.fromRGB(58, 132, 232), nil, 11)
				sendBtn.MouseButton1Click:Connect(function()
					if targetBetta and Callbacks.OnGiftBetta then
						Callbacks.OnGiftBetta(plr.UserId, targetBetta.Id)
					end
				end)
			end
		end
		if others == 0 then
			local emptyRow = Instance.new("Frame")
			emptyRow.Size = UDim2.new(1, -8, 0, 44)
			emptyRow.BackgroundColor3 = GLASS_CARD
			emptyRow.BorderSizePixel = 0
			emptyRow.Parent = ModalScroll
			AddCorner(emptyRow, 10)
			CreateLabel(emptyRow, UDim2.new(1, -24, 1, 0), UDim2.fromOffset(14, 0), "ยังไม่มีผู้เล่นอื่นในเซิร์ฟเวอร์ขณะนี้ (ลองเปิด Test 2 Players ใน Studio)", 11, TEXT_MUTED, false)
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

function BettaUI.CloseTopMenu(): boolean
	if IsDetailOpen then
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
	end
	return false
end

local function BuildMainHUD()
	-- 1. Top-Center Hero Betta Stat Card
	HeroCard = Instance.new("Frame")
	HeroCard.Name = "HeroBettaCard"
	HeroCard.AnchorPoint = Vector2.new(0.5, 0)
	HeroCard.Position = UDim2.new(0.5, 0, 0, 8)
	HeroCard.Size = UDim2.fromOffset(572, 98)
	HeroCard.BackgroundColor3 = GLASS_BG
	HeroCard.BackgroundTransparency = 0.10
	HeroCard.BorderSizePixel = 0
	HeroCard.Active = true
	HeroCard.ClipsDescendants = true
	HeroCard.Parent = ScreenGui
	AttachResponsiveScale(HeroCard)
	AddCorner(HeroCard, 14)
	HeroRefs.CardStroke = AddStroke(HeroCard, BORDER_SOFT, 1.4, 0.2)
	AddGradient(HeroCard, Color3.fromRGB(22, 32, 54), Color3.fromRGB(10, 15, 26), 90)

	HeroRefs.TopAccent = Instance.new("Frame")
	HeroRefs.TopAccent.Size = UDim2.new(1, 0, 0, 3)
	HeroRefs.TopAccent.BackgroundColor3 = GOLD_ACCENT
	HeroRefs.TopAccent.BorderSizePixel = 0
	HeroRefs.TopAccent.Parent = HeroCard

	HeroViewport = Instance.new("ViewportFrame")
	HeroViewport.Size = UDim2.fromOffset(76, 76)
	HeroViewport.Position = UDim2.fromOffset(10, 12)
	HeroViewport.BackgroundColor3 = Color3.fromRGB(8, 14, 28)
	HeroViewport.BorderSizePixel = 0
	HeroViewport.Parent = HeroCard
	AddCorner(HeroViewport, 11)
	AddStroke(HeroViewport, Color3.fromRGB(78, 134, 210), 1.1, 0.3)

	HeroRefs.LevelBadge = CreateLabel(HeroViewport, UDim2.fromOffset(42, 16), UDim2.new(1, -44, 1, -18), "Lv.1", 10, Color3.fromRGB(14, 18, 26), true, Enum.TextXAlignment.Center)
	HeroRefs.LevelBadge.BackgroundTransparency = 0
	HeroRefs.LevelBadge.BackgroundColor3 = GOLD_ACCENT
	AddCorner(HeroRefs.LevelBadge, 5)

	HeroRefs.Rarity = CreateLabel(HeroCard, UDim2.fromOffset(78, 17), UDim2.fromOffset(96, 10), "COMMON", 9, Color3.fromRGB(14, 18, 26), true, Enum.TextXAlignment.Center)
	HeroRefs.Rarity.BackgroundTransparency = 0
	HeroRefs.Rarity.BackgroundColor3 = Color3.fromRGB(175, 185, 200)
	AddCorner(HeroRefs.Rarity, 6)

	HeroRefs.Location = CreateLabel(HeroCard, UDim2.fromOffset(88, 17), UDim2.fromOffset(178, 10), "ในฟาร์ม", 9, Color3.fromRGB(12, 18, 26), true, Enum.TextXAlignment.Center)
	HeroRefs.Location.BackgroundTransparency = 0
	HeroRefs.Location.BackgroundColor3 = Color3.fromRGB(64, 196, 132)
	AddCorner(HeroRefs.Location, 6)

	HeroRefs.Name = CreateLabel(HeroCard, UDim2.fromOffset(142, 18), UDim2.fromOffset(272, 9), "กำลังโหลด...", 13, TEXT_PRIMARY, true)
	HeroRefs.PassiveLine = CreateLabel(HeroCard, UDim2.fromOffset(318, 15), UDim2.fromOffset(96, 30), "-", 10, TEXT_MUTED, false)

	HeroRefs.StatChips = {}
	local statDefs = {
		{ Key = "HP", X = 96, W = 58, Col = Color3.fromRGB(48, 128, 92) },
		{ Key = "ATK", X = 158, W = 58, Col = Color3.fromRGB(168, 56, 62) },
		{ Key = "DEF", X = 220, W = 56, Col = Color3.fromRGB(54, 108, 178) },
		{ Key = "SPD", X = 280, W = 56, Col = Color3.fromRGB(46, 146, 168) },
		{ Key = "CRIT", X = 340, W = 70, Col = Color3.fromRGB(146, 84, 186) },
	}
	for _, sd in ipairs(statDefs) do
		local chip = CreateLabel(HeroCard, UDim2.fromOffset(sd.W, 18), UDim2.fromOffset(sd.X, 49), sd.Key .. " -", 10, Color3.fromRGB(245, 250, 255), true, Enum.TextXAlignment.Center)
		chip.BackgroundTransparency = 0.2
		chip.BackgroundColor3 = sd.Col
		AddCorner(chip, 5)
		HeroRefs.StatChips[sd.Key] = chip
	end

	local _, expFill, expText = CreateBar(HeroCard, UDim2.fromOffset(314, 16), UDim2.fromOffset(96, 72), Color3.fromRGB(72, 142, 245), "EXP 0 / 50")
	HeroRefs.ExpFill = expFill
	HeroRefs.ExpText = expText

	local _, hFill, hText = CreateBar(HeroCard, UDim2.fromOffset(142, 19), UDim2.fromOffset(420, 12), Color3.fromRGB(54, 198, 114), "อิ่ม 100%")
	local _, mFill, mText = CreateBar(HeroCard, UDim2.fromOffset(142, 19), UDim2.fromOffset(420, 39), Color3.fromRGB(238, 152, 54), "คึก 100%")
	local _, cFill, cText = CreateBar(HeroCard, UDim2.fromOffset(142, 19), UDim2.fromOffset(420, 66), Color3.fromRGB(58, 178, 238), "น้ำใส 95%")
	HeroRefs.HungerFill = hFill
	HeroRefs.HungerText = hText
	HeroRefs.MoodFill = mFill
	HeroRefs.MoodText = mText
	HeroRefs.CleanFill = cFill
	HeroRefs.CleanText = cText

	-- 2. Right Control Panel (Positioned below PlayerList at Y=112, Collapsible)
	RightPanel = Instance.new("Frame")
	RightPanel.Name = "RightControlPanel"
	RightPanel.AnchorPoint = Vector2.new(1, 0)
	RightPanel.Position = UDim2.new(1, -14, 0, 112)
	RightPanel.Size = UDim2.fromOffset(252, 368)
	RightPanel.BackgroundColor3 = GLASS_BG
	RightPanel.BackgroundTransparency = 0.10
	RightPanel.BorderSizePixel = 0
	RightPanel.Active = true
	RightPanel.ClipsDescendants = true
	RightPanel.Parent = ScreenGui
	AttachResponsiveScale(RightPanel)
	AddCorner(RightPanel, 14)
	AddStroke(RightPanel, BORDER_SOFT, 1.3, 0.2)
	AddGradient(RightPanel, Color3.fromRGB(20, 30, 50), Color3.fromRGB(10, 15, 26), 90)

	CurrencyLabels.Coins = CreateLabel(RightPanel, UDim2.fromOffset(132, 18), UDim2.fromOffset(12, 8), "เหรียญ: 0", 13, GOLD_ACCENT, true)
	CurrencyLabels.Points = CreateLabel(RightPanel, UDim2.fromOffset(132, 16), UDim2.fromOffset(12, 26), "แต้ม: 0", 12, Color3.fromRGB(130, 215, 255), true)
	CurrencyLabels.Rank = CreateLabel(RightPanel, UDim2.fromOffset(228, 15), UDim2.fromOffset(12, 44), "มือใหม่ · 1000 RP", 10, Color3.fromRGB(185, 238, 195), true)

	local boostBtn = CreateButton(RightPanel, UDim2.fromOffset(52, 26), UDim2.fromOffset(146, 10), "+10k", Color3.fromRGB(40, 156, 112), nil, 11, 8)
	boostBtn.MouseButton1Click:Connect(function()
		if Callbacks.OnGrantTest then Callbacks.OnGrantTest() end
	end)

	local collapseBtn = CreateButton(RightPanel, UDim2.fromOffset(38, 26), UDim2.fromOffset(202, 10), "ย่อ", GLASS_SOFT, TEXT_PRIMARY, 10, 8)
	AddStroke(collapseBtn, BORDER_SOFT, 1, 0.3)

	RightBodyHolder = Instance.new("Frame")
	RightBodyHolder.Position = UDim2.fromOffset(0, 66)
	RightBodyHolder.Size = UDim2.new(1, 0, 0, 302)
	RightBodyHolder.BackgroundTransparency = 1
	RightBodyHolder.Parent = RightPanel

	collapseBtn.MouseButton1Click:Connect(function()
		IsRightPanelCollapsed = not IsRightPanelCollapsed
		collapseBtn.Text = IsRightPanelCollapsed and "ขยาย" or "ย่อ"
		RightBodyHolder.Visible = not IsRightPanelCollapsed
		RightPanel.Size = IsRightPanelCollapsed and UDim2.fromOffset(252, 66) or UDim2.fromOffset(252, 368)
	end)

	CreateLabel(RightBodyHolder, UDim2.fromOffset(228, 15), UDim2.fromOffset(12, 2), "กติกาสนาม (ยก · เวลา · ธีมเวที)", 10, TEXT_MUTED, true)
	for i, rVal in ipairs(BettaConfig.Constants.RoundChoices or { 1, 3, 5 }) do
		local chip = CreateButton(RightBodyHolder, UDim2.fromOffset(72, 24), UDim2.fromOffset(12 + (i - 1) * 78, 20), string.format("%d ยก", rVal), GLASS_SOFT, TEXT_PRIMARY, 11, 7)
		RoundChips[rVal] = chip
		chip.MouseButton1Click:Connect(function()
			if Callbacks.OnMatchConfigChanged then Callbacks.OnMatchConfigChanged(rVal, nil, nil) end
		end)
	end

	for i, tVal in ipairs(BettaConfig.Constants.RoundTimeChoices or { 15, 30, 45, 60 }) do
		local chip = CreateButton(RightBodyHolder, UDim2.fromOffset(53, 24), UDim2.fromOffset(12 + (i - 1) * 58, 48), string.format("%dวิ", tVal), GLASS_SOFT, TEXT_PRIMARY, 11, 7)
		TimeChips[tVal] = chip
		chip.MouseButton1Click:Connect(function()
			if Callbacks.OnMatchConfigChanged then Callbacks.OnMatchConfigChanged(nil, tVal, nil) end
		end)
	end

	for i, thKey in ipairs(BettaConfig.ArenaThemeOrder or { "Standard", "Canal", "Neon", "Champion" }) do
		local th = BettaConfig.ArenaThemes[thKey]
		local chip = CreateButton(RightBodyHolder, UDim2.fromOffset(111, 22), UDim2.fromOffset(12 + ((i - 1) % 2) * 117, 76 + math.floor((i - 1) / 2) * 26), th and th.Name or thKey, GLASS_SOFT, TEXT_MUTED, 10, 6)
		ThemeChips[thKey] = chip
		chip.MouseButton1Click:Connect(function()
			if Callbacks.OnMatchConfigChanged then Callbacks.OnMatchConfigChanged(nil, nil, thKey) end
		end)
	end

	CreateLabel(RightBodyHolder, UDim2.fromOffset(228, 15), UDim2.fromOffset(12, 130), "วาร์ปหมู่บ้าน", 10, TEXT_MUTED, true)
	local warps = {
		{ Key = "Stadium", Label = "สนามประลอง", Col = Color3.fromRGB(196, 62, 72) },
		{ Key = "Farm", Label = "ฟาร์มส่วนตัว", Col = Color3.fromRGB(122, 76, 212) },
		{ Key = "Market", Label = "ตลาดร้านค้า", Col = Color3.fromRGB(58, 126, 224) },
		{ Key = "Houses", Label = "บ้านพักฟื้นฟู", Col = Color3.fromRGB(48, 152, 92) },
	}
	for idx, w in ipairs(warps) do
		local colIdx = (idx - 1) % 2
		local rowIdx = math.floor((idx - 1) / 2)
		local btn = CreateButton(RightBodyHolder, UDim2.fromOffset(111, 32), UDim2.fromOffset(12 + colIdx * 117, 148 + rowIdx * 37), w.Label, w.Col, nil, 11, 8)
		btn.MouseButton1Click:Connect(function()
			if Callbacks.OnTeleport then Callbacks.OnTeleport(w.Key) end
		end)
	end

	local mgWarpBtn = CreateButton(RightBodyHolder, UDim2.fromOffset(228, 28), UDim2.fromOffset(12, 223), "วาร์ปไปซุ้มวงล้อ & ลานมินิเกม", Color3.fromRGB(168, 92, 32), nil, 10, 8)
	mgWarpBtn.MouseButton1Click:Connect(function()
		if Callbacks.OnTeleport then Callbacks.OnTeleport("Minigames") end
	end)

	local camQuick = CreateButton(RightBodyHolder, UDim2.fromOffset(122, 32), UDim2.fromOffset(12, 258), "มุมกล้องเวที [C]", GLASS_SOFT, TEXT_PRIMARY, 10, 8)
	AddStroke(camQuick, BORDER_SOFT, 1, 0.35)
	DockRefs.QuickCamBtn = camQuick
	camQuick.MouseButton1Click:Connect(function()
		if Callbacks.OnToggleCamera then Callbacks.OnToggleCamera() end
	end)

	local jarQuick = CreateButton(RightBodyHolder, UDim2.fromOffset(100, 32), UDim2.fromOffset(140, 258), "ถือโหลพกพา", Color3.fromRGB(46, 86, 138), TEXT_PRIMARY, 10, 8)
	AddStroke(jarQuick, BORDER_SOFT, 1, 0.35)
	jarQuick.MouseButton1Click:Connect(function()
		if Callbacks.OnEquipJar then Callbacks.OnEquipJar() end
	end)

	-- 3. Compact 3-Capsule Grouped Bottom Dock (698px total width — zero overflow)
	BottomDock = Instance.new("Frame")
	BottomDock.Name = "BottomActionCapsules"
	BottomDock.AnchorPoint = Vector2.new(0.5, 1)
	BottomDock.Position = UDim2.new(0.5, 0, 1, -8)
	BottomDock.Size = UDim2.fromOffset(698, 76)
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
		cap.Size = UDim2.fromOffset(width, 74)
		cap.BackgroundColor3 = GLASS_BG
		cap.BackgroundTransparency = 0.08
		cap.BorderSizePixel = 0
		cap.Active = true
		cap.Parent = BottomDock
		AddCorner(cap, 14)
		AddStroke(cap, borderCol, 1.3, 0.25)
		AddGradient(cap, Color3.fromRGB(22, 32, 54), Color3.fromRGB(9, 14, 24), 90)

		CreateLabel(cap, UDim2.new(1, -12, 0, 14), UDim2.fromOffset(8, 3), headerText, 9, TEXT_MUTED, true, Enum.TextXAlignment.Center)

		local row = Instance.new("Frame")
		row.Position = UDim2.fromOffset(6, 19)
		row.Size = UDim2.new(1, -12, 0, 50)
		row.BackgroundTransparency = 1
		row.Parent = cap
		local rl = Instance.new("UIListLayout")
		rl.FillDirection = Enum.FillDirection.Horizontal
		rl.HorizontalAlignment = Enum.HorizontalAlignment.Center
		rl.VerticalAlignment = Enum.VerticalAlignment.Center
		rl.Padding = UDim.new(0, 5)
		rl.Parent = row
		return row
	end

	local function addMiniCard(rowParent: Instance, width: number, bgCol: Color3, barCol: Color3, hotkey: string?, titleText: string, subText: string, onClick)
		local h, s, v = bgCol:ToHSV()
		local hoverCol = Color3.fromHSV(h, math.max(0, s * 0.9), math.min(1, v * 1.18))

		local btn = Instance.new("TextButton")
		btn.Size = UDim2.fromOffset(width, 48)
		btn.BackgroundColor3 = bgCol
		btn.AutoButtonColor = false
		btn.Text = ""
		btn.BorderSizePixel = 0
		btn.ClipsDescendants = true
		btn.Parent = rowParent
		AddCorner(btn, 10)
		AddStroke(btn, Color3.fromRGB(255, 255, 255), 1, 0.84)
		BindHoverTween(btn, bgCol, hoverCol)

		local topBar = Instance.new("Frame")
		topBar.Size = UDim2.new(1, 0, 0, 3)
		topBar.BackgroundColor3 = barCol
		topBar.BorderSizePixel = 0
		topBar.Parent = btn

		if hotkey and hotkey ~= "" then
			local hk = CreateLabel(btn, UDim2.fromOffset(17, 13), UDim2.new(1, -19, 0, 5), hotkey, 8, Color3.fromRGB(235, 245, 255), true, Enum.TextXAlignment.Center)
			hk.BackgroundTransparency = 0.25
			hk.BackgroundColor3 = Color3.fromRGB(12, 18, 30)
			AddCorner(hk, 4)
		end

		local titleLbl = CreateLabel(btn, UDim2.new(1, -10, 0, 18), UDim2.fromOffset(6, 7), titleText, 11, Color3.fromRGB(255, 255, 255), true)
		local subLbl = CreateLabel(btn, UDim2.new(1, -10, 0, 14), UDim2.fromOffset(6, 28), subText, 9, Color3.fromRGB(210, 226, 248), false)

		btn.MouseButton1Click:Connect(onClick)
		return { Btn = btn, Bar = topBar, Title = titleLbl, Sub = subLbl }
	end

	-- Capsule 1: Care & Jar (210px)
	local cap1 = createCapsule(210, "ดูแลปลา", Color3.fromRGB(72, 198, 168))
	DockRefs.FeedCard = addMiniCard(cap1, 62, Color3.fromRGB(28, 92, 62), Color3.fromRGB(72, 224, 138), "F", "อาหาร", "มี 50", function()
		if Callbacks.OnFeed then Callbacks.OnFeed("Pellet") end
	end)
	DockRefs.CleanCard = addMiniCard(cap1, 62, Color3.fromRGB(26, 86, 126), Color3.fromRGB(78, 205, 255), nil, "เปลี่ยนน้ำ", "ใส 95%", function()
		if Callbacks.OnCleanTank then Callbacks.OnCleanTank() end
	end)
	DockRefs.JarCard = addMiniCard(cap1, 64, Color3.fromRGB(28, 92, 148), Color3.fromRGB(78, 198, 255), "J", "ตักใส่โหล", "จากฟาร์ม", function()
		if Callbacks.OnScoopOrReturn then Callbacks.OnScoopOrReturn() end
	end)

	-- Capsule 2: Main Menu & Minigame Hub (278px)
	local cap2 = createCapsule(278, "เมนู & มินิเกม", Color3.fromRGB(248, 198, 72))
	DockRefs.FarmCard = addMiniCard(cap2, 62, Color3.fromRGB(36, 74, 152), Color3.fromRGB(108, 168, 255), nil, "คลังปลา", "5/20 ตัว", function()
		SetModalVisible(true, "Inventory")
	end)
	addMiniCard(cap2, 60, Color3.fromRGB(168, 104, 24), GOLD_ACCENT, nil, "ร้านค้า", "แอพช้อป", function()
		ShopFilter = "All"
		SetModalVisible(true, "ShopGacha")
	end)
	addMiniCard(cap2, 64, Color3.fromRGB(32, 118, 108), Color3.fromRGB(64, 232, 196), nil, "มินิเกม", "6 เกม", function()
		SetModalVisible(true, "Minigames")
	end)
	DockRefs.BreedCard = addMiniCard(cap2, 64, Color3.fromRGB(104, 42, 92), Color3.fromRGB(242, 138, 178), nil, "ผสมพันธุ์", "พร้อม", function()
		SetModalVisible(true, "Breeding")
	end)

	-- Capsule 3: Combat Arena (190px)
	local cap3 = createCapsule(190, "สนามประลอง", Color3.fromRGB(235, 92, 102))
	DockRefs.BotCard = addMiniCard(cap3, 60, Color3.fromRGB(78, 46, 148), Color3.fromRGB(172, 118, 255), "B", "ดวล AI", "3ยก 30วิ", function()
		if Callbacks.OnRequestDuel then Callbacks.OnRequestDuel("Bot") end
	end)
	DockRefs.PvPCard = addMiniCard(cap3, 58, Color3.fromRGB(152, 72, 28), Color3.fromRGB(255, 172, 68), "M", "PvP", "หาคู่", function()
		if Callbacks.OnRequestDuel then Callbacks.OnRequestDuel("PvP") end
	end)
	addMiniCard(cap3, 48, Color3.fromRGB(112, 42, 108), Color3.fromRGB(235, 112, 208), nil, "ชม AI", "เวที", function()
		if Callbacks.OnStartExhibition then Callbacks.OnStartExhibition() end
	end)

	RefreshMatchConfigChips()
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
	header.Position = UDim2.new(0.5, 0, 0, 8)
	header.Size = UDim2.fromOffset(690, 88)
	header.BackgroundColor3 = GLASS_BG
	header.BackgroundTransparency = 0.10
	header.BorderSizePixel = 0
	header.Active = true
	header.Parent = BattleHUD
	AttachResponsiveScale(header)
	AddCorner(header, 14)
	AddStroke(header, GOLD_ACCENT, 1.4, 0.22)
	AddGradient(header, Color3.fromRGB(22, 32, 54), Color3.fromRGB(10, 15, 26), 90)

	BattleRefs.YouName = CreateLabel(header, UDim2.fromOffset(180, 20), UDim2.fromOffset(14, 8), "มุมแดง", 13, Color3.fromRGB(140, 240, 185), true)
	BattleRefs.YouPipsHolder = Instance.new("Frame")
	BattleRefs.YouPipsHolder.Size = UDim2.fromOffset(84, 16)
	BattleRefs.YouPipsHolder.Position = UDim2.fromOffset(196, 10)
	BattleRefs.YouPipsHolder.BackgroundTransparency = 1
	BattleRefs.YouPipsHolder.Parent = header
	local yPipLayout = Instance.new("UIListLayout")
	yPipLayout.FillDirection = Enum.FillDirection.Horizontal
	yPipLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
	yPipLayout.Padding = UDim.new(0, 5)
	yPipLayout.Parent = BattleRefs.YouPipsHolder

	local _, yHpFill, yHpText = CreateBar(header, UDim2.fromOffset(266, 20), UDim2.fromOffset(14, 34), Color3.fromRGB(224, 62, 74), "HP 100 / 100")
	local _, yEnFill, yEnText = CreateBar(header, UDim2.fromOffset(266, 14), UDim2.fromOffset(14, 60), Color3.fromRGB(58, 178, 245), "EN 25 / 100")
	BattleRefs.YouHpFill = yHpFill
	BattleRefs.YouHpText = yHpText
	BattleRefs.YouEnFill = yEnFill
	BattleRefs.YouEnText = yEnText

	local clockBox = Instance.new("Frame")
	clockBox.AnchorPoint = Vector2.new(0.5, 0)
	clockBox.Position = UDim2.new(0.5, 0, 0, 9)
	clockBox.Size = UDim2.fromOffset(114, 70)
	clockBox.BackgroundColor3 = GLASS_SOFT
	clockBox.BorderSizePixel = 0
	clockBox.Parent = header
	AddCorner(clockBox, 11)
	AddStroke(clockBox, GOLD_ACCENT, 1.3, 0.25)

	BattleRefs.RoundLabel = CreateLabel(clockBox, UDim2.fromScale(1, 0.40), UDim2.fromOffset(0, 4), "ยก 1 / 3", 12, GOLD_ACCENT, true, Enum.TextXAlignment.Center)
	BattleRefs.TimerLabel = CreateLabel(clockBox, UDim2.fromScale(1, 0.56), UDim2.fromScale(0, 0.40), "00:30", 20, TEXT_PRIMARY, true, Enum.TextXAlignment.Center)

	BattleRefs.EnemyName = CreateLabel(header, UDim2.fromOffset(180, 20), UDim2.new(1, -194, 0, 8), "มุมน้ำเงิน", 13, Color3.fromRGB(165, 205, 255), true, Enum.TextXAlignment.Right)
	BattleRefs.EnemyPipsHolder = Instance.new("Frame")
	BattleRefs.EnemyPipsHolder.Size = UDim2.fromOffset(84, 16)
	BattleRefs.EnemyPipsHolder.Position = UDim2.new(1, -280, 0, 10)
	BattleRefs.EnemyPipsHolder.BackgroundTransparency = 1
	BattleRefs.EnemyPipsHolder.Parent = header
	local ePipLayout = Instance.new("UIListLayout")
	ePipLayout.FillDirection = Enum.FillDirection.Horizontal
	ePipLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
	ePipLayout.Padding = UDim.new(0, 5)
	ePipLayout.Parent = BattleRefs.EnemyPipsHolder

	local _, eHpFill, eHpText = CreateBar(header, UDim2.fromOffset(266, 20), UDim2.new(1, -280, 0, 34), Color3.fromRGB(54, 134, 238), "HP 100 / 100")
	local _, eEnFill, eEnText = CreateBar(header, UDim2.fromOffset(266, 14), UDim2.new(1, -280, 0, 60), Color3.fromRGB(58, 178, 245), "EN 25 / 100")
	BattleRefs.EnemyHpFill = eHpFill
	BattleRefs.EnemyHpText = eHpText
	BattleRefs.EnemyEnFill = eEnFill
	BattleRefs.EnemyEnText = eEnText

	local skillBar = Instance.new("Frame")
	skillBar.AnchorPoint = Vector2.new(0.5, 1)
	skillBar.Position = UDim2.new(0.5, 0, 1, -10)
	skillBar.Size = UDim2.fromOffset(572, 60)
	skillBar.BackgroundColor3 = GLASS_BG
	skillBar.BackgroundTransparency = 0.10
	skillBar.BorderSizePixel = 0
	skillBar.Active = true
	skillBar.Parent = BattleHUD
	AttachResponsiveScale(skillBar)
	AddCorner(skillBar, 14)
	AddStroke(skillBar, BORDER_SOFT, 1.3, 0.2)

	local sLayout = Instance.new("UIListLayout")
	sLayout.FillDirection = Enum.FillDirection.Horizontal
	sLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	sLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	sLayout.Padding = UDim.new(0, 8)
	sLayout.Parent = skillBar

	for idx = 1, 2 do
		local btn = CreateButton(skillBar, UDim2.fromOffset(204, 42), UDim2.new(), "[Skill " .. idx .. "]", Color3.fromRGB(58, 126, 232), nil, 12, 10)
		SkillButtons[idx] = btn
		btn.MouseButton1Click:Connect(function()
			local sk = btn:GetAttribute("SkillKey")
			if sk and Callbacks.OnUseSkill then Callbacks.OnUseSkill(sk) end
		end)
	end

	BattleRefs.CamToggleBtn = CreateButton(skillBar, UDim2.fromOffset(128, 42), UDim2.new(), "มุมกล้องเวที [C]", GLASS_SOFT, TEXT_PRIMARY, 11, 10)
	AddStroke(BattleRefs.CamToggleBtn, BORDER_SOFT, 1, 0.3)
	BattleRefs.CamToggleBtn.MouseButton1Click:Connect(function()
		if Callbacks.OnToggleCamera then Callbacks.OnToggleCamera() end
	end)

	CenterBanner = Instance.new("Frame")
	CenterBanner.AnchorPoint = Vector2.new(0.5, 0)
	CenterBanner.Position = UDim2.new(0.5, 0, 0, 102)
	CenterBanner.Size = UDim2.fromOffset(480, 86)
	CenterBanner.BackgroundColor3 = GLASS_BG
	CenterBanner.BackgroundTransparency = 0.08
	CenterBanner.BorderSizePixel = 0
	CenterBanner.Active = true
	CenterBanner.Visible = false
	CenterBanner.Parent = ScreenGui
	AttachResponsiveScale(CenterBanner)
	AddCorner(CenterBanner, 14)
	AddStroke(CenterBanner, GOLD_ACCENT, 1.8, 0.1)

	BattleRefs.BannerTitle = CreateLabel(CenterBanner, UDim2.new(1, -20, 0, 30), UDim2.fromOffset(10, 8), "", 18, GOLD_ACCENT, true, Enum.TextXAlignment.Center)
	BattleRefs.BannerSub = CreateLabel(CenterBanner, UDim2.new(1, -20, 0, 20), UDim2.fromOffset(10, 40), "", 12, TEXT_PRIMARY, false, Enum.TextXAlignment.Center)
	local bannerBarBg, bannerBarFill = CreateBar(CenterBanner, UDim2.new(1, -36, 0, 10), UDim2.fromOffset(18, 66), GOLD_ACCENT)
	BattleRefs.BannerBarBg = bannerBarBg
	BattleRefs.BannerBarFill = bannerBarFill
	bannerBarBg.Visible = false
end

local function RenderWinPips(holder: Frame, wins: number, needed: number, activeColor: Color3)
	for _, ch in ipairs(holder:GetChildren()) do
		if ch:IsA("Frame") then
			ch:Destroy()
		end
	end
	for i = 1, math.max(1, needed) do
		local pip = Instance.new("Frame")
		pip.Size = UDim2.fromOffset(12, 12)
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
	ModalBackdrop.BackgroundTransparency = 0.42
	ModalBackdrop.Active = true
	ModalBackdrop.Visible = false
	ModalBackdrop.ZIndex = 20
	ModalBackdrop.Parent = ScreenGui
	AddModalBlocker(ModalBackdrop, function()
		SetModalVisible(false)
	end)

	ModalFrame = Instance.new("Frame")
	ModalFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	ModalFrame.Position = UDim2.fromScale(0.5, 0.5)
	ModalFrame.Size = UDim2.fromOffset(856, 544)
	ModalFrame.BackgroundColor3 = GLASS_BG
	ModalFrame.BackgroundTransparency = 0.04
	ModalFrame.BorderSizePixel = 0
	ModalFrame.Active = true
	ModalFrame.ZIndex = 2
	ModalFrame.Parent = ModalBackdrop
	AttachResponsiveScale(ModalFrame)
	AddCorner(ModalFrame, 16)
	AddStroke(ModalFrame, BORDER_SOFT, 1.5, 0.15)
	AddGradient(ModalFrame, Color3.fromRGB(20, 30, 52), Color3.fromRGB(10, 15, 26), 90)

	CreateLabel(ModalFrame, UDim2.fromOffset(338, 28), UDim2.fromOffset(18, 12), "ศูนย์จัดการฟาร์ม & แอพช้อปปิ้งปลากัด", 16, GOLD_ACCENT, true)

	ModalCoinsLbl = CreateLabel(ModalFrame, UDim2.fromOffset(172, 26), UDim2.fromOffset(368, 13), "เหรียญ: 0", 12, GOLD_ACCENT, true, Enum.TextXAlignment.Center)
	ModalCoinsLbl.BackgroundTransparency = 0.15
	ModalCoinsLbl.BackgroundColor3 = Color3.fromRGB(22, 34, 58)
	AddCorner(ModalCoinsLbl, 8)
	AddStroke(ModalCoinsLbl, GOLD_ACCENT, 1, 0.45)

	ModalPointsLbl = CreateLabel(ModalFrame, UDim2.fromOffset(158, 26), UDim2.fromOffset(548, 13), "แต้ม: 0", 12, Color3.fromRGB(130, 215, 255), true, Enum.TextXAlignment.Center)
	ModalPointsLbl.BackgroundTransparency = 0.15
	ModalPointsLbl.BackgroundColor3 = Color3.fromRGB(22, 34, 58)
	AddCorner(ModalPointsLbl, 8)
	AddStroke(ModalPointsLbl, Color3.fromRGB(92, 178, 255), 1, 0.45)

	local closeBtn = CreateButton(ModalFrame, UDim2.fromOffset(34, 30), UDim2.new(1, -46, 0, 12), "X", Color3.fromRGB(196, 56, 68), nil, 14, 8)
	closeBtn.MouseButton1Click:Connect(function()
		SetModalVisible(false)
	end)

	local tabs = {
		{ Key = "Inventory", Label = "คลังปลากัด" },
		{ Key = "Care", Label = "ดูแล & ฝึก" },
		{ Key = "Minigames", Label = "มินิเกม (6)" },
		{ Key = "Breeding", Label = "เพาะพันธุ์" },
		{ Key = "ShopGacha", Label = "ร้านค้า" },
		{ Key = "Farm", Label = "ฟาร์ม" },
		{ Key = "QuestsTrade", Label = "เควสต์ & อันดับ" },
	}
	for i, t in ipairs(tabs) do
		local tb = CreateButton(ModalFrame, UDim2.fromOffset(112, 32), UDim2.fromOffset(18 + (i - 1) * 118, 48), t.Label, GLASS_SOFT, TEXT_MUTED, 11, 9)
		TabButtons[t.Key] = tb
		tb.MouseButton1Click:Connect(function()
			CurrentTab = t.Key
			PendingSellBettaId = nil
			RebuildModalContent(false)
		end)
	end

	ShopFilterBar = Instance.new("Frame")
	ShopFilterBar.Size = UDim2.new(1, -36, 0, 30)
	ShopFilterBar.Position = UDim2.fromOffset(18, 88)
	ShopFilterBar.BackgroundTransparency = 1
	ShopFilterBar.Visible = false
	ShopFilterBar.Parent = ModalFrame

	local filters = {
		{ Key = "All", Label = "ทั้งหมด" },
		{ Key = "Fish", Label = "กาชา & ปลากัด (6)" },
		{ Key = "Food", Label = "อาหารปลา (6)" },
		{ Key = "Item", Label = "ไอเทม & สกิล (6)" },
	}
	for i, f in ipairs(filters) do
		local fb = CreateButton(ShopFilterBar, UDim2.fromOffset(198, 28), UDim2.fromOffset((i - 1) * 204, 1), f.Label, GLASS_SOFT, TEXT_PRIMARY, 11, 8)
		ShopFilterButtons[f.Key] = fb
		fb.MouseButton1Click:Connect(function()
			ShopFilter = f.Key
			RebuildModalContent(false)
		end)
	end

	FarmSummaryBar = Instance.new("Frame")
	FarmSummaryBar.Size = UDim2.new(1, -36, 0, 50)
	FarmSummaryBar.Position = UDim2.fromOffset(18, 88)
	FarmSummaryBar.BackgroundColor3 = Color3.fromRGB(20, 38, 62)
	FarmSummaryBar.BorderSizePixel = 0
	FarmSummaryBar.Visible = false
	FarmSummaryBar.Parent = ModalFrame
	AddCorner(FarmSummaryBar, 10)
	AddStroke(FarmSummaryBar, GOLD_ACCENT, 1.2, 0.25)
	local fTitle = CreateLabel(FarmSummaryBar, UDim2.new(1, -20, 0, 20), UDim2.fromOffset(12, 6), "สถานะฟาร์มส่วนตัว", 13, GOLD_ACCENT, true)
	fTitle.Name = "TitleLbl"
	local fSub = CreateLabel(FarmSummaryBar, UDim2.new(1, -20, 0, 16), UDim2.fromOffset(12, 27), "-", 11, Color3.fromRGB(165, 225, 255), false)
	fSub.Name = "SubLbl"

	ModalScroll = Instance.new("ScrollingFrame")
	ModalScroll.Size = UDim2.new(1, -36, 1, -100)
	ModalScroll.Position = UDim2.fromOffset(18, 88)
	ModalScroll.CanvasSize = UDim2.fromOffset(0, 0)
	ModalScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	ModalScroll.BackgroundTransparency = 1
	ModalScroll.BorderSizePixel = 0
	ModalScroll.ScrollBarThickness = 6
	ModalScroll.Parent = ModalFrame

	MinigameBackdrop = Instance.new("Frame")
	MinigameBackdrop.Position = UDim2.fromOffset(0, -64)
	MinigameBackdrop.Size = UDim2.new(1, 0, 1, 64)
	MinigameBackdrop.BackgroundColor3 = Color3.fromRGB(4, 8, 16)
	MinigameBackdrop.BackgroundTransparency = 0.35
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
	ToastFrame.Position = UDim2.new(0.5, 0, 0, 112)
	ToastFrame.Size = UDim2.fromOffset(520, 34)
	ToastFrame.BackgroundColor3 = GLASS_BG
	ToastFrame.BackgroundTransparency = 0.08
	ToastFrame.Visible = false
	ToastFrame.ZIndex = 40
	ToastFrame.Parent = ScreenGui
	AddCorner(ToastFrame, 10)
	AddStroke(ToastFrame, Color3.fromRGB(68, 212, 138), 1.4, 0.1)
	ToastLabel = CreateLabel(ToastFrame, UDim2.new(1, -16, 1, 0), UDim2.fromOffset(8, 0), "", 12, TEXT_PRIMARY, true, Enum.TextXAlignment.Center)
end

local function ShowBanner(titleText: string, subText: string, borderColor: Color3?, autoHideSeconds: number?, barPct: number?)
	if not CenterBanner then
		return
	end
	BattleRefs.BannerTitle.Text = titleText
	BattleRefs.BannerSub.Text = subText or ""
	BattleRefs.BannerTitle.TextColor3 = borderColor or GOLD_ACCENT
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
	local label = isArenaCam and "ออกมุมกล้อง [C]" or "มุมกล้องเวที [C]"
	local bg = isArenaCam and Color3.fromRGB(224, 148, 42) or GLASS_SOFT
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
		DockRefs.PvPCard.Title.Text = isQueued and "รอคู่..." or "PvP"
		DockRefs.PvPCard.Sub.Text = isQueued and "กดยกเลิก" or "หาคู่"
		DockRefs.PvPCard.Btn.BackgroundColor3 = isQueued and Color3.fromRGB(218, 152, 36) or Color3.fromRGB(152, 72, 28)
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
	ToastLabel.TextColor3 = isError and Color3.fromRGB(255, 165, 165) or Color3.fromRGB(215, 255, 232)
	local stroke = ToastFrame:FindFirstChildOfClass("UIStroke")
	if stroke then
		stroke.Color = isError and Color3.fromRGB(238, 72, 78) or Color3.fromRGB(68, 212, 138)
	end
	ToastFrame.Visible = true
	task.delay(3.4, function()
		if ToastToken == myToken and ToastFrame then
			ToastFrame.Visible = false
		end
	end)
end

function BettaUI.OnCountdown(data)
	SetModalVisible(false)
	CloseTrainingMinigame()
	CloseProductDetail()
	CloseLuckyWheel(true)
	local maxCount = math.max(1, data.MaxCount or 5)
	local count = data.Count or 5
	ShowBanner(
		string.format("ปล่อยปลาครบ 2 ทีมแล้ว! นับถอยหลัง  %d  วินาที", count),
		string.format("%s  VS  %s  (%d ยก · %dวิ)", data.RedName or "แดง", data.BlueName or "น้ำเงิน", data.TotalRounds or 1, data.RoundSeconds or 30),
		GOLD_ACCENT,
		nil,
		count / maxCount
	)
end

function BettaUI.OnMatchStart(data)
	InCombat = true
	SetModalVisible(false)
	CloseTrainingMinigame()
	CloseProductDetail()
	CloseLuckyWheel(true)
	if HeroCard then HeroCard.Visible = false end
	if BottomDock then BottomDock.Visible = false end
	if RightPanel then RightPanel.Visible = false end
	if CenterBanner then CenterBanner.Visible = false end
	if BattleHUD then BattleHUD.Visible = true end

	BattleRefs.YouName.Text = string.format("%s (Lv.%d)", data.You.Betta.Name, data.You.Betta.Level)
	BattleRefs.EnemyName.Text = string.format("%s (Lv.%d)", data.Enemy.Betta.Name, data.Enemy.Betta.Level)
	BattleRefs.RoundLabel.Text = string.format("ยก %d / %d", data.CurrentRound or 1, data.TotalRounds or 1)
	BattleRefs.TimerLabel.Text = FormatClock(data.RoundSeconds or 30)
	RenderWinPips(BattleRefs.YouPipsHolder, 0, data.WinsNeeded or 1, Color3.fromRGB(238, 78, 88))
	RenderWinPips(BattleRefs.EnemyPipsHolder, 0, data.WinsNeeded or 1, Color3.fromRGB(68, 148, 245))

	local isSpec = (data.IsSpectator == true)
	for i = 1, 2 do
		local btn = SkillButtons[i]
		local skKey = data.You.Betta.Skills and data.You.Betta.Skills[i]
		local skInfo = skKey and BettaConfig.Skills[skKey]
		if btn and skInfo and not isSpec then
			btn.Visible = true
			btn:SetAttribute("SkillKey", skKey)
			btn.Text = string.format("[%d] %s (%d EN)", i, skInfo.Name, skInfo.EnergyCost)
		elseif btn then
			btn.Visible = false
		end
	end
end

function BettaUI.OnStateUpdate(data)
	if not BattleHUD or not BattleHUD.Visible then
		return
	end
	local yHp = math.max(0, math.floor(data.YouHP or 0))
	local yMax = math.max(1, math.floor(data.YouMaxHP or 100))
	local eHp = math.max(0, math.floor(data.EnemyHP or 0))
	local eMax = math.max(1, math.floor(data.EnemyMaxHP or 100))

	BattleRefs.YouHpFill.Size = UDim2.fromScale(math.clamp(yHp / yMax, 0, 1), 1)
	BattleRefs.YouHpText.Text = string.format("HP %d / %d", yHp, yMax)
	BattleRefs.YouEnFill.Size = UDim2.fromScale(math.clamp((data.YouEN or 0) / 100, 0, 1), 1)
	BattleRefs.YouEnText.Text = string.format("EN %d / 100", math.floor(data.YouEN or 0))

	BattleRefs.EnemyHpFill.Size = UDim2.fromScale(math.clamp(eHp / eMax, 0, 1), 1)
	BattleRefs.EnemyHpText.Text = string.format("HP %d / %d", eHp, eMax)
	BattleRefs.EnemyEnFill.Size = UDim2.fromScale(math.clamp((data.EnemyEN or 0) / 100, 0, 1), 1)
	BattleRefs.EnemyEnText.Text = string.format("EN %d / 100", math.floor(data.EnemyEN or 0))

	BattleRefs.RoundLabel.Text = string.format("ยก %d / %d", data.CurrentRound or 1, data.TotalRounds or 1)
	BattleRefs.TimerLabel.Text = FormatClock(data.TimeLeft or 0)
	RenderWinPips(BattleRefs.YouPipsHolder, data.YouWins or 0, data.WinsNeeded or 1, Color3.fromRGB(238, 78, 88))
	RenderWinPips(BattleRefs.EnemyPipsHolder, data.EnemyWins or 0, data.WinsNeeded or 1, Color3.fromRGB(68, 148, 245))
end

function BettaUI.OnSkillUsed(data)
	if data and data.Skill then
		BettaUI.ShowToast(string.format("%s ใช้สกิล %s!", (data.Caster == "You") and "ปลาของคุณ" or tostring(data.Caster), data.Skill), false)
	end
end

function BettaUI.OnRoundEnd(data)
	if not data then
		return
	end
	local wt = (data.WinType == "KO") and "น็อกเอาต์" or "คะแนน HP"
	ShowBanner(
		string.format("จบยก %d: %s ชนะ (%s)", data.Round or 1, data.WinnerName or "ผู้ชนะ", wt),
		string.format("คะแนนรวม แดง %d - %d น้ำเงิน", data.RedWins or 0, data.BlueWins or 0),
		Color3.fromRGB(92, 224, 165),
		1.5
	)
end

function BettaUI.OnIntermission(data)
	if not data then
		return
	end
	BattleRefs.TimerLabel.Text = string.format("พัก %ds", data.SecondsLeft or 0)
	ShowBanner(
		string.format("พักระหว่างยก — เริ่มยก %d/%d ใน %d วิ", data.NextRound or 2, data.TotalRounds or 3, data.SecondsLeft or 1),
		"ฟื้นฟู +35% MaxHP และรีเซ็ตคูลดาวน์สกิล!",
		Color3.fromRGB(92, 188, 255),
		nil
	)
end

function BettaUI.OnMatchEnd(data)
	InCombat = false
	if data.IsSpectator then
		ShowBanner(
			string.format("แชมป์สังเวียน: %s", data.WinnerName or ""),
			data.Reason or "จบการแข่งขัน",
			GOLD_ACCENT,
			2.6
		)
	else
		local won = (data.Won == true)
		local sub = won
			and string.format("%s  |  +%d เหรียญ  +%d แต้ม  +%d EXP", data.Reason or "", data.RewardCoins or 0, data.RewardPoints or 0, data.RewardExp or 0)
			or string.format("%s  |  ได้รับ +%d EXP ปลอบใจ", data.Reason or "", data.RewardExp or 0)
		ShowBanner(
			won and string.format("ชัยชนะ! %s คว้าแชมป์!", data.WinnerName or "") or string.format("พ่ายแพ้ให้ %s", data.WinnerName or ""),
			sub,
			won and Color3.fromRGB(74, 224, 145) or Color3.fromRGB(238, 86, 94),
			2.8
		)
	end

	task.delay(2.6, function()
		if not InCombat then
			if BattleHUD then BattleHUD.Visible = false end
			if CenterBanner then CenterBanner.Visible = false end
			if HeroCard then HeroCard.Visible = true end
			if BottomDock then BottomDock.Visible = true end
			if RightPanel then RightPanel.Visible = true end
		end
	end)
end

return BettaUI
