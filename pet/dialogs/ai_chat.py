# -*- coding: utf-8 -*-
"""
桌面萌宠 · 轻量 AI 对话弹窗 (ChatDialog)
通过后台线程调用 pet.ai_client，支持 OpenAI/DeepSeek/MiniMax 兼容接口或本地拟真降级，
回复中的 [ACTION:...] 标签会自动触发宠物动作。
"""

import threading
from PyQt6.QtCore import Qt, pyqtSignal, QObject
from PyQt6.QtGui import QFont
from PyQt6.QtWidgets import (
    QApplication, QCheckBox, QDialog, QVBoxLayout, QHBoxLayout, QLabel, QLineEdit, QPushButton, QTextEdit
)

from pet.ai_client import request_ai_chat
from pet.audio import sound_manager
from pet.theme import qss
from pet.tts import speak_async


class _ChatSignals(QObject):
    finished = pyqtSignal(str, str, bool)


class ChatDialog(QDialog):
    """与波可聊两句的轻量赛博对话弹窗。"""

    def __init__(self, model, pet_window=None, parent=None):
        super().__init__(parent or pet_window)
        self.model = model
        self.pet_window = pet_window
        self._signals = _ChatSignals()
        self._signals.finished.connect(self._on_reply_ready)

        self.setWindowTitle("💬 和波可聊两句")
        self.setFixedSize(400, 360)
        self.setWindowFlags(self.windowFlags() | Qt.WindowType.WindowStaysOnTopHint)
        self.setStyleSheet(qss("""
            QDialog {
                background-color: @slate_900@;
                color: @slate_50@;
            }
            QTextEdit {
                background-color: @slate_800@;
                color: @slate_50@;
                border: 1px solid @slate_700@;
                border-radius: 10px;
                padding: 8px;
            }
            QLineEdit {
                background-color: @slate_800@;
                color: @slate_50@;
                border: 1px solid @sky_500@;
                border-radius: 8px;
                padding: 6px 10px;
            }
            QPushButton {
                background-color: @sky_500@;
                color: @slate_900@;
                font-weight: bold;
                border-radius: 8px;
                padding: 6px 14px;
            }
            QPushButton:hover {
                background-color: @sky_400@;
            }
        """))

        layout = QVBoxLayout(self)
        layout.setContentsMargins(14, 14, 14, 14)
        layout.setSpacing(10)

        header_row = QHBoxLayout()
        mode_hint = "云端 AI 模式" if (model.ai_api_key or "").strip() else "本地拟真模式（可在设置中填入 API Key 开启云端 AI）"
        header = QLabel(f"🐾 {model.name} · {mode_hint}")
        header.setFont(QFont("Microsoft YaHei UI", 9, QFont.Weight.Bold))
        header.setStyleSheet(qss("color: @sky_400@;"))
        header_row.addWidget(header)
        header_row.addStretch()
        self.tts_cb = QCheckBox("🔊 语音播报")
        self.tts_cb.setChecked(False)
        self.tts_cb.setStyleSheet(qss("color: @slate_300@; font-size: 11px;"))
        header_row.addWidget(self.tts_cb)
        layout.addLayout(header_row)

        self.history_box = QTextEdit()
        self.history_box.setReadOnly(True)
        self.history_box.setFont(QFont("Microsoft YaHei UI", 9))
        self.history_box.append("🐾 波可：主人好呀~ 今天想聊点什么？")
        layout.addWidget(self.history_box)

        input_row = QHBoxLayout()
        self.input_edit = QLineEdit()
        self.input_edit.setPlaceholderText("输入想对波可说的话，按回车发送...")
        self.input_edit.returnPressed.connect(self._send_message)
        input_row.addWidget(self.input_edit)

        self.clip_btn = QPushButton("📋 剪贴板")
        self.clip_btn.setToolTip("读取剪贴板内容并让波可帮忙解释或总结")
        self.clip_btn.clicked.connect(self._ask_clipboard)
        input_row.addWidget(self.clip_btn)

        self.send_btn = QPushButton("发送")
        self.send_btn.clicked.connect(self._send_message)
        input_row.addWidget(self.send_btn)
        layout.addLayout(input_row)

    def _ask_clipboard(self):
        clip = QApplication.clipboard().text().strip() if QApplication.clipboard() else ""
        if not clip:
            self.history_box.append("\n🐾 波可：剪贴板里空空的哦~ 先复制一段文字或报错再来问我吧！")
            return
        snippet = clip[:600]
        self.input_edit.setText(f"请帮我简明解释或总结这段内容：\n{snippet}")
        self._send_message()

    def _send_message(self):
        text = self.input_edit.text().strip()
        if not text:
            return
        self.input_edit.clear()
        self.send_btn.setEnabled(False)
        self.history_box.append(f"\n🧑 主人：{text}")
        sound_manager.play("click")

        def _worker():
            reply, action, is_fallback = request_ai_chat(
                prompt=text,
                api_key=getattr(self.model, "ai_api_key", ""),
                base_url=getattr(self.model, "ai_base_url", ""),
                model_name=getattr(self.model, "ai_model", "gpt-4o-mini"),
                pet_name=self.model.name,
                personality_name=self.model.personality_info["name"],
            )
            self._signals.finished.emit(reply, action or "", is_fallback)

        threading.Thread(target=_worker, daemon=True).start()

    def _on_reply_ready(self, reply: str, action: str, is_fallback: bool):
        self.send_btn.setEnabled(True)
        self.history_box.append(f"🐾 波可：{reply}")
        if self.tts_cb.isChecked() and getattr(self.model, "sound_enabled", True):
            speak_async(reply, enabled=True)
        if self.pet_window is not None:
            if action and action not in ("FEED", "BATH"):
                self.pet_window.play_action(action, custom_msg=reply, allow_interrupt_focus=False)
            else:
                self.pet_window.dialogue.say(reply, duration=5.0)
