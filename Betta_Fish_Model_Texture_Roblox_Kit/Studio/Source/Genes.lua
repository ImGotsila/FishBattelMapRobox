-- Server-side, game-defined two-allele inheritance.
local G = {}
G.Breeds = {"Plakat", "Halfmoon", "Crowntail", "DumboEar", "DoubleTail", "GiantPlakat"}
G.Patterns = {"Solid", "Butterfly", "Marble"}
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
G.Presets = {
    Ruby = {"Ruby", "Rose", "Pearl", "Solid"},
    Sapphire = {"Sapphire", "Navy", "Ice", "Butterfly"},
    Jade = {"Jade", "Teal", "Gold", "Butterfly"},
    Koi = {"Pearl", "Coral", "Ruby", "Marble"},
    Orchid = {"Violet", "Rose", "Pearl", "Butterfly"},
    Midnight = {"Navy", "Plum", "Ice", "Marble"},
    Copper = {"Copper", "Wine", "Gold", "Solid"},
    Glacier = {"Ice", "Teal", "Pearl", "Butterfly"},
    Lotus = {"Rose", "Pearl", "Plum", "Marble"},
    Mustard = {"Teal", "Gold", "Navy", "Butterfly"},
    Samurai = {"Graphite", "Wine", "Pearl", "Marble"},
    Solar = {"Gold", "Coral", "Copper", "Solid"},
}

local loci = {"Morph", "Body", "Fin", "Accent", "Pattern"}
local function rank(value, choices)
    for i, item in ipairs(choices) do
        if value == item then return i end
    end
    return nil
end

function G.Validate(dna)
    assert(type(dna) == "table", "DNA must be a table")
    for _, locus in ipairs(loci) do
        local pair = dna[locus]
        assert(type(pair) == "table" and #pair == 2, "Missing allele pair: " .. locus)
        for i = 1, 2 do
            local value = pair[i]
            if locus == "Morph" then assert(rank(value, G.Breeds), "Unknown morph")
            elseif locus == "Pattern" then assert(rank(value, G.Patterns), "Unknown pattern")
            else assert(G.Colors[value], "Unknown color allele: " .. tostring(value)) end
        end
    end
    return dna
end

function G.Founder(breed, preset)
    local p = assert(G.Presets[preset], "Unknown preset: " .. tostring(preset))
    return G.Validate({Morph={breed,breed}, Body={p[1],p[1]}, Fin={p[2],p[2]},
        Accent={p[3],p[3]}, Pattern={p[4],p[4]}})
end

function G.Cross(a, b, rng)
    G.Validate(a)
    G.Validate(b)
    rng = rng or Random.new()
    local baby = {}
    for _, locus in ipairs(loci) do
        baby[locus] = {a[locus][rng:NextInteger(1,2)], b[locus][rng:NextInteger(1,2)]}
        -- Randomize expression order for the morph, retaining both parental alleles.
        if rng:NextInteger(0,1) == 1 then
            baby[locus][1], baby[locus][2] = baby[locus][2], baby[locus][1]
        end
    end
    return baby
end

function G.Express(dna)
    G.Validate(dna)
    local function color(pair)
        return G.Colors[pair[1]]:Lerp(G.Colors[pair[2]], 0.5)
    end
    local p = dna.Pattern
    local pattern = G.Patterns[math.max(rank(p[1],G.Patterns),rank(p[2],G.Patterns))]
    return {Breed=dna.Morph[1], Pattern=pattern,
        Body=color(dna.Body), Fin=color(dna.Fin), Accent=color(dna.Accent)}
end
return G
