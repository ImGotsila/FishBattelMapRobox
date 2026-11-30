-- BakeWorld.luau  (ปลอดภัย: ไม่สร้างทับ)
-- วางทั้งไฟล์ใน Command Bar ของ Roblox Studio (ตอน "ไม่ได้ Play") แล้วกด Enter
--
-- ผล: สร้างโลกทั้งหมดลง Workspace.WorldDecor เป็นของจริง แก้ไข/ย้าย/ลบ/เพิ่มได้ใน Studio
--     ถ้า WorldDecor ถูก Bake หรือมีของอยู่แล้ว สคริปต์จะ "ไม่ทำอะไร" เพื่อไม่ให้งานที่แก้ไว้หาย
-- หลัง Bake: กด Ctrl+S เพื่อ Save place
-- ตอนกด Play: เกมจะใช้ WorldDecor ที่แก้ไว้ตามเดิม ไม่ล้าง ไม่วางใหม่ (ปุ่มโต้ตอบผูกกลับให้อัตโนมัติ)

local WorldBuilder = require(game:GetService("ServerScriptService"):WaitForChild("WorldBuilder"))
local ok, msg = WorldBuilder.Bake(false)
print((ok and "✅ " or "⚠️ ") .. msg)
