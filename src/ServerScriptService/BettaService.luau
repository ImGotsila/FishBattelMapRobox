-- ServerScriptService/BettaService (ModuleScript)
-- Server-authoritative API for spawning 6-breed rigged Betta models, tinting patterns via
-- SurfaceAppearance (AlphaMode.Overlay) + MeshPart.Color, saving/reading DNA, changing presets,
-- and server-side genetic breeding.
--
-- Usage example (Server Script):
--   local Fish = require(game.ServerScriptService.BettaService)
--   local motherDNA = Fish.Genes.Founder("Halfmoon", "Ruby")
--   motherDNA.Body = {"Ruby", "Gold"}
--   local fatherDNA = Fish.Genes.Founder("DumboEar", "Sapphire")
--   fatherDNA.Body = {"Sapphire", "Jade"}
--   local mother = Fish.Spawn(motherDNA, CFrame.new(-6, 5, 0), workspace)
--   local father = Fish.Spawn(fatherDNA, CFrame.new(6, 5, 0), workspace)
--   local baby, babyDNA = Fish.Breed(mother, father, CFrame.new(0, 5, -7), workspace)

local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local SharedFolder = ReplicatedStorage:WaitForChild("Shared")
local BettaGenes = require(SharedFolder:WaitForChild("BettaGenes"))

local Fish = {
	Genes = BettaGenes,
}

local function assertServer(actionName: string)
	assert(RunService:IsServer(), "BettaService." .. actionName .. " must be called from the server")
end

local function findAssets(): Folder?
	local folder = ServerStorage:FindFirstChild("BettaAssets")
	if folder and folder:IsA("Folder") then
		return folder
	end
	return nil
end

local function requireAssets(): Folder
	return assert(
		findAssets(),
		"Missing ServerStorage.BettaAssets. Import the GLB models in Studio and run BettaAssetSetup.Install() in Edit mode first."
	)
end

local function hasValidSurface(inst: Instance?): boolean
	if not inst or not inst:IsA("SurfaceAppearance") then
		return false
	end
	-- Do not read inst.ColorMap at runtime (requires Plugin capability).
	-- BettaAssetSetup validates ColorMap in Edit mode and marks HasColorMap = true.
	return inst:GetAttribute("HasColorMap") ~= false
end

local function resolveDNAInput(source)
	if typeof(source) == "Instance" then
		return Fish.ReadDNA(source)
	elseif type(source) == "string" then
		return Fish.DecodeDNA(source)
	elseif type(source) == "table" then
		return BettaGenes.Clone(source)
	end
	error("Expected a Betta Model, DNA table, or DNA JSON string", 2)
end

-- Checks whether both the breed template and requested pattern SurfaceAppearance assets are ready.
-- If pattern is omitted, defaults to "Solid".
function Fish.Available(breed: string, pattern: string?): boolean
	if type(breed) ~= "string" then
		return false
	end
	local resolvedBreed = BettaGenes.MapGameSpeciesToBreed(breed)
	local resolvedPattern = pattern or "Solid"
	local assets = findAssets()
	if not assets then
		return false
	end
	local templates = assets:FindFirstChild("Templates")
	local looks = assets:FindFirstChild("Looks")
	if not (templates and looks) then
		return false
	end
	local template = templates:FindFirstChild(resolvedBreed)
	local breedLooks = looks:FindFirstChild(resolvedBreed)
	local patternFolder = breedLooks and breedLooks:FindFirstChild(resolvedPattern)
	if not (template and template:IsA("Model") and patternFolder) then
		return false
	end
	return hasValidSurface(patternFolder:FindFirstChild("Body"))
		and hasValidSurface(patternFolder:FindFirstChild("Fins"))
end

-- Returns an overview of which breeds and patterns are staged in ServerStorage.BettaAssets.
function Fish.GetAssetReport()
	local readyBreeds = {}
	local missingBreeds = {}
	local patternsByBreed = {}
	for _, breed in ipairs(BettaGenes.Breeds) do
		local readyPatterns = {}
		for _, pattern in ipairs(BettaGenes.Patterns) do
			if Fish.Available(breed, pattern) then
				table.insert(readyPatterns, pattern)
			end
		end
		patternsByBreed[breed] = readyPatterns
		if #readyPatterns > 0 then
			table.insert(readyBreeds, breed)
		else
			table.insert(missingBreeds, breed)
		end
	end
	return {
		ReadyBreeds = readyBreeds,
		MissingBreeds = missingBreeds,
		PatternsByBreed = patternsByBreed,
	}
end

function Fish.EncodeDNA(dna): string
	local validated = BettaGenes.Serialize(dna)
	return HttpService:JSONEncode(validated)
end

function Fish.DecodeDNA(raw)
	if type(raw) == "string" then
		local ok, decoded = pcall(function()
			return HttpService:JSONDecode(raw)
		end)
		assert(ok, "Invalid BettaDNA JSON: " .. tostring(decoded))
		return BettaGenes.Validate(decoded)
	end
	return BettaGenes.Clone(raw)
end

-- Reads and validates the DNA table stored on a fish Model (or JSON/table input).
function Fish.ReadDNA(fish)
	if typeof(fish) == "Instance" then
		local json = assert(fish:GetAttribute("BettaDNA"), "Fish model has no BettaDNA attribute: " .. fish:GetFullName())
		return Fish.DecodeDNA(json)
	end
	return Fish.DecodeDNA(fish)
end

-- Returns a DataStore-safe DNA table and its JSON string representation.
function Fish.SaveDNA(fishOrDNA)
	local dna = resolveDNAInput(fishOrDNA)
	return dna, Fish.EncodeDNA(dna)
end

-- Applies a DNA table to an existing spawned fish model of the same expressed breed.
-- Reuses staged SurfaceAppearance textures with AlphaMode.Overlay tinting instead of duplicating models per color.
function Fish.ApplyDNA(model: Model, dna)
	assertServer("ApplyDNA")
	assert(typeof(model) == "Instance" and model:IsA("Model"), "ApplyDNA expects a Model")
	local cleanDNA = BettaGenes.Clone(dna)
	local v = BettaGenes.Express(cleanDNA)

	assert(model:GetAttribute("Breed") == v.Breed, "Different morph (" .. tostring(model:GetAttribute("Breed")) .. " vs " .. v.Breed .. "); use Spawn with this DNA")

	local activePattern = v.Pattern
	assert(
		Fish.Available(v.Breed, activePattern),
		"Missing template or Looks_" .. v.Breed .. " for pattern '" .. activePattern .. "'. Import Models/" .. v.Breed .. ".glb and PatternBanks/Looks_" .. v.Breed .. ".glb then run BettaAssetSetup.Install()."
	)

	local folder = requireAssets().Looks[v.Breed][activePattern]
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("MeshPart") then
			local zone = part:GetAttribute("ColorZone") or BettaGenes.GetColorZone(part.Name)
			if zone == "Body" or zone == "Fin" or zone == "Accent" then
				local sa = part:FindFirstChildWhichIsA("SurfaceAppearance")
				local surfaceName = (zone == "Body") and "Body" or "Fins"
				if not sa or sa:GetAttribute("BettaPattern") ~= activePattern then
					local replacement = folder[surfaceName]:Clone()
					replacement.Name = "FishSurface"
					replacement:SetAttribute("BettaPattern", activePattern)
					if sa then
						sa:Destroy()
					end
					replacement.Parent = part
					sa = replacement
				end
				-- Note: AlphaMode = Enum.AlphaMode.Overlay is configured on staged templates in Edit mode
				-- by BettaAssetSetup.Install() because SurfaceAppearance.AlphaMode is read-only at runtime.
				sa.Color = v[zone]
				-- Secondary color shows through transparent regions of the RGBA Overlay texture
				part.Color = (zone == "Accent") and v.Fin or v.Accent
				part.Transparency = 0
			end
		end
	end

	model:SetAttribute("Pattern", activePattern)
	model:SetAttribute("BodyColor", v.Body)
	model:SetAttribute("FinColor", v.Fin)
	model:SetAttribute("AccentColor", v.Accent)
	model:SetAttribute("BettaDNA", Fish.EncodeDNA(cleanDNA))
	return model
end

-- Spawns a rigged 3D Betta model from a validated DNA table at the given CFrame and parent.
function Fish.Spawn(dna, pose: CFrame?, parent: Instance?): Model
	assertServer("Spawn")
	local cleanDNA = BettaGenes.Clone(dna)
	local v = BettaGenes.Express(cleanDNA)
	assert(
		Fish.Available(v.Breed, v.Pattern),
		"Import Models/" .. v.Breed .. ".glb and PatternBanks/Looks_" .. v.Breed .. ".glb and run BettaAssetSetup.Install() first (missing " .. v.Breed .. "/" .. v.Pattern .. ")"
	)

	local m = requireAssets().Templates[v.Breed]:Clone()
	local success, err = pcall(function()
		m.Name = v.Breed
		m:SetAttribute("Breed", v.Breed)
		m:SetAttribute("FinSpeed", 1)
		m:SetAttribute("FinStrength", 1)
		m:SetAttribute("FinPhase", Random.new():NextNumber(0, 2 * math.pi))
		m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
		Fish.ApplyDNA(m, cleanDNA)
		m:PivotTo(pose or CFrame.new())
		CollectionService:AddTag(m, "BettaSwimmer")
		m.Parent = parent or workspace
	end)
	if not success then
		m:Destroy()
		error(err, 2)
	end
	return m
end

-- Convenience helper: creates a founder fish directly from (breed, preset).
function Fish.SpawnPreset(breed: string, preset: string, pose: CFrame?, parent: Instance?)
	assertServer("SpawnPreset")
	local dna = BettaGenes.Founder(breed, preset)
	local model = Fish.Spawn(dna, pose, parent)
	return model, dna
end

-- Changes the color & pattern preset of an existing spawned fish while preserving its Morph alleles.
function Fish.SetPreset(model: Model, preset: string): Model
	assertServer("SetPreset")
	local old = Fish.ReadDNA(model)
	local dna = BettaGenes.Founder(old.Morph[1], preset)
	dna.Morph = { old.Morph[1], old.Morph[2] }
	return Fish.ApplyDNA(model, dna)
end

-- Adjusts per-fish client fin animation parameters (FinSpeed: 0..4, FinStrength: 0..2).
function Fish.SetFinMotion(model: Model, finSpeed: number?, finStrength: number?): Model
	assert(typeof(model) == "Instance" and model:IsA("Model"), "SetFinMotion expects a Model")
	if finSpeed ~= nil then
		model:SetAttribute("FinSpeed", math.clamp(finSpeed, 0, 4))
	end
	if finStrength ~= nil then
		model:SetAttribute("FinStrength", math.clamp(finStrength, 0, 2))
	end
	return model
end

-- Server-side genetic cross without spawning a 3D model (useful for profile/DataStore breeding tanks).
function Fish.BreedDNA(motherOrDNA, fatherOrDNA, rng)
	assertServer("BreedDNA")
	local motherDNA = resolveDNAInput(motherOrDNA)
	local fatherDNA = resolveDNAInput(fatherOrDNA)
	return BettaGenes.Cross(motherDNA, fatherDNA, rng)
end

-- Server-side breeding: crosses two parent fish (Models or DNA tables), spawns the child, and returns (childModel, childDNA).
function Fish.Breed(mother, father, pose: CFrame?, parent: Instance?, rng)
	assertServer("Breed")
	local childDNA = Fish.BreedDNA(mother, father, rng)
	local childModel = Fish.Spawn(childDNA, pose, parent)
	return childModel, childDNA
end

return Fish
