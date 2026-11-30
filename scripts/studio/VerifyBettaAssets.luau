-- VerifyBettaAssets.luau
-- วางทั้งไฟล์ใน Command Bar ของ Roblox Studio เพื่อตรวจสอบความครบถ้วนของ MeshPart, Bone และ SurfaceAppearance (ColorMap/NormalMap/Overlay)

local BettaAssetSetup = require(game:GetService("ServerScriptService"):WaitForChild("BettaAssetSetup"))
local ok = BettaAssetSetup.Verify()
print(ok and "ALL BETTA ASSETS VERIFIED OK" or "BETTA ASSETS HAVE ISSUES - SEE WARNINGS ABOVE")
