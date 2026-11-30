-- StatsCalculator.lua – pure XP / level / prestige math (no side effects)

local StatsCalculator = {}

local MAX_LEVEL = 100
local XP_PER_LEVEL = 1000

--- XP required to advance from `level` to `level + 1`.
function StatsCalculator.xpForLevel(level)
	return XP_PER_LEVEL * math.max(1, math.floor(level))
end

--- Applies `gained` XP to (level, xp). Returns newLevel, newXp.
function StatsCalculator.addXp(level, xp, gained)
	level = math.clamp(math.floor(level), 1, MAX_LEVEL)
	xp = math.max(0, xp) + math.max(0, gained)
	while level < MAX_LEVEL and xp >= StatsCalculator.xpForLevel(level) do
		xp -= StatsCalculator.xpForLevel(level)
		level += 1
	end
	if level >= MAX_LEVEL then
		xp = 0
	end
	return level, xp
end

--- Prestige multiplier: +10% per prestige rank.
function StatsCalculator.prestigeMultiplier(prestige)
	return 1 + 0.1 * math.max(0, math.floor(prestige or 0))
end

--- Win rate in [0, 1].
function StatsCalculator.winRate(wins, losses)
	local total = wins + losses
	if total <= 0 then
		return 0
	end
	return wins / total
end

StatsCalculator.MAX_LEVEL = MAX_LEVEL

return StatsCalculator
