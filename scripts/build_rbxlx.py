#!/usr/bin/env python3
"""Builds BettaGame_MVP.rbxlx from the Luau source files in src/ with Future Lighting & Atmosphere."""

import csv
import xml.etree.ElementTree as ET
from pathlib import Path
from xml.sax.saxutils import escape

import generate_ui_assets

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "src"
CSV_PATH = ROOT / "UI_Asset_Map.csv"
CUSTOM_MODELS_DIR = ROOT / "custom_models"
OUT_FILES = [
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

REMOTES = [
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
]


class ReferentGen:
    def __init__(self) -> None:
        self._n = 0

    def next(self) -> str:
        self._n += 1
        return f"RBX{self._n:04X}"


def cdata(text: str) -> str:
    return "<![CDATA[" + text.replace("]]>", "]]]]><![CDATA[>") + "]]>"


def prop_string(name: str, val: str) -> str:
    return f'<string name="{escape(name)}">{escape(val)}</string>'


def prop_bool(name: str, val: bool) -> str:
    return f'<bool name="{escape(name)}">{"true" if val else "false"}</bool>'


def prop_float(name: str, val: float) -> str:
    return f'<float name="{escape(name)}">{val}</float>'


def prop_int(name: str, val: int) -> str:
    return f'<int name="{escape(name)}">{val}</int>'


def prop_token(name: str, val: int) -> str:
    return f'<token name="{escape(name)}">{val}</token>'


def prop_vector3(name: str, x: float, y: float, z: float) -> str:
    return f'<Vector3 name="{escape(name)}"><X>{x}</X><Y>{y}</Y><Z>{z}</Z></Vector3>'


def prop_cframe(name: str, x: float, y: float, z: float) -> str:
    return (
        f'<CoordinateFrame name="{escape(name)}">'
        f"<X>{x}</X><Y>{y}</Y><Z>{z}</Z>"
        "<R00>1</R00><R01>0</R01><R02>0</R02>"
        "<R10>0</R10><R11>1</R11><R12>0</R12>"
        "<R20>0</R20><R21>0</R21><R22>1</R22>"
        "</CoordinateFrame>"
    )


def prop_color3(name: str, r: float, g: float, b: float) -> str:
    return f'<Color3 name="{escape(name)}"><R>{r}</R><G>{g}</G><B>{b}</B></Color3>'


def prop_color3uint8(name: str, r: int, g: int, b: int) -> str:
    val = (0xFF << 24) | ((r & 0xFF) << 16) | ((g & 0xFF) << 8) | (b & 0xFF)
    return f'<Color3uint8 name="{escape(name)}">{val}</Color3uint8>'


def item(refs: ReferentGen, cls: str, name: str, props: list[str], children: list[str] | None = None, indent: int = 1) -> str:
    pad = "\t" * indent
    p_pad = "\t" * (indent + 1)
    lines = [f'{pad}<Item class="{escape(cls)}" referent="{refs.next()}">', f"{p_pad}<Properties>", f"{p_pad}\t{prop_string('Name', name)}"]
    for p in props:
        lines.append(f"{p_pad}\t{p}")
    lines.append(f"{p_pad}</Properties>")
    if children:
        lines.extend(children)
    lines.append(f"{pad}</Item>")
    return "\n".join(lines)


def make_script_item(refs: ReferentGen, cls: str, name: str, path: Path, indent: int) -> str:
    source = path.read_text(encoding="utf-8")
    props = [f'<ProtectedString name="Source">{cdata(source)}</ProtectedString>']
    if cls in ("Script", "LocalScript"):
        props.append(prop_bool("Disabled", False))
    return item(refs, cls, name, props, indent=indent)


def prop_content(name: str, url: str) -> str:
    if not url:
        return f'<Content name="{escape(name)}"><null></null></Content>'
    return f'<Content name="{escape(name)}"><url>{escape(url)}</url></Content>'


def make_ui_assets_folder(refs: ReferentGen) -> str:
    decal_items: list[str] = []
    if CSV_PATH.exists():
        with CSV_PATH.open("r", encoding="utf-8-sig", newline="") as f:
            for row in csv.DictReader(f):
                key = (row.get("asset_key") or "").strip()
                if not key:
                    continue
                img_uri = (row.get("image_asset_uri") or "").strip()
                anim_uri = (row.get("animation_asset_uri") or "").strip()
                children: list[str] = []
                if anim_uri or key.startswith("emote_"):
                    children.append(
                        item(
                            refs,
                            "Animation",
                            "EmoteAnimation",
                            [prop_content("AnimationId", anim_uri)],
                            indent=4,
                        )
                    )
                decal_items.append(
                    item(
                        refs,
                        "Decal",
                        key,
                        [prop_content("Texture", img_uri)],
                        children if children else None,
                        indent=3,
                    )
                )
    return item(refs, "Folder", "UIAssets", [], decal_items, indent=2)


def make_custom_models_folder(refs: ReferentGen) -> str:
    subfolders = ["Cars", "Trees", "Flowers", "Bushes", "Plants", "Rocks", "Barriers", "Minigames", "Fireworks"]
    folder_items: list[str] = [item(refs, "Folder", sf, [], indent=3) for sf in subfolders]
    extra_xml_blocks: list[str] = []

    if CUSTOM_MODELS_DIR.exists():
        for rbxmx_path in sorted(CUSTOM_MODELS_DIR.glob("*.rbxmx")):
            try:
                tree = ET.parse(rbxmx_path)
                root = tree.getroot()
                for child in root.findall("Item"):
                    for elem in child.iter("Item"):
                        elem.attrib["referent"] = refs.next()
                    extra_xml_blocks.append(ET.tostring(child, encoding="unicode"))
            except ET.ParseError as exc:
                print(f"Warning: skipped invalid .rbxmx {rbxmx_path.name}: {exc}")

    children = folder_items + extra_xml_blocks
    return item(refs, "Folder", "CustomModels", [], children, indent=2)


def main() -> None:
    generate_ui_assets.main()
    refs = ReferentGen()

    # Workspace children
    baseplate = item(
        refs,
        "Part",
        "Baseplate",
        [
            prop_bool("Anchored", True),
            prop_bool("Locked", True),
            prop_cframe("CFrame", 0, -8, 0),
            prop_vector3("size", 780, 16, 780),
            prop_color3uint8("Color3uint8", 66, 122, 58),
            prop_token("Material", 1280),
            prop_token("TopSurface", 0),
            prop_token("BottomSurface", 0),
        ],
        indent=2,
    )

    spawn = item(
        refs,
        "SpawnLocation",
        "SpawnLocation",
        [
            prop_bool("Anchored", True),
            prop_cframe("CFrame", 0, 0.25, 58),
            prop_vector3("size", 10, 0.5, 10),
            prop_float("Transparency", 1.0),
            prop_color3uint8("Color3uint8", 162, 144, 118),
            prop_int("Duration", 0),
            prop_token("TopSurface", 0),
            prop_token("BottomSurface", 0),
        ],
        indent=2,
    )

    tanks_folder = item(refs, "Folder", "Tanks", [], indent=2)
    arena_folder = item(refs, "Folder", "CombatArena", [], indent=2)
    world_folder = item(refs, "Folder", "WorldDecor", [], indent=2)
    npcs_folder = item(refs, "Folder", "VillageNPCs", [], indent=2)
    clients_folder = item(refs, "Folder", "TestClients", [], indent=2)
    betta_imports_folder = item(refs, "Folder", "BettaImports", [], indent=2)

    workspace_item = item(refs, "Workspace", "Workspace", [], [baseplate, spawn, tanks_folder, arena_folder, world_folder, npcs_folder, clients_folder, betta_imports_folder], indent=1)

    # Future Lighting + Atmosphere + Post-Processing (Balanced non-overexposed)
    atmo = item(
        refs,
        "Atmosphere",
        "SanctuaryAtmosphere",
        [
            prop_float("Density", 0.24),
            prop_float("Offset", 0.20),
            prop_color3("Color", 0.78, 0.83, 0.89),
            prop_color3("Decay", 0.40, 0.44, 0.50),
            prop_float("Glare", 0.08),
            prop_float("Haze", 1.0),
        ],
        indent=2,
    )
    bloom = item(
        refs,
        "BloomEffect",
        "SanctuaryBloom",
        [
            prop_bool("Enabled", True),
            prop_float("Intensity", 0.12),
            prop_float("Size", 18.0),
            prop_float("Threshold", 1.15),
        ],
        indent=2,
    )
    sunrays = item(
        refs,
        "SunRaysEffect",
        "SanctuarySunRays",
        [
            prop_bool("Enabled", True),
            prop_float("Intensity", 0.025),
            prop_float("Spread", 0.25),
        ],
        indent=2,
    )
    cc = item(
        refs,
        "ColorCorrectionEffect",
        "SanctuaryColorGrade",
        [
            prop_bool("Enabled", True),
            prop_float("Brightness", 0.0),
            prop_float("Contrast", 0.08),
            prop_float("Saturation", 0.06),
            prop_color3("TintColor", 0.99, 0.98, 0.96),
        ],
        indent=2,
    )

    lighting_item = item(
        refs,
        "Lighting",
        "Lighting",
        [
            prop_token("Technology", 4),  # Future Lighting
            prop_bool("GlobalShadows", True),
            prop_float("ClockTime", 15.2),
            prop_float("Brightness", 1.55),
            prop_float("ExposureCompensation", -0.25),
            prop_float("EnvironmentDiffuseScale", 0.55),
            prop_float("EnvironmentSpecularScale", 0.45),
            prop_color3("Ambient", 0.20, 0.23, 0.27),
            prop_color3("OutdoorAmbient", 0.35, 0.38, 0.46),
        ],
        [atmo, bloom, sunrays, cc],
        indent=1,
    )

    # ReplicatedStorage
    remote_items = [item(refs, "RemoteEvent", r_name, [], indent=3) for r_name in REMOTES]
    remotes_folder = item(refs, "Folder", "Remotes", [], remote_items, indent=2)
    ui_assets_folder = make_ui_assets_folder(refs)
    custom_models_folder = make_custom_models_folder(refs)

    shared_dir = SRC / "ReplicatedStorage" / "Shared"
    shared_items = [
        make_script_item(refs, "ModuleScript", "BettaConfig", shared_dir / "BettaConfig.luau", indent=3),
        make_script_item(refs, "ModuleScript", "BettaGenes", shared_dir / "BettaGenes.luau", indent=3),
        make_script_item(refs, "ModuleScript", "BettaModelBuilder", shared_dir / "BettaModelBuilder.luau", indent=3),
        make_script_item(refs, "ModuleScript", "UIAssetPixels", shared_dir / "UIAssetPixels.luau", indent=3),
        make_script_item(refs, "ModuleScript", "UIAssetMap", shared_dir / "UIAssetMap.luau", indent=3),
    ]
    shared_folder = item(refs, "Folder", "Shared", [], shared_items, indent=2)
    betta_client_assets_folder = item(
        refs,
        "Folder",
        "BettaClientAssets",
        [],
        [
            item(refs, "Folder", "Templates", [], indent=3),
            item(refs, "Folder", "Looks", [], indent=3),
        ],
        indent=2,
    )

    rep_storage_item = item(refs, "ReplicatedStorage", "ReplicatedStorage", [], [remotes_folder, ui_assets_folder, custom_models_folder, betta_client_assets_folder, shared_folder], indent=1)

    # ServerStorage (BettaAssets staging folders for imported 3D models & pattern looks)
    betta_assets_folder = item(
        refs,
        "Folder",
        "BettaAssets",
        [],
        [
            item(refs, "Folder", "Templates", [], indent=3),
            item(refs, "Folder", "Looks", [], indent=3),
            item(refs, "Folder", "ImportSources", [], indent=3),
        ],
        indent=2,
    )
    server_storage_item = item(refs, "ServerStorage", "ServerStorage", [], [betta_assets_folder], indent=1)

    # ServerScriptService
    sss_dir = SRC / "ServerScriptService"
    sss_items = [
        make_script_item(refs, "ModuleScript", "BettaService", sss_dir / "BettaService.luau", indent=2),
        make_script_item(refs, "ModuleScript", "BettaAssetSetup", sss_dir / "BettaAssetSetup.luau", indent=2),
        make_script_item(refs, "ModuleScript", "DataManager", sss_dir / "DataManager.luau", indent=2),
        make_script_item(refs, "ModuleScript", "BettaManager", sss_dir / "BettaManager.luau", indent=2),
        make_script_item(refs, "ModuleScript", "WorldBuilder", sss_dir / "WorldBuilder.luau", indent=2),
        make_script_item(refs, "ModuleScript", "VillageNPCManager", sss_dir / "VillageNPCManager.luau", indent=2),
        make_script_item(refs, "ModuleScript", "TankManager", sss_dir / "TankManager.luau", indent=2),
        make_script_item(refs, "ModuleScript", "JarToolManager", sss_dir / "JarToolManager.luau", indent=2),
        make_script_item(refs, "ModuleScript", "TestClientManager", sss_dir / "TestClientManager.luau", indent=2),
        make_script_item(refs, "ModuleScript", "CombatManager", sss_dir / "CombatManager.luau", indent=2),
        make_script_item(refs, "Script", "MainServer", sss_dir / "MainServer.luau", indent=2),
        make_script_item(refs, "Script", "BettaShowcase", sss_dir / "BettaShowcase.server.luau", indent=2),
    ]
    sss_item = item(refs, "ServerScriptService", "ServerScriptService", [], sss_items, indent=1)

    # StarterPlayer -> StarterPlayerScripts
    sps_dir = SRC / "StarterPlayer" / "StarterPlayerScripts"
    sps_items = [
        make_script_item(refs, "ModuleScript", "BettaUI", sps_dir / "BettaUI.luau", indent=3),
        make_script_item(refs, "LocalScript", "ClientController", sps_dir / "ClientController.luau", indent=3),
        make_script_item(refs, "LocalScript", "BettaFinMotion", sps_dir / "BettaFinMotion.client.luau", indent=3),
    ]
    sps_folder = item(refs, "StarterPlayerScripts", "StarterPlayerScripts", [], sps_items, indent=2)
    starter_player_props = [
        prop_bool("EnableMouseLockOption", False),
        prop_token("CameraMode", 0),
        prop_float("CameraMinZoomDistance", 5.0),
        prop_float("CameraMaxZoomDistance", 58.0),
    ]
    starter_player_item = item(refs, "StarterPlayer", "StarterPlayer", starter_player_props, [sps_folder], indent=1)

    xml_content = "\n".join(
        [
            '<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">',
            "\t<External>null</External>",
            "\t<External>nil</External>",
            workspace_item,
            lighting_item,
            rep_storage_item,
            server_storage_item,
            sss_item,
            starter_player_item,
            "</roblox>",
            "",
        ]
    )

    for out_path in OUT_FILES:
        try:
            out_path.write_text(xml_content, encoding="utf-8")
            print(f"Built {out_path.name}: {len(sss_items) + len(shared_items) + len(sps_items)} scripts, {len(REMOTES)} RemoteEvents ({out_path.stat().st_size} bytes)")
        except PermissionError:
            print(f"Skipped {out_path.name} (currently locked in Roblox Studio)")


if __name__ == "__main__":
    main()

