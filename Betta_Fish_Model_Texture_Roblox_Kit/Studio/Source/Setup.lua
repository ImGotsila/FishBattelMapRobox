-- Run in the Studio Command Bar in edit mode after importing the models.
local S={}
local breeds={"Plakat","Halfmoon","Crowntail","DumboEar","DoubleTail","GiantPlakat"}
local basic={"Body","Dorsal","Anal","Pectoral_L","Pectoral_R","Pelvic_L","Pelvic_R","Gill_L","Gill_R","Eye_L","Eye_R","Nostril_L","Nostril_R","MouthLine","UpperLip","LowerLip"}
local Storage=game:GetService("ServerStorage")
local function folder(parent,name)
    local value=parent:FindFirstChild(name)
    if value then
        assert(value:IsA("Folder") and value:GetAttribute("BettaKitOwned"),"Name already in use: "..value:GetFullName())
        return value
    end
    value=Instance.new("Folder");value.Name=name;value:SetAttribute("BettaKitOwned",true);value.Parent=parent
    return value
end
local function replace(parent,item,name)
    local old=parent:FindFirstChild(name)
    if old then
        assert(old:GetAttribute("BettaKitOwned"),"Name already in use: "..old:GetFullName())
        old:Destroy()
    end
    item.Name=name;item:SetAttribute("BettaKitOwned",true);item.Parent=parent
end
local function locate(name,archive)
    local staging=workspace:FindFirstChild("BettaImports")
    local list={}
    local function search(container)
        for _,v in ipairs(container:GetChildren()) do
            if v.Name==name and v:IsA("Model") then table.insert(list,v) end
        end
    end
    if staging then search(staging) end
    search(workspace)
    assert(#list<=1,"Duplicate import: "..name)
    return list[1] or archive:FindFirstChild(name)
end
local function canonicalPart(model,name)
    local direct, wrapped = {}, {}
    local function named(value)
        return value == name or value == name.."_geo" or value == name.."_Node"
    end
    for _, p in ipairs(model:GetDescendants()) do
        if p:IsA("MeshPart") then
            if named(p.Name) then
                table.insert(direct, p)
            elseif p.Parent:IsA("Model") and named(p.Parent.Name) then
                table.insert(wrapped, p)
            end
        end
    end
    local matches = #direct > 0 and direct or wrapped
    assert(#matches==1,"Expected one MeshPart "..name.." in "..model.Name..", found "..#matches..". Turn off Merge Meshes.")
    return matches[1]
end
local function surface(p)
    local sa=p:FindFirstChildWhichIsA("SurfaceAppearance")
    if sa and sa.ColorMap~="" then
        sa=sa:Clone()
    else
        assert(p.TextureID~="",p:GetFullName()..": missing PBR ColorMap. Add the PNG from Textures in Studio.")
        sa=Instance.new("SurfaceAppearance");sa.ColorMap=p.TextureID
        warn("BettaKit used TextureID on "..p.Name.."; assign the matching NormalMap in edit mode for full detail.")
    end
    sa.AlphaMode=Enum.AlphaMode.Overlay;sa.Color=Color3.new(1,1,1)
    return sa
end
local function group(n)
    if n=="Body" then return "Body" end
    if n:match("^Gill_") or n:match("^Pelvic_") then return "Accent" end
    if n:match("^Tail") or n:match("^Pectoral_") or n=="Dorsal" or n=="Anal" then return "Fin" end
    return "Fixed"
end
local function stageModel(source,breed)
    local copy=source:Clone()
    local ok,res=pcall(function()
        local names=table.clone(basic)
        if breed=="DoubleTail" then table.insert(names,"TailUpper");table.insert(names,"TailLower")
        else table.insert(names,"Tail") end
        local bones={}
        for _,o in ipairs(copy:GetDescendants()) do
            if o:IsA("Bone") then bones[o.Name]=true end
        end
        assert(bones.FaceAnchor and bones.RestRoot,"Missing skeleton on "..breed..". Import as Custom, with Keep Zero Influence Bones.")
        for _,name in ipairs(names) do
            local p=canonicalPart(copy,name);p.Name=name
            p:SetAttribute("ColorZone",group(name))
            if group(name)=="Fin" or name:match("^Pelvic_") then
                assert(bones[name.."_Base"] and bones[name.."_Tip"],"Missing fin bones: "..breed.."/"..name)
            end
        end
        for _,o in ipairs(copy:GetDescendants()) do
            if o:IsA("BasePart") then
                o.Anchored=true;o.CanCollide=false;o.CanTouch=false;o.Massless=true
            elseif o:IsA("AnimationController") then o:Destroy() end
        end
        local body=canonicalPart(copy,"Body")
        copy.PrimaryPart=body;copy:SetAttribute("Breed",breed)
        local solid=Instance.new("Folder");solid.Name="Solid"
        local b=surface(body);b.Name="Body";b.Parent=solid
        local f=surface(canonicalPart(copy,breed=="DoubleTail" and "TailUpper" or "Tail"));f.Name="Fins";f.Parent=solid
        return solid
    end)
    if not ok then copy:Destroy();error(res,0) end
    return copy,res
end
local function stageBank(source)
    local bank={}
    for _,pattern in ipairs({"Butterfly","Marble"}) do
        local container=Instance.new("Folder");container.Name=pattern
        for _,stem in ipairs({"Body","Fins"}) do
            local part=canonicalPart(source,pattern.."_"..stem)
            local sa=surface(part);sa.Name=stem;sa.Parent=container
        end
        bank[pattern]=container
    end
    return bank
end
local function archiveSource(src,archive)
    if src.Parent==archive then return end
    local previous=archive:FindFirstChild(src.Name)
    if previous then
        -- Preserve an earlier import when the user brings in a revised one.
        local i=1
        while archive:FindFirstChild(src.Name.."_previous_"..i) do i=i+1 end
        previous.Name=src.Name.."_previous_"..i
    end
    src.Parent=archive
end
function S.Install(showDemo)
    assert(not game:GetService("RunService"):IsRunning(),"Stop Play before installing")
    local assets=folder(Storage,"BettaAssets")
    local templates=folder(assets,"Templates");local looks=folder(assets,"Looks")
    local archive=folder(assets,"ImportSources")
    for _,breed in ipairs(breeds) do
        local m=locate(breed,archive);local bank=locate("Looks_"..breed,archive)
        if m then
            local copy,solid=stageModel(m,breed)
            local patterns=bank and stageBank(bank) or {}
            local b=folder(looks,breed)
            replace(b,solid,"Solid")
            for name,value in pairs(patterns) do replace(b,value,name) end
            replace(templates,copy,breed);archiveSource(m,archive)
            if bank then archiveSource(bank,archive) end
            print("BettaKit: "..breed..(bank and " / 3 patterns" or " / Solid"))
        elseif bank then warn("Import the fish model for "..breed.." before its pattern bank.") end
    end
    assert(#templates:GetChildren()>0,"No fish imported. Put e.g. Halfmoon and Looks_Halfmoon in Workspace, then run Install again.")
    local kit=script.Parent
    local service=kit:WaitForChild("BettaService"):Clone()
    replace(game:GetService("ServerScriptService"),service,"BettaService")
    local client=kit:WaitForChild("FinMotion"):Clone();client.Disabled=false
    replace(game:GetService("StarterPlayer").StarterPlayerScripts,client,"BettaFinMotion")
    local demo=kit:WaitForChild("Showcase"):Clone();demo.Disabled=not showDemo
    replace(game:GetService("ServerScriptService"),demo,"BettaShowcase")
    print("BettaKit installed. "..#templates:GetChildren().." breeds. Demo: "..tostring(showDemo==true)..". Press Play.")
    return #templates:GetChildren()
end
return S
