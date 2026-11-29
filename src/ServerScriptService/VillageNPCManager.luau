-- ServerScriptService/VillageNPCManager (ModuleScript)
-- Spawns 12 lively, articulated Thai Betta Village NPCs (inspired by NPC Spawn, custom-built for Betta Village):
-- includes strolling villagers walking along the curved pathways with arm/leg swing animation,
-- cheering ringside spectators, and interactive NPCs (Village Mayor gift, Arena Elder tips, Pond Kid, Fairground Hostess).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local SharedFolder = ReplicatedStorage:WaitForChild("Shared")
local BettaModelBuilder = require(SharedFolder:WaitForChild("BettaModelBuilder"))

local VillageNPCManager = {}
local ActiveNPCs = {}
local HeartbeatConn = nil
local Callbacks = {}

local NPC_DEFS = {
	{
		Id = "MayorMan",
		Name = "ผู้ใหญ่บ้านมั่น",
		RoleTag = "ผู้ใหญ่บ้านใจดี",
		Pos = Vector3.new(-13, 0, 50),
		LookAt = Vector3.new(0, 0, 58),
		Shirt = Color3.fromRGB(238, 188, 68),
		Pants = Color3.fromRGB(68, 48, 34),
		Skin = Color3.fromRGB(240, 198, 162),
		Hat = "FarmerHat",
		Speech = "สวัสดีหลานๆ! มารับขวัญถุงจากผู้ใหญ่บ้านได้เลยนะ!",
		PromptAction = "รับขวัญถุงหมู่บ้าน (+350 เหรียญ)",
		OnInteractType = "MayorGift",
		WaveArm = true,
	},
	{
		Id = "ElderThong",
		Name = "ปู่ทองคำ",
		RoleTag = "เซียนปลากัดอาวุโส",
		Pos = Vector3.new(25, 0, 21),
		LookAt = Vector3.new(0, 0, 10),
		Shirt = Color3.fromRGB(168, 56, 52),
		Pants = Color3.fromRGB(48, 52, 64),
		Skin = Color3.fromRGB(232, 188, 152),
		Hat = "Headband",
		HoldFish = { Species = "KoiGalaxy", Color = { R = 255, G = 204, B = 58 } },
		Speech = "ก่อนลงสนาม อย่าลืมป้อนอาหารให้ปลาคึกเต็ม 100% นะ!",
		PromptAction = "ขอเคล็ดลับเลี้ยงปลากัดแชมป์",
		OnInteractType = "ElderTip",
	},
	{
		Id = "BoyJoi",
		Name = "เด็กชายจ้อย",
		RoleTag = "นักช้อนปลาทุ่งนา",
		Pos = Vector3.new(-44, 0, 145),
		LookAt = Vector3.new(-56, 0, 154),
		Shirt = Color3.fromRGB(58, 184, 138),
		Pants = Color3.fromRGB(48, 78, 128),
		Skin = Color3.fromRGB(242, 202, 168),
		Scale = 0.86,
		Hat = "Cap",
		Speech = "ในสระบัวมีปลากัดทองคำซ่อนอยู่ด้วย มาช้อนแข่งกัน!",
		PromptAction = "ช้อนปลากัดทุ่งนากับจ้อย!",
		OnInteractType = "OpenPond",
		WaveArm = true,
	},
	{
		Id = "GirlNoona",
		Name = "หนูนา",
		RoleTag = "ทูตงานวัดหมู่บ้าน",
		Pos = Vector3.new(-64, 0, 66),
		LookAt = Vector3.new(-52, 0, 58),
		Shirt = Color3.fromRGB(238, 92, 158),
		Pants = Color3.fromRGB(64, 52, 92),
		Skin = Color3.fromRGB(248, 210, 178),
		Hat = "HairBun",
		Speech = "วงล้อนำโชคหมุนฟรีทุก 20 วินาที แวะมาลุ้นแจ็คพอตสิจ๊ะ!",
		PromptAction = "เปิดวงล้อนำโชคงานวัด!",
		OnInteractType = "OpenWheel",
		WaveArm = true,
	},
	{
		Id = "MechanicWin",
		Name = "พี่วินสายซิ่ง",
		RoleTag = "ดูแลรถชมหมู่บ้าน",
		Pos = Vector3.new(18, 0, 66),
		LookAt = Vector3.new(25, 0, 68),
		Shirt = Color3.fromRGB(242, 124, 42),
		Pants = Color3.fromRGB(36, 44, 58),
		Skin = Color3.fromRGB(236, 194, 158),
		Hat = "Cap",
		Speech = "แมพหมู่บ้านกว้างขึ้นเยอะ! กดเสกรถสปอร์ตมินิขับชมวิวได้เลย!",
		PromptAction = "เสกรถสปอร์ตชมหมู่บ้านฟรี!",
		OnInteractType = "SpawnCar",
	},
	{
		Id = "SpecTonkla",
		Name = "น้องต้นกล้า",
		RoleTag = "กองเชียร์ข้างสนาม",
		Pos = Vector3.new(-29, 0, 15),
		LookAt = Vector3.new(0, 0, 2),
		Shirt = Color3.fromRGB(64, 156, 245),
		Pants = Color3.fromRGB(42, 54, 78),
		Skin = Color3.fromRGB(244, 204, 172),
		Scale = 0.88,
		Speech = "มุมแดงสู้เขา! พองครีบสวยมากเลย!",
		WaveArm = true,
	},
	{
		Id = "SpecBaibua",
		Name = "น้องใบบัว",
		RoleTag = "กองเชียร์ข้างสนาม",
		Pos = Vector3.new(29, 0, 15),
		LookAt = Vector3.new(0, 0, 2),
		Shirt = Color3.fromRGB(248, 168, 58),
		Pants = Color3.fromRGB(78, 54, 96),
		Skin = Color3.fromRGB(246, 208, 176),
		Scale = 0.88,
		Hat = "HairBun",
		Speech = "มุมน้ำเงินเร็วมาก! กดสกิลสะบัดหางเลย!",
		WaveArm = true,
	},
	{
		Id = "TeaUncle",
		Name = "อาแปะชงชา",
		RoleTag = "ชมรมจับคู่ปลากัด",
		Pos = Vector3.new(131, 0, -47),
		LookAt = Vector3.new(122, 0, -44),
		Shirt = Color3.fromRGB(142, 92, 58),
		Pants = Color3.fromRGB(52, 46, 42),
		Skin = Color3.fromRGB(244, 208, 176),
		Hat = "FarmerHat",
		Speech = "แวะจิบชา เล่นเปิดการ์ดจับคู่ปลากัดฝึกสมองกันก่อนสิ!",
		PromptAction = "เล่นมินิเกมจับคู่ปลากัด!",
		OnInteractType = "OpenMemory",
	},
	-- 4 Strolling Villagers walking smoothly along the curved village roads!
	{
		Id = "WalkerMarket",
		Name = "น้าพรชมตลาด",
		RoleTag = "ชาวบ้านเดินเล่น",
		Waypoints = {
			Vector3.new(38, 0, 64),
			Vector3.new(78, 0, 52),
			Vector3.new(112, 0, 26),
			Vector3.new(130, 0, -8),
			Vector3.new(124, 0, -44),
		},
		WalkSpeed = 7.5,
		Shirt = Color3.fromRGB(72, 188, 122),
		Pants = Color3.fromRGB(58, 64, 88),
		Skin = Color3.fromRGB(242, 200, 166),
		Hat = "FarmerHat",
		Speech = "ทางเดินโค้งไปตลาดร่มรื่นเดินสบายจังเลย~",
	},
	{
		Id = "WalkerHamlet",
		Name = "ป้าสายเรือนไทย",
		RoleTag = "ชาวบ้านเรือนไทย",
		Waypoints = {
			Vector3.new(-38, 0, 65),
			Vector3.new(-78, 0, 54),
			Vector3.new(-114, 0, 26),
			Vector3.new(-132, 0, -10),
			Vector3.new(-124, 0, -48),
		},
		WalkSpeed = 7.0,
		Shirt = Color3.fromRGB(186, 86, 212),
		Pants = Color3.fromRGB(58, 48, 72),
		Skin = Color3.fromRGB(240, 198, 164),
		Hat = "HairBun",
		HoldFish = { Species = "Halfmoon", Color = { R = 58, G = 178, B = 252 } },
		Speech = "เพิ่งแวะพักฟื้นปลากัดที่เรือนไทยมา สดชื่นสุดๆ!",
	},
	{
		Id = "WalkerFarmNorth",
		Name = "พี่เข้มฟาร์มเหนือ",
		RoleTag = "นักเพาะปลากัด",
		Waypoints = {
			Vector3.new(-84, 0, -106),
			Vector3.new(-44, 0, -123),
			Vector3.new(0, 0, -110),
			Vector3.new(44, 0, -123),
			Vector3.new(84, 0, -106),
		},
		WalkSpeed = 8.2,
		Shirt = Color3.fromRGB(52, 118, 214),
		Pants = Color3.fromRGB(38, 44, 58),
		Skin = Color3.fromRGB(234, 190, 154),
		Hat = "Cap",
		HoldFish = { Species = "Giant", Color = { R = 238, G = 64, B = 78 } },
		Speech = "โซนฟาร์มส่วนตัวด้านเหนือเงียบสงบ กว้างขวางมาก!",
	},
	{
		Id = "WalkerBridge",
		Name = "ลุงมีริมคลอง",
		RoleTag = "คนรักธรรมชาติ",
		Waypoints = {
			Vector3.new(-8, 0, 76),
			Vector3.new(0, 0, 96),
			Vector3.new(0, 0, 122),
			Vector3.new(24, 0, 136),
			Vector3.new(42, 0, 146),
		},
		WalkSpeed = 6.8,
		Shirt = Color3.fromRGB(128, 158, 68),
		Pants = Color3.fromRGB(68, 56, 44),
		Skin = Color3.fromRGB(230, 186, 148),
		Hat = "FarmerHat",
		Speech = "น้ำในคลองหมู่บ้านใสแจ๋ว เห็นปลากัดว่ายเต็มสระบัวเลย!",
	},
}

local ELDER_TIPS = {
	"เคล็ดลับ #1: ปลากัดที่อารมณ์ดีเกิน 80% จะกัดแรงขึ้น +10% ในสนามแข่ง!",
	"เคล็ดลับ #2: ผสมพันธุ์ปลากัดต่างสายพันธุ์ มีโอกาส 15% ได้ลูกปลากาแล็กซี่สุดหายาก!",
	"เคล็ดลับ #3: อย่าลืมอัปผังสกิลเซียนปลากัด (Skill Tree) เพื่อเริ่มแข่งด้วยพลังสกิล 45 EN!",
	"เคล็ดลับ #4: ซื้อโคมไฟอุ่นน้ำในฟาร์ม จะช่วยลดเวลาฟักไข่เหลือแค่ 8 วินาที!",
}

local function CreateLimb(parent: Instance, props)
	local p = Instance.new("Part")
	p.Name = props.Name or "Part"
	p.Shape = props.Shape or Enum.PartType.Block
	p.Size = props.Size
	p.Color = props.Color
	p.Material = props.Material or Enum.Material.SmoothPlastic
	p.Transparency = props.Transparency or 0
	p.Anchored = true
	p.CanCollide = (props.CanCollide == true)
	p.CanQuery = (props.CanQuery == true)
	p.CanTouch = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CFrame = props.CFrame or CFrame.new()
	p.Parent = parent
	return p
end

local function BuildVillagerModel(def)
	local s = def.Scale or 1.0
	local model = Instance.new("Model")
	model.Name = "NPC_" .. def.Id

	local startPos = (def.Waypoints and def.Waypoints[1]) or def.Pos or Vector3.new(0, 0, 40)
	local lookTarget = (def.Waypoints and def.Waypoints[2]) or def.LookAt or (startPos + Vector3.new(0, 0, -5))
	local rootCF = CFrame.lookAt(startPos + Vector3.new(0, 3.0 * s, 0), Vector3.new(lookTarget.X, startPos.Y + 3.0 * s, lookTarget.Z))

	local torso = CreateLimb(model, {
		Name = "Torso",
		Size = Vector3.new(1.9 * s, 2.0 * s, 0.95 * s),
		Color = def.Shirt,
		CanCollide = true,
		CanQuery = true,
		CFrame = rootCF,
	})
	model.PrimaryPart = torso

	local head = CreateLimb(model, {
		Name = "Head",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(1.3 * s, 1.3 * s, 1.3 * s),
		Color = def.Skin,
		CFrame = rootCF * CFrame.new(0, 1.65 * s, 0),
	})

	-- Friendly Eyes & Smile
	local leftEye = CreateLimb(model, {
		Name = "LeftEye",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(0.16 * s, 0.18 * s, 0.12 * s),
		Color = Color3.fromRGB(24, 24, 32),
		CFrame = head.CFrame * CFrame.new(-0.22 * s, 0.08 * s, -0.58 * s),
	})
	local rightEye = CreateLimb(model, {
		Name = "RightEye",
		Shape = Enum.PartType.Ball,
		Size = Vector3.new(0.16 * s, 0.18 * s, 0.12 * s),
		Color = Color3.fromRGB(24, 24, 32),
		CFrame = head.CFrame * CFrame.new(0.22 * s, 0.08 * s, -0.58 * s),
	})
	local smile = CreateLimb(model, {
		Name = "Smile",
		Size = Vector3.new(0.34 * s, 0.08 * s, 0.10 * s),
		Color = Color3.fromRGB(168, 72, 68),
		CFrame = head.CFrame * CFrame.new(0, -0.16 * s, -0.60 * s),
	})

	local hatPart = nil
	if def.Hat == "FarmerHat" then
		hatPart = CreateLimb(model, {
			Name = "Hat",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.22 * s, 2.2 * s, 2.2 * s),
			Color = Color3.fromRGB(218, 182, 108),
			Material = Enum.Material.Fabric,
			CFrame = head.CFrame * CFrame.new(0, 0.62 * s, 0) * CFrame.Angles(0, 0, math.rad(90)),
		})
	elseif def.Hat == "Cap" then
		hatPart = CreateLimb(model, {
			Name = "Hat",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(1.36 * s, 0.85 * s, 1.45 * s),
			Color = def.Shirt,
			CFrame = head.CFrame * CFrame.new(0, 0.36 * s, -0.08 * s),
		})
	elseif def.Hat == "HairBun" then
		hatPart = CreateLimb(model, {
			Name = "Hat",
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(1.38 * s, 1.15 * s, 1.38 * s),
			Color = Color3.fromRGB(42, 32, 28),
			CFrame = head.CFrame * CFrame.new(0, 0.24 * s, 0.08 * s),
		})
	else
		hatPart = CreateLimb(model, {
			Name = "Hat",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.24 * s, 1.36 * s, 1.36 * s),
			Color = Color3.fromRGB(248, 198, 68),
			CFrame = head.CFrame * CFrame.new(0, 0.34 * s, 0) * CFrame.Angles(0, 0, math.rad(90)),
		})
	end

	local leftArm = CreateLimb(model, {
		Name = "LeftArm",
		Size = Vector3.new(0.78 * s, 1.85 * s, 0.78 * s),
		Color = def.Skin,
		CFrame = rootCF * CFrame.new(-1.38 * s, 0, 0),
	})
	local rightArm = CreateLimb(model, {
		Name = "RightArm",
		Size = Vector3.new(0.78 * s, 1.85 * s, 0.78 * s),
		Color = def.Skin,
		CFrame = rootCF * CFrame.new(1.38 * s, 0, 0),
	})
	local leftLeg = CreateLimb(model, {
		Name = "LeftLeg",
		Size = Vector3.new(0.86 * s, 1.95 * s, 0.88 * s),
		Color = def.Pants,
		CFrame = rootCF * CFrame.new(-0.48 * s, -1.95 * s, 0),
	})
	local rightLeg = CreateLimb(model, {
		Name = "RightLeg",
		Size = Vector3.new(0.86 * s, 1.95 * s, 0.88 * s),
		Color = def.Pants,
		CFrame = rootCF * CFrame.new(0.48 * s, -1.95 * s, 0),
	})

	local heldJar = nil
	local heldFish = nil
	if def.HoldFish then
		heldJar = CreateLimb(model, {
			Name = "HeldJar",
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(1.1 * s, 0.95 * s, 0.95 * s),
			Color = Color3.fromRGB(195, 238, 255),
			Transparency = 0.72,
			CFrame = rootCF * CFrame.new(1.38 * s, 0.45 * s, -1.05 * s) * CFrame.Angles(0, 0, math.rad(90)),
		})
		heldFish = BettaModelBuilder.CreateFishModel({
			Name = "NPCBetta",
			Species = def.HoldFish.Species,
			Color = def.HoldFish.Color,
		}, 0.34 * s, true)
		heldFish.Parent = model
	end

	-- Compact, friendly NPC Overhead Name + Speech Tag (short MaxDistance = 26 so zero distant clutter!)
	local bb = Instance.new("BillboardGui")
	bb.Name = "VillagerTag"
	bb.Size = UDim2.fromOffset(196, 54)
	bb.StudsOffset = Vector3.new(0, 2.35 * s, 0)
	bb.MaxDistance = 26
	bb.AlwaysOnTop = false
	bb.Parent = head

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(16, 26, 44)
	bg.BackgroundTransparency = 0.14
	bg.BorderSizePixel = 0
	bg.Parent = bb
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = bg
	local stroke = Instance.new("UIStroke")
	stroke.Color = def.OnInteractType and Color3.fromRGB(252, 204, 72) or Color3.fromRGB(92, 178, 248)
	stroke.Thickness = 1.8
	stroke.Parent = bg

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.new(1, -12, 0, 20)
	nameLbl.Position = UDim2.fromOffset(6, 3)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = Enum.Font.GothamBold
	nameLbl.TextSize = 12
	nameLbl.TextColor3 = Color3.fromRGB(255, 232, 128)
	nameLbl.Text = string.format("%s (%s)", def.Name, def.RoleTag)
	nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
	nameLbl.Parent = bg

	local speechLbl = Instance.new("TextLabel")
	speechLbl.Size = UDim2.new(1, -12, 0, 28)
	speechLbl.Position = UDim2.fromOffset(6, 23)
	speechLbl.BackgroundTransparency = 1
	speechLbl.Font = Enum.Font.GothamMedium
	speechLbl.TextSize = 11
	speechLbl.TextColor3 = Color3.fromRGB(224, 242, 255)
	speechLbl.TextWrapped = true
	speechLbl.Text = def.Speech or ""
	speechLbl.Parent = bg

	if def.OnInteractType and def.PromptAction then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "NPCInteractPrompt"
		prompt.ObjectText = def.Name
		prompt.ActionText = def.PromptAction
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 12
		prompt.Parent = torso
		prompt.Triggered:Connect(function(triggerPlayer)
			if def.OnInteractType == "ElderTip" then
				local tip = ELDER_TIPS[math.random(1, #ELDER_TIPS)]
				speechLbl.Text = tip
				if Callbacks.OnNotify then
					Callbacks.OnNotify(triggerPlayer, "ปู่ทองคำ: " .. tip, false)
				end
			elseif Callbacks.OnInteract then
				Callbacks.OnInteract(triggerPlayer, def.OnInteractType, speechLbl)
			end
		end)
	end

	return {
		Def = def,
		Scale = s,
		Model = model,
		Torso = torso,
		Head = head,
		LeftEye = leftEye,
		RightEye = rightEye,
		Smile = smile,
		HatPart = hatPart,
		LeftArm = leftArm,
		RightArm = rightArm,
		LeftLeg = leftLeg,
		RightLeg = rightLeg,
		HeldJar = heldJar,
		HeldFish = heldFish,
		SpeechLbl = speechLbl,
		CurrentPos = startPos,
		WpIndex = 2,
		WpDir = 1,
		Phase = math.random() * 6.28,
	}
end

local function PoseVillager(npc, rootCF: CFrame, walkSwing: number, waveTime: number?)
	local s = npc.Scale
	npc.Torso.CFrame = rootCF
	local headCF = rootCF * CFrame.new(0, 1.65 * s, 0)
	npc.Head.CFrame = headCF
	npc.LeftEye.CFrame = headCF * CFrame.new(-0.22 * s, 0.08 * s, -0.58 * s)
	npc.RightEye.CFrame = headCF * CFrame.new(0.22 * s, 0.08 * s, -0.58 * s)
	npc.Smile.CFrame = headCF * CFrame.new(0, -0.16 * s, -0.60 * s)

	if npc.HatPart then
		local hatType = npc.Def.Hat
		if hatType == "FarmerHat" then
			npc.HatPart.CFrame = headCF * CFrame.new(0, 0.62 * s, 0) * CFrame.Angles(0, 0, math.rad(90))
		elseif hatType == "Cap" then
			npc.HatPart.CFrame = headCF * CFrame.new(0, 0.36 * s, -0.08 * s)
		elseif hatType == "HairBun" then
			npc.HatPart.CFrame = headCF * CFrame.new(0, 0.24 * s, 0.08 * s)
		else
			npc.HatPart.CFrame = headCF * CFrame.new(0, 0.34 * s, 0) * CFrame.Angles(0, 0, math.rad(90))
		end
	end

	npc.LeftLeg.CFrame = rootCF * CFrame.new(-0.48 * s, -1.0 * s, 0) * CFrame.Angles(walkSwing, 0, 0) * CFrame.new(0, -0.95 * s, 0)
	npc.RightLeg.CFrame = rootCF * CFrame.new(0.48 * s, -1.0 * s, 0) * CFrame.Angles(-walkSwing, 0, 0) * CFrame.new(0, -0.95 * s, 0)

	if npc.Def.WaveArm and waveTime then
		local waveAng = math.rad(145) + math.sin(waveTime * 6) * 0.35
		npc.LeftArm.CFrame = rootCF * CFrame.new(-1.38 * s, 0.75 * s, 0) * CFrame.Angles(waveAng, 0, math.rad(-18)) * CFrame.new(0, -0.75 * s, 0)
	else
		npc.LeftArm.CFrame = rootCF * CFrame.new(-1.38 * s, 0.75 * s, 0) * CFrame.Angles(-walkSwing * 0.85, 0, 0) * CFrame.new(0, -0.75 * s, 0)
	end

	if npc.HeldJar then
		npc.RightArm.CFrame = rootCF * CFrame.new(1.38 * s, 0.2 * s, -0.45 * s) * CFrame.Angles(math.rad(65), 0, 0)
		npc.HeldJar.CFrame = rootCF * CFrame.new(1.38 * s, 0.55 * s, -1.12 * s) * CFrame.Angles(0, 0, math.rad(90))
		if npc.HeldFish then
			npc.HeldFish:PivotTo(rootCF * CFrame.new(1.38 * s, 0.52 * s, -1.12 * s) * CFrame.Angles(0, math.rad(90), 0))
		end
	else
		npc.RightArm.CFrame = rootCF * CFrame.new(1.38 * s, 0.75 * s, 0) * CFrame.Angles(walkSwing * 0.85, 0, 0) * CFrame.new(0, -0.75 * s, 0)
	end
end

local WALK_ANIM_IDS = { R15 = "rbxassetid://507777826", R6 = "rbxassetid://180426354" }
local IDLE_ANIM_IDS = { R15 = "rbxassetid://507766388", R6 = "rbxassetid://180435571" }

-- Split the "NPC Spawn" asset into individual real characters (every Model that has a Humanoid + HumanoidRootPart)
local function CollectRealNpcTemplates()
	local ServerStorage = game:GetService("ServerStorage")
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local found, seen = {}, {}
	local function scan(root: Instance?)
		if not root then
			return
		end
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("Model") and not seen[d] and d:FindFirstChildOfClass("Humanoid") and d:FindFirstChild("HumanoidRootPart") then
				seen[d] = true
				table.insert(found, d)
			end
		end
	end
	local cache = ServerStorage:FindFirstChild("InventoryAssetCache")
	scan(cache and cache:FindFirstChild("NPCs"))
	local cm = ReplicatedStorage:FindFirstChild("CustomModels")
	scan(cm and cm:FindFirstChild("NPCs"))
	return found
end

local function BuildRealNpc(def, template: Model)
	local model = template:Clone()
	model.Name = "NPC_" .. def.Id
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Script") or d:IsA("LocalScript") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = false
		end
	end
	local hum = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	local head = model:FindFirstChild("Head") or root
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.WalkSpeed = def.WalkSpeed or 7.2
	hum.BreakJointsOnDeath = false
	pcall(function()
		model:ScaleTo(def.Scale or 1.0)
	end)

	local startPos = (def.Waypoints and def.Waypoints[1]) or def.Pos or Vector3.new(0, 0, 40)
	local lookTarget = (def.Waypoints and def.Waypoints[2]) or def.LookAt or (startPos + Vector3.new(0, 0, -5))
	model:PivotTo(CFrame.lookAt(startPos + Vector3.new(0, 4, 0), Vector3.new(lookTarget.X, startPos.Y + 4, lookTarget.Z)))

	local bb = Instance.new("BillboardGui")
	bb.Name = "VillagerTag"
	bb.Size = UDim2.fromOffset(196, 54)
	bb.StudsOffset = Vector3.new(0, 2.6, 0)
	bb.MaxDistance = 26
	bb.AlwaysOnTop = false
	bb.Parent = head

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(16, 26, 44)
	bg.BackgroundTransparency = 0.14
	bg.BorderSizePixel = 0
	bg.Parent = bb
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = bg
	local stroke = Instance.new("UIStroke")
	stroke.Color = def.OnInteractType and Color3.fromRGB(252, 204, 72) or Color3.fromRGB(92, 178, 248)
	stroke.Thickness = 1.8
	stroke.Parent = bg

	local nameLbl = Instance.new("TextLabel")
	nameLbl.Size = UDim2.new(1, -12, 0, 20)
	nameLbl.Position = UDim2.fromOffset(6, 3)
	nameLbl.BackgroundTransparency = 1
	nameLbl.Font = Enum.Font.GothamBold
	nameLbl.TextSize = 12
	nameLbl.TextColor3 = Color3.fromRGB(255, 232, 128)
	nameLbl.Text = string.format("%s (%s)", def.Name, def.RoleTag or "ชาวบ้าน")
	nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
	nameLbl.Parent = bg

	local speechLbl = Instance.new("TextLabel")
	speechLbl.Size = UDim2.new(1, -12, 0, 28)
	speechLbl.Position = UDim2.fromOffset(6, 23)
	speechLbl.BackgroundTransparency = 1
	speechLbl.Font = Enum.Font.GothamMedium
	speechLbl.TextSize = 11
	speechLbl.TextColor3 = Color3.fromRGB(224, 242, 255)
	speechLbl.TextWrapped = true
	speechLbl.Text = def.Speech or ""
	speechLbl.Parent = bg

	if def.OnInteractType and def.PromptAction then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "NPCInteractPrompt"
		prompt.ObjectText = def.Name
		prompt.ActionText = def.PromptAction
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 12
		prompt.Parent = root
		prompt.Triggered:Connect(function(triggerPlayer)
			if def.OnInteractType == "ElderTip" then
				local tip = ELDER_TIPS[math.random(1, #ELDER_TIPS)]
				speechLbl.Text = tip
				if Callbacks.OnNotify then
					Callbacks.OnNotify(triggerPlayer, def.Name .. ": " .. tip, false)
				end
			elseif Callbacks.OnInteract then
				Callbacks.OnInteract(triggerPlayer, def.OnInteractType, speechLbl)
			end
		end)
	end

	return {
		Def = def,
		IsReal = true,
		Model = model,
		Humanoid = hum,
		Root = root,
		CurrentPos = startPos,
		WpIndex = 2,
		WpDir = 1,
		Phase = 0,
		MoveTimer = 0,
		SpeechLbl = speechLbl,
	}
end

local function SetupRealNpcAnimations(npc)
	local hum = npc.Humanoid
	local animator = hum:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = hum
	end
	local rigKey = (hum.RigType == Enum.HumanoidRigType.R6) and "R6" or "R15"
	local function loadTrack(id: string)
		local anim = Instance.new("Animation")
		anim.AnimationId = id
		local ok, track = pcall(function()
			return animator:LoadAnimation(anim)
		end)
		if ok and track then
			track.Looped = true
			return track
		end
		return nil
	end
	local hasRoute = npc.Def.Waypoints and #npc.Def.Waypoints >= 2
	local track = loadTrack(hasRoute and WALK_ANIM_IDS[rigKey] or IDLE_ANIM_IDS[rigKey])
	if track then
		track:Play()
	end
	pcall(function()
		npc.Root:SetNetworkOwner(nil)
	end)
end

function VillageNPCManager.Initialize(callbacks)
	Callbacks = callbacks or {}

	local folder = Workspace:FindFirstChild("VillageNPCs")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "VillageNPCs"
		folder.Parent = Workspace
	end
	folder:ClearAllChildren()
	table.clear(ActiveNPCs)

	local templates = CollectRealNpcTemplates()
	for i = #templates, 2, -1 do
		local j = math.random(i)
		templates[i], templates[j] = templates[j], templates[i]
	end
	local cursor = 0
	print("[VillageNPCManager] พบตัวละครจริงจาก NPC Spawn: " .. #templates .. " ตัว")

	for _, def in ipairs(NPC_DEFS) do
		local realNpc = nil
		if #templates > 0 then
			cursor = (cursor % #templates) + 1
			local ok, res = pcall(BuildRealNpc, def, templates[cursor])
			if ok then
				realNpc = res
			else
				warn("[VillageNPCManager] สร้าง NPC จริงไม่สำเร็จ: " .. tostring(res))
			end
		end
		if realNpc then
			realNpc.Model.Parent = folder
			SetupRealNpcAnimations(realNpc)
			table.insert(ActiveNPCs, realNpc)
		else
			local npc = BuildVillagerModel(def)
			npc.Model.Parent = folder
			local initLook = (def.Waypoints and def.Waypoints[2]) or def.LookAt or (npc.CurrentPos + Vector3.new(0, 0, -4))
			local initCF = CFrame.lookAt(npc.CurrentPos + Vector3.new(0, 3.0 * npc.Scale, 0), Vector3.new(initLook.X, npc.CurrentPos.Y + 3.0 * npc.Scale, initLook.Z))
			PoseVillager(npc, initCF, 0, 0)
			table.insert(ActiveNPCs, npc)
		end
	end

	if HeartbeatConn then
		HeartbeatConn:Disconnect()
	end
	HeartbeatConn = RunService.Heartbeat:Connect(function(dt)
		for _, npc in ipairs(ActiveNPCs) do
			if npc.IsReal then
				local wps = npc.Def.Waypoints
				if npc.Model.Parent and wps and #wps >= 2 then
					local target = wps[npc.WpIndex]
					local rp = npc.Root.Position
					local dist = Vector3.new(target.X - rp.X, 0, target.Z - rp.Z).Magnitude
					if dist < 3.2 then
						local nextIdx = npc.WpIndex + npc.WpDir
						if nextIdx > #wps then
							npc.WpDir = -1
							nextIdx = #wps - 1
						elseif nextIdx < 1 then
							npc.WpDir = 1
							nextIdx = 2
						end
						npc.WpIndex = nextIdx
						npc.MoveTimer = 0
					else
						npc.MoveTimer -= dt
						if npc.MoveTimer <= 0 then
							npc.MoveTimer = 0.8
							npc.Humanoid:MoveTo(Vector3.new(target.X, rp.Y, target.Z))
						end
					end
				end
				continue
			end
			npc.Phase += dt
			local wps = npc.Def.Waypoints
			if wps and #wps >= 2 then
				local target = wps[npc.WpIndex]
				local delta = Vector3.new(target.X - npc.CurrentPos.X, 0, target.Z - npc.CurrentPos.Z)
				local dist = delta.Magnitude
				local spd = npc.Def.WalkSpeed or 7.2

				if dist <= 0.45 then
					npc.CurrentPos = Vector3.new(target.X, 0, target.Z)
					local nextIdx = npc.WpIndex + npc.WpDir
					if nextIdx > #wps then
						npc.WpDir = -1
						nextIdx = #wps - 1
					elseif nextIdx < 1 then
						npc.WpDir = 1
						nextIdx = 2
					end
					npc.WpIndex = nextIdx
				else
					local dir = delta.Unit
					npc.CurrentPos += dir * math.min(dist, spd * dt)
					local swing = math.sin(npc.Phase * 7.5) * 0.55
					local bob = math.abs(math.sin(npc.Phase * 7.5)) * 0.14
					local groundY = (math.abs(npc.CurrentPos.X) < 5.8 and math.abs(npc.CurrentPos.Z - 108) < 12)
						and math.max(0, 1.5 - math.abs(npc.CurrentPos.Z - 108) * 0.12)
						or 0
					local rootPos = Vector3.new(npc.CurrentPos.X, groundY + 3.0 * npc.Scale + bob, npc.CurrentPos.Z)
					local rootCF = CFrame.lookAt(rootPos, rootPos + dir * 4)
					PoseVillager(npc, rootCF, swing, nil)
				end
			elseif npc.Def.WaveArm then
				local look = npc.Def.LookAt or (npc.CurrentPos + Vector3.new(0, 0, -4))
				local bob = math.sin(npc.Phase * 2.5) * 0.05
				local rootPos = npc.CurrentPos + Vector3.new(0, 3.0 * npc.Scale + bob, 0)
				local rootCF = CFrame.lookAt(rootPos, Vector3.new(look.X, rootPos.Y, look.Z))
				PoseVillager(npc, rootCF, 0, npc.Phase)
			end
		end
	end)
end

return VillageNPCManager
