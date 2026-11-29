#!/usr/bin/env python3
"""Generates UIAssetPixels.luau and UIAssetMap.luau from UI_Asset_Map.csv and ui_assets/*.png."""

import base64
import csv
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
CSV_PATH = ROOT / "UI_Asset_Map.csv"
PNG_DIR = ROOT / "ui_assets"
SHARED_DIR = ROOT / "src" / "ReplicatedStorage" / "Shared"


def target_dimensions(filename: str, w: int, h: int) -> tuple[int, int]:
    if filename == "window_bg_pattern.png":
        return (256, 192)
    if w == 1024 and h == 256:
        return (288, 72)
    if w == 512 and h == 256:
        return (176, 88)
    return (120, 120)


def encode_png_rgba_rle(png_path: Path, tw: int, th: int) -> str:
    im = Image.open(png_path).convert("RGBA")
    im_resized = im.resize((tw, th), Image.Resampling.LANCZOS)
    quant = im_resized.quantize(colors=256, method=Image.Quantize.FASTOCTREE)
    pal_rgba = bytes(quant.getpalette("RGBA"))
    n_cols = max(1, min(256, len(pal_rgba) // 4))
    pal_rgba = pal_rgba[: n_cols * 4]

    idx_bytes = quant.tobytes()
    rle = bytearray()
    total_px = len(idx_bytes)
    i = 0
    while i < total_px:
        val = idx_bytes[i]
        run = 1
        while i + run < total_px and idx_bytes[i + run] == val and run < 255:
            run += 1
        rle.append(run)
        rle.append(val)
        i += run

    header = bytes([
        tw & 0xFF,
        (tw >> 8) & 0xFF,
        th & 0xFF,
        (th >> 8) & 0xFF,
        (n_cols - 1) & 0xFF,
    ])
    blob = header + pal_rgba + bytes(rle)
    return base64.b64encode(blob).decode("ascii")


def luau_escape(s: str) -> str:
    return (
        s.replace("\\", "\\\\")
        .replace('"', '\\"')
        .replace("\n", "\\n")
        .replace("\r", "")
    )


def main() -> None:
    rows: list[dict[str, str]] = []
    with CSV_PATH.open("r", encoding="utf-8-sig", newline="") as f:
        reader = csv.DictReader(f)
        for row in reader:
            key = (row.get("asset_key") or "").strip()
            if key:
                rows.append(row)

    if len(rows) != 50:
        raise RuntimeError(f"Expected 50 rows in UI_Asset_Map.csv, found {len(rows)}")

    pixels_lines = [
        "-- ReplicatedStorage/Shared/UIAssetPixels (ModuleScript)",
        "-- Auto-generated from ui_assets/*.png (50 RGBA UI graphics compressed with 256-color RGBA palette + RLE).",
        "-- Used automatically via AssetService:CreateEditableImage when rbxassetid:// is not yet populated.",
        "",
        "local UIAssetPixels = {",
    ]

    map_lines = [
        "-- ReplicatedStorage/Shared/UIAssetMap (ModuleScript)",
        "-- Official 50-asset UI registry synced with UI_Asset_Map.csv + ReplicatedStorage.UIAssets + EditableImage fallback.",
        "",
        'local AssetService = game:GetService("AssetService")',
        'local ReplicatedStorage = game:GetService("ReplicatedStorage")',
        "",
        'local UIAssetPixels = require(script.Parent:WaitForChild("UIAssetPixels"))',
        "",
        "local UIAssetMap = {}",
        "UIAssetMap.Entries = {",
    ]

    total_b64_bytes = 0
    for row in rows:
        key = row["asset_key"].strip()
        filename = row["filename"].strip()
        w = int(row["width_px"])
        h = int(row["height_px"])
        group = row["group"].strip()
        title = row["ชื่อในเกม"].strip()
        suggested = row["suggested_gui_class"].strip()
        shortcut = (row.get("shortcut") or "").strip()
        img_uri = (row.get("image_asset_uri") or "").strip()
        anim_uri = (row.get("animation_asset_uri") or "").strip()

        png_path = PNG_DIR / filename
        if not png_path.exists():
            raise FileNotFoundError(f"Missing PNG asset: {png_path}")

        tw, th = target_dimensions(filename, w, h)
        b64 = encode_png_rgba_rle(png_path, tw, th)
        total_b64_bytes += len(b64)
        pixels_lines.append(f'\t{key} = "{b64}",')

        map_lines.extend([
            f"\t{key} = {{",
            f'\t\tKey = "{luau_escape(key)}",',
            f'\t\tFilename = "{luau_escape(filename)}",',
            f"\t\tWidth = {w},",
            f"\t\tHeight = {h},",
            f'\t\tGroup = "{luau_escape(group)}",',
            f'\t\tTitle = "{luau_escape(title)}",',
            f'\t\tSuggestedClass = "{luau_escape(suggested)}",',
            f'\t\tShortcut = "{luau_escape(shortcut)}",',
            f'\t\tImageUri = "{luau_escape(img_uri)}",',
            f'\t\tAnimationUri = "{luau_escape(anim_uri)}",',
            "\t},",
        ])

    pixels_lines.append("}")
    pixels_lines.append("")
    pixels_lines.append("return UIAssetPixels")
    pixels_lines.append("")

    map_lines.extend([
        "}",
        "",
        "-- Fast pure-Luau Base64 + RGBA Palette RLE decoder into pooled EditableImage instances",
        "local B64_CHARS = \"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/\"",
        "local B64_DEC = {}",
        "for i = 1, #B64_CHARS do",
        "\tB64_DEC[string.byte(B64_CHARS, i)] = i - 1",
        "end",
        "",
        "local EditableCache = {}",
        "local EditableSupported = true",
        "",
        "local function DecodeBase64ToBuffer(b64: string): (buffer, number)",
        "\tlocal len = #b64",
        "\tif len == 0 then",
        "\t\treturn buffer.create(0), 0",
        "\tend",
        "\tlocal pad = 0",
        "\tif string.byte(b64, len) == 61 then pad += 1 end",
        "\tif len > 1 and string.byte(b64, len - 1) == 61 then pad += 1 end",
        "\tlocal outLen = math.floor((len * 3) / 4) - pad",
        "\tlocal out = buffer.create(outLen + 4)",
        "\tlocal outIdx = 0",
        "\tfor i = 1, len, 4 do",
        "\t\tlocal c1, c2, c3, c4 = string.byte(b64, i, i + 3)",
        "\t\tlocal v1 = B64_DEC[c1] or 0",
        "\t\tlocal v2 = B64_DEC[c2] or 0",
        "\t\tlocal v3 = B64_DEC[c3] or 0",
        "\t\tlocal v4 = B64_DEC[c4] or 0",
        "\t\tlocal n = bit32.bor(bit32.lshift(v1, 18), bit32.lshift(v2, 12), bit32.lshift(v3, 6), v4)",
        "\t\tbuffer.writeu8(out, outIdx, bit32.band(bit32.rshift(n, 16), 0xFF))",
        "\t\tbuffer.writeu8(out, outIdx + 1, bit32.band(bit32.rshift(n, 8), 0xFF))",
        "\t\tbuffer.writeu8(out, outIdx + 2, bit32.band(n, 0xFF))",
        "\t\toutIdx += 3",
        "\tend",
        "\treturn out, outLen",
        "end",
        "",
        "local function GetOrCreateEditableImage(assetKey: string)",
        "\tif not EditableSupported then",
        "\t\treturn nil",
        "\tend",
        "\tlocal cached = EditableCache[assetKey]",
        "\tif cached ~= nil then",
        "\t\treturn cached ~= false and cached or nil",
        "\tend",
        "\tlocal b64 = UIAssetPixels[assetKey]",
        "\tif not b64 or b64 == \"\" then",
        "\t\tEditableCache[assetKey] = false",
        "\t\treturn nil",
        "\tend",
        "",
        "\tlocal ok, result = pcall(function()",
        "\t\tlocal rawBuf, rawLen = DecodeBase64ToBuffer(b64)",
        "\t\tif rawLen < 9 then",
        "\t\t\treturn nil",
        "\t\tend",
        "\t\tlocal w = buffer.readu16(rawBuf, 0)",
        "\t\tlocal h = buffer.readu16(rawBuf, 2)",
        "\t\tlocal nCols = buffer.readu8(rawBuf, 4) + 1",
        "\t\tlocal palU32 = table.create(nCols)",
        "\t\tlocal off = 5",
        "\t\tfor c = 0, nCols - 1 do",
        "\t\t\tpalU32[c] = buffer.readu32(rawBuf, off)",
        "\t\t\toff += 4",
        "\t\tend",
        "",
        "\t\tlocal totalPixels = w * h",
        "\t\tlocal pixBuf = buffer.create(totalPixels * 4)",
        "\t\tlocal pxIdx = 0",
        "\t\twhile off + 1 < rawLen and pxIdx < totalPixels do",
        "\t\t\tlocal run = buffer.readu8(rawBuf, off)",
        "\t\t\tlocal colIdx = buffer.readu8(rawBuf, off + 1)",
        "\t\t\toff += 2",
        "\t\t\tlocal rgbaWord = palU32[colIdx] or 0",
        "\t\t\tfor _ = 1, run do",
        "\t\t\t\tif pxIdx >= totalPixels then",
        "\t\t\t\t\tbreak",
        "\t\t\t\tend",
        "\t\t\t\tbuffer.writeu32(pixBuf, pxIdx * 4, rgbaWord)",
        "\t\t\t\tpxIdx += 1",
        "\t\t\tend",
        "\t\tend",
        "",
        "\t\tlocal imgSize = Vector2.new(w, h)",
        "\t\tlocal editable = AssetService:CreateEditableImage({ Size = imgSize })",
        "\t\teditable:WritePixelsBuffer(Vector2.zero, imgSize, pixBuf)",
        "\t\treturn editable",
        "\tend)",
        "",
        "\tif ok and result then",
        "\t\tEditableCache[assetKey] = result",
        "\t\treturn result",
        "\tend",
        "\tEditableCache[assetKey] = false",
        "\treturn nil",
        "end",
        "",
        "function UIAssetMap.ResolveImageUri(assetKey: string): string",
        "\tlocal uiFolder = ReplicatedStorage:FindFirstChild(\"UIAssets\")",
        "\tif uiFolder then",
        "\t\tlocal item = uiFolder:FindFirstChild(assetKey)",
        "\t\tif item then",
        "\t\t\tif item:IsA(\"Decal\") and item.Texture ~= \"\" then",
        "\t\t\t\treturn item.Texture",
        "\t\t\telseif (item:IsA(\"ImageLabel\") or item:IsA(\"ImageButton\")) and item.Image ~= \"\" then",
        "\t\t\t\treturn item.Image",
        "\t\t\telseif item:IsA(\"StringValue\") and item.Value ~= \"\" then",
        "\t\t\t\treturn item.Value",
        "\t\t\tend",
        "\t\tend",
        "\tend",
        "\tlocal entry = UIAssetMap.Entries[assetKey]",
        "\tif entry and entry.ImageUri and entry.ImageUri ~= \"\" then",
        "\t\treturn entry.ImageUri",
        "\tend",
        "\treturn \"\"",
        "end",
        "",
        "function UIAssetMap.ApplyImage(guiObj: Instance, assetKey: string): boolean",
        "\tif not guiObj or not (guiObj:IsA(\"ImageLabel\") or guiObj:IsA(\"ImageButton\")) then",
        "\t\treturn false",
        "\tend",
        "\tlocal uri = UIAssetMap.ResolveImageUri(assetKey)",
        "\tif uri ~= \"\" then",
        "\t\tguiObj.Image = uri",
        "\t\treturn true",
        "\tend",
        "\tlocal editable = GetOrCreateEditableImage(assetKey)",
        "\tif editable then",
        "\t\tlocal ok = pcall(function()",
        "\t\t\tguiObj.ImageContent = Content.fromObject(editable)",
        "\t\tend)",
        "\t\tif ok then",
        "\t\t\treturn true",
        "\t\tend",
        "\tend",
        "\treturn false",
        "end",
        "",
        "function UIAssetMap.GetAnimationUri(assetKey: string, fallbackUri: string?): string",
        "\tlocal uiFolder = ReplicatedStorage:FindFirstChild(\"UIAssets\")",
        "\tif uiFolder then",
        "\t\tlocal item = uiFolder:FindFirstChild(assetKey)",
        "\t\tif item then",
        "\t\t\tlocal attr = item:GetAttribute(\"AnimationUri\")",
        "\t\t\tif typeof(attr) == \"string\" and attr ~= \"\" then",
        "\t\t\t\treturn attr",
        "\t\t\tend",
        "\t\t\tlocal animChild = item:FindFirstChildOfClass(\"Animation\")",
        "\t\t\tif animChild and animChild.AnimationId ~= \"\" then",
        "\t\t\t\treturn animChild.AnimationId",
        "\t\t\tend",
        "\t\tend",
        "\tend",
        "\tlocal entry = UIAssetMap.Entries[assetKey]",
        "\tif entry and entry.AnimationUri and entry.AnimationUri ~= \"\" then",
        "\t\treturn entry.AnimationUri",
        "\tend",
        "\treturn fallbackUri or \"\"",
        "end",
        "",
        "return UIAssetMap",
        "",
    ])

    (SHARED_DIR / "UIAssetPixels.luau").write_text("\n".join(pixels_lines), encoding="utf-8")
    (SHARED_DIR / "UIAssetMap.luau").write_text("\n".join(map_lines), encoding="utf-8")
    print(f"Generated UIAssetPixels.luau ({total_b64_bytes / 1024:.1f} KB) and UIAssetMap.luau ({len(rows)} entries).")


if __name__ == "__main__":
    main()
