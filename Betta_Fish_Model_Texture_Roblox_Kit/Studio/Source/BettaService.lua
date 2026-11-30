local Http = game:GetService("HttpService")
local Tags = game:GetService("CollectionService")
local Storage = game:GetService("ServerStorage")
local G = require(script:WaitForChild("Genes"))
local Fish = {Genes = G}
local function assets()
    return assert(Storage:FindFirstChild("BettaAssets"), "Run BettaKit.Setup.Install in Studio edit mode first")
end

function Fish.Available(breed, pattern)
    local a = assets()
    local templates, looks = a:FindFirstChild("Templates"), a:FindFirstChild("Looks")
    local b = looks and looks:FindFirstChild(breed)
    local p = b and b:FindFirstChild(pattern)
    return (templates and templates:FindFirstChild(breed) and p and p:FindFirstChild("Body") and p:FindFirstChild("Fins")) ~= nil
end

function Fish.ReadDNA(fish)
    local json = assert(fish:GetAttribute("BettaDNA"), "Fish has no BettaDNA")
    return G.Validate(Http:JSONDecode(json))
end

function Fish.ApplyDNA(model, dna)
    local v = G.Express(dna)
    assert(model:GetAttribute("Breed") == v.Breed, "Different morph; use Spawn with this DNA")
    assert(Fish.Available(v.Breed,v.Pattern), "Missing templates or Looks_" .. v.Breed .. " for " .. v.Pattern)
    local folder = assets().Looks[v.Breed][v.Pattern]
    for _, part in ipairs(model:GetDescendants()) do
        if part:IsA("MeshPart") then
            local zone = part:GetAttribute("ColorZone")
            if zone == "Body" or zone == "Fin" or zone == "Accent" then
                local sa = part:FindFirstChildWhichIsA("SurfaceAppearance")
                local surface = zone == "Body" and "Body" or "Fins"
                if not sa or sa:GetAttribute("BettaPattern") ~= v.Pattern then
                    local replacement = folder[surface]:Clone()
                    replacement.Name = "FishSurface"
                    replacement:SetAttribute("BettaPattern",v.Pattern)
                    if sa then sa:Destroy() end
                    replacement.Parent = part
                    sa = replacement
                end
                sa.Color = v[zone]
                part.Color = zone == "Accent" and v.Fin or v.Accent
                part.Transparency = 0
            end
        end
    end
    model:SetAttribute("Pattern",v.Pattern)
    model:SetAttribute("BodyColor",v.Body)
    model:SetAttribute("FinColor",v.Fin)
    model:SetAttribute("AccentColor",v.Accent)
    model:SetAttribute("BettaDNA",Http:JSONEncode(dna))
    return model
end

function Fish.Spawn(dna, pose, parent)
    local v = G.Express(dna)
    assert(Fish.Available(v.Breed,v.Pattern), "Import " .. v.Breed .. " and its pattern bank first")
    local m = assets().Templates[v.Breed]:Clone()
    local success, err = pcall(function()
        m.Name = v.Breed
        m:SetAttribute("Breed",v.Breed)
        m:SetAttribute("FinSpeed",1)
        m:SetAttribute("FinStrength",1)
        m:SetAttribute("FinPhase",Random.new():NextNumber(0,2*math.pi))
        m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
        Fish.ApplyDNA(m,dna)
        m:PivotTo(pose or CFrame.new())
        Tags:AddTag(m,"BettaSwimmer")
        m.Parent = parent or workspace
    end)
    if not success then m:Destroy(); error(err,2) end
    return m
end

function Fish.SetPreset(model,preset)
    local old = Fish.ReadDNA(model)
    local dna = G.Founder(old.Morph[1],preset)
    dna.Morph = old.Morph
    return Fish.ApplyDNA(model,dna)
end

function Fish.Breed(mother,father,pose,parent,rng)
    local child = G.Cross(Fish.ReadDNA(mother),Fish.ReadDNA(father),rng)
    return Fish.Spawn(child,pose,parent),child
end
return Fish
