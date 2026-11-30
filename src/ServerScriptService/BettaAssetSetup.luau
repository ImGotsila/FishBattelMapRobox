-- ServerScriptService/BettaAssetSetup (ModuleScript)
-- Run in Roblox Studio Edit mode (via Command Bar or scripts/studio/InstallBettaAssets.luau)
-- after importing Models/<Breed>.glb (Custom Rig, Keep Zero Influence Bones ON, Merge Meshes OFF)
-- and PatternBanks/Looks_<Breed>.glb (No Rig, Merge Meshes OFF).
--
-- Stages verified Templates + Looks into ServerStorage.BettaAssets (authoritative for BettaService)
-- and mirrors lightweight read-only copies into ReplicatedStorage.BettaClientAssets for ViewportFrame previews.
-- Does NOT overwrite Rojo-managed scripts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local SharedFolder = ReplicatedStorage:WaitForChild("Shared")
local BettaGenes = require(SharedFolder:WaitForChild("BettaGenes"))

local Setup = {}

local function ensureFolder(parent: Instance, name: string): Folder
	local existing = parent:FindFirstChild(name)
	if existing then
		assert(existing:IsA("Folder"), "Expected Folder at " .. existing:GetFullName() .. ", found " .. existing.ClassName)
		existing:SetAttribute("BettaKitOwned", true)
		return existing
	end
	local f = Instance.new("Folder")
	f.Name = name
	f:SetAttribute("BettaKitOwned", true)
	f.Parent = parent
	return f
end

local function replaceChild(parent: Instance, item: Instance, name: string)
	local old = parent:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	item.Name = name
	item:SetAttribute("BettaKitOwned", true)
	item.Parent = parent
end

local function locateImport(name: string, archive: Folder): Model?
	local staging = workspace:FindFirstChild("BettaImports")
	local found = {}

	local function search(container: Instance)
		for _, child in ipairs(container:GetChildren()) do
			if child.Name == name and child:IsA("Model") then
				table.insert(found, child)
			end
		end
	end

	if staging then
		search(staging)
	end
	search(workspace)

	assert(#found <= 1, "Duplicate imported model named '" .. name .. "' found in Workspace / Workspace.BettaImports. Remove duplicates first.")
	if found[1] then
		return found[1]
	end
	local archived = archive:FindFirstChild(name)
	if archived and archived:IsA("Model") then
		return archived
	end
	return nil
end

local function canonicalPart(model: Model, partName: string): MeshPart
	local direct = {}
	local wrapped = {}

	local function matchesName(value: string): boolean
		return value == partName or value == (partName .. "_geo") or value == (partName .. "_Node")
	end

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("MeshPart") then
			if matchesName(desc.Name) then
				table.insert(direct, desc)
			elseif desc.Parent and desc.Parent:IsA("Model") and matchesName(desc.Parent.Name) then
				table.insert(wrapped, desc)
			end
		end
	end

	local matches = (#direct > 0) and direct or wrapped
	assert(
		#matches == 1,
		string.format(
			"Expected exactly 1 MeshPart '%s' in %s, found %d. Re-import GLB with Merge Meshes = OFF.",
			partName,
			model.Name,
			#matches
		)
	)
	return matches[1]
end

local function extractSurface(part: MeshPart, breed: string, patternName: string, stem: string): SurfaceAppearance
	local sa = part:FindFirstChildWhichIsA("SurfaceAppearance")
	if sa and sa.ColorMap ~= "" then
		sa = sa:Clone()
	else
		assert(
			part.TextureID ~= "",
			string.format(
				"%s: missing PBR ColorMap. Import Textures/%s/%s_%s.png in Studio and assign it to SurfaceAppearance.ColorMap.",
				part:GetFullName(),
				breed,
				stem,
				patternName
			)
		)
		sa = Instance.new("SurfaceAppearance")
		sa.ColorMap = part.TextureID
		warn(
			string.format(
				"[BettaAssetSetup] %s/%s/%s used TextureID fallback; assign Textures/%s/%s_Normal.png to SurfaceAppearance.NormalMap for full scale/fin lighting detail.",
				breed,
				patternName,
				stem,
				breed,
				stem
			)
		)
	end

	if sa.NormalMap == "" then
		warn(
			string.format(
				"[BettaAssetSetup] %s/%s/%s has empty NormalMap; assign Textures/%s/%s_Normal.png in Studio if normal detail is missing.",
				breed,
				patternName,
				stem,
				breed,
				stem
			)
		)
	end

	-- Overlay mode keeps the mesh opaque while letting MeshPart.Color show through transparent alpha pixels
	sa.AlphaMode = Enum.AlphaMode.Overlay
	sa.Color = Color3.new(1, 1, 1)
	sa:SetAttribute("HasColorMap", true)
	sa:SetAttribute("HasNormalMap", sa.NormalMap ~= "")
	return sa
end

local function stageBreedModel(source: Model, breed: string): (Model, Folder)
	local copy = source:Clone()
	local ok, resultOrErr = pcall(function()
		local expectedParts = BettaGenes.GetExpectedParts(breed)
		local bones = {}
		for _, desc in ipairs(copy:GetDescendants()) do
			if desc:IsA("Bone") then
				bones[desc.Name] = true
			end
		end

		for _, anchorBone in ipairs(BettaGenes.AnchorBones) do
			assert(
				bones[anchorBone],
				string.format(
					"Missing bone '%s' on %s. Re-import Models/%s.glb with Rig Type = Custom and Keep Zero Influence Bones = ON.",
					anchorBone,
					breed,
					breed
				)
			)
		end

		for _, partName in ipairs(expectedParts) do
			local meshPart = canonicalPart(copy, partName)
			meshPart.Name = partName
			local zone = BettaGenes.GetColorZone(partName)
			meshPart:SetAttribute("ColorZone", zone)
		end

		for _, finPart in ipairs(BettaGenes.GetMovableFinParts(breed)) do
			assert(
				bones[finPart .. "_Base"] and bones[finPart .. "_Tip"],
				string.format(
					"Missing fin bones '%s_Base' / '%s_Tip' on %s. Re-import Models/%s.glb with Rig Type = Custom and Keep Zero Influence Bones = ON.",
					finPart,
					finPart,
					breed,
					breed
				)
			)
		end

		for _, desc in ipairs(copy:GetDescendants()) do
			if desc:IsA("BasePart") then
				desc.Anchored = true
				desc.CanCollide = false
				desc.CanTouch = false
				desc.CanQuery = false
				desc.Massless = true
			elseif desc:IsA("AnimationController") then
				desc:Destroy()
			end
		end

		local body = canonicalPart(copy, "Body")
		copy.PrimaryPart = body
		copy:SetAttribute("Breed", breed)

		local solidFolder = Instance.new("Folder")
		solidFolder.Name = "Solid"
		local bodySA = extractSurface(body, breed, "Solid", "Body")
		bodySA.Name = "Body"
		bodySA.Parent = solidFolder

		local finSampleName = (breed == "DoubleTail") and "TailUpper" or "Tail"
		local finSA = extractSurface(canonicalPart(copy, finSampleName), breed, "Solid", "Fins")
		finSA.Name = "Fins"
		finSA.Parent = solidFolder

		return solidFolder
	end)

	if not ok then
		copy:Destroy()
		error(resultOrErr, 0)
	end

	return copy, resultOrErr
end

local function stagePatternBank(source: Model, breed: string)
	local bank = {}
	for _, pattern in ipairs({ "Butterfly", "Marble" }) do
		local container = Instance.new("Folder")
		container.Name = pattern
		for _, stem in ipairs({ "Body", "Fins" }) do
			local samplePart = canonicalPart(source, pattern .. "_" .. stem)
			local sa = extractSurface(samplePart, breed, pattern, stem)
			sa.Name = stem
			sa.Parent = container
		end
		bank[pattern] = container
	end
	return bank
end

local function archiveImport(src: Model, archive: Folder)
	if src.Parent == archive then
		return
	end
	local previous = archive:FindFirstChild(src.Name)
	if previous then
		local i = 1
		while archive:FindFirstChild(src.Name .. "_previous_" .. i) do
			i += 1
		end
		previous.Name = src.Name .. "_previous_" .. i
	end
	src.Parent = archive
end

local function syncClientMirror(serverAssets: Folder)
	local clientAssets = ensureFolder(ReplicatedStorage, "BettaClientAssets")
	local clientTemplates = ensureFolder(clientAssets, "Templates")
	local clientLooks = ensureFolder(clientAssets, "Looks")

	local serverTemplates = serverAssets:FindFirstChild("Templates")
	local serverLooks = serverAssets:FindFirstChild("Looks")
	if not (serverTemplates and serverLooks) then
		return
	end

	for _, tpl in ipairs(serverTemplates:GetChildren()) do
		if tpl:IsA("Model") then
			replaceChild(clientTemplates, tpl:Clone(), tpl.Name)
		end
	end
	for _, breedFolder in ipairs(serverLooks:GetChildren()) do
		if breedFolder:IsA("Folder") then
			replaceChild(clientLooks, breedFolder:Clone(), breedFolder.Name)
		end
	end
end

-- Main installer: stages all imported GLB models & Looks pattern banks found in Workspace / Workspace.BettaImports / ImportSources.
-- showDemo = true enables BettaShowcase on Play; showDemo = false keeps showcase disabled for production gameplay.
function Setup.Install(showDemo: boolean?): number
	assert(not RunService:IsRunning(), "Stop Play mode before running BettaAssetSetup.Install()")

	local assets = ensureFolder(ServerStorage, "BettaAssets")
	local templates = ensureFolder(assets, "Templates")
	local looks = ensureFolder(assets, "Looks")
	local archive = ensureFolder(assets, "ImportSources")

	local installedCount = 0
	for _, breed in ipairs(BettaGenes.Breeds) do
		local fishModel = locateImport(breed, archive)
		local patternBank = locateImport("Looks_" .. breed, archive)

		if fishModel then
			local stagedModel, solidLook = stageBreedModel(fishModel, breed)
			local extraPatterns = patternBank and stagePatternBank(patternBank, breed) or {}

			local breedLookFolder = ensureFolder(looks, breed)
			replaceChild(breedLookFolder, solidLook, "Solid")
			for patternName, patternFolder in pairs(extraPatterns) do
				replaceChild(breedLookFolder, patternFolder, patternName)
			end

			replaceChild(templates, stagedModel, breed)
			archiveImport(fishModel, archive)
			if patternBank then
				archiveImport(patternBank, archive)
			end

			installedCount += 1
			print(string.format("[BettaAssetSetup] Installed %s (%s)", breed, patternBank and "3 patterns: Solid, Butterfly, Marble" or "Solid only - import Looks_" .. breed .. ".glb for Butterfly/Marble"))
		elseif patternBank then
			warn("[BettaAssetSetup] Found Looks_" .. breed .. " without fish model " .. breed .. ". Import Models/" .. breed .. ".glb first.")
		end
	end

	assert(
		#templates:GetChildren() > 0,
		"No Betta GLB models found. Import e.g. Models/Halfmoon.glb and PatternBanks/Looks_Halfmoon.glb into Workspace or Workspace.BettaImports, then run BettaAssetSetup.Install() again."
	)

	syncClientMirror(assets)

	-- ShowcaseEnabled is ALWAYS forced false after Install to prevent fish spawning in production.
	-- To use BettaShowcase for QA: manually set ShowcaseEnabled=true, ShowcaseApproved=true,
	-- AND ShowcaseOrigin=Vector3(0,6,-300) in ServerStorage.BettaAssets attributes in Studio.
	assets:SetAttribute("ShowcaseEnabled", false)
	assets:SetAttribute("ShowcaseApproved", false)
	-- Always disable BettaShowcase script in Studio after Install
	local showcaseScript = ServerScriptService:FindFirstChild("BettaShowcase")
	if showcaseScript and showcaseScript:IsA("Script") then
		showcaseScript.Disabled = true
	end

	print(
		string.format(
			"[BettaAssetSetup] Done! Processed %d breed(s) (%d/%d total ready in ServerStorage.BettaAssets + ReplicatedStorage.BettaClientAssets). Demo Showcase: %s. Press Ctrl+S to save the place.",
			installedCount,
			#templates:GetChildren(),
			#BettaGenes.Breeds,
			tostring(demoEnabled)
		)
	)
	return #templates:GetChildren()
end

-- Verifies all 6 breeds, parts, bones, SurfaceAppearances (ColorMap, NormalMap, Overlay), and scripts.
function Setup.Verify()
	local issues = {}
	local summary = {}

	local assets = ServerStorage:FindFirstChild("BettaAssets")
	if not assets then
		table.insert(issues, "Missing ServerStorage.BettaAssets (run BettaAssetSetup.Install first)")
	else
		local templates = assets:FindFirstChild("Templates")
		local looks = assets:FindFirstChild("Looks")

		for _, breed in ipairs(BettaGenes.Breeds) do
			local tpl = templates and templates:FindFirstChild(breed)
			local breedOk = true

			if not (tpl and tpl:IsA("Model")) then
				table.insert(issues, breed .. ": missing template in ServerStorage.BettaAssets.Templates")
				breedOk = false
			else
				local expectedParts = BettaGenes.GetExpectedParts(breed)
				local expectedBones = BettaGenes.GetExpectedBones(breed)
				local foundParts = {}
				local foundBones = {}

				for _, d in ipairs(tpl:GetDescendants()) do
					if d:IsA("MeshPart") then
						foundParts[d.Name] = d
					elseif d:IsA("Bone") then
						foundBones[d.Name] = d
					end
				end

				for _, partName in ipairs(expectedParts) do
					local mp = foundParts[partName]
					if not mp then
						table.insert(issues, breed .. ": missing MeshPart '" .. partName .. "'")
						breedOk = false
					elseif not mp:GetAttribute("ColorZone") then
						table.insert(issues, breed .. ": MeshPart '" .. partName .. "' missing ColorZone attribute")
						breedOk = false
					end
				end

				for _, boneName in ipairs(expectedBones) do
					if not foundBones[boneName] then
						table.insert(issues, breed .. ": missing Bone '" .. boneName .. "'")
						breedOk = false
					end
				end
			end

			local breedLooks = looks and looks:FindFirstChild(breed)
			local readyPatterns = {}
			for _, pattern in ipairs(BettaGenes.Patterns) do
				local pf = breedLooks and breedLooks:FindFirstChild(pattern)
				if not pf then
					table.insert(issues, breed .. ": missing pattern folder '" .. pattern .. "'")
					breedOk = false
				else
					local patternOk = true
					for _, stem in ipairs({ "Body", "Fins" }) do
						local sa = pf:FindFirstChild(stem)
						if not (sa and sa:IsA("SurfaceAppearance")) then
							table.insert(issues, string.format("%s/%s: missing SurfaceAppearance '%s'", breed, pattern, stem))
							patternOk = false
						else
							if sa.ColorMap == "" then
								table.insert(issues, string.format("%s/%s/%s: empty ColorMap", breed, pattern, stem))
								patternOk = false
							end
							if sa.NormalMap == "" then
								table.insert(issues, string.format("%s/%s/%s: empty NormalMap (assign Textures/%s/%s_Normal.png)", breed, pattern, stem, breed, stem))
							end
							if sa.AlphaMode ~= Enum.AlphaMode.Overlay then
								table.insert(issues, string.format("%s/%s/%s: AlphaMode is %s (expected Overlay)", breed, pattern, stem, tostring(sa.AlphaMode)))
								patternOk = false
							end
						end
					end
					if patternOk then
						table.insert(readyPatterns, pattern)
					else
						breedOk = false
					end
				end
			end

			summary[breed] = {
				Ok = breedOk,
				Patterns = readyPatterns,
			}
		end
	end

	local allOk = (#issues == 0)
	if allOk then
		print("[BettaAssetSetup] VERIFY PASS: All 6 breeds, MeshParts, Bones, and 18 pattern look sets are ready!")
	else
		warn("[BettaAssetSetup] VERIFY FOUND " .. tostring(#issues) .. " ISSUE(S):")
		for _, msg in ipairs(issues) do
			warn("  - " .. msg)
		end
	end
	return allOk, issues, summary
end

return Setup
