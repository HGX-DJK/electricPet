# -*- coding: utf-8 -*-
"""
桌面萌宠 · 零外部依赖轻量 AI 对话客户端
仅使用 Python 标准库 (urllib.request / json / re)，支持 OpenAI / DeepSeek / MiniMax 兼容接口，
未配置 API Key 时自动降级为本地拟真陪伴回复。
"""

import json
import random
import re
import urllib.error
import urllib.request
from typing import Callable, Optional, Tuple

_ACTION_RE = re.compile(r"\[ACTION:(SPIN|YARN|SLEEP|FEED|BATH|DANCE|BUTTERFLY|TILT)\]", re.IGNORECASE)

_ACTION_MAP = {
    "SPIN": "HAPPY_SPIN",
    "YARN": "PLAY_YARN",
    "SLEEP": "DOZE_OFF",
    "DANCE": "HEAD_BOB_MUSIC",
    "BUTTERFLY": "CHASE_BUTTERFLY",
    "TILT": "TILT_HEAD",
    "FEED": "FEED",
    "BATH": "BATH",
}


def parse_ai_reply(raw_text: str) -> Tuple[str, Optional[str]]:
    """清洗 AI 回复中的 [ACTION:...] 指令标签并返回 (纯文本, 动作代号)。"""
    if not raw_text:
        return "波可歪着小脑袋看着主人~ 🐾", None
    action_code = None
    match = _ACTION_RE.search(raw_text)
    if match:
        action_code = _ACTION_MAP.get(match.group(1).upper())
    clean_text = _ACTION_RE.sub("", raw_text).strip()
    return clean_text or "喵呜~ 主人叫波可有什么事呀？✨", action_code


def local_fallback_reply(prompt: str, pet_name: str = "波可", mood: float = 90.0) -> Tuple[str, Optional[str]]:
    """无 API Key 或网络异常时的本地拟真智能回复。"""
    low = (prompt or "").lower()
    if any(k in low for k in ("累", "困", "辛苦", "tired", "sleep")):
        return f"主人辛苦啦！{pet_name}给你揉揉肩，记得喝口水休息 5 分钟哦~ 💤", "TILT_HEAD"
    if any(k in low for k in ("饿", "吃", "饭", "鱼", "hungry", "eat")):
        return "听到吃的！波可的耳朵瞬间竖起来啦~ 🐟✨", "HAPPY_SPIN"
    if any(k in low for k in ("代码", "bug", "写", "程序", "code", "python")):
        return "波可已经戴好极客护目镜，帮主人一起盯着屏幕抓 Bug！💻⚡", "TILT_HEAD"
    if any(k in low for k in ("开心", "棒", "可爱", "乖", "good", "cute")):
        return "嘿嘿~ 被主人夸奖好开心，原地转个圈圈给你看！✨", "HAPPY_SPIN"
    if any(k in low for k in ("跳舞", "歌", "音乐", "dance", "music")):
        return "收到！动次打次~ 戴上耳机跟波可一起摇摆！🎧🎵", "HEAD_BOB_MUSIC"
    mood_hint = "今天状态超棒" if mood >= 80 else "有点想求摸摸"
    return random.choice([
        f"{pet_name}一直都在桌面上陪着主人呢~ ({mood_hint}) 🐾",
        "喵呜？主人是在跟波可说话吗~ 歪头认真倾听中！👀",
        "只要主人在身边，波可就充满能量啦！✨",
    ]), "SIT_WAG_TAIL"


def request_ai_chat(
    prompt: str,
    api_key: str,
    base_url: str = "https://api.openai.com/v1/chat/completions",
    model_name: str = "gpt-4o-mini",
    pet_name: str = "波可",
    personality_name: str = "纯真软萌体",
    timeout: float = 15.0,
) -> Tuple[str, Optional[str], bool]:
    """
    同步发起对话请求（供后台线程调用）。
    返回: (reply_text, action_code, is_fallback)
    """
    key = (api_key or "").strip()
    if not key:
        text, act = local_fallback_reply(prompt, pet_name=pet_name)
        return text, act, True

    url = (base_url or "https://api.openai.com/v1/chat/completions").strip()
    if not url.endswith("/chat/completions"):
        url = url.rstrip("/") + "/chat/completions"

    system_prompt = (
        f"你是桌面电子宠物「{pet_name}」，当前性格是「{personality_name}」。"
        "请用简洁、治愈、可爱的中文回复主人（不超过60字）。"
        "如果合适，可在回复末尾附带一个动作指令标签："
        "[ACTION:SPIN]、[ACTION:DANCE]、[ACTION:TILT]、[ACTION:YARN] 或 [ACTION:SLEEP]。"
    )
    payload = {
        "model": (model_name or "gpt-4o-mini").strip(),
        "messages": [
            {"role": "system", "content": system_prompt},
            {"role": "user", "content": prompt},
        ],
        "max_tokens": 140,
        "temperature": 0.8,
    }
    data = json.dumps(payload, ensure_ascii=False).encode("utf-8")
    req = urllib.request.Request(
        url,
        data=data,
        headers={
            "Content-Type": "application/json",
            "Authorization": f"Bearer {key}",
        },
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            body = json.loads(resp.read().decode("utf-8", errors="replace"))
        choices = body.get("choices") or []
        if choices:
            msg = choices[0].get("message", {}).get("content", "")
            text, act = parse_ai_reply(msg)
            return text, act, False
    except Exception:
        pass

    text, act = local_fallback_reply(prompt, pet_name=pet_name)
    return text, act, True
