#!/usr/bin/env python3
"""Static validator for BettaGame_MVP Luau sources, Rojo config, and .rbxlx place file."""

import csv
import json
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "src"
CSV_PATH = ROOT / "UI_Asset_Map.csv"
RBXLX_FILES = [
    ROOT / "BettaGame_MVP.rbxlx",
    ROOT / "BettaVillage_NEW.rbxlx",
    ROOT / "BettaVillage_v5.rbxlx",
    ROOT / "BettaVillage_v6.rbxlx",
    ROOT / "BettaVillage_v7.rbxlx",
    ROOT / "BettaVillage_v8.rbxlx",
    ROOT / "BettaVillage_v9.rbxlx",
    ROOT / "BettaVillage_v10.rbxlx",
    ROOT / "BettaVillage_v11.rbxlx",
    ROOT / "BettaVillage_v12.rbxlx",
    ROOT / "BettaVillage_v13.rbxlx",
    ROOT / "BettaVillage_v14.rbxlx",
    ROOT / "BettaVillage_v15.rbxlx",
]
ROJO_JSON = ROOT / "default.project.json"

EXPECTED_SCRIPTS = {
    "BettaConfig": SRC / "ReplicatedStorage/Shared/BettaConfig.luau",
    "BettaGenes": SRC / "ReplicatedStorage/Shared/BettaGenes.luau",
    "BettaModelBuilder": SRC / "ReplicatedStorage/Shared/BettaModelBuilder.luau",
    "UIAssetPixels": SRC / "ReplicatedStorage/Shared/UIAssetPixels.luau",
    "UIAssetMap": SRC / "ReplicatedStorage/Shared/UIAssetMap.luau",
    "BettaService": SRC / "ServerScriptService/BettaService.luau",
    "BettaAssetSetup": SRC / "ServerScriptService/BettaAssetSetup.luau",
    "DataManager": SRC / "ServerScriptService/DataManager.luau",
    "BettaManager": SRC / "ServerScriptService/BettaManager.luau",
    "WorldBuilder": SRC / "ServerScriptService/WorldBuilder.luau",
    "VillageNPCManager": SRC / "ServerScriptService/VillageNPCManager.luau",
    "TankManager": SRC / "ServerScriptService/TankManager.luau",
    "JarToolManager": SRC / "ServerScriptService/JarToolManager.luau",
    "TestClientManager": SRC / "ServerScriptService/TestClientManager.luau",
    "CombatManager": SRC / "ServerScriptService/CombatManager.luau",
    "MainServer": SRC / "ServerScriptService/MainServer.luau",
    "BettaShowcase": SRC / "ServerScriptService/BettaShowcase.server.luau",
    "BettaUI": SRC / "StarterPlayer/StarterPlayerScripts/BettaUI.luau",
    "ClientController": SRC / "StarterPlayer/StarterPlayerScripts/ClientController.luau",
    "BettaFinMotion": SRC / "StarterPlayer/StarterPlayerScripts/BettaFinMotion.client.luau",
}

EXPECTED_REMOTES = {
    "FeedBetta",
    "RequestDuel",
    "UseSkill",
    "UpdatePlayerData",
    "CombatEvent",
    "EquipBetta",
    "BuyBetta",
    "Notify",
    "RequestSync",
    "UseItem",
    "BuyItem",
    "GrantTestResources",
    "OpenShopUI",
    "EquipJar",
    "EnterStadiumCorner",
    "StartExhibition",
    "TeleportZone",
    "CleanTank",
    "RollGacha",
    "BreedBettas",
    "ScoopBetta",
    "ReturnBetta",
    "CollectBreeding",
    "CancelBreeding",
    "TrainBetta",
    "BuyFarmUpgrade",
    "ClaimQuest",
    "SellOrTradeBetta",
    "SpinLuckyWheel",
    "UpdateLeaderboard",
    "EquipTrail",
    "UnlockSkillNode",
    "SpawnVehicle",
    "ClaimDailyReward",
    "ClaimIndexReward",
    "RedeemCode",
    "SaveSettings",
    "ClaimDailyQuestBonus",
}


def strip_comments_and_strings(code: str) -> str:
    """Replace comments and string literals with spaces while preserving line structure."""
    out: list[str] = []
    i = 0
    n = len(code)

    while i < n:
        ch = code[i]
        if code.startswith("--[", i):
            eq_end = i + 3
            while eq_end < n and code[eq_end] == "=":
                eq_end += 1
            if eq_end < n and code[eq_end] == "[":
                close_seq = "]" + ("=" * (eq_end - (i + 3))) + "]"
                end_idx = code.find(close_seq, eq_end + 1)
                end_idx = (end_idx + len(close_seq)) if end_idx != -1 else n
                out.append(" " * (end_idx - i))
                i = end_idx
                continue

        if code.startswith("--", i):
            nl = code.find("\n", i)
            end_idx = nl if nl != -1 else n
            out.append(" " * (end_idx - i))
            i = end_idx
            continue

        if ch == "[" and i + 1 < n and code[i + 1] in ("[", "="):
            eq_end = i + 1
            while eq_end < n and code[eq_end] == "=":
                eq_end += 1
            if eq_end < n and code[eq_end] == "[":
                close_seq = "]" + ("=" * (eq_end - (i + 1))) + "]"
                end_idx = code.find(close_seq, eq_end + 1)
                if end_idx != -1:
                    out.append(" " * (end_idx + len(close_seq) - i))
                    i = end_idx + len(close_seq)
                    continue

        if ch in ('"', "'"):
            quote = ch
            j = i + 1
            while j < n:
                if code[j] == "\\":
                    j += 2
                    continue
                if code[j] == quote:
                    j += 1
                    break
                j += 1
            out.append(" " * (j - i))
            i = j
            continue

        out.append(ch)
        i += 1

    return "".join(out)


def check_luau_file(name: str, path: Path) -> list[str]:
    errors: list[str] = []
    if not path.exists():
        return [f"Missing file: {path}"]

    raw = path.read_text(encoding="utf-8")
    cleaned = strip_comments_and_strings(raw)

    if "!=" in cleaned:
        errors.append(f"{name}: Found '!=' (must use '~=' in Luau)")

    pairs = {")": "(", "]": "[", "}": "{"}
    stack: list[str] = []
    for ch in cleaned:
        if ch in "([{":
            stack.append(ch)
        elif ch in ")]}":
            if not stack or stack[-1] != pairs[ch]:
                errors.append(f"{name}: Unbalanced delimiter '{ch}'")
                break
            stack.pop()
    if stack:
        errors.append(f"{name}: Unclosed delimiters {stack}")

    tokens = re.findall(r"(?<![.:])\b(function|if|for|while|do|repeat|end|until)\b", cleaned)
    block_stack: list[str] = []
    awaiting_do = False
    for tok in tokens:
        if tok in ("for", "while"):
            block_stack.append(tok)
            awaiting_do = True
        elif tok == "do":
            if awaiting_do:
                awaiting_do = False
            else:
                block_stack.append("do")
        elif tok in ("function", "if", "repeat"):
            awaiting_do = False
            block_stack.append(tok)
        elif tok == "until":
            awaiting_do = False
            if not block_stack or block_stack[-1] != "repeat":
                errors.append(f"{name}: 'until' without matching 'repeat'")
                break
            block_stack.pop()
        elif tok == "end":
            awaiting_do = False
            if not block_stack or block_stack[-1] == "repeat":
                errors.append(f"{name}: Unexpected 'end'")
                break
            block_stack.pop()
    if block_stack:
        errors.append(f"{name}: Unclosed blocks {block_stack}")

    for m in re.finditer(r"\bRemotes\.([A-Za-z_][A-Za-z0-9_]*)", cleaned):
        r_name = m.group(1)
        if r_name not in EXPECTED_REMOTES:
            errors.append(f"{name}: Unknown RemoteEvent reference Remotes.{r_name}")

    for m in re.finditer(r"require\([^)]*?(?:WaitForChild\s*\(\s*[\"']([A-Za-z0-9_]+)[\"']\s*\)|\.([A-Za-z0-9_]+))\s*\)", raw):
        mod_name = m.group(1) or m.group(2)
        if mod_name not in EXPECTED_SCRIPTS:
            errors.append(f"{name}: require() targets unknown module '{mod_name}'")

    return errors


def check_rojo() -> list[str]:
    if not ROJO_JSON.exists():
        return ["Missing default.project.json"]
    try:
        data = json.loads(ROJO_JSON.read_text(encoding="utf-8"))
        remotes = set(data["tree"]["ReplicatedStorage"]["Remotes"].keys()) - {"$className"}
        if remotes != EXPECTED_REMOTES:
            return [f"default.project.json remotes mismatch: {remotes ^ EXPECTED_REMOTES}"]
    except Exception as exc:
        return [f"Invalid default.project.json: {exc}"]
    return []


def check_rbxlx(rbxlx_path: Path) -> list[str]:
    errors: list[str] = []
    if not rbxlx_path.exists():
        return [f"Missing {rbxlx_path.name}"]

    try:
        tree = ET.parse(rbxlx_path)
    except ET.ParseError as exc:
        return [f"XML parse error in {rbxlx_path.name}: {exc}"]

    root = tree.getroot()
    referents: set[str] = set()
    found_remotes: set[str] = set()
    found_scripts: dict[str, str] = {}

    for elem in root.iter("Item"):
        ref = elem.attrib.get("referent")
        if not ref:
            errors.append(f"{rbxlx_path.name}: Item missing referent: {elem.attrib.get('class')}")
        elif ref in referents:
            errors.append(f"{rbxlx_path.name}: Duplicate referent: {ref}")
        else:
            referents.add(ref)

    def get_name(el: ET.Element) -> str:
        p = el.find("Properties")
        n = p.find("string[@name='Name']") if p is not None else None
        return n.text if (n is not None and n.text) else ""

    for service in root.findall("Item"):
        s_cls = service.attrib.get("class")
        if s_cls == "ReplicatedStorage":
            for child in service.findall("Item"):
                c_name = get_name(child)
                if c_name == "Remotes":
                    for r in child.findall("Item"):
                        if r.attrib.get("class") == "RemoteEvent":
                            found_remotes.add(get_name(r))
                elif c_name == "Shared":
                    for s in child.findall("Item"):
                        if s.attrib.get("class") in ("Script", "LocalScript", "ModuleScript"):
                            props = s.find("Properties")
                            src_el = props.find("ProtectedString[@name='Source']") if props is not None else None
                            found_scripts[get_name(s)] = (src_el.text or "") if src_el is not None else ""
        elif s_cls == "ServerScriptService":
            for s in service.findall("Item"):
                if s.attrib.get("class") in ("Script", "LocalScript", "ModuleScript"):
                    props = s.find("Properties")
                    src_el = props.find("ProtectedString[@name='Source']") if props is not None else None
                    found_scripts[get_name(s)] = (src_el.text or "") if src_el is not None else ""
        elif s_cls == "StarterPlayer":
            for folder in service.findall("Item"):
                if get_name(folder) == "StarterPlayerScripts":
                    for s in folder.findall("Item"):
                        if s.attrib.get("class") in ("Script", "LocalScript", "ModuleScript"):
                            props = s.find("Properties")
                            src_el = props.find("ProtectedString[@name='Source']") if props is not None else None
                            found_scripts[get_name(s)] = (src_el.text or "") if src_el is not None else ""

    if found_remotes != EXPECTED_REMOTES:
        errors.append(f"{rbxlx_path.name} RemoteEvents mismatch: missing={EXPECTED_REMOTES - found_remotes}, extra={found_remotes - EXPECTED_REMOTES}")

    if set(found_scripts.keys()) != set(EXPECTED_SCRIPTS.keys()):
        errors.append(f"{rbxlx_path.name} scripts mismatch: missing={set(EXPECTED_SCRIPTS) - set(found_scripts)}")

    for name, path in EXPECTED_SCRIPTS.items():
        if name in found_scripts:
            expected_src = path.read_text(encoding="utf-8")
            if found_scripts[name] != expected_src:
                errors.append(f"{rbxlx_path.name} script '{name}' source differs from {path}")

    return errors


def check_ui_assets() -> list[str]:
    errors: list[str] = []
    if not CSV_PATH.exists():
        return ["Missing UI_Asset_Map.csv"]
    ui_code = (SRC / "StarterPlayer/StarterPlayerScripts/BettaUI.luau").read_text(encoding="utf-8")
    cfg_code = (SRC / "ReplicatedStorage/Shared/BettaConfig.luau").read_text(encoding="utf-8")
    combined = ui_code + "\n" + cfg_code
    with CSV_PATH.open("r", encoding="utf-8-sig", newline="") as f:
        keys = [r["asset_key"].strip() for r in csv.DictReader(f) if r.get("asset_key")]
    if len(keys) != 50:
        errors.append(f"Expected 50 rows in UI_Asset_Map.csv, found {len(keys)}")
    for k in keys:
        if f'"{k}"' not in combined:
            errors.append(f"UI asset_key '{k}' is never referenced in BettaUI.luau or BettaConfig.luau")
        if not (ROOT / "ui_assets" / f"{k}.png").exists():
            errors.append(f"Missing PNG file ui_assets/{k}.png")
    return errors


def main() -> int:
    all_errors: list[str] = []

    for name, path in EXPECTED_SCRIPTS.items():
        all_errors.extend(check_luau_file(name, path))

    all_errors.extend(check_rojo())
    all_errors.extend(check_ui_assets())
    checked_rbxlx = []
    for rbxlx_path in RBXLX_FILES:
        lock_path = Path(str(rbxlx_path) + ".lock")
        if lock_path.exists():
            print(f"Warning: Skipping {rbxlx_path.name} (locked in Roblox Studio)")
            continue
        checked_rbxlx.append(rbxlx_path)
        all_errors.extend(check_rbxlx(rbxlx_path))

    if all_errors:
        print("VALIDATION FAILED:")
        for err in all_errors:
            print(" -", err)
        return 1

    names = ", ".join(p.name for p in checked_rbxlx)
    print(f"PASS: All {len(EXPECTED_SCRIPTS)} Luau scripts, {len(EXPECTED_REMOTES)} RemoteEvents, default.project.json, and [{names}] verified.")
    return 0


if __name__ == "__main__":
    sys.exit(main())

