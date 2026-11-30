# คู่มือนำเข้าและติดตั้งชุดโมเดลปลากัด 6 สายพันธุ์ใน Roblox Studio

> ไฟล์สคริปต์ทั้งหมดเชื่อมต่อกับโครงสร้าง Rojo (`default.project.json`) และ `.rbxlx` ของโปรเจกต์นี้เรียบร้อยแล้ว
> เหลือเพียงขั้นตอน **Import 3D** ไฟล์ `.glb` (เพื่ออัปโหลด Mesh และ Texture ภายใต้บัญชี/กลุ่มเจ้าของเกมใน Roblox Studio) และรันสคริปต์จัดเตรียม Asset ในโหมด Edit

---

## สิ่งที่เชื่อมต่อไว้แล้วในโปรเจกต์

| ส่วนประกอบ | ตำแหน่งไฟล์ | หน้าที่ |
|---|---|---|
| ข้อมูลยีน สี พรีเซ็ต และชื่อชิ้นส่วน/กระดูก | `src/ReplicatedStorage/Shared/BettaGenes.luau` | ยีน 5 หมวด (`Morph`, `Body`, `Fin`, `Accent`, `Pattern`), สีตั้งต้น 15 สี, พรีเซ็ต 12 ชุด, กติกาความเด่นลาย `Marble > Butterfly > Solid` |
| API ฝั่งเซิร์ฟเวอร์ | `src/ServerScriptService/BettaService.luau` | `Spawn`, `SpawnPreset`, `ReadDNA`, `SaveDNA`, `ApplyDNA`, `SetPreset`, `SetFinMotion`, `Breed`, `BreedDNA`, `Available`, `GetAssetReport` |
| ตัวติดตั้งและตรวจ Asset (โหมด Edit) | `src/ServerScriptService/BettaAssetSetup.luau` | ตรวจ MeshPart 17/18 ชิ้น, Bone 16/18 ชิ้น, `SurfaceAppearance` (`ColorMap`, `NormalMap`, `AlphaMode = Overlay`), จัดเก็บลง `ServerStorage.BettaAssets` และทำสำเนาอ่านอย่างเดียวลง `ReplicatedStorage.BettaClientAssets` สำหรับ ViewportFrame |
| ขยับครีบฝั่งไคลเอนต์ | `src/StarterPlayer/StarterPlayerScripts/BettaFinMotion.client.luau` | ขยับกระดูก `*_Base` -> `*_Tip` ของปลาที่มีแท็ก `BettaSwimmer` รองรับ `FinSpeed`, `FinStrength`, หางแยกสองกลีบของ `DoubleTail` (`TailUpper`/`TailLower`) และครีบอกกว้างของ `DumboEar` |
| เดโมและตัวอย่างผสมพันธุ์ | `src/ServerScriptService/BettaShowcase.server.luau` | สร้างปลาครบทั้ง 6 สายพันธุ์ (12 ตัว ครบทั้ง 12 พรีเซ็ต) + คู่พ่อแม่ Heterozygous และลูกปลา 4 ตัวใน `Workspace.BettaColorShowcase` |
| เชื่อมระบบเกมเดิม | `BettaConfig.luau`, `BettaModelBuilder.luau`, `DataManager.luau`, `BettaManager.luau`, `TankManager.luau`, `BettaUI.luau` | เพิ่มสายพันธุ์ `DumboEar`, เก็บและโหลด `DNA` ในโปรไฟล์ผู้เล่น, ผสมพันธุ์ด้วยยีนฝั่งเซิร์ฟเวอร์, ใช้โมเดล GLB จริงอัตโนมัติในโหล/โหลพกพา/สังเวียน/UI และคงโมเดลสำรองเดิมไว้หากยังไม่ได้นำเข้า GLB |

---

## ขั้นตอนที่ต้องทำใน Roblox Studio (นำเข้า Mesh & Texture)

### ขั้นที่ 1: เปิดโปรเจกต์ใน Roblox Studio
- เปิดไฟล์ `BettaGame_MVP.rbxlx` (หรือ `BettaVillage_v15.rbxlx`) หรือซิงค์ผ่าน Rojo (`rojo serve default.project.json`) ขณะอยู่ใน **โหมด Edit** (ยังไม่ได้กด Play)
- ตรวจสอบว่าใน Explorer มีโฟลเดอร์ `Workspace.BettaImports`, `ServerStorage.BettaAssets`, `ReplicatedStorage.BettaClientAssets` และสคริปต์ `BettaService`, `BettaAssetSetup`, `BettaShowcase`, `BettaFinMotion`

### ขั้นที่ 2: Import 3D โมเดลปลากัดทั้ง 6 สายพันธุ์
1. เปิด **Avatar / Mesh Importer → Import 3D** เลือกไฟล์ทั้งหมดใน `Betta_Fish_Model_Texture_Roblox_Kit/Models/`:
   - `Plakat.glb`
   - `Halfmoon.glb`
   - `Crowntail.glb`
   - `DumboEar.glb`
   - `DoubleTail.glb`
   - `GiantPlakat.glb`
2. ตั้งค่า Importer สำหรับไฟล์โมเดลปลาทั้ง 6 ดังนี้:
   - **Rig Type**: `Custom`
   - **Keep Zero Influence Bones**: **เปิด (ON)** *(จำเป็นมาก เพื่อให้เก็บ `RestRoot` และ `FaceAnchor`)*
   - **Merge Meshes**: **ปิด (OFF)** *(ต้องเก็บ MeshPart แยก 17 ชิ้น และ 18 ชิ้นสำหรับ `DoubleTail`)*
   - **Import Textures / PBR**: **เปิด (ON)**
   - **Scale / File Units**: `Stud`
   - **Creator / Asset Owner**: เลือกบัญชีหรือกลุ่มเจ้าของเกมเพื่อให้สิทธิ์โหลด Mesh และ Texture ถูกต้อง

### ขั้นที่ 3: Import 3D ชุดคลังลาย (`PatternBanks/Looks_*.glb`) ทั้ง 6 ไฟล์
1. เปิด **Import 3D** เลือกไฟล์ทั้งหมดใน `Betta_Fish_Model_Texture_Roblox_Kit/PatternBanks/`:
   - `Looks_Plakat.glb`
   - `Looks_Halfmoon.glb`
   - `Looks_Crowntail.glb`
   - `Looks_DumboEar.glb`
   - `Looks_DoubleTail.glb`
   - `Looks_GiantPlakat.glb`
2. ตั้งค่า Importer สำหรับชุด `Looks_*.glb` ดังนี้:
   - **Rig Type**: `No Rig`
   - **Merge Meshes**: **ปิด (OFF)** *(แต่ละไฟล์มี 4 ชิ้น: `Butterfly_Body`, `Butterfly_Fins`, `Marble_Body`, `Marble_Fins`)*
   - **Import Textures / PBR**: **เปิด (ON)**

### ขั้นที่ 4: จัดวางและตรวจชื่อก่อนรันตัวติดตั้ง
- วางโมเดลที่นำเข้าทั้ง 12 ชิ้นไว้ใต้ `Workspace.BettaImports` (หรือ `Workspace` โดยตรง)
- ตรวจชื่อโมเดลชั้นนอกให้ตรงตามชื่อไฟล์โดยตัด `.glb` ออก (ตรงตัวพิมพ์ใหญ่-เล็ก):
  - `Plakat`, `Halfmoon`, `Crowntail`, `DumboEar`, `DoubleTail`, `GiantPlakat`
  - `Looks_Plakat`, `Looks_Halfmoon`, `Looks_Crowntail`, `Looks_DumboEar`, `Looks_DoubleTail`, `Looks_GiantPlakat`

### ขั้นที่ 5: รันตัวติดตั้งและตรวจ Asset ใน Command Bar (โหมด Edit)
1. เปิด **View → Command Bar** และ **View → Output**
2. รันสคริปต์ติดตั้ง (คัดลอกจาก `scripts/studio/InstallBettaAssets.luau`):
   ```lua
   local BettaAssetSetup = require(game:GetService("ServerScriptService"):WaitForChild("BettaAssetSetup"))
   BettaAssetSetup.Install(true) -- ใช้ false หากไม่ต้องการเปิดเดโม BettaColorShowcase ตอน Play
   ```
3. รันสคริปต์ตรวจสอบความครบถ้วน (คัดลอกจาก `scripts/studio/VerifyBettaAssets.luau`):
   ```lua
   local BettaAssetSetup = require(game:GetService("ServerScriptService"):WaitForChild("BettaAssetSetup"))
   BettaAssetSetup.Verify()
   ```
4. ตรวจใน Output ว่าขึ้น `VERIFY PASS: All 6 breeds, MeshParts, Bones, and 18 pattern look sets are ready!`
5. หากมีการเตือนว่า `empty NormalMap` หรือ `missing PBR ColorMap` ให้เปิดโฟลเดอร์ `Betta_Fish_Model_Texture_Roblox_Kit/Textures/<Breed>/` นำเข้า PNG (`Body_Solid.png`, `Body_Butterfly.png`, `Body_Marble.png`, `Body_Normal.png`, `Fins_Solid.png`, `Fins_Butterfly.png`, `Fins_Marble.png`, `Fins_Normal.png`) ผ่าน Asset Manager แล้วนำไปใส่ใน `SurfaceAppearance.ColorMap` และ `SurfaceAppearance.NormalMap` ของชิ้นส่วนต้นฉบับใน `ServerStorage.BettaAssets.ImportSources` จากนั้นรัน `BettaAssetSetup.Install(true)` ซ้ำ
6. กด **Ctrl+S** เพื่อบันทึก Place (ถ้าใช้ Rojo ให้เปิดซิงค์ได้ปกติ เพราะ `default.project.json` ตั้ง `$ignoreUnknownInstances: true` ให้ `BettaImports`, `ServerStorage.BettaAssets` และ `ReplicatedStorage.BettaClientAssets` แล้ว)

---

## วิธีเปิดเดโมและทดสอบใช้งาน

### 1. ทดสอบเดโมอัตโนมัติ (`BettaColorShowcase`)
1. รัน `BettaAssetSetup.Install(true)` ในโหมด Edit แล้วกด **Play (F5)**
2. ใน Explorer เปิดดู `Workspace.BettaColorShowcase` คลิกเลือกปลาตัวใดก็ได้แล้วกด **F** เพื่อซูมกล้อง (พิกัดเริ่มต้นอยู่ที่ `(0, 6, -52)` บริเวณสวนด้านเหนือของสนามประลอง)
3. **ผลที่คาดว่าจะเห็น:**
   - มีปลาครบทั้ง **6 สายพันธุ์** สายพันธุ์ละ 2 พรีเซ็ต รวม 12 ตัว ครบทั้ง 12 พรีเซ็ต (`Ruby`, `Sapphire`, `Jade`, `Koi`, `Orchid`, `Midnight`, `Copper`, `Glacier`, `Lotus`, `Mustard`, `Samurai`, `Solar`)
   - มีพ่อแม่พันธุ์ `BreedMother_Halfmoon` (`Body = Ruby/Gold`) และ `BreedFather_DumboEar` (`Body = Sapphire/Jade`) พร้อมลูกปลา 4 ตัว (`Offspring_1`..`Offspring_4`) ที่แสดงรูปทรงและสีผสมจากยีนพ่อแม่แตกต่างกันในครอกเดียวกัน และลายแสดงตามกติกาเกม `Marble > Butterfly > Solid`
   - ครีบทุกชิ้นขยับพริ้วจากโคน (`*_Base`) ไปปลาย (`*_Tip`), `DoubleTail` ขยับหางกลีบบน-ล่างแยกจังหวะกัน, `DumboEar` โบกครีบอกกว้างเป็นพิเศษ และปลาแถวที่ 2 ขยับเร็ว/แรงกว่าแถวแรก (`FinSpeed = 1.35`, `FinStrength = 1.2`)
   - โหลเลี้ยงปลาในฟาร์ม โหลพกพา สนามประลอง และหน้าต่าง UI จะเปลี่ยนมาใช้โมเดล 3D จริงทั้ง 6 สายพันธุ์โดยอัตโนมัติ

### 2. ทดสอบเรียกใช้ API ด้วยตัวเอง (Server Command Bar ขณะ Play)
```lua
local Fish = require(game.ServerScriptService.BettaService)

-- ตรวจความพร้อมของ Asset
print("Halfmoon Butterfly ready:", Fish.Available("Halfmoon", "Butterfly"))
print("DoubleTail Marble ready:", Fish.Available("DoubleTail", "Marble"))

-- สร้างพ่อแม่ heterozygous แล้วผสมลูก
local motherDNA = Fish.Genes.Founder("Halfmoon", "Ruby")
motherDNA.Body = { "Ruby", "Gold" }

local fatherDNA = Fish.Genes.Founder("DumboEar", "Sapphire")
fatherDNA.Body = { "Sapphire", "Jade" }

local mother = Fish.Spawn(motherDNA, CFrame.new(-6, 5, 0), workspace)
local father = Fish.Spawn(fatherDNA, CFrame.new(6, 5, 0), workspace)
local baby, babyDNA = Fish.Breed(mother, father, CFrame.new(0, 5, -7), workspace)

-- อ่านและบันทึก DNA + เปลี่ยนพรีเซ็ต + ปรับการขยับครีบ
local savedTable, savedJson = Fish.SaveDNA(baby)
print("Baby DNA:", Fish.Genes.FormatDNA(savedTable))
print("Saved JSON:", savedJson)

Fish.SetPreset(mother, "Koi")
Fish.SetFinMotion(baby, 1.5, 1.2)
```

---

## วิธีแก้ปัญหาเมื่อผลไม่ตรงตามคาด

| อาการ | สาเหตุที่พบบ่อย | วิธีแก้ไข |
|---|---|---|
| **ตัวติดตั้งหาโมเดลหรือชิ้นส่วนไม่เจอ** (`Expected exactly 1 MeshPart ...`) | ชื่อโมเดลชั้นนอกไม่ตรงกับชื่อสายพันธุ์ หรือเปิด **Merge Meshes** ตอน Import 3D | ตรวจชื่อใน `Workspace` / `Workspace.BettaImports` ให้ตรงตัวพิมพ์ใหญ่-เล็ก (`Plakat`, `Looks_Plakat`, ฯลฯ) และนำเข้า `.glb` ใหม่โดย **ปิด Merge Meshes** |
| **ตัวติดตั้งแจ้งขาดกระดูก** (`Missing bone FaceAnchor/RestRoot` หรือ `Missing fin bones`) | นำเข้าไฟล์โมเดลปลาด้วย `No Rig` หรือไม่ได้เปิด **Keep Zero Influence Bones** | นำเข้า `Models/<Breed>.glb` ใหม่ โดยเลือก **Rig Type = Custom** และเปิด **Keep Zero Influence Bones = ON** |
| **ปลาเป็นสีเทา สีเพี้ยน หรือไม่เห็นลายขอบ Butterfly/Marble** | ลืมนำเข้า `Looks_<Breed>.glb`, อัปโหลด Asset ผิดบัญชีเจ้าของเกม, `AlphaMode` ไม่ใช่ `Overlay`, หรือ Studio ไม่ได้สร้าง `SurfaceAppearance` | รัน `BettaAssetSetup.Verify()` เพื่อดูว่าชิ้นใดขาด `ColorMap`/`NormalMap`/`Overlay` หากขาดให้เพิ่ม PNG จาก `Textures/<Breed>/` ใส่ `SurfaceAppearance` ของต้นฉบับใน `ServerStorage.BettaAssets.ImportSources` ตั้ง `AlphaMode = Overlay` แล้วรัน `Install` ใหม่ |
| **ครีบไม่ขยับ** | ดูในโหมด Edit (ต้นฉบับจะนิ่ง), กล้องอยู่ไกลเกิน 180 studs, ปลาไม่ได้ติดแท็ก `BettaSwimmer`, หรือตั้ง `FinSpeed`/`FinStrength` เป็น 0 | กด **Play** แล้วพาตัวละคร/กล้องเข้าใกล้ปลาภายใน 180 studs ตรวจว่า `BettaFinMotion` อยู่ใน `StarterPlayerScripts` ไม่ได้ถูก Disable, ปลาสร้างผ่าน `BettaService.Spawn` หรือ `BettaModelBuilder.CreateFishModel` และค่า `FinSpeed`/`FinStrength` > 0 |
| **DoubleTail ขยับหางไม่แยกสองกลีบ** | นำเข้าผิดไฟล์ หรือชิ้นส่วนถูกรวมเป็น `Tail` เดี่ยว | ตรวจใน `ServerStorage.BettaAssets.Templates.DoubleTail` ว่ามี MeshPart ชื่อ `TailUpper` และ `TailLower` พร้อมกระดูก `TailUpper_Base`, `TailUpper_Tip`, `TailLower_Base`, `TailLower_Tip` |
