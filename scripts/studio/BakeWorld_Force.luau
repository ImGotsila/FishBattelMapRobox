-- BakeWorld_Force.luau  (อันตราย: ล้าง WorldDecor แล้วสร้างใหม่ทั้งหมด)
-- ใช้เฉพาะตอนต้องการรีเซ็ตโลกกลับเป็นค่าจากโค้ด — สิ่งที่แก้เองใน Workspace.WorldDecor จะหาย
-- วางใน Command Bar ตอนไม่ได้ Play

local WorldBuilder = require(game:GetService("ServerScriptService"):WaitForChild("WorldBuilder"))
local ok, msg = WorldBuilder.Bake(true)
print((ok and "✅ " or "⚠️ ") .. msg)
