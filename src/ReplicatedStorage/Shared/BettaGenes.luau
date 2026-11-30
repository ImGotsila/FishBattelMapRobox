-- ReplicatedStorage/Shared/BettaGenes (ModuleScript)
-- Shared two-allele genetics, color palette, 12 presets, game-rule pattern dominance,
-- and canonical MeshPart / ColorZone / Bone definitions for all 6 Betta breeds.
-- Note: Breeding rolls and fish spawning are executed authoritatively on the server (BettaService / BettaManager).

local G = {}

-- 6 canonical Betta model breeds matching Models/<Breed>.glb and PatternBanks/Looks_<Breed>.glb
G.Breeds = { "Plakat", "Halfmoon", "Crowntail", "DumboEar", "DoubleTail", "GiantPlakat" }

-- Supported texture pattern layers (reuses original textures tinted via SurfaceAppearance.Color + MeshPart.Color)
G.Patterns = { "Solid", "Butterfly", "Marble" }

-- [GAME RULE] ลำดับความเด่นของลายสำหรับกติกาในเกม (ไม่ใช่พันธุศาสตร์ปลากัดตามธรรมชาติจริง)
-- เรียงจากเด่นที่สุด -> อ่อนที่สุด: Marble > Butterfly > Solid
-- หากต้องการเปลี่ยนกติกาความเด่นของลายในอนาคต ให้สลับลำดับในตาราง G.PatternDominance นี้เพียงจุดเดียว
G.PatternDominance = { "Marble", "Butterfly", "Solid" }

-- Five independent two-allele gene loci
G.Loci = { "Morph", "Body", "Fin", "Accent", "Pattern" }

-- Base color alleles (add new colors here without editing any 3D model or texture)
G.Colors = {
	Ruby = Color3.fromRGB(205, 40, 68),
	Rose = Color3.fromRGB(242, 129, 182),
	Pearl = Color3.fromRGB(238, 235, 221),
	Sapphire = Color3.fromRGB(70, 126, 234),
	Navy = Color3.fromRGB(52, 65, 108),
	Ice = Color3.fromRGB(167, 221, 240),
	Jade = Color3.fromRGB(85, 196, 156),
	Teal = Color3.fromRGB(38, 157, 166),
	Gold = Color3.fromRGB(241, 181, 71),
	Coral = Color3.fromRGB(241, 121, 91),
	Violet = Color3.fromRGB(170, 124, 224),
	Plum = Color3.fromRGB(129, 74, 148),
	Copper = Color3.fromRGB(189, 121, 83),
	Wine = Color3.fromRGB(162, 60, 88),
	Graphite = Color3.fromRGB(85, 92, 106),
}

-- Ordered list of the 12 default color presets
G.PresetOrder = {
	"Ruby",
	"Sapphire",
	"Jade",
	"Koi",
	"Orchid",
	"Midnight",
	"Copper",
	"Glacier",
	"Lotus",
	"Mustard",
	"Samurai",
	"Solar",
}

-- Each preset defines { BodyColorAllele, FinColorAllele, AccentColorAllele, PatternAllele }
G.Presets = {
	Ruby = { "Ruby", "Rose", "Pearl", "Solid" },
	Sapphire = { "Sapphire", "Navy", "Ice", "Butterfly" },
	Jade = { "Jade", "Teal", "Gold", "Butterfly" },
	Koi = { "Pearl", "Coral", "Ruby", "Marble" },
	Orchid = { "Violet", "Rose", "Pearl", "Butterfly" },
	Midnight = { "Navy", "Plum", "Ice", "Marble" },
	Copper = { "Copper", "Wine", "Gold", "Solid" },
	Glacier = { "Ice", "Teal", "Pearl", "Butterfly" },
	Lotus = { "Rose", "Pearl", "Plum", "Marble" },
	Mustard = { "Teal", "Gold", "Navy", "Butterfly" },
	Samurai = { "Graphite", "Wine", "Pearl", "Marble" },
	Solar = { "Gold", "Coral", "Copper", "Solid" },
}

-- Standard MeshPart names verified against Reference/Betta_Parts.csv and Models/*.glb
-- DoubleTail replaces "Tail" with "TailUpper" and "TailLower" (18 parts instead of 17).
G.BasicParts = {
	"Body",
	"Dorsal",
	"Anal",
	"Pectoral_L",
	"Pectoral_R",
	"Pelvic_L",
	"Pelvic_R",
	"Gill_L",
	"Gill_R",
	"Eye_L",
	"Eye_R",
	"Nostril_L",
	"Nostril_R",
	"MouthLine",
	"UpperLip",
	"LowerLip",
}

G.AnchorBones = { "RestRoot", "FaceAnchor" }

-- Mapping between existing BettaGame_MVP species keys and the 6 GLB model breeds + default presets
G.SpeciesToBreed = {
	Plakat = "Plakat",
	Halfmoon = "Halfmoon",
	Crowntail = "Crowntail",
	DumboEar = "DumboEar",
	DoubleTail = "DoubleTail",
	GiantPlakat = "GiantPlakat",
	Giant = "GiantPlakat",
	Koi = "Plakat",
	KoiGalaxy = "Halfmoon",
	DragonScale = "Plakat",
}

G.SpeciesDefaultPreset = {
	Plakat = "Ruby",
	Halfmoon = "Sapphire",
	Crowntail = "Jade",
	DumboEar = "Orchid",
	DoubleTail = "Lotus",
	GiantPlakat = "Midnight",
	Giant = "Midnight",
	Koi = "Koi",
	KoiGalaxy = "Midnight",
	DragonScale = "Solar",
}

G.BreedToGameSpecies = {
	Plakat = "Plakat",
	Halfmoon = "Halfmoon",
	Crowntail = "Crowntail",
	DumboEar = "DumboEar",
	DoubleTail = "DoubleTail",
	GiantPlakat = "Giant",
}

local function indexOf(value: string, list: { string }): number?
	for i, item in ipairs(list) do
		if value == item then
			return i
		end
	end
	return nil
end

function G.GetColorZone(partName: string): string
	if partName == "Body" then
		return "Body"
	end
	if string.match(partName, "^Gill_") or string.match(partName, "^Pelvic_") then
		return "Accent"
	end
	if string.match(partName, "^Tail") or string.match(partName, "^Pectoral_") or partName == "Dorsal" or partName == "Anal" then
		return "Fin"
	end
	return "Fixed"
end

function G.GetExpectedParts(breed: string): { string }
	local parts = table.clone(G.BasicParts)
	if breed == "DoubleTail" then
		table.insert(parts, "TailUpper")
		table.insert(parts, "TailLower")
	else
		table.insert(parts, "Tail")
	end
	return parts
end

function G.GetMovableFinParts(breed: string): { string }
	if breed == "DoubleTail" then
		return {
			"TailUpper",
			"TailLower",
			"Dorsal",
			"Anal",
			"Pectoral_L",
			"Pectoral_R",
			"Pelvic_L",
			"Pelvic_R",
		}
	end
	return {
		"Tail",
		"Dorsal",
		"Anal",
		"Pectoral_L",
		"Pectoral_R",
		"Pelvic_L",
		"Pelvic_R",
	}
end

function G.GetExpectedBones(breed: string): { string }
	local bones = table.clone(G.AnchorBones)
	for _, finPart in ipairs(G.GetMovableFinParts(breed)) do
		table.insert(bones, finPart .. "_Base")
		table.insert(bones, finPart .. "_Tip")
	end
	return bones
end

function G.MapGameSpeciesToBreed(speciesKey: string?): string
	if type(speciesKey) == "string" then
		if indexOf(speciesKey, G.Breeds) then
			return speciesKey
		end
		local mapped = G.SpeciesToBreed[speciesKey]
		if mapped then
			return mapped
		end
	end
	return "Plakat"
end

function G.DefaultPresetForSpecies(speciesKey: string?): string
	if type(speciesKey) == "string" then
		local preset = G.SpeciesDefaultPreset[speciesKey]
		if preset and G.Presets[preset] then
			return preset
		end
	end
	return "Ruby"
end

function G.MapBreedToGameSpecies(breed: string?): string
	if type(breed) == "string" and G.BreedToGameSpecies[breed] then
		return G.BreedToGameSpecies[breed]
	end
	return "Plakat"
end

function G.ResolvePattern(alleleA: string, alleleB: string): string
	local rankA = indexOf(alleleA, G.PatternDominance)
	local rankB = indexOf(alleleB, G.PatternDominance)
	assert(rankA, "Unknown pattern allele: " .. tostring(alleleA))
	assert(rankB, "Unknown pattern allele: " .. tostring(alleleB))
	-- Smaller index in G.PatternDominance means higher dominance (default: 1=Marble > 2=Butterfly > 3=Solid)
	return G.PatternDominance[math.min(rankA, rankB)]
end

function G.Validate(dna)
	assert(type(dna) == "table", "DNA must be a table")
	for _, locus in ipairs(G.Loci) do
		local pair = dna[locus]
		assert(type(pair) == "table" and #pair == 2, "Missing allele pair: " .. locus)
		for i = 1, 2 do
			local value = pair[i]
			if locus == "Morph" then
				assert(type(value) == "string" and indexOf(value, G.Breeds), "Unknown morph allele: " .. tostring(value))
			elseif locus == "Pattern" then
				assert(type(value) == "string" and indexOf(value, G.Patterns) and indexOf(value, G.PatternDominance), "Unknown pattern allele: " .. tostring(value))
			else
				assert(type(value) == "string" and G.Colors[value] ~= nil, "Unknown color allele: " .. tostring(value))
			end
		end
	end
	return dna
end

function G.IsValid(dna): boolean
	local ok = pcall(G.Validate, dna)
	return ok
end

function G.Clone(dna)
	G.Validate(dna)
	local copy = {}
	for _, locus in ipairs(G.Loci) do
		copy[locus] = { dna[locus][1], dna[locus][2] }
	end
	return copy
end

function G.Serialize(dna)
	return G.Clone(dna)
end

function G.Deserialize(raw)
	if type(raw) ~= "table" then
		return nil
	end
	local copy = {}
	for _, locus in ipairs(G.Loci) do
		local pair = raw[locus]
		if type(pair) ~= "table" or #pair ~= 2 then
			return nil
		end
		copy[locus] = { pair[1], pair[2] }
	end
	if not G.IsValid(copy) then
		return nil
	end
	return copy
end

function G.Founder(breed: string, preset: string)
	local resolvedBreed = G.MapGameSpeciesToBreed(breed)
	assert(indexOf(breed, G.Breeds) or G.SpeciesToBreed[breed], "Unknown morph/breed: " .. tostring(breed))
	local p = assert(G.Presets[preset], "Unknown preset: " .. tostring(preset))
	return G.Validate({
		Morph = { resolvedBreed, resolvedBreed },
		Body = { p[1], p[1] },
		Fin = { p[2], p[2] },
		Accent = { p[3], p[3] },
		Pattern = { p[4], p[4] },
	})
end

function G.Cross(motherDNA, fatherDNA, rng)
	G.Validate(motherDNA)
	G.Validate(fatherDNA)
	local generator = rng or Random.new()
	local baby = {}
	for _, locus in ipairs(G.Loci) do
		local fromMother = motherDNA[locus][generator:NextInteger(1, 2)]
		local fromFather = fatherDNA[locus][generator:NextInteger(1, 2)]
		baby[locus] = { fromMother, fromFather }
		-- Randomize allele slot order so Morph[1] (expressed breed) is a fair 50/50 while retaining both alleles.
		if generator:NextInteger(0, 1) == 1 then
			baby[locus][1], baby[locus][2] = baby[locus][2], baby[locus][1]
		end
	end
	return baby
end

function G.Express(dna)
	G.Validate(dna)
	local function mixColor(pair: { string }): Color3
		return G.Colors[pair[1]]:Lerp(G.Colors[pair[2]], 0.5)
	end
	local pattern = G.ResolvePattern(dna.Pattern[1], dna.Pattern[2])
	return {
		Breed = dna.Morph[1],
		Pattern = pattern,
		Body = mixColor(dna.Body),
		Fin = mixColor(dna.Fin),
		Accent = mixColor(dna.Accent),
	}
end

function G.Color3ToRGBTable(c: Color3): { R: number, G: number, B: number }
	return {
		R = math.clamp(math.round(c.R * 255), 0, 255),
		G = math.clamp(math.round(c.G * 255), 0, 255),
		B = math.clamp(math.round(c.B * 255), 0, 255),
	}
end

function G.FormatDNA(dna): string
	G.Validate(dna)
	local v = G.Express(dna)
	return string.format(
		"Breed=%s (%s/%s) | Pattern=%s (%s/%s) | Body=%s/%s | Fin=%s/%s | Accent=%s/%s",
		v.Breed,
		dna.Morph[1],
		dna.Morph[2],
		v.Pattern,
		dna.Pattern[1],
		dna.Pattern[2],
		dna.Body[1],
		dna.Body[2],
		dna.Fin[1],
		dna.Fin[2],
		dna.Accent[1],
		dna.Accent[2]
	)
end

return G
