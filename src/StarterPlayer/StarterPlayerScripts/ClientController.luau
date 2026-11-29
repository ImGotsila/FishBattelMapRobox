-- StarterPlayerScripts/ClientController (LocalScript)
-- Connects UI callbacks, Ringside Stadium Camera, match rules (Rounds, Timer, ArenaTheme), hotkeys ([F]/[J]/[B]/[M]/[C]), and 28 RemoteEvents.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local LocalPlayer = Players.LocalPlayer

pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	LocalPlayer.CameraMode = Enum.CameraMode.Classic
	LocalPlayer.CameraMinZoomDistance = 5
	LocalPlayer.CameraMaxZoomDistance = 52
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	UserInputService.MouseIconEnabled = true
end)

local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local BettaUI = require(script.Parent:WaitForChild("BettaUI"))

local CurrentProfile = nil
local InMatch = false
local UsingStadiumCam = false
local MenuCameraFrozen = false
local CamToken = 0
local MatchConfig = {
	TotalRounds = 3,
	RoundSeconds = 30,
	ArenaTheme = "Standard",
}

local STADIUM_CAM_CF = CFrame.lookAt(Vector3.new(0, 6.4, 13.8), Vector3.new(0, 5.6, 2.0))

local function SetStadiumCamera(enabled: boolean)
	local cam = Workspace.CurrentCamera
	if not cam then
		return
	end
	UsingStadiumCam = enabled
	if enabled then
		cam.CameraType = Enum.CameraType.Scriptable
		cam.CFrame = STADIUM_CAM_CF
	elseif MenuCameraFrozen then
		cam.CameraType = Enum.CameraType.Scriptable
	else
		cam.CameraType = Enum.CameraType.Custom
	end
	BettaUI.SetCameraButtonState(UsingStadiumCam)
end

BettaUI.Init({
	OnFeed = function(foodKey: string, bettaId: string?)
		if not CurrentProfile then
			return
		end
		Remotes.FeedBetta:FireServer(bettaId or CurrentProfile.EquippedBettaId, foodKey)
	end,
	OnUseItem = function(itemKey: string, bettaId: string?)
		if not CurrentProfile then
			return
		end
		Remotes.UseItem:FireServer(bettaId or CurrentProfile.EquippedBettaId, itemKey)
	end,
	OnBuyItem = function(itemKey: string, quantity: number)
		Remotes.BuyItem:FireServer(itemKey, quantity)
	end,
	OnEquip = function(bettaId: string)
		Remotes.EquipBetta:FireServer(bettaId)
	end,
	OnBuy = function(speciesKey: string, customName: string?)
		Remotes.BuyBetta:FireServer(speciesKey, customName)
	end,
	OnCleanTank = function(bettaId: string?)
		if not CurrentProfile then
			return
		end
		Remotes.CleanTank:FireServer(bettaId or CurrentProfile.EquippedBettaId)
	end,
	OnScoopOrReturn = function(bettaId: string?)
		if not CurrentProfile then
			return
		end
		local targetId = bettaId or CurrentProfile.EquippedBettaId
		if CurrentProfile.CarriedBettaId == targetId then
			Remotes.ReturnBetta:FireServer()
		else
			Remotes.ScoopBetta:FireServer(targetId)
		end
	end,
	OnRollGacha = function(currencyType: string)
		Remotes.RollGacha:FireServer(currencyType)
	end,
	OnStartBreeding = function(p1Id: string, p2Id: string)
		Remotes.BreedBettas:FireServer(p1Id, p2Id)
	end,
	OnCollectBreeding = function()
		Remotes.CollectBreeding:FireServer()
	end,
	OnCancelBreeding = function()
		Remotes.CancelBreeding:FireServer()
	end,
	OnTrainBetta = function(mode: string, scoreTier: string?, bettaId: string?)
		if not CurrentProfile then
			return
		end
		Remotes.TrainBetta:FireServer(bettaId or CurrentProfile.EquippedBettaId, mode, scoreTier)
	end,
	OnBuyFarmUpgrade = function(upgradeKey: string)
		Remotes.BuyFarmUpgrade:FireServer(upgradeKey)
	end,
	OnClaimQuest = function(questKey: string)
		Remotes.ClaimQuest:FireServer(questKey)
	end,
	OnSellBetta = function(bettaId: string)
		Remotes.SellOrTradeBetta:FireServer("Sell", bettaId, 0)
	end,
	OnGiftBetta = function(targetUserId: number, bettaId: string)
		Remotes.SellOrTradeBetta:FireServer("Gift", bettaId, targetUserId)
	end,
	OnMatchConfigChanged = function(totalRounds: number?, roundSeconds: number?, arenaTheme: string?)
		if totalRounds then
			MatchConfig.TotalRounds = totalRounds
		end
		if roundSeconds then
			MatchConfig.RoundSeconds = roundSeconds
		end
		if arenaTheme then
			MatchConfig.ArenaTheme = arenaTheme
		end
		BettaUI.SetMatchConfig(MatchConfig)
	end,
	OnEquipJar = function()
		Remotes.EquipJar:FireServer()
	end,
	OnRequestDuel = function(mode: string)
		Remotes.RequestDuel:FireServer(mode, MatchConfig)
	end,
	OnStartExhibition = function()
		Remotes.StartExhibition:FireServer(MatchConfig)
	end,
	OnUseSkill = function(skillKey: string)
		if InMatch then
			Remotes.UseSkill:FireServer(skillKey)
		end
	end,
	OnGrantTest = function()
		Remotes.GrantTestResources:FireServer()
	end,
	OnToggleCamera = function()
		SetStadiumCamera(not UsingStadiumCam)
	end,
	OnTeleport = function(zoneName: string)
		Remotes.TeleportZone:FireServer(zoneName)
	end,
	OnSpinLuckyWheel = function()
		Remotes.SpinLuckyWheel:FireServer()
	end,
	OnMenuStateChanged = function(isOpen: boolean)
		MenuCameraFrozen = isOpen
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
		if isOpen then
			local cam = Workspace.CurrentCamera
			if cam and not UsingStadiumCam then
				cam.CameraType = Enum.CameraType.Scriptable
			end
			pcall(function()
				ContextActionService:BindActionAtPriority("BettaMenuCameraSink", function()
					return Enum.ContextActionResult.Sink
				end, false, Enum.ContextActionPriority.High.Value + 400, Enum.UserInputType.MouseButton2, Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift)
			end)
		else
			pcall(function()
				ContextActionService:UnbindAction("BettaMenuCameraSink")
			end)
			SetStadiumCamera(UsingStadiumCam)
		end
	end,
})

BettaUI.SetMatchConfig(MatchConfig)

Remotes.UpdatePlayerData.OnClientEvent:Connect(function(profile)
	CurrentProfile = profile
	BettaUI.UpdateProfile(profile)
end)

Remotes.Notify.OnClientEvent:Connect(function(message: string, isError: boolean)
	BettaUI.ShowToast(message, isError)
	if string.find(message, "กำลังรอผู้เล่นอื่นกดดวล", 1, true) then
		BettaUI.SetQueueState(true)
	elseif string.find(message, "ยกเลิกการรอคิว", 1, true) then
		BettaUI.SetQueueState(false)
	end
end)

Remotes.OpenShopUI.OnClientEvent:Connect(function(tabName: string?)
	if tabName == "Minigame_LuckyWheel" then
		BettaUI.OpenLuckyWheel()
	elseif typeof(tabName) == "string" and string.sub(tabName, 1, 9) == "Minigame_" then
		local mode = string.sub(tabName, 10)
		BettaUI.OpenTrainingMinigame(mode)
	else
		BettaUI.OpenModal(tabName or "Shop")
	end
end)

Remotes.SpinLuckyWheel.OnClientEvent:Connect(function(result)
	BettaUI.OnLuckyWheelResult(result)
end)

Remotes.UpdateLeaderboard.OnClientEvent:Connect(function(entries)
	BettaUI.UpdateLeaderboard(entries)
end)

Remotes.CombatEvent.OnClientEvent:Connect(function(eventType: string, data)
	if eventType == "Countdown" then
		CamToken += 1
		BettaUI.SetQueueState(false)
		SetStadiumCamera(true)
		BettaUI.OnCountdown(data)
	elseif eventType == "MatchStart" then
		CamToken += 1
		InMatch = (data.IsSpectator ~= true)
		BettaUI.SetQueueState(false)
		SetStadiumCamera(true)
		BettaUI.OnMatchStart(data)
		print("[สังเวียน] เริ่มการต่อสู้:", data.You.Betta.Name, "VS", data.Enemy.Betta.Name)
	elseif eventType == "StateUpdate" then
		BettaUI.OnStateUpdate(data)
	elseif eventType == "SkillUsed" then
		BettaUI.OnSkillUsed(data)
	elseif eventType == "RoundEnd" then
		BettaUI.OnRoundEnd(data)
	elseif eventType == "Intermission" then
		BettaUI.OnIntermission(data)
	elseif eventType == "MatchEnd" then
		InMatch = false
		BettaUI.SetQueueState(false)
		BettaUI.OnMatchEnd(data)
		local token = CamToken
		task.delay(2.8, function()
			if CamToken == token and not InMatch then
				SetStadiumCamera(false)
			end
		end)
	end
end)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if input.KeyCode == Enum.KeyCode.Escape and BettaUI.IsAnyMenuOpen() then
		BettaUI.CloseTopMenu()
		return
	end
	if gameProcessed or not CurrentProfile then
		return
	end
	if BettaUI.IsAnyMenuOpen() then
		return
	end

	local equippedId = CurrentProfile.EquippedBettaId
	local equipped = CurrentProfile.Bettas and CurrentProfile.Bettas[equippedId]

	if input.KeyCode == Enum.KeyCode.F then
		Remotes.FeedBetta:FireServer(equippedId, "Pellet")
	elseif input.KeyCode == Enum.KeyCode.J then
		if CurrentProfile.CarriedBettaId then
			Remotes.ReturnBetta:FireServer()
		else
			Remotes.ScoopBetta:FireServer(equippedId)
		end
	elseif input.KeyCode == Enum.KeyCode.M then
		Remotes.RequestDuel:FireServer("PvP", MatchConfig)
	elseif input.KeyCode == Enum.KeyCode.B then
		Remotes.RequestDuel:FireServer("Bot", MatchConfig)
	elseif input.KeyCode == Enum.KeyCode.C then
		SetStadiumCamera(not UsingStadiumCam)
	elseif input.KeyCode == Enum.KeyCode.One and InMatch and equipped then
		local skill1 = equipped.Skills[1]
		if skill1 then
			Remotes.UseSkill:FireServer(skill1)
		end
	elseif input.KeyCode == Enum.KeyCode.Two and InMatch and equipped then
		local skill2 = equipped.Skills[2]
		if skill2 then
			Remotes.UseSkill:FireServer(skill2)
		end
	end
end)

Remotes.RequestSync:FireServer()
