# -*- coding: utf-8 -*-
"""
桌面萌宠 · 外置自定义皮肤包加载器 (V2: 多帧序列 + 分层 Paper-Doll 部件 + 配饰锚点)
支持从 %APPDATA%/ElectricPet/custom_skins/<skin_id>/ 读取：
1. manifest.json:
   {
     "name": "自定义皮肤名",
     "icon": "🎨",
     "desc": "描述",
     "mode": "parts" | "sequence" | "single",
     "fps": 8,
     "anchors": {
       "head": [0.0, 0.0],
       "face": [0.0, 0.0],
       "neck": [0.0, 0.0],
       "back": [0.0, 0.0],
       "hand": [0.0, 0.0]
     }
   }
2. 分层部件 (parts/):
   tail.png / body.png / head.png / ear_l.png / ear_r.png /
   eyes_open.png / eyes_blink.png / eyes_happy.png / eyes_sleep.png
3. 多帧序列:
   idle_0.png, idle_1.png... / walk_0.png... / sleep_0.png... / happy_0.png...
4. 单帧兜底:
   idle.png / walk.png / sleep.png
"""

import json
import os
import re
from typing import Any, Dict, List, Optional, Tuple

_FRAME_RE = re.compile(r"^([a-z]+)_(\d+)\.png$", re.IGNORECASE)
_MANIFEST_CACHE: Dict[str, Dict[str, Any]] = {}

DEFAULT_ANCHORS: Dict[str, Tuple[float, float]] = {
    "head": (0.0, 0.0),
    "face": (0.0, 0.0),
    "neck": (0.0, 0.0),
    "back": (0.0, 0.0),
    "hand": (0.0, 0.0),
}


def get_custom_skins_dir(app_dir: Optional[str] = None) -> str:
    if app_dir is None:
        app_dir = os.path.join(os.environ.get("APPDATA", os.path.expanduser("~")), "ElectricPet")
    return os.path.join(app_dir, "custom_skins")


def _iter_custom_skin_roots(app_dir: Optional[str] = None) -> List[str]:
    roots = [get_custom_skins_dir(app_dir)]
    if app_dir is None:
        repo_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
        local_skins = os.path.join(repo_root, "custom_skins")
        if os.path.normcase(os.path.abspath(local_skins)) != os.path.normcase(os.path.abspath(roots[0])):
            roots.append(local_skins)
    return roots


def _safe_skin_dir(skin_id: str, app_dir: Optional[str] = None) -> Optional[str]:
    if not skin_id or not skin_id.startswith("custom:"):
        return None
    folder = skin_id.split(":", 1)[1]
    if not folder or "/" in folder or "\\" in folder or ".." in folder:
        return None
    for root in _iter_custom_skin_roots(app_dir):
        skin_dir = os.path.join(root, folder)
        if os.path.isdir(skin_dir):
            return skin_dir
    return None


def _scan_sequence_frames(skin_dir: str) -> Dict[str, List[str]]:
    """扫描 <state>_<idx>.png 多帧序列并按帧号排序。"""
    grouped: Dict[str, List[Tuple[int, str]]] = {}
    try:
        entries = os.listdir(skin_dir)
    except OSError:
        return {}
    for fname in entries:
        m = _FRAME_RE.match(fname)
        if not m:
            continue
        state_key = m.group(1).lower()
        idx = int(m.group(2))
        fpath = os.path.join(skin_dir, fname)
        if os.path.isfile(fpath):
            grouped.setdefault(state_key, []).append((idx, fpath))
    return {
        k: [p for _, p in sorted(v, key=lambda item: item[0])]
        for k, v in grouped.items()
    }


def _scan_parts(skin_dir: str) -> Dict[str, str]:
    """扫描 parts/ 子目录下的分层部件 PNG。"""
    parts_dir = os.path.join(skin_dir, "parts")
    if not os.path.isdir(parts_dir):
        return {}
    out: Dict[str, str] = {}
    for key in (
        "tail", "body", "head", "ear_l", "ear_r",
        "eyes_open", "eyes_blink", "eyes_happy", "eyes_sleep",
    ):
        p = os.path.join(parts_dir, f"{key}.png")
        if os.path.isfile(p):
            out[key] = p
    return out


def _parse_anchors(raw: Any) -> Dict[str, Tuple[float, float]]:
    anchors = dict(DEFAULT_ANCHORS)
    if not isinstance(raw, dict):
        return anchors
    for slot in DEFAULT_ANCHORS:
        val = raw.get(slot)
        if isinstance(val, (list, tuple)) and len(val) >= 2:
            try:
                anchors[slot] = (
                    max(-80.0, min(80.0, float(val[0]))),
                    max(-80.0, min(80.0, float(val[1]))),
                )
            except (TypeError, ValueError):
                pass
    return anchors


def load_custom_skin_pack(skin_id: str, app_dir: Optional[str] = None) -> Optional[Dict[str, Any]]:
    """读取并缓存完整皮肤包元信息（含 mode / fps / anchors / frames / parts）。"""
    skin_dir = _safe_skin_dir(skin_id, app_dir)
    if not skin_dir:
        return None

    cached = _MANIFEST_CACHE.get(skin_dir)
    if cached is not None:
        return cached

    manifest_path = os.path.join(skin_dir, "manifest.json")
    meta: Dict[str, Any] = {}
    if os.path.isfile(manifest_path):
        try:
            with open(manifest_path, "r", encoding="utf-8") as f:
                loaded = json.load(f)
            if isinstance(loaded, dict):
                meta = loaded
        except Exception:
            meta = {}

    parts = _scan_parts(skin_dir)
    frames = _scan_sequence_frames(skin_dir)
    idle_single = os.path.join(skin_dir, "idle.png")
    has_single = os.path.isfile(idle_single)

    if not parts and not frames and not has_single:
        return None

    raw_mode = str(meta.get("mode") or "").lower()
    if raw_mode in ("parts", "sequence", "single"):
        mode = raw_mode
    elif parts.get("body") and parts.get("head"):
        mode = "parts"
    elif frames:
        mode = "sequence"
    else:
        mode = "single"

    try:
        fps = max(1.0, min(30.0, float(meta.get("fps", 8.0))))
    except (TypeError, ValueError):
        fps = 8.0

    pack = {
        "id": skin_id,
        "folder": os.path.basename(skin_dir),
        "dir": skin_dir,
        "name": str(meta.get("name") or os.path.basename(skin_dir)),
        "icon": str(meta.get("icon") or "🎨"),
        "desc": str(meta.get("desc") or "用户自定义外置皮肤包"),
        "mode": mode,
        "fps": fps,
        "anchors": _parse_anchors(meta.get("anchors")),
        "parts": parts,
        "frames": frames,
        "single": {
            "idle": idle_single if has_single else "",
            "walk": os.path.join(skin_dir, "walk.png") if os.path.isfile(os.path.join(skin_dir, "walk.png")) else "",
            "sleep": os.path.join(skin_dir, "sleep.png") if os.path.isfile(os.path.join(skin_dir, "sleep.png")) else "",
        },
    }
    if len(_MANIFEST_CACHE) < 64:
        _MANIFEST_CACHE[skin_dir] = pack
    return pack


def clear_custom_skin_cache():
    _MANIFEST_CACHE.clear()


def list_custom_skins(app_dir: Optional[str] = None) -> List[Dict[str, Any]]:
    """扫描所有合法的自定义外置皮肤包（支持单帧、序列帧与分层部件）。"""
    results = []
    seen_folders = set()
    for root in _iter_custom_skin_roots(app_dir):
        if not os.path.isdir(root):
            continue
        for folder in sorted(os.listdir(root)):
            if folder in seen_folders:
                continue
            pack = load_custom_skin_pack(f"custom:{folder}", app_dir=app_dir)
            if pack is not None:
                seen_folders.add(folder)
                results.append(pack)
    return results


def _state_bucket(state: str) -> str:
    if state in ("SLEEP", "DOZE_OFF", "KNEADING_BISCUITS"):
        return "sleep"
    if state in ("WALK", "SPRINT", "WALK_LEFT", "WALK_RIGHT"):
        return "walk"
    if state in ("ROLL_ON_BACK", "BUNNY_KICKS"):
        return "roll"
    if state in ("PLAY_YARN", "CATCH_MOUSE", "CHASE_BUTTERFLY", "CAT_STRETCH", "STRETCH_YAWN"):
        return "play"
    if state in ("HAPPY_SPIN", "HIGH_FIVE", "GLASS_BOOP", "PEEK_A_BOO"):
        return "happy"
    return "idle"


def resolve_custom_skin_image(
    skin_id: str,
    state: str,
    app_dir: Optional[str] = None,
    anim_time: float = 0.0,
) -> Optional[str]:
    """根据皮肤包状态与动画时间解析当前应渲染的 PNG 路径（支持多帧序列）。"""
    pack = load_custom_skin_pack(skin_id, app_dir=app_dir)
    if not pack:
        return None

    bucket = _state_bucket(state)
    frames = pack["frames"]
    seq = frames.get(bucket) or (frames.get("happy") if bucket in ("roll", "play") else None) or frames.get("idle")
    if seq:
        eff_fps = max(1.0, pack["fps"] * 0.45) if bucket == "sleep" else pack["fps"]
        idx = int(max(0.0, anim_time) * eff_fps) % len(seq)
        return seq[idx]

    single = pack["single"]
    return single.get(bucket) or (single.get("happy") if bucket in ("roll", "play") else None) or single.get("idle") or None
