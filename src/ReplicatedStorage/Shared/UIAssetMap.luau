-- ReplicatedStorage/Shared/UIAssetMap (ModuleScript)
-- Official 50-asset UI registry synced with UI_Asset_Map.csv + ReplicatedStorage.UIAssets + EditableImage fallback.

local AssetService = game:GetService("AssetService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local UIAssetPixels = require(script.Parent:WaitForChild("UIAssetPixels"))

local UIAssetMap = {}
UIAssetMap.Entries = {
	hex_frame_gold = {
		Key = "hex_frame_gold",
		Filename = "hex_frame_gold.png",
		Width = 512,
		Height = 512,
		Group = "Skill Tree",
		Title = "กรอบทอง • ปลดล็อกแล้ว",
		SuggestedClass = "ImageLabel",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	hex_frame_active = {
		Key = "hex_frame_active",
		Filename = "hex_frame_active.png",
		Width = 512,
		Height = 512,
		Group = "Skill Tree",
		Title = "กรอบมรกต • อัปเกรดได้",
		SuggestedClass = "ImageLabel",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	hex_frame_locked = {
		Key = "hex_frame_locked",
		Filename = "hex_frame_locked.png",
		Width = 512,
		Height = 512,
		Group = "Skill Tree",
		Title = "กรอบล็อก",
		SuggestedClass = "ImageLabel",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	skill_center_egg = {
		Key = "skill_center_egg",
		Filename = "skill_center_egg.png",
		Width = 512,
		Height = 512,
		Group = "Skill Tree",
		Title = "ไข่ทองแกนกลาง",
		SuggestedClass = "ImageLabel",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	skill_feed_master = {
		Key = "skill_feed_master",
		Filename = "skill_feed_master.png",
		Width = 512,
		Height = 512,
		Group = "Skill Tree",
		Title = "มือทองนักป้อน",
		SuggestedClass = "ImageLabel",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	skill_pond_master = {
		Key = "skill_pond_master",
		Filename = "skill_pond_master.png",
		Width = 512,
		Height = 512,
		Group = "Skill Tree",
		Title = "เซียนช้อนปลาริมบึง",
		SuggestedClass = "ImageLabel",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	skill_trainer_pro = {
		Key = "skill_trainer_pro",
		Filename = "skill_trainer_pro.png",
		Width = 512,
		Height = 512,
		Group = "Skill Tree",
		Title = "ครูฝึกจอมอึด",
		SuggestedClass = "ImageLabel",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	skill_arena_fury = {
		Key = "skill_arena_fury",
		Filename = "skill_arena_fury.png",
		Width = 512,
		Height = 512,
		Group = "Skill Tree",
		Title = "จิตวิญญาณนักสู้",
		SuggestedClass = "ImageLabel",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	skill_dragon_scales = {
		Key = "skill_dragon_scales",
		Filename = "skill_dragon_scales.png",
		Width = 512,
		Height = 512,
		Group = "Skill Tree",
		Title = "เกล็ดมังกรคุ้มกาย",
		SuggestedClass = "ImageLabel",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	skill_grand_breeder = {
		Key = "skill_grand_breeder",
		Filename = "skill_grand_breeder.png",
		Width = 512,
		Height = 512,
		Group = "Skill Tree",
		Title = "ปรมาจารย์เพาะพันธุ์ทอง",
		SuggestedClass = "ImageLabel",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	window_bg_pattern = {
		Key = "window_bg_pattern",
		Filename = "window_bg_pattern.png",
		Width = 1024,
		Height = 768,
		Group = "Window & HUD",
		Title = "พื้นหน้าต่างหลัก",
		SuggestedClass = "ImageLabel",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	header_ribbon_gold = {
		Key = "header_ribbon_gold",
		Filename = "header_ribbon_gold.png",
		Width = 1024,
		Height = 256,
		Group = "Window & HUD",
		Title = "ริบบิ้นชื่อหน้า",
		SuggestedClass = "ImageLabel",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	btn_green = {
		Key = "btn_green",
		Filename = "btn_green.png",
		Width = 512,
		Height = 256,
		Group = "Window & HUD",
		Title = "ปุ่มยืนยัน",
		SuggestedClass = "ImageButton",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	btn_blue = {
		Key = "btn_blue",
		Filename = "btn_blue.png",
		Width = 512,
		Height = 256,
		Group = "Window & HUD",
		Title = "ปุ่มดูหรือย้อนกลับ",
		SuggestedClass = "ImageButton",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	btn_gold = {
		Key = "btn_gold",
		Filename = "btn_gold.png",
		Width = 512,
		Height = 256,
		Group = "Window & HUD",
		Title = "ปุ่มรางวัลเด่น",
		SuggestedClass = "ImageButton",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	btn_red = {
		Key = "btn_red",
		Filename = "btn_red.png",
		Width = 512,
		Height = 256,
		Group = "Window & HUD",
		Title = "ปุ่มยกเลิก",
		SuggestedClass = "ImageButton",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	healthbar_frame = {
		Key = "healthbar_frame",
		Filename = "healthbar_frame.png",
		Width = 1024,
		Height = 256,
		Group = "Window & HUD",
		Title = "กรอบหลอด HP / EN",
		SuggestedClass = "ImageLabel",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	icon_heart_3d = {
		Key = "icon_heart_3d",
		Filename = "icon_heart_3d.png",
		Width = 512,
		Height = 512,
		Group = "Window & HUD",
		Title = "หัวใจ HP",
		SuggestedClass = "ImageLabel",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	icon_energy_bolt = {
		Key = "icon_energy_bolt",
		Filename = "icon_energy_bolt.png",
		Width = 512,
		Height = 512,
		Group = "Window & HUD",
		Title = "สายฟ้า EN",
		SuggestedClass = "ImageLabel",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	icon_coin_gold = {
		Key = "icon_coin_gold",
		Filename = "icon_coin_gold.png",
		Width = 512,
		Height = 512,
		Group = "Window & HUD",
		Title = "เหรียญเงินในเกม",
		SuggestedClass = "ImageLabel",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	icon_star_gem = {
		Key = "icon_star_gem",
		Filename = "icon_star_gem.png",
		Width = 512,
		Height = 512,
		Group = "Window & HUD",
		Title = "แต้มดาว",
		SuggestedClass = "ImageLabel",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	nav_fish_bag = {
		Key = "nav_fish_bag",
		Filename = "nav_fish_bag.png",
		Width = 512,
		Height = 512,
		Group = "Navigation",
		Title = "ปลาของฉัน",
		SuggestedClass = "ImageButton",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	nav_shop = {
		Key = "nav_shop",
		Filename = "nav_shop.png",
		Width = 512,
		Height = 512,
		Group = "Navigation",
		Title = "ร้านค้า",
		SuggestedClass = "ImageButton",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	nav_minigames = {
		Key = "nav_minigames",
		Filename = "nav_minigames.png",
		Width = 512,
		Height = 512,
		Group = "Navigation",
		Title = "มินิเกม",
		SuggestedClass = "ImageButton",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	nav_skilltree = {
		Key = "nav_skilltree",
		Filename = "nav_skilltree.png",
		Width = 512,
		Height = 512,
		Group = "Navigation",
		Title = "ผังสกิล",
		SuggestedClass = "ImageButton",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	nav_breeding = {
		Key = "nav_breeding",
		Filename = "nav_breeding.png",
		Width = 512,
		Height = 512,
		Group = "Navigation",
		Title = "เพาะพันธุ์",
		SuggestedClass = "ImageButton",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	nav_farm = {
		Key = "nav_farm",
		Filename = "nav_farm.png",
		Width = 512,
		Height = 512,
		Group = "Navigation",
		Title = "อัปเกรดฟาร์ม",
		SuggestedClass = "ImageButton",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	nav_quests = {
		Key = "nav_quests",
		Filename = "nav_quests.png",
		Width = 512,
		Height = 512,
		Group = "Navigation",
		Title = "ภารกิจและอันดับ",
		SuggestedClass = "ImageButton",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	nav_feed = {
		Key = "nav_feed",
		Filename = "nav_feed.png",
		Width = 512,
		Height = 512,
		Group = "Quick Actions",
		Title = "ให้อาหาร",
		SuggestedClass = "ImageButton",
		Shortcut = "F",
		ImageUri = "",
		AnimationUri = "",
	},
	nav_clean = {
		Key = "nav_clean",
		Filename = "nav_clean.png",
		Width = 512,
		Height = 512,
		Group = "Quick Actions",
		Title = "เปลี่ยนน้ำ",
		SuggestedClass = "ImageButton",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	nav_scoop = {
		Key = "nav_scoop",
		Filename = "nav_scoop.png",
		Width = 512,
		Height = 512,
		Group = "Quick Actions",
		Title = "ตักปลา",
		SuggestedClass = "ImageButton",
		Shortcut = "J",
		ImageUri = "",
		AnimationUri = "",
	},
	nav_duel = {
		Key = "nav_duel",
		Filename = "nav_duel.png",
		Width = 512,
		Height = 512,
		Group = "Quick Actions",
		Title = "ลงสนามแข่ง",
		SuggestedClass = "ImageButton",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	nav_car = {
		Key = "nav_car",
		Filename = "nav_car.png",
		Width = 512,
		Height = 512,
		Group = "Quick Actions",
		Title = "เสกรถขับ",
		SuggestedClass = "ImageButton",
		Shortcut = "V",
		ImageUri = "",
		AnimationUri = "",
	},
	nav_emote = {
		Key = "nav_emote",
		Filename = "nav_emote.png",
		Width = 512,
		Height = 512,
		Group = "Quick Actions",
		Title = "ท่าเต้น",
		SuggestedClass = "ImageButton",
		Shortcut = "G",
		ImageUri = "",
		AnimationUri = "",
	},
	emote_wave = {
		Key = "emote_wave",
		Filename = "emote_wave.png",
		Width = 512,
		Height = 512,
		Group = "Emotes",
		Title = "โบกมือ",
		SuggestedClass = "ImageButton",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	emote_dance = {
		Key = "emote_dance",
		Filename = "emote_dance.png",
		Width = 512,
		Height = 512,
		Group = "Emotes",
		Title = "เต้นแชมป์",
		SuggestedClass = "ImageButton",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	emote_cheer = {
		Key = "emote_cheer",
		Filename = "emote_cheer.png",
		Width = 512,
		Height = 512,
		Group = "Emotes",
		Title = "ไชโย",
		SuggestedClass = "ImageButton",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	emote_laugh = {
		Key = "emote_laugh",
		Filename = "emote_laugh.png",
		Width = 512,
		Height = 512,
		Group = "Emotes",
		Title = "หัวเราะ",
		SuggestedClass = "ImageButton",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	emote_point = {
		Key = "emote_point",
		Filename = "emote_point.png",
		Width = 512,
		Height = 512,
		Group = "Emotes",
		Title = "ชี้ท้าดวล",
		SuggestedClass = "ImageButton",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	emote_twirl = {
		Key = "emote_twirl",
		Filename = "emote_twirl.png",
		Width = 512,
		Height = 512,
		Group = "Emotes",
		Title = "หมุนตัว",
		SuggestedClass = "ImageButton",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	gacha_egg_whole = {
		Key = "gacha_egg_whole",
		Filename = "gacha_egg_whole.png",
		Width = 512,
		Height = 512,
		Group = "Gacha Egg Reveal",
		Title = "ไข่ก่อนฟัก",
		SuggestedClass = "ImageLabel",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	gacha_egg_cracked = {
		Key = "gacha_egg_cracked",
		Filename = "gacha_egg_cracked.png",
		Width = 512,
		Height = 512,
		Group = "Gacha Egg Reveal",
		Title = "ไข่แตกร้าว",
		SuggestedClass = "ImageLabel",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	fx_sunburst_glow = {
		Key = "fx_sunburst_glow",
		Filename = "fx_sunburst_glow.png",
		Width = 512,
		Height = 512,
		Group = "Gacha Egg Reveal",
		Title = "แสงเปิดตัวปลา",
		SuggestedClass = "ImageLabel",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	ui_daily_giftbox = {
		Key = "ui_daily_giftbox",
		Filename = "ui_daily_giftbox.png",
		Width = 512,
		Height = 512,
		Group = "Daily Login Rewards",
		Title = "ของขวัญเช็กชื่อ",
		SuggestedClass = "ImageLabel",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	ui_day7_chest = {
		Key = "ui_day7_chest",
		Filename = "ui_day7_chest.png",
		Width = 512,
		Height = 512,
		Group = "Daily Login Rewards",
		Title = "หีบรางวัลวันที่ 7",
		SuggestedClass = "ImageLabel",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	nav_fish_book = {
		Key = "nav_fish_book",
		Filename = "nav_fish_book.png",
		Width = 512,
		Height = 512,
		Group = "Betta Index",
		Title = "สมุดสายพันธุ์",
		SuggestedClass = "ImageButton",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	banner_victory_trophy = {
		Key = "banner_victory_trophy",
		Filename = "banner_victory_trophy.png",
		Width = 512,
		Height = 512,
		Group = "Victory / Defeat",
		Title = "ชนะสังเวียน",
		SuggestedClass = "ImageLabel",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	banner_defeat_flag = {
		Key = "banner_defeat_flag",
		Filename = "banner_defeat_flag.png",
		Width = 512,
		Height = 512,
		Group = "Victory / Defeat",
		Title = "ลองใหม่อีกครั้ง",
		SuggestedClass = "ImageLabel",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	nav_settings_gear = {
		Key = "nav_settings_gear",
		Filename = "nav_settings_gear.png",
		Width = 512,
		Height = 512,
		Group = "Settings & Codes",
		Title = "ตั้งค่า",
		SuggestedClass = "ImageButton",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
	icon_promo_ticket = {
		Key = "icon_promo_ticket",
		Filename = "icon_promo_ticket.png",
		Width = 512,
		Height = 512,
		Group = "Settings & Codes",
		Title = "โค้ดของขวัญ",
		SuggestedClass = "ImageLabel",
		Shortcut = "",
		ImageUri = "",
		AnimationUri = "",
	},
}

-- Fast pure-Luau Base64 + RGBA Palette RLE decoder into pooled EditableImage instances
local B64_CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local B64_DEC = {}
for i = 1, #B64_CHARS do
	B64_DEC[string.byte(B64_CHARS, i)] = i - 1
end

local EditableCache = {}
local EditableSupported = true

local function DecodeBase64ToBuffer(b64: string): (buffer, number)
	local len = #b64
	if len == 0 then
		return buffer.create(0), 0
	end
	local pad = 0
	if string.byte(b64, len) == 61 then pad += 1 end
	if len > 1 and string.byte(b64, len - 1) == 61 then pad += 1 end
	local outLen = math.floor((len * 3) / 4) - pad
	local out = buffer.create(outLen + 4)
	local outIdx = 0
	for i = 1, len, 4 do
		local c1, c2, c3, c4 = string.byte(b64, i, i + 3)
		local v1 = B64_DEC[c1] or 0
		local v2 = B64_DEC[c2] or 0
		local v3 = B64_DEC[c3] or 0
		local v4 = B64_DEC[c4] or 0
		local n = bit32.bor(bit32.lshift(v1, 18), bit32.lshift(v2, 12), bit32.lshift(v3, 6), v4)
		buffer.writeu8(out, outIdx, bit32.band(bit32.rshift(n, 16), 0xFF))
		buffer.writeu8(out, outIdx + 1, bit32.band(bit32.rshift(n, 8), 0xFF))
		buffer.writeu8(out, outIdx + 2, bit32.band(n, 0xFF))
		outIdx += 3
	end
	return out, outLen
end

local function GetOrCreateEditableImage(assetKey: string)
	if not EditableSupported then
		return nil
	end
	local cached = EditableCache[assetKey]
	if cached ~= nil then
		return cached ~= false and cached or nil
	end
	local b64 = UIAssetPixels[assetKey]
	if not b64 or b64 == "" then
		EditableCache[assetKey] = false
		return nil
	end

	local ok, result = pcall(function()
		local rawBuf, rawLen = DecodeBase64ToBuffer(b64)
		if rawLen < 9 then
			return nil
		end
		local w = buffer.readu16(rawBuf, 0)
		local h = buffer.readu16(rawBuf, 2)
		local nCols = buffer.readu8(rawBuf, 4) + 1
		local palU32 = table.create(nCols)
		local off = 5
		for c = 0, nCols - 1 do
			palU32[c] = buffer.readu32(rawBuf, off)
			off += 4
		end

		local totalPixels = w * h
		local pixBuf = buffer.create(totalPixels * 4)
		local pxIdx = 0
		while off + 1 < rawLen and pxIdx < totalPixels do
			local run = buffer.readu8(rawBuf, off)
			local colIdx = buffer.readu8(rawBuf, off + 1)
			off += 2
			local rgbaWord = palU32[colIdx] or 0
			for _ = 1, run do
				if pxIdx >= totalPixels then
					break
				end
				buffer.writeu32(pixBuf, pxIdx * 4, rgbaWord)
				pxIdx += 1
			end
		end

		local imgSize = Vector2.new(w, h)
		local editable = AssetService:CreateEditableImage({ Size = imgSize })
		editable:WritePixelsBuffer(Vector2.zero, imgSize, pixBuf)
		return editable
	end)

	if ok and result then
		EditableCache[assetKey] = result
		return result
	end
	EditableCache[assetKey] = false
	return nil
end

function UIAssetMap.ResolveImageUri(assetKey: string): string
	local uiFolder = ReplicatedStorage:FindFirstChild("UIAssets")
	if uiFolder then
		local item = uiFolder:FindFirstChild(assetKey)
		if item then
			if item:IsA("Decal") and item.Texture ~= "" then
				return item.Texture
			elseif (item:IsA("ImageLabel") or item:IsA("ImageButton")) and item.Image ~= "" then
				return item.Image
			elseif item:IsA("StringValue") and item.Value ~= "" then
				return item.Value
			end
		end
	end
	local entry = UIAssetMap.Entries[assetKey]
	if entry and entry.ImageUri and entry.ImageUri ~= "" then
		return entry.ImageUri
	end
	return ""
end

function UIAssetMap.ApplyImage(guiObj: Instance, assetKey: string): boolean
	if not guiObj or not (guiObj:IsA("ImageLabel") or guiObj:IsA("ImageButton")) then
		return false
	end
	local uri = UIAssetMap.ResolveImageUri(assetKey)
	if uri ~= "" then
		guiObj.Image = uri
		return true
	end
	local editable = GetOrCreateEditableImage(assetKey)
	if editable then
		local ok = pcall(function()
			guiObj.ImageContent = Content.fromObject(editable)
		end)
		if ok then
			return true
		end
	end
	return false
end

function UIAssetMap.GetAnimationUri(assetKey: string, fallbackUri: string?): string
	local uiFolder = ReplicatedStorage:FindFirstChild("UIAssets")
	if uiFolder then
		local item = uiFolder:FindFirstChild(assetKey)
		if item then
			local attr = item:GetAttribute("AnimationUri")
			if typeof(attr) == "string" and attr ~= "" then
				return attr
			end
			local animChild = item:FindFirstChildOfClass("Animation")
			if animChild and animChild.AnimationId ~= "" then
				return animChild.AnimationId
			end
		end
	end
	local entry = UIAssetMap.Entries[assetKey]
	if entry and entry.AnimationUri and entry.AnimationUri ~= "" then
		return entry.AnimationUri
	end
	return fallbackUri or ""
end

return UIAssetMap
