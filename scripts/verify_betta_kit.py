#!/usr/bin/env python3
"""Cross-verifies Betta_Fish_Model_Texture_Roblox_Kit assets (GLBs, PNGs, CSV)
against the Luau scripts and Rojo project configuration."""

import csv
import json
import re
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
KIT = ROOT / "Betta_Fish_Model_Texture_Roblox_Kit"
SRC = ROOT / "src"

EXPECTED_BREEDS = ["Plakat", "Halfmoon", "Crowntail", "DumboEar", "DoubleTail", "GiantPlakat"]
EXPECTED_PRESETS = [
    "Ruby", "Sapphire", "Jade", "Koi", "Orchid", "Midnight",
    "Copper", "Glacier", "Lotus", "Mustard", "Samurai", "Solar",
]
EXPECTED_TEXTURES = [
    ("Body_Solid.png", 6),
    ("Body_Butterfly.png", 6),
    ("Body_Marble.png", 6),
    ("Body_Normal.png", 2),
    ("Body_Original.png", 2),
    ("Fins_Solid.png", 6),
    ("Fins_Butterfly.png", 6),
    ("Fins_Marble.png", 6),
    ("Fins_Normal.png", 2),
    ("Fins_Original.png", 2),
    ("Eye_Original.png", 2),
]


def read_glb_json(path: Path) -> dict:
    data = path.read_bytes()
    magic, _, _ = struct.unpack_from("<4sII", data, 0)
    assert magic == b"glTF", f"Not a valid GLB file: {path}"
    clen, _ = struct.unpack_from("<II", data, 12)
    return json.loads(data[20 : 20 + clen].decode("utf-8"))


def main() -> int:
    errors: list[str] = []

    if not KIT.exists():
        print(f"FAIL: Missing kit directory {KIT}")
        return 1

    # 1. Parse Betta_Parts.csv
    csv_path = KIT / "Reference" / "Betta_Parts.csv"
    if not csv_path.exists():
        errors.append(f"Missing CSV: {csv_path}")
        csv_parts_by_breed: dict[str, set[str]] = {}
        csv_bones_by_breed: dict[str, set[str]] = {}
    else:
        csv_parts_by_breed = {b: set() for b in EXPECTED_BREEDS}
        csv_bones_by_breed = {b: set() for b in EXPECTED_BREEDS}
        with csv_path.open("r", encoding="utf-8-sig", newline="") as f:
            rows = list(csv.DictReader(f))
        if len(rows) != 103:
            errors.append(f"Expected 103 rows in Betta_Parts.csv, found {len(rows)}")
        for row in rows:
            breed = row["Breed"].strip()
            part = row["RobloxMeshPart"].strip()
            bones_raw = row["Bones"].strip()
            if breed not in csv_parts_by_breed:
                errors.append(f"Unexpected breed in CSV: {breed}")
                continue
            csv_parts_by_breed[breed].add(part)
            for bname in [x.strip() for x in bones_raw.split("/") if x.strip()]:
                csv_bones_by_breed[breed].add(bname)

    # 2. Verify all 6 Models/*.glb, PatternBanks/Looks_*.glb, Blender/*.blend, Textures/<Breed>/*.png
    for breed in EXPECTED_BREEDS:
        blend_path = KIT / "Blender" / f"{breed}.blend"
        model_path = KIT / "Models" / f"{breed}.glb"
        looks_path = KIT / "PatternBanks" / f"Looks_{breed}.glb"
        tex_dir = KIT / "Textures" / breed

        for req_path in (blend_path, model_path, looks_path, tex_dir):
            if not req_path.exists():
                errors.append(f"Missing kit asset: {req_path.relative_to(ROOT)}")

        if model_path.exists():
            gltf = read_glb_json(model_path)
            nodes = gltf.get("nodes", [])
            mesh_nodes = {n.get("name") for n in nodes if "mesh" in n}
            skin_joints: set[str] = set()
            for skin in gltf.get("skins", []):
                for j in skin.get("joints", []):
                    skin_joints.add(nodes[j].get("name"))

            expected_parts = csv_parts_by_breed.get(breed, set())
            expected_bones = csv_bones_by_breed.get(breed, set())

            if mesh_nodes != expected_parts:
                errors.append(
                    f"{model_path.name} MeshPart mismatch vs CSV: missing={expected_parts - mesh_nodes}, extra={mesh_nodes - expected_parts}"
                )
            if skin_joints != expected_bones:
                errors.append(
                    f"{model_path.name} Bone mismatch vs CSV: missing={expected_bones - skin_joints}, extra={skin_joints - expected_bones}"
                )

            # Check materials include Body_Tintable & Fins_Tintable with both baseColorTexture & normalTexture
            mats = {m.get("name"): m for m in gltf.get("materials", [])}
            for mat_name in ("Body_Tintable", "Fins_Tintable"):
                m = mats.get(mat_name)
                if not m:
                    errors.append(f"{model_path.name}: missing material '{mat_name}'")
                else:
                    if not m.get("pbrMetallicRoughness", {}).get("baseColorTexture"):
                        errors.append(f"{model_path.name}: {mat_name} missing baseColorTexture")
                    if not m.get("normalTexture"):
                        errors.append(f"{model_path.name}: {mat_name} missing normalTexture")

        if looks_path.exists():
            lgltf = read_glb_json(looks_path)
            lnodes = {n.get("name") for n in lgltf.get("nodes", []) if "mesh" in n}
            expected_look_nodes = {"Butterfly_Body", "Butterfly_Fins", "Marble_Body", "Marble_Fins"}
            if lnodes != expected_look_nodes:
                errors.append(f"{looks_path.name}: expected {expected_look_nodes}, got {lnodes}")
            if lgltf.get("skins"):
                errors.append(f"{looks_path.name}: expected No Rig (0 skins), found {len(lgltf['skins'])}")
            lmats = {m.get("name"): m for m in lgltf.get("materials", [])}
            for mname in expected_look_nodes:
                m = lmats.get(mname)
                if not m:
                    errors.append(f"{looks_path.name}: missing material {mname}")
                else:
                    if not m.get("pbrMetallicRoughness", {}).get("baseColorTexture"):
                        errors.append(f"{looks_path.name}: {mname} missing baseColorTexture")
                    if not m.get("normalTexture"):
                        errors.append(f"{looks_path.name}: {mname} missing normalTexture")

        if tex_dir.exists():
            for fname, expected_ct in EXPECTED_TEXTURES:
                fpath = tex_dir / fname
                if not fpath.exists():
                    errors.append(f"Missing texture: {fpath.relative_to(ROOT)}")
                else:
                    hdr = fpath.read_bytes()[:32]
                    if hdr[:8] != b"\x89PNG\r\n\x1a\n":
                        errors.append(f"Invalid PNG signature: {fpath.relative_to(ROOT)}")
                    else:
                        _, _, _, ct = struct.unpack_from(">IIBB", hdr, 16)
                        if ct != expected_ct:
                            errors.append(f"{fpath.relative_to(ROOT)}: expected PNG color_type {expected_ct}, got {ct}")

    # 3. Verify Luau scripts reference exact breed names, presets, pattern dominance, parts, and bones
    genes_src = (SRC / "ReplicatedStorage/Shared/BettaGenes.luau").read_text(encoding="utf-8")
    service_src = (SRC / "ServerScriptService/BettaService.luau").read_text(encoding="utf-8")
    setup_src = (SRC / "ServerScriptService/BettaAssetSetup.luau").read_text(encoding="utf-8")
    motion_src = (SRC / "StarterPlayer/StarterPlayerScripts/BettaFinMotion.client.luau").read_text(encoding="utf-8")

    for breed in EXPECTED_BREEDS:
        if f'"{breed}"' not in genes_src:
            errors.append(f"BettaGenes.luau missing breed '{breed}'")
    for preset in EXPECTED_PRESETS:
        if f"{preset} =" not in genes_src:
            errors.append(f"BettaGenes.luau missing preset '{preset}'")
    if 'G.PatternDominance = { "Marble", "Butterfly", "Solid" }' not in genes_src:
        errors.append("BettaGenes.luau PatternDominance is not Marble > Butterfly > Solid")

    for api_fn in ("Fish.Available", "Fish.ReadDNA", "Fish.SaveDNA", "Fish.ApplyDNA", "Fish.Spawn", "Fish.SpawnPreset", "Fish.SetPreset", "Fish.SetFinMotion", "Fish.Breed", "Fish.BreedDNA"):
        if f"function {api_fn}" not in service_src:
            errors.append(f"BettaService.luau missing API function {api_fn}")

    if "Enum.AlphaMode.Overlay" not in setup_src:
        errors.append("Missing Enum.AlphaMode.Overlay enforcement in BettaAssetSetup")
    builder_src = (SRC / "ReplicatedStorage/Shared/BettaModelBuilder.luau").read_text(encoding="utf-8")
    for rname, rsrc in [("BettaService", service_src), ("BettaModelBuilder", builder_src)]:
        code_only = "\n".join(line.split("--", 1)[0] for line in rsrc.splitlines())
        for prop in (".AlphaMode", ".ColorMap", ".NormalMap"):
            if prop in code_only:
                errors.append(f"Runtime script {rname} must not access SurfaceAppearance{prop} (Plugin capability only)")

    for required_token in ("TailUpper", "TailLower", "DumboEar", "FinSpeed", "FinStrength", "BettaSwimmer"):
        if required_token not in motion_src:
            errors.append(f"BettaFinMotion.client.luau missing '{required_token}'")

    # Ensure zero fabricated Roblox asset IDs were introduced in any new Betta script
    new_scripts = [
        SRC / "ReplicatedStorage/Shared/BettaGenes.luau",
        SRC / "ServerScriptService/BettaService.luau",
        SRC / "ServerScriptService/BettaAssetSetup.luau",
        SRC / "ServerScriptService/BettaShowcase.server.luau",
        SRC / "StarterPlayer/StarterPlayerScripts/BettaFinMotion.client.luau",
    ]
    for spath in new_scripts:
        content = spath.read_text(encoding="utf-8")
        if re.search(r"rbxassetid://\d+", content):
            errors.append(f"{spath.name}: must NOT contain fabricated rbxassetid:// values")

    # 4. Verify Rojo default.project.json protects imported asset folders
    rojo = json.loads((ROOT / "default.project.json").read_text(encoding="utf-8"))
    tree = rojo.get("tree", {})
    if not tree.get("Workspace", {}).get("BettaImports", {}).get("$ignoreUnknownInstances"):
        errors.append("default.project.json missing $ignoreUnknownInstances on Workspace.BettaImports")
    if not tree.get("ServerStorage", {}).get("BettaAssets", {}).get("$ignoreUnknownInstances"):
        errors.append("default.project.json missing $ignoreUnknownInstances on ServerStorage.BettaAssets")
    if not tree.get("ReplicatedStorage", {}).get("BettaClientAssets", {}).get("$ignoreUnknownInstances"):
        errors.append("default.project.json missing $ignoreUnknownInstances on ReplicatedStorage.BettaClientAssets")

    if errors:
        print("BETTA KIT VERIFICATION FAILED:")
        for e in errors:
            print(" -", e)
        return 1

    print(
        f"PASS: Verified 6 breeds (6 .blend, 6 .glb, 6 Looks_*.glb, 66 RGBA/RGB PNGs), 103 Betta_Parts.csv entries, "
        f"12 presets, Marble > Butterfly > Solid rule, API surface, Rojo protection, and 0 fabricated Asset IDs."
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
