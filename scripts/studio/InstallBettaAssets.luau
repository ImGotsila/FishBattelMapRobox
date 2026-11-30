-- InstallBettaAssets.luau
-- วางทั้งไฟล์ใน Command Bar ของ Roblox Studio (ขณะอยู่ในโหมด Edit — หยุด Play ก่อน) แล้วกด Enter
--
-- ก่อนรัน:
--   1. Import 3D ไฟล์ Models/*.glb ทั้ง 6 สายพันธุ์ (Rig Type = Custom, Keep Zero Influence Bones = ON, Merge Meshes = OFF, Scale = Stud)
--   2. Import 3D ไฟล์ PatternBanks/Looks_*.glb ทั้ง 6 ไฟล์ (Rig Type = No Rig, Merge Meshes = OFF)
--   3. วางโมเดลที่นำเข้าไว้ใน Workspace หรือ Workspace.BettaImports โดยชื่อโมเดลตรงกับชื่อไฟล์ที่ตัด .glb ออก
--
-- เปลี่ยน true เป็น false หากไม่ต้องการให้แสดง BettaColorShowcase ตอนกด Play

local BettaAssetSetup = require(game:GetService("ServerScriptService"):WaitForChild("BettaAssetSetup"))
local count = BettaAssetSetup.Install(true)
print(string.format("BettaAssetSetup finished: %d breed(s) ready. Save place (Ctrl+S) then press Play.", count))
