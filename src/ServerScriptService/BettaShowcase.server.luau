-- ServerScriptService/BettaShowcase (Script)
-- Spawns a complete demonstration gallery in Workspace.BettaColorShowcase when enabled via
-- BettaAssetSetup.Install(true) (or ServerStorage.BettaAssets:SetAttribute("ShowcaseEnabled", true)).
--
-- Demonstrates:
--   1. All 6 breeds x 2 presets = 12 fish covering all 12 required color presets
--      (Ruby, Sapphire, Jade, Koi, Orchid, Midnight, Copper, Glacier, Lotus, Mustard, Samurai, Solar)
--   2. Heterozygous breeding pair (Halfmoon Ruby/Gold x DumboEar Sapphire/Jade) + 4 offspring
--      showing inherited morph, blended body/fin/accent colors, and Marble > Butterfly > Solid dominance
--   3. Per-fish FinSpeed & FinStrength customization

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")

local BettaAssets = ServerStorage:FindFirstChild("BettaAssets")

-- ❌ PRODUCTION GUARD: Showcase is OFF by default.
-- To enable for QA only: set ServerStorage.BettaAssets attribute ShowcaseEnabled=true
-- AND ALSO set ShowcaseApproved=true (requires both flags to prevent accidental enable).
-- Never enable in production — fish spawn loose in the world at ShowcaseOrigin.
local function isShowcaseApproved(): boolean
	if BettaAssets == nil then return false end
	if BettaAssets:GetAttribute("ShowcaseEnabled") ~= true then return false end
	if BettaAssets:GetAttribute("ShowcaseApproved") ~= true then return false end
	-- Extra guard: origin must be explicitly set far from village (Z < -200)
	local origin = BettaAssets:GetAttribute("ShowcaseOrigin")
	if typeof(origin) ~= "Vector3" then return false end
	if origin.Z > -200 then
		warn("[BettaShowcase] ShowcaseOrigin Z=" .. tostring(origin.Z) .. " is too close to village (must be < -200). Showcase blocked.")
		return false
	end
	return true
end

if not isShowcaseApproved() then
	return
end

local Fish = require(ServerScriptService:WaitForChild("BettaService"))
if workspace:FindFirstChild("BettaColorShowcase") then
	return
end

local report = Fish.GetAssetReport()
if #report.ReadyBreeds == 0 then
	warn("[BettaShowcase] ShowcaseEnabled is true, but no Betta GLB models are staged in ServerStorage.BettaAssets yet.")
	return
end

local function attachLabel(fishModel: Model, titleText: string, detailText: string)
	local anchor = fishModel.PrimaryPart or fishModel:FindFirstChildWhichIsA("BasePart", true)
	if not anchor then
		return
	end
	local bb = Instance.new("BillboardGui")
	bb.Name = "ShowcaseLabel"
	bb.Size = UDim2.fromOffset(230, 56)
	bb.StudsOffset = Vector3.new(0, 3.2, 0)
	bb.MaxDistance = 90
	bb.AlwaysOnTop = false
	bb.Parent = anchor

	local bg = Instance.new("Frame")
	bg.Size = UDim2.fromScale(1, 1)
	bg.BackgroundColor3 = Color3.fromRGB(16, 26, 44)
	bg.BackgroundTransparency = 0.16
	bg.BorderSizePixel = 0
	bg.Parent = bb

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = bg

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -10, 0.48, 0)
	title.Position = UDim2.fromOffset(5, 2)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBold
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(255, 232, 140)
	title.Text = titleText
	title.Parent = bg

	local sub = Instance.new("TextLabel")
	sub.Size = UDim2.new(1, -10, 0.44, 0)
	sub.Position = UDim2.new(0, 5, 0.50, 0)
	sub.BackgroundTransparency = 1
	sub.Font = Enum.Font.GothamMedium
	sub.TextScaled = true
	sub.TextColor3 = Color3.fromRGB(205, 236, 255)
	sub.Text = detailText
	sub.Parent = bg
end

local showcaseOrigin = (BettaAssets and typeof(BettaAssets:GetAttribute("ShowcaseOrigin")) == "Vector3")
	and BettaAssets:GetAttribute("ShowcaseOrigin")
	or Vector3.new(0, 6, -52)

local parentFolder = Instance.new("Folder")
parentFolder.Name = "BettaColorShowcase"
parentFolder.Parent = workspace

-- 1) Spawn at least 2 fish per breed (12 fish covering all 6 breeds & all 12 color presets)
local breedPresetPairs = {
	{ "Ruby", "Sapphire" },
	{ "Jade", "Koi" },
	{ "Orchid", "Midnight" },
	{ "Copper", "Glacier" },
	{ "Lotus", "Mustard" },
	{ "Samurai", "Solar" },
}

local spawnedCatalog = {}
for i, breed in ipairs(Fish.Genes.Breeds) do
	local presets = breedPresetPairs[i]
	for j, preset in ipairs(presets) do
		local dna = Fish.Genes.Founder(breed, preset)
		local expressed = Fish.Genes.Express(dna)
		if Fish.Available(breed, expressed.Pattern) then
			local pos = showcaseOrigin + Vector3.new((i - 3.5) * 10, 0, -(j - 1) * 8)
			local fish = Fish.Spawn(dna, CFrame.new(pos), parentFolder)
			fish.Name = breed .. "_" .. preset
			-- Demonstrate per-fish FinSpeed & FinStrength controls on second row
			if j == 2 then
				Fish.SetFinMotion(fish, 1.35, 1.2)
			end
			attachLabel(fish, string.format("%s · %s", breed, preset), string.format("Pattern: %s | FinSpeed=%.2f", expressed.Pattern, fish:GetAttribute("FinSpeed") or 1))
			table.insert(spawnedCatalog, fish)
		end
	end
end

-- 2) Heterozygous Breeding Pair Example (exact API usage demonstration)
-- Mother: Halfmoon / Ruby with heterozygous Body {"Ruby", "Gold"}
-- Father: DumboEar / Sapphire with heterozygous Body {"Sapphire", "Jade"}
local motherBreed = Fish.Available("Halfmoon", "Solid") and "Halfmoon" or report.ReadyBreeds[1]
local fatherBreed = Fish.Available("DumboEar", "Butterfly") and "DumboEar" or report.ReadyBreeds[#report.ReadyBreeds]
local motherPreset = "Ruby"
local fatherPreset = Fish.Available(fatherBreed, "Butterfly") and "Sapphire" or "Copper"

local motherDNA = Fish.Genes.Founder(motherBreed, motherPreset)
motherDNA.Body = { "Ruby", "Gold" }

local fatherDNA = Fish.Genes.Founder(fatherBreed, fatherPreset)
fatherDNA.Body = { "Sapphire", "Jade" }

local breedOrigin = showcaseOrigin + Vector3.new(0, 0, -20)
local motherExp = Fish.Genes.Express(motherDNA)
local fatherExp = Fish.Genes.Express(fatherDNA)

if Fish.Available(motherExp.Breed, motherExp.Pattern) and Fish.Available(fatherExp.Breed, fatherExp.Pattern) then
	local mother = Fish.Spawn(motherDNA, CFrame.new(breedOrigin + Vector3.new(-6, 0, 0)), parentFolder)
	mother.Name = "BreedMother_" .. motherExp.Breed
	attachLabel(mother, "Mother: " .. motherExp.Breed, string.format("Body: %s/%s · %s", motherDNA.Body[1], motherDNA.Body[2], motherExp.Pattern))

	local father = Fish.Spawn(fatherDNA, CFrame.new(breedOrigin + Vector3.new(6, 0, 0)), parentFolder)
	father.Name = "BreedFather_" .. fatherExp.Breed
	attachLabel(father, "Father: " .. fatherExp.Breed, string.format("Body: %s/%s · %s", fatherDNA.Body[1], fatherDNA.Body[2], fatherExp.Pattern))

	print("[BettaShowcase] Mother DNA:", Fish.Genes.FormatDNA(motherDNA))
	print("[BettaShowcase] Father DNA:", Fish.Genes.FormatDNA(fatherDNA))

	-- Spawn a clutch of 4 offspring from the same heterozygous parents to demonstrate allele segregation
	local rng = Random.new(2026)
	for childIdx = 1, 4 do
		local xOff = (childIdx - 2.5) * 9
		local childPose = CFrame.new(breedOrigin + Vector3.new(xOff, 0, -9))
		local okBreed, childOrErr, childDNA = pcall(function()
			return Fish.Breed(mother, father, childPose, parentFolder, rng)
		end)
		if okBreed and childOrErr and childDNA then
			local childExp = Fish.Genes.Express(childDNA)
			childOrErr.Name = "Offspring_" .. tostring(childIdx) .. "_" .. childExp.Breed
			attachLabel(
				childOrErr,
				string.format("Offspring #%d (%s)", childIdx, childExp.Breed),
				string.format("Body:%s/%s · %s", childDNA.Body[1], childDNA.Body[2], childExp.Pattern)
			)
			print(string.format("[BettaShowcase] Offspring #%d DNA: %s", childIdx, Fish.Genes.FormatDNA(childDNA)))
		else
			warn(string.format("[BettaShowcase] Skipped Offspring #%d (missing pattern/breed asset): %s", childIdx, tostring(childOrErr)))
		end
	end
end

print(string.format("[BettaShowcase] Spawned %d catalog fish + breeding family at Workspace.BettaColorShowcase (origin: %s). Select a fish in Explorer and press F to focus.", #spawnedCatalog, tostring(showcaseOrigin)))
