-- วางสคริปต์นี้ทั้งก้อนใน Command Bar ของ Roblox Studio (โหมด Edit) แล้วกด Enter
-- จะดึงโมเดลทั้ง 23 ชิ้นจากคลังเข้า ReplicatedStorage.CustomModels/<หมวด> อัตโนมัติ
local RS = game:GetService("ReplicatedStorage")
local cm = RS:FindFirstChild("CustomModels") or Instance.new("Folder")
cm.Name = "CustomModels"
cm.Parent = RS

local LIST = {
	Cars = { 15500402955, 6810376207, 3538190934, 2810302648 },
	Barriers = { 124644138584895 },
	SakuraTrees = { 3725991689 },
	SakuraFlowers = { 101176034116232 },
	Trees = { 134415912049856, 94055093701018 },
	DeadTrees = { 139664456469994 },
	Bushes = { 15022313886, 115308480678894 },
	Plants = { 76571880079471, 110041835584960, 80849694547329 },
	Rocks = { 126771651786952, 80706818511305, 137199252341412 },
	Minigames = { 6312437586, 6312410980, 6312490490, 6485560874 },
	Fireworks = { 5289125756 },
}

local okCount, failCount = 0, 0
for category, ids in pairs(LIST) do
	local folder = cm:FindFirstChild(category) or Instance.new("Folder")
	folder.Name = category
	folder.Parent = cm
	for _, id in ipairs(ids) do
		local ok, objs = pcall(function()
			return game:GetObjects("rbxassetid://" .. id)
		end)
		if ok and objs then
			for _, o in ipairs(objs) do
				-- ถ้าเป็น Model ห่อชั้นเดียว ให้แกะออก
				local kids = o:GetChildren()
				if o:IsA("Model") and #kids == 1 and (kids[1]:IsA("Model") or kids[1]:IsA("Sky") or kids[1]:IsA("BasePart")) then
					kids[1].Parent = folder
					o:Destroy()
				else
					o.Parent = folder
				end
			end
			okCount += 1
		else
			failCount += 1
			warn("โหลดไม่สำเร็จ:", id, objs)
		end
	end
end
print(("นำเข้าสำเร็จ %d ชิ้น, ล้มเหลว %d ชิ้น -> กด Ctrl+S แล้ว Play ได้เลย"):format(okCount, failCount))
