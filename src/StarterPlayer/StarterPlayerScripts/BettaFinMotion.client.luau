-- StarterPlayerScripts/BettaFinMotion (LocalScript)
-- Client-side procedural fin animation driven by the rigged Bone hierarchy inside each Betta model.
-- Animates every fish tagged "BettaSwimmer" from fin root (*_Base) to fin tip (*_Tip),
-- including independent upper/lower tail lobe undulation for DoubleTail and broad pectoral sweep for DumboEar.
-- Supports per-fish attributes:
--   FinSpeed    (0..4, default 1)
--   FinStrength (0..2, default 1)
--   FinPhase    (radians offset so fish do not move in unison)

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local TAU = 2 * math.pi
local MAX_ANIMATE_DISTANCE = 180
local IDENTITY = CFrame.new()

local tracked = {}

local function resetNeutral(state)
	for _, joint in ipairs(state.joints) do
		if joint.bone and joint.bone.Parent then
			joint.bone.Transform = IDENTITY
		end
	end
	state.posed = false
end

local function untrack(model: Instance)
	local state = tracked[model]
	if not state then
		return
	end
	for _, conn in ipairs(state.links) do
		conn:Disconnect()
	end
	resetNeutral(state)
	tracked[model] = nil
end

local function track(model: Instance)
	if tracked[model] or not model:IsA("Model") then
		return
	end
	local state = {
		dirty = true,
		joints = {},
		links = {},
		posed = false,
		clock = nil,
	}
	tracked[model] = state

	local function onDescendantChanged(inst: Instance)
		if inst:IsA("Bone") then
			state.dirty = true
		end
	end

	table.insert(state.links, model.DescendantAdded:Connect(onDescendantChanged))
	table.insert(state.links, model.DescendantRemoving:Connect(onDescendantChanged))
	table.insert(state.links, model.Destroying:Connect(function()
		untrack(model)
	end))
end

local function rebuildSkeleton(model: Model, state)
	resetNeutral(state)
	state.dirty = false
	state.joints = {}

	local byName = {}
	local allBones = {}
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("Bone") then
			byName[desc.Name] = desc
			table.insert(allBones, desc)
		end
	end

	local tailBase = byName.Tail_Base or byName.TailUpper_Base
	local faceAnchor = byName.FaceAnchor
	if not (tailBase and faceAnchor and byName.Pectoral_L_Base and byName.Pectoral_R_Base and byName.Dorsal_Base and byName.Anal_Base) then
		return
	end

	local tailPos = tailBase.WorldPosition
	if byName.TailLower_Base then
		tailPos = (tailPos + byName.TailLower_Base.WorldPosition) * 0.5
	end

	local longVec = tailPos - faceAnchor.WorldPosition
	local acrossVec = byName.Pectoral_R_Base.WorldPosition - byName.Pectoral_L_Base.WorldPosition
	if longVec.Magnitude < 0.0001 or acrossVec.Magnitude < 0.0001 then
		return
	end
	longVec = longVec.Unit

	local upVec = longVec:Cross(acrossVec)
	if upVec.Magnitude < 0.0001 then
		return
	end
	upVec = upVec.Unit
	if upVec:Dot(byName.Dorsal_Base.WorldPosition - byName.Anal_Base.WorldPosition) < 0 then
		upVec = -upVec
	end

	local breed = model:GetAttribute("Breed")

	for _, bone in ipairs(allBones) do
		local key, suffix = string.match(bone.Name, "^(.-)_([A-Za-z]+)$")
		if suffix == "Base" or suffix == "Tip" then
			local isTip = (suffix == "Tip")
			local side = (string.sub(key, -2) == "_L") and -1 or 1
			local xAmp = 0
			local zAmp = 0
			local rate = 1
			local phaseOffset = 0

			if string.sub(key, 1, 4) == "Tail" then
				zAmp = isTip and 0.28 or 0.17
				if key == "TailLower" then
					-- DoubleTail lower lobe moves independently from TailUpper with distinct phase & cadence
					zAmp = zAmp * 0.88
					rate = 1.08
					phaseOffset = 0.55
				elseif key == "TailUpper" then
					phaseOffset = -0.15
				end
			elseif key == "Dorsal" or key == "Anal" then
				xAmp = (isTip and 0.14 or 0.08) * ((key == "Anal") and -1 or 1)
				phaseOffset = (key == "Anal") and 0.35 or 0
			elseif string.sub(key, 1, 8) == "Pectoral" then
				xAmp = side * (isTip and 0.09 or 0.06)
				zAmp = side * (isTip and 0.22 or 0.16)
				rate = 2.0
				if breed == "DumboEar" then
					xAmp = xAmp * 1.24
					zAmp = zAmp * 1.16
					rate = 1.42
				end
			elseif string.sub(key, 1, 6) == "Pelvic" then
				xAmp = side * (isTip and 0.13 or 0.075)
			end

			if xAmp ~= 0 or zAmp ~= 0 then
				local worldFrame = bone.WorldCFrame
				table.insert(state.joints, {
					bone = bone,
					x = xAmp,
					z = zAmp,
					rate = rate,
					phaseOffset = phaseOffset,
					-- Tip trails behind Base for organic root-to-tip wave motion
					lag = isTip and 0.22 or 0.045,
					longAxis = worldFrame:VectorToObjectSpace(longVec),
					upAxis = worldFrame:VectorToObjectSpace(upVec),
				})
			end
		end
	end
end

CollectionService:GetInstanceAddedSignal("BettaSwimmer"):Connect(track)
CollectionService:GetInstanceRemovedSignal("BettaSwimmer"):Connect(untrack)
for _, existing in ipairs(CollectionService:GetTagged("BettaSwimmer")) do
	track(existing)
end

RunService.PreSimulation:Connect(function(dt: number)
	local camera = workspace.CurrentCamera
	local now = workspace:GetServerTimeNow()

	for model, state in pairs(tracked) do
		if not model.Parent then
			untrack(model)
		elseif not model:IsDescendantOf(workspace) then
			-- Temporarily out of Workspace (e.g., carried jar unequipped into Backpack): pause without losing tracking
			if state.posed then
				resetNeutral(state)
			end
		else
			if state.dirty then
				rebuildSkeleton(model, state)
			end

			local inRange = camera ~= nil and (model:GetPivot().Position - camera.CFrame.Position).Magnitude < MAX_ANIMATE_DISTANCE
			local strength = math.clamp(tonumber(model:GetAttribute("FinStrength")) or 1, 0, 2)
			local speed = math.clamp(tonumber(model:GetAttribute("FinSpeed")) or 1, 0, 4)

			if inRange and strength > 0 and speed > 0 and #state.joints > 0 then
				if not state.clock then
					state.clock = (now * 0.72 * TAU + (tonumber(model:GetAttribute("FinPhase")) or 0)) % (TAU * 100)
				end
				state.clock = (state.clock + dt * 0.72 * TAU * speed) % (TAU * 100)

				for _, joint in ipairs(state.joints) do
					if joint.bone and joint.bone.Parent then
						local phase = state.clock * joint.rate + joint.phaseOffset
						local wave = math.sin(phase) + joint.lag * (math.cos(phase) - math.cos(2 * phase))
						joint.bone.Transform = CFrame.fromAxisAngle(joint.longAxis, joint.x * wave * strength)
							* CFrame.fromAxisAngle(joint.upAxis, joint.z * wave * strength)
					end
				end
				state.posed = true
			elseif state.posed then
				resetNeutral(state)
			end
		end
	end
end)
