#!/usr/bin/env python3
"""Safely updates script Sources in existing .rbxlx files without overwriting
any Studio-imported models, BettaAssets, WorldDecor, or CustomModels."""

import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "src"

SCRIPTS = {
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


def cdata(text: str) -> str:
    return "<![CDATA[" + text.replace("]]>", "]]]]><![CDATA[>") + "]]>"


def get_name(el: ET.Element) -> str:
    pr = el.find("Properties")
    if pr is None:
        return ""
    for s in pr.findall("string"):
        if s.attrib.get("name") == "Name":
            return s.text or ""
    return ""


def find_script_referents(rbxlx_path: Path) -> dict[str, str]:
    root = ET.parse(rbxlx_path).getroot()
    refs: dict[str, str] = {}
    script_classes = ("Script", "LocalScript", "ModuleScript")

    for svc in root.findall("Item"):
        cls = svc.attrib.get("class")
        if cls == "ReplicatedStorage":
            for child in svc.findall("Item"):
                if get_name(child) == "Shared":
                    for s in child.findall("Item"):
                        if s.attrib.get("class") in script_classes:
                            refs[get_name(s)] = s.attrib["referent"]
        elif cls == "ServerScriptService":
            for s in svc.findall("Item"):
                if s.attrib.get("class") in script_classes:
                    refs[get_name(s)] = s.attrib["referent"]
        elif cls == "StarterPlayer":
            for folder in svc.findall("Item"):
                if get_name(folder) == "StarterPlayerScripts":
                    for s in folder.findall("Item"):
                        if s.attrib.get("class") in script_classes:
                            refs[get_name(s)] = s.attrib["referent"]
    return refs


def sync_file(rbxlx_path: Path) -> int:
    lock_path = Path(str(rbxlx_path) + ".lock")
    if lock_path.exists():
        print(f"SKIP {rbxlx_path.name} (locked by Roblox Studio)")
        return 0

    refs = find_script_referents(rbxlx_path)
    xml_text = rbxlx_path.read_text(encoding="utf-8")
    updated = 0

    for name, src_path in SCRIPTS.items():
        ref = refs.get(name)
        if not ref:
            continue
        new_src = src_path.read_text(encoding="utf-8")
        pattern = re.compile(
            rf'(<Item class="(?:Script|LocalScript|ModuleScript)" referent="{re.escape(ref)}">\s*<Properties>.*?<ProtectedString name="Source">)(.*?)(</ProtectedString>)',
            re.S,
        )
        m = pattern.search(xml_text)
        if not m:
            raise RuntimeError(f"Could not locate Source tag for {name} ({ref}) in {rbxlx_path.name}")
        desired_inner = cdata(new_src)
        if m.group(2) != desired_inner:
            xml_text = xml_text[: m.start(2)] + desired_inner + xml_text[m.end(2) :]
            updated += 1

    if updated > 0:
        rbxlx_path.write_text(xml_text, encoding="utf-8")
    print(f"SYNC {rbxlx_path.name}: updated {updated} script(s)")
    return updated


def main() -> int:
    rbxlx_files = sorted(ROOT.glob("*.rbxlx"))
    for p in rbxlx_files:
        sync_file(p)
    return 0


if __name__ == "__main__":
    sys.exit(main())
