local F=require(game:GetService("ServerScriptService"):WaitForChild("BettaService"))
if workspace:FindFirstChild("BettaColorShowcase") then return end
local parent=Instance.new("Folder"); parent.Name="BettaColorShowcase";parent.Parent=workspace
local choices={{"Ruby","Sapphire"},{"Jade","Koi"},{"Orchid","Midnight"},{"Copper","Glacier"},{"Lotus","Mustard"},{"Samurai","Solar"}}
local parents={}
for i,breed in ipairs(F.Genes.Breeds) do
    for j,preset in ipairs(choices[i]) do
        local dna=F.Genes.Founder(breed,preset)
        if F.Available(breed,F.Genes.Express(dna).Pattern) then
            local fish=F.Spawn(dna,CFrame.new((i-3.5)*10,5,-(j-1)*8),parent)
            fish.Name=breed.."_"..preset
            table.insert(parents,fish)
        end
    end
end
if #parents>=2 then
    local baby=F.Genes.Cross(F.ReadDNA(parents[1]),F.ReadDNA(parents[#parents]),Random.new(42))
    local v=F.Genes.Express(baby)
    if F.Available(v.Breed,v.Pattern) then
        local child=F.Spawn(baby,CFrame.new(0,5,-17),parent)
        child.Name="Offspring_example"
    end
end
