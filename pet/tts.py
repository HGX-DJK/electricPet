# -*- coding: utf-8 -*-
"""
桌面萌宠 · 轻量原生语音朗读模块 (Windows SAPI)
零第三方依赖，在后台线程调用系统语音合成，不阻塞 Qt 主线程。
"""

import subprocess
import sys
import threading

_tts_lock = threading.Lock()


def sanitize_tts_text(text: str) -> str:
    """清洗文本中的控制字符，限制长度，确保安全传入语音引擎。"""
    if not text:
        return ""
    cleaned = "".join(ch for ch in str(text) if ch.isprintable() and ch not in ('"', "'", "`", "$"))
    return cleaned.strip()[:160]


def speak_async(text: str, enabled: bool = True) -> bool:
    """异步朗读文本；非 Windows 或禁用时静默返回 False。"""
    if not enabled or sys.platform != "win32":
        return False
    safe_text = sanitize_tts_text(text)
    if not safe_text:
        return False

    def _run():
        if not _tts_lock.acquire(blocking=False):
            return
        try:
            ps_cmd = (
                "Add-Type -AssemblyName System.Speech; "
                "$s = New-Object System.Speech.Synthesis.SpeechSynthesizer; "
                "$s.Rate = 1; "
                f"$s.Speak('{safe_text}')"
            )
            creationflags = getattr(subprocess, "CREATE_NO_WINDOW", 0)
            subprocess.run(
                ["powershell", "-NoProfile", "-NonInteractive", "-Command", ps_cmd],
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                timeout=12,
                creationflags=creationflags,
            )
        except Exception:
            pass
        finally:
            _tts_lock.release()

    threading.Thread(target=_run, daemon=True).start()
    return True
