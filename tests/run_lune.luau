-- Standalone smoke tests for modules that do not require Roblox services.
-- Lune supplies Luau; this deterministic Random stub exercises quest selection rules.

local randomStub = {}
function randomStub.new(seed)
	local state = (math.floor(seed or 1) % 2147483646) + 1
	return {
		NextInteger = function(_, low, high)
			state = (state * 48271) % 2147483647
			return low + (state % (high - low + 1))
		end,
		NextNumber = function(_, low, high)
			state = (state * 48271) % 2147483647
			local u = state / 2147483647
			if low and high then
				return low + u * (high - low)
			end
			return u
		end,
	}
end

local color3MT = {}
color3MT.__index = color3MT
function color3MT:Lerp(other, alpha)
	return setmetatable({
		R = self.R + (other.R - self.R) * alpha,
		G = self.G + (other.G - self.G) * alpha,
		B = self.B + (other.B - self.B) * alpha,
	}, color3MT)
end

Color3 = {
	fromRGB = function(r, g, b)
		return setmetatable({ R = r / 255, G = g / 255, B = b / 255 }, color3MT)
	end,
	new = function(r, g, b)
		return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, color3MT)
	end,
}

Random = randomStub

local BettaConfig = require("../src/ReplicatedStorage/Shared/BettaConfig")
local BettaGenes = require("../src/ReplicatedStorage/Shared/BettaGenes")
local StatsCalculator = require("../src/ReplicatedStorage/Shared/StatsCalculator")

local passed = 0
local function check(condition, message)
	if not condition then
		error("FAIL: " .. message, 2)
	end
	passed += 1
end

local level, xp = StatsCalculator.addXp(1, 0, 1500)
check(level == 2 and xp == 500, "XP threshold and carry-over")
level = StatsCalculator.addXp(99, 0, 10 ^ 9)
check(level == StatsCalculator.MAX_LEVEL, "maximum level")
level, xp = StatsCalculator.addXp(3, 10, -500)
check(level == 3 and xp == 10, "negative XP is ignored")
check(StatsCalculator.winRate(0, 0) == 0, "empty win rate")
check(StatsCalculator.winRate(3, 1) == 0.75, "win rate ratio")

check(BettaConfig.GetDayIndex(0) == 0, "day index before reset")
check(BettaConfig.GetDayIndex(61200) == 1, "day index at Thailand midnight")
check(BettaConfig.GetSecondsUntilReset(0) == 61200, "seconds to Thailand midnight")

local tierPlan = { "Hard", "Medium", "Easy", "Easy" }
for day = 20000, 20100 do
	local first = BettaConfig.GetDailyQuestSet(day)
	local second = BettaConfig.GetDailyQuestSet(day)
	check(#first == BettaConfig.DailyQuest.Count, "daily quest count for day " .. day)
	local usedEvents = {}
	for index, questKey in ipairs(first) do
		check(questKey == second[index], "same day returns same quests")
		local quest = BettaConfig.Quests[questKey]
		check(quest ~= nil and quest.Tier == tierPlan[index], "quest tier for day " .. day)
		check(not usedEvents[quest.Event], "events are unique for day " .. day)
		usedEvents[quest.Event] = true
	end
end

-- BettaGenes tests: 6 breeds, 12 presets, part/bone schema, Marble > Butterfly > Solid, heterozygous cross & persistence
check(#BettaGenes.Breeds == 6, "6 canonical Betta breeds")
check(#BettaGenes.PresetOrder == 12, "12 required color presets")
for _, breed in ipairs(BettaGenes.Breeds) do
	local parts = BettaGenes.GetExpectedParts(breed)
	local bones = BettaGenes.GetExpectedBones(breed)
	if breed == "DoubleTail" then
		check(#parts == 18, "DoubleTail has 18 MeshParts (TailUpper + TailLower)")
		check(#bones == 18, "DoubleTail has 18 Bones (TailUpper/TailLower Base & Tip)")
	else
		check(#parts == 17, breed .. " has 17 MeshParts")
		check(#bones == 16, breed .. " has 16 Bones")
	end
end

for _, presetName in ipairs(BettaGenes.PresetOrder) do
	local founder = BettaGenes.Founder("Halfmoon", presetName)
	local serialized = BettaGenes.Serialize(founder)
	local reloaded = BettaGenes.Deserialize(serialized)
	check(reloaded ~= nil, "DNA round-trip for preset " .. presetName)
	local exp = BettaGenes.Express(reloaded)
	check(exp.Breed == "Halfmoon" and exp.Pattern == BettaGenes.Presets[presetName][4], "Express founder " .. presetName)
end

-- Game-rule pattern dominance: Marble > Butterfly > Solid
check(BettaGenes.ResolvePattern("Marble", "Solid") == "Marble", "Marble > Solid")
check(BettaGenes.ResolvePattern("Solid", "Marble") == "Marble", "Solid vs Marble -> Marble")
check(BettaGenes.ResolvePattern("Marble", "Butterfly") == "Marble", "Marble > Butterfly")
check(BettaGenes.ResolvePattern("Butterfly", "Solid") == "Butterfly", "Butterfly > Solid")
check(BettaGenes.ResolvePattern("Solid", "Solid") == "Solid", "Solid + Solid -> Solid")

-- Heterozygous parents produce varied offspring in the same clutch & blend colors via Lerp
local motherDNA = BettaGenes.Founder("Halfmoon", "Ruby")
motherDNA.Body = { "Ruby", "Gold" }
local fatherDNA = BettaGenes.Founder("DumboEar", "Sapphire")
fatherDNA.Body = { "Sapphire", "Jade" }

local seenBodyPairs = {}
local seenBreeds = {}
local breedRng = Random.new(12345)
for _ = 1, 40 do
	local baby = BettaGenes.Cross(motherDNA, fatherDNA, breedRng)
	local exp = BettaGenes.Express(baby)
	check(exp.Pattern == "Butterfly", "Solid x Butterfly -> Butterfly under game rule")
	seenBreeds[exp.Breed] = true
	local b1, b2 = baby.Body[1], baby.Body[2]
	local key = (b1 < b2) and (b1 .. "/" .. b2) or (b2 .. "/" .. b1)
	seenBodyPairs[key] = true
end
local bodyVariantCount = 0
for _ in pairs(seenBodyPairs) do
	bodyVariantCount += 1
end
check(seenBreeds.Halfmoon and seenBreeds.DumboEar, "both parental morphs appear across clutch")
check(bodyVariantCount == 4, "heterozygous parents yield all 4 Body color allele pairs")

print(string.format("PASS: %d standalone Luau checks", passed))
