# Bake โลกลง Workspace (แก้ไขได้ตอนไม่รัน)

1. เปิด place ใน Studio (ซิงค์ผ่าน Rojo) ตอน **ไม่ได้ Play**
2. (ครั้งแรก) นำเข้าโมเดลจากคลังเข้า `ReplicatedStorage.CustomModels` ด้วย `custom_models/import_in_studio.luau` (ไม่บังคับ — Bake จะพยายามโหลดให้เองถ้ามีสิทธิ์)
3. วาง `scripts/studio/BakeWorld.luau` ใน **Command Bar** → Enter
4. โลกจะอยู่ที่ `Workspace.WorldDecor` เป็น Part/Model จริง แก้ไข ย้าย ลบ เพิ่มได้ แล้ว **Ctrl+S**
5. กด Play: เกมใช้ของใน Workspace ตามเดิม **ไม่ล้าง ไม่วางใหม่**
   - ปุ่ม [E] (ProximityPrompt) ถูกผูกกลับอัตโนมัติผ่าน Attribute `BakeId` — อย่าลบ Attribute นี้ และอย่าเปลี่ยนชื่อ Prompt/Model ที่มีปุ่ม (ย้ายตำแหน่งได้อิสระ)

| สคริปต์ | ทำอะไร |
|---|---|
| `BakeWorld.luau` | Bake ครั้งแรก; ถ้า Bake ไว้แล้วจะไม่ทำอะไร (กันงานหาย) |
| `BakeWorld_Force.luau` | ล้างแล้วสร้างใหม่ทั้งหมด (รีเซ็ต) |

ตัวเลือก: ตั้ง Attribute `ForceRuntimeWorld = true` บน `ReplicatedStorage` เพื่อให้เกมสร้างโลกสดตอนรันแทน (เหมือนเดิมก่อนมี Bake)

> หมายเหตุ: `default.project.json` ตั้ง `$ignoreUnknownInstances` ให้ `WorldDecor` เพื่อให้ Rojo ไม่ลบของที่แก้ใน Studio
> และอย่าใช้ `scripts/build_rbxlx.py` สร้างทับไฟล์ .rbxlx ที่ Bake/แก้ไขไว้แล้ว
