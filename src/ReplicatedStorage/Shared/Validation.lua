-- Validation.lua – central validation helpers for client/server inputs

local Validation = {}

--- Ensures a player object is valid
function Validation.validatePlayer(player)
    if not player or not player:IsA("Player") then
        return false, "Invalid player object"
    end
    return true
end

--- Validates that a RemoteEvent parameter list matches an expected schema.
--- schema is an array of tables {type = "string"|"number"|"boolean"|"table", nullable = true/false}
function Validation.validateParams(params, schema)
    if #params ~= #schema then
        return false, "Expected "..#schema.." arguments, got "..#params
    end
    for i, expect in ipairs(schema) do
        local val = params[i]
        if val == nil then
            if not expect.nullable then
                return false, string.format("Argument %d is nil but not nullable", i)
            end
        else
            local valType = typeof(val)
            if valType ~= expect.type then
                return false, string.format("Argument %d expected %s, got %s", i, expect.type, valType)
            end
        end
    end
    return true
end

--- Example: validate combat request (attackerId, defenderId, skillName)
function Validation.validateCombatRequest(attackerId, defenderId, skillName)
    return Validation.validateParams({attackerId, defenderId, skillName}, {
        {type = "number", nullable = false},
        {type = "number", nullable = false},
        {type = "string", nullable = false},
    })
end

return Validation
