-- BettaData.lua – defines data schema & helpers for Betta pets

local BettaData = {}

-- Example schema (stored in DataStore as a table)
BettaData.Default = {
    id = "",          -- unique UUID
    name = "Unnamed",
    level = 1,
    xp = 0,
    rarity = "Common", -- Common, Rare, Epic, Legendary
    traits = {},       -- list of trait strings
    skin = "Default",
    ownerUserId = 0,
}

--- Creates a new Betta instance from defaults
function BettaData.new(id, ownerUserId, name)
    local betta = {}
    betta.id = id or ""
    betta.ownerUserId = ownerUserId or 0
    betta.name = name or BettaData.Default.name
    betta.level = BettaData.Default.level
    betta.xp = BettaData.Default.xp
    betta.rarity = BettaData.Default.rarity
    betta.traits = BettaData.Default.traits
    betta.skin = BettaData.Default.skin
    return betta
end

--- Validates a Betta table (returns true + nil or false + error string)
function BettaData.validate(betta)
    if type(betta) ~= "table" then
        return false, "Betta must be a table"
    end
    if not betta.id or betta.id == "" then
        return false, "Betta.id missing"
    end
    if not betta.ownerUserId or betta.ownerUserId <= 0 then
        return false, "Betta.ownerUserId invalid"
    end
    if betta.level < 1 or betta.level > 100 then
        return false, "Betta.level out of range"
    end
    if betta.xp < 0 then
        return false, "Betta.xp negative"
    end
    -- Additional domain checks can be added here
    return true
end

return BettaData
