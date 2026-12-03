# -*- coding: utf-8 -*-
"""
桌面萌宠 · 外置自定义皮肤包加载器
支持从 %APPDATA%/ElectricPet/custom_skins/<skin_id>/ 读取用户自绘 PNG 序列/贴图：
- manifest.json: {"name": "自定义皮肤名", "icon": "🎨", "desc": "描述"}
- idle.png (必需) / walk.png (可选) / sleep.png (可选)
"""

import json
import os
from typing import Dict, List, Optional


def get_custom_skins_dir(app_dir: Optional[str] = None) -> str:
    if app_dir is None:
        app_dir = os.path.join(os.environ.get("APPDATA", os.path.expanduser("~")), "ElectricPet")
    return os.path.join(app_dir, "custom_skins")


def list_custom_skins(app_dir: Optional[str] = None) -> List[Dict[str, str]]:
    """扫描所有合法的自定义外置皮肤包（必须包含 idle.png）。"""
    root = get_custom_skins_dir(app_dir)
    if not os.path.isdir(root):
        return []

    results = []
    for folder in sorted(os.listdir(root)):
        skin_dir = os.path.join(root, folder)
        if not os.path.isdir(skin_dir):
            continue
        idle_png = os.path.join(skin_dir, "idle.png")
        if not os.path.isfile(idle_png):
            continue

        manifest_path = os.path.join(skin_dir, "manifest.json")
        name = folder
        icon = "🎨"
        desc = "用户自定义外置皮肤包"
        if os.path.isfile(manifest_path):
            try:
                with open(manifest_path, "r", encoding="utf-8") as f:
                    meta = json.load(f)
                if isinstance(meta, dict):
                    name = str(meta.get("name") or name)
                    icon = str(meta.get("icon") or icon)
                    desc = str(meta.get("desc") or desc)
            except Exception:
                pass

        results.append({
            "id": f"custom:{folder}",
            "folder": folder,
            "name": name,
            "icon": icon,
            "desc": desc,
            "dir": skin_dir,
            "idle": idle_png,
            "walk": os.path.join(skin_dir, "walk.png") if os.path.isfile(os.path.join(skin_dir, "walk.png")) else idle_png,
            "sleep": os.path.join(skin_dir, "sleep.png") if os.path.isfile(os.path.join(skin_dir, "sleep.png")) else idle_png,
        })
    return results


def resolve_custom_skin_image(skin_id: str, state: str, app_dir: Optional[str] = None) -> Optional[str]:
    """根据 skin_id ('custom:<folder>') 与状态返回对应 PNG 路径。"""
    if not skin_id or not skin_id.startswith("custom:"):
        return None
    folder = skin_id.split(":", 1)[1]
    if not folder or "/" in folder or "\\" in folder or ".." in folder:
        return None
    skin_dir = os.path.join(get_custom_skins_dir(app_dir), folder)
    if not os.path.isdir(skin_dir):
        return None

    if state in ("SLEEP", "DOZE_OFF"):
        candidate = os.path.join(skin_dir, "sleep.png")
        if os.path.isfile(candidate):
            return candidate
    if state in ("WALK_LEFT", "WALK_RIGHT"):
        candidate = os.path.join(skin_dir, "walk.png")
        if os.path.isfile(candidate):
            return candidate
    idle = os.path.join(skin_dir, "idle.png")
    return idle if os.path.isfile(idle) else None
