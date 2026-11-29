Custom Models Folder (สำหรับนำโมเดลจาก Roblox Toolbox มาใส่ให้สคริปต์รวมไฟล์อัตโนมัติ)
================================================================================

วิธีใช้งานแบบง่ายที่สุด (ใน Roblox Studio):
1. เปิดไฟล์ BettaVillage_v14.rbxlx ใน Roblox Studio
2. ในหน้าต่าง Explorer ให้ไปที่ ReplicatedStorage -> CustomModels
3. ลากโมเดลที่โหลดไว้ในกล่องเครื่องมือ (เช่น รถสปอร์ต, Sakura Tree, Rock4/Rock5, Bushes, Planta 1-3, Roadbarrier, Big Bass Wheel, HD Fireworks) วางลงใน ReplicatedStorage -> CustomModels ได้เลย (วางรวมกันหรือแยกโฟลเดอร์ย่อยก็ได้ ระบบจะคัดแยกจากชื่อให้อัตโนมัติ!)
4. กด Play เพื่อดูผลลัพธ์ทันที

วิธีบันทึกรวมเข้ากับการ Build อัตโนมัติ:
- คลิกขวาที่ ReplicatedStorage -> CustomModels ใน Studio เลือก "Save to File..."
- บันทึกเป็น .rbxmx ไว้ในโฟลเดอร์ m:\RoboxMap\custom_models\ นี้ (เช่น CustomModels.rbxmx)
- จากนั้นเวลา Build ด้วย scripts/build_rbxlx.py โมเดลทั้งหมดจะถูกฝังเข้าทุกไฟล์ .rbxlx อัตโนมัติ


������ѵ��ѵ�: �Դ import_in_studio.luau �����ҧ������� Command Bar �ͧ Studio (���� Edit) �� Enter ���ʹ֧���ŷ�� 23 ��鹨ҡ��ѧ��� CustomModels
