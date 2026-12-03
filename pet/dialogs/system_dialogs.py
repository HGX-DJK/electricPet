# -*- coding: utf-8 -*-
import copy
import math
import os
import random
import sys
try:
    import winreg
except ImportError:
    winreg = None
from PyQt6.QtCore import Qt, QTimer, QPropertyAnimation, QEasingCurve, QRectF, QEvent, QPoint, QPointF
from PyQt6.QtWidgets import (
    QWidget, QDialog, QVBoxLayout, QHBoxLayout, QLabel, QLineEdit, QInputDialog,
    QPushButton, QProgressBar, QSlider, QCheckBox, QComboBox,
    QFrame, QGridLayout, QTabWidget, QScrollArea, QGraphicsDropShadowEffect,
    QApplication, QStackedWidget
)
from PyQt6.QtGui import QFont, QIcon, QColor, QPainter, QCursor, QBrush, QPen, QLinearGradient, QRadialGradient
from pet.audio import sound_manager
from pet.custom_skins import list_custom_skins
from pet.model import GACHA_POOL
from pet.qt_safe import safe_slot
from pet.theme import Alpha, Palette, qss
from pet.menus import (
    SKIN_CATALOG, ActionCardButton, CyberHoloChamberWidget,
    ModernBaseDialog, CyberGearCard, CyberTabButton,
)

class FocusDialog(ModernBaseDialog):
    """赛博全息深度专注力场 (Cyber Focus Matrix)"""
    def __init__(self, model, pet_window, parent=None):
        super().__init__(
            title="深度专注 · 赛博心流力场",
            subtitle="设定专注时长，波可将开启静默心流守护",
            icon_emoji="🍅",
            parent=pet_window or parent,
            fixed_width=450,
            fixed_height=440
        )
        self.model = model
        self.pet_window = pet_window
        self.selected_minutes = 25

        self._refresh_timer = QTimer(self)
        self._refresh_timer.timeout.connect(self._on_tick_update)

        self._build_ui()

    def _build_ui(self):
        # 清空现有子控件
        while self.content_layout.count():
            item = self.content_layout.takeAt(0)
            if item.widget():
                item.widget().deleteLater()

        if self.model.is_studying:
            self._build_active_view()
            self._refresh_timer.start(1000)
        else:
            self._build_setup_view()
            self._refresh_timer.stop()

    def _build_active_view(self):
        layout = self.content_layout
        layout.setSpacing(14)

        # 正在专注全息 HUD 卡片
        hud_card = QFrame()
        hud_card.setStyleSheet(qss("""
            QFrame {
                background: qlineargradient(x1:0, y1:0, x2:0, y2:1, stop:0 @ink_95@, stop:1 @slate_900_95@);
                border: 1.5px solid @sky_500@;
                border-radius: 16px;
            }
        """))
        card_l = QVBoxLayout(hud_card)
        card_l.setContentsMargins(18, 16, 18, 16)
        card_l.setAlignment(Qt.AlignmentFlag.AlignCenter)

        status_lbl = QLabel("🛡️ 深度心流守护力场已展开")
        status_lbl.setFont(QFont("Microsoft YaHei UI", 11, QFont.Weight.Bold))
        status_lbl.setStyleSheet(qss("color: @sky_400@;"))
        status_lbl.setAlignment(Qt.AlignmentFlag.AlignCenter)
        card_l.addWidget(status_lbl)

        # 倒计时大字符
        self.time_lbl = QLabel(self._format_time_left())
        self.time_lbl.setFont(QFont("Consolas", 36, QFont.Weight.Bold))
        self.time_lbl.setStyleSheet(qss("color: @slate_50@; letter-spacing: 2px; padding: 10px 0;"))
        self.time_lbl.setAlignment(Qt.AlignmentFlag.AlignCenter)
        card_l.addWidget(self.time_lbl)

        # 全息进度条
        self.pbar = QProgressBar()
        self.pbar.setFixedHeight(8)
        self.pbar.setTextVisible(False)
        self.pbar.setStyleSheet(qss("""
            QProgressBar {
                background-color: @slate_800@;
                border: none;
                border-radius: 4px;
            }
            QProgressBar::chunk {
                background: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 @sky_600@, stop:1 @sky_400@);
                border-radius: 4px;
            }
        """))
        total = max(1, int(self.model.study_duration))
        left = max(0, int(self.model.study_time_left))
        elapsed = max(0, total - left)
        self.pbar.setRange(0, total)
        self.pbar.setValue(elapsed)
        card_l.addWidget(self.pbar)

        tip_lbl = QLabel(f"总时长: {int(total // 60)} 分钟 · 达成后自动奖励 50 EXP 与大量好心情 ✨")
        tip_lbl.setFont(QFont("Microsoft YaHei UI", 9))
        tip_lbl.setStyleSheet(qss("color: @slate_400@; margin-top: 6px;"))
        tip_lbl.setAlignment(Qt.AlignmentFlag.AlignCenter)
        card_l.addWidget(tip_lbl)

        layout.addWidget(hud_card)
        layout.addStretch()

        # 底部操作按钮
        btn_box = QHBoxLayout()
        btn_cancel = QPushButton("⏹️ 提前结束专注")
        btn_cancel.setFixedHeight(38)
        btn_cancel.setStyleSheet(qss("""
            QPushButton {
                background-color: @rose_500_15@;
                border: 1px solid @rose_500@;
                color: @rose_300@;
                border-radius: 12px;
                font-weight: 500;
            }
            QPushButton:hover {
                background-color: @rose_500_30@;
                color: @white@;
            }
        """))
        btn_cancel.clicked.connect(self._stop_focus)
        btn_box.addWidget(btn_cancel)

        btn_keep = QPushButton("🛡️ 保持静默守护")
        btn_keep.setObjectName("PrimaryBtn")
        btn_keep.setFixedHeight(38)
        btn_keep.clicked.connect(self.accept)
        btn_box.addWidget(btn_keep)

        layout.addLayout(btn_box)

    def _format_time_left(self):
        secs = max(0, int(getattr(self.model, "study_time_left", 0)))
        m = secs // 60
        s = secs % 60
        return f"{m:02d}:{s:02d}"

    def _on_tick_update(self):
        if not self.model.is_studying:
            self._refresh_timer.stop()
            self._build_ui()
            return
        if hasattr(self, "time_lbl"):
            self.time_lbl.setText(self._format_time_left())
        if hasattr(self, "pbar"):
            total = max(1, int(self.model.study_duration))
            left = max(0, int(self.model.study_time_left))
            self.pbar.setValue(max(0, total - left))

    def _stop_focus(self):
        self.model.cancel_focus_timer()
        if self.pet_window:
            self.pet_window.dialogue.say("专注提前结束啦。随时欢迎开启下一次心流旅程！☕")
        self._build_ui()

    def _build_setup_view(self):
        layout = self.content_layout
        layout.setSpacing(10)

        title = QLabel("🎯 选择极客专注模式或滑动微调：")
        title.setFont(QFont("Microsoft YaHei UI", 11, QFont.Weight.Bold))
        title.setStyleSheet(qss("color: @slate_50@;"))
        layout.addWidget(title)

        # 4 战术预设网格
        grid = QGridLayout()
        grid.setSpacing(8)

        presets = [
            (15, "⚡ 15m 灵感极速跑", "短促高能冲刺"),
            (25, "🍅 25m 经典番茄钟", "标准心流节拍"),
            (45, "💻 45m 深度工坊", "深度复杂任务"),
            (60, "🚀 60m 极客沉浸代码", "彻底心流模式"),
        ]

        self.preset_btns = []
        for idx, (m, name, desc) in enumerate(presets):
            btn = QPushButton(f"{name}\n{desc}")
            btn.setFixedHeight(54)
            btn.setFont(QFont("Microsoft YaHei UI", 9))
            btn.setCursor(Qt.CursorShape.PointingHandCursor)
            btn.clicked.connect(lambda checked, mins=m: self._select_preset(mins))
            grid.addWidget(btn, idx // 2, idx % 2)
            self.preset_btns.append((m, btn))

        layout.addLayout(grid)

        # 滑块自由微调
        slider_card = QFrame()
        slider_card.setStyleSheet(qss("""
            QFrame {
                background: @slate_900_70@;
                border: 1px solid @slate_700@;
                border-radius: 12px;
                padding: 6px;
            }
        """))
        sl_layout = QVBoxLayout(slider_card)
        sl_layout.setContentsMargins(10, 6, 10, 6)
        sl_layout.setSpacing(4)

        self.custom_val_lbl = QLabel(f"自定义时长调节: {self.selected_minutes} 分钟")
        self.custom_val_lbl.setFont(QFont("Microsoft YaHei UI", 9, QFont.Weight.Bold))
        self.custom_val_lbl.setStyleSheet(qss("color: @sky_400@;"))
        sl_layout.addWidget(self.custom_val_lbl)

        self.slider = QSlider(Qt.Orientation.Horizontal)
        self.slider.setRange(5, 120)
        self.slider.setValue(self.selected_minutes)
        self.slider.setStyleSheet(qss("""
            QSlider::groove:horizontal {
                height: 6px;
                background: @slate_800@;
                border-radius: 3px;
            }
            QSlider::sub-page:horizontal {
                background: @sky_500@;
                border-radius: 3px;
            }
            QSlider::handle:horizontal {
                background: @sky_400@;
                width: 16px;
                margin-top: -5px;
                margin-bottom: -5px;
                border-radius: 8px;
            }
        """))
        self.slider.valueChanged.connect(self._on_slider_change)
        sl_layout.addWidget(self.slider)

        layout.addWidget(slider_card)

        # 绑定便签待办作为本轮专注目标
        self.memo_goal_combo = QComboBox()
        self.memo_goal_combo.addItem("📌 自由专注（不绑定便签待办）")
        memo_widget = getattr(self.pet_window, "memo", None) if self.pet_window else None
        if memo_widget is not None and hasattr(memo_widget, "text_edit"):
            raw_lines = [ln.strip() for ln in memo_widget.text_edit.toPlainText().splitlines() if ln.strip()]
            for ln in raw_lines[:10]:
                self.memo_goal_combo.addItem(f"📝 {ln[:28]}")
        layout.addWidget(self.memo_goal_combo)

        layout.addStretch()

        # 底部操作栏
        btn_box = QHBoxLayout()
        btn_cancel = QPushButton("取消")
        btn_cancel.setFixedHeight(38)
        btn_cancel.clicked.connect(self.reject)
        btn_box.addWidget(btn_cancel)

        self.btn_start = QPushButton(f"🚀 启动专注 ({self.selected_minutes}分钟)", self)
        self.btn_start.setObjectName("PrimaryBtn")
        self.btn_start.setFixedHeight(38)
        self.btn_start.clicked.connect(self._start_focus)
        btn_box.addWidget(self.btn_start)

        layout.addLayout(btn_box)
        self._update_preset_button_styles()

    def _select_preset(self, mins):
        self.selected_minutes = mins
        self.slider.setValue(mins)
        self._update_preset_button_styles()

    def _on_slider_change(self, val):
        self.selected_minutes = val
        self.custom_val_lbl.setText(f"自定义时长调节: {val} 分钟")
        self.btn_start.setText(f"🚀 启动专注 ({val}分钟)")
        self._update_preset_button_styles()

    def _update_preset_button_styles(self):
        for m, btn in getattr(self, "preset_btns", []):
            if m == self.selected_minutes:
                btn.setStyleSheet(qss("""
                    QPushButton {
                        background: @sky_500_25@;
                        border: 1.5px solid @sky_400@;
                        color: @white@;
                        border-radius: 12px;
                        font-weight: bold;
                    }
                """))
            else:
                btn.setStyleSheet(qss("""
                    QPushButton {
                        background: @slate_800_70@;
                        border: 1px solid @slate_700_80@;
                        color: @slate_400@;
                        border-radius: 12px;
                    }
                    QPushButton:hover {
                        border-color: @sky_500@;
                        color: @slate_50@;
                    }
                """))

    def _start_focus(self):
        self.model.start_focus_timer(self.selected_minutes)
        goal_text = ""
        if hasattr(self, "memo_goal_combo") and self.memo_goal_combo.currentIndex() > 0:
            goal_text = self.memo_goal_combo.currentText().lstrip("📝 ").strip()
            self.model.focus_goal = goal_text
        else:
            self.model.focus_goal = ""
        if self.pet_window:
            if goal_text:
                self.pet_window.dialogue.say(f"🍅 专注目标【{goal_text}】已锁定！接下来 {self.selected_minutes} 分钟一起冲刺~ 📖")
            else:
                self.pet_window.dialogue.say(f"🍅 全息专注力场启动！接下来的 {self.selected_minutes} 分钟，波可会认真陪伴主人专注工作哦~ 📖✏️")
        self.accept()

class StatusDialog(ModernBaseDialog):
    """宠物详细状态属性面板"""
    def __init__(self, model, parent=None):
        super().__init__(
            title="萌宠档案 · 状态体征",
            subtitle="波可的多维健康体征与成长档案",
            icon_emoji="📊",
            parent=parent,
            fixed_width=460,
            fixed_height=640
        )
        self.model = model

        layout = self.content_layout
        layout.setSpacing(8)

        # 头部等级与称号
        header = QHBoxLayout()
        avatar = QLabel("🐱" if model.pet_type == "cat" else ("🐶" if model.pet_type == "dog" else ("🫧" if model.pet_type == "slime" else "🐧")))
        avatar.setFont(QFont("Segoe UI Emoji", 30))
        avatar.setFixedSize(50, 50)
        avatar.setAlignment(Qt.AlignmentFlag.AlignCenter)
        avatar.setStyleSheet(qss("background-color: @slate_800_80@; border-radius: 25px; border: 2px solid @sky_400@;"))
        header.addWidget(avatar)

        title_info = QVBoxLayout()
        title_info.setSpacing(2)
        name_lbl = QLabel(f"{model.name}  Lv.{model.level}")
        name_lbl.setFont(QFont("Microsoft YaHei UI", 13, QFont.Weight.Bold))
        name_lbl.setStyleSheet(qss("color: @slate_50@; background: transparent; border: none;"))
        stage_info = model.stage_info
        bond_info = model.bond_info
        buff_str = " · ✨元气满分" if model.is_well_cared else ""
        title_lbl = QLabel(
            f"{stage_info['name']} · 第 {model.total_days} 天 · {bond_info['title']} ({model.intimacy}){buff_str}"
        )
        title_lbl.setStyleSheet(qss("color: @sky_400@; font-weight: 500; font-size: 11px;"))
        title_info.addWidget(name_lbl)
        title_info.addWidget(title_lbl)
        header.addLayout(title_info)
        layout.addLayout(header)

        # 羁绊特权提示条
        bond_lbl = QLabel(f"💞 羁绊 Lv.{bond_info['tier']} 特权: {bond_info['bonus']}   |   ⚖️ {model.weight}kg")
        bond_lbl.setFont(QFont("Microsoft YaHei UI", 8))
        bond_lbl.setStyleSheet(qss("color: @pink_400@; background: transparent; border: none;"))
        layout.addWidget(bond_lbl)

        # 3 标签页布局：彻底消除纵向挤压，信息分区清晰
        self.status_tabs = QTabWidget()
        self.status_tabs.setStyleSheet(qss("""
            QTabWidget::pane {
                border: 1px solid @slate_700@;
                border-radius: 10px;
                background: @slate_900_70@;
                padding: 8px;
            }
            QTabBar::tab {
                background: @slate_800_70@;
                color: @slate_400@;
                padding: 6px 12px;
                margin-right: 4px;
                border-top-left-radius: 8px;
                border-top-right-radius: 8px;
                font-size: 11px;
                font-weight: bold;
            }
            QTabBar::tab:selected {
                background: @sky_500_25@;
                color: @sky_400@;
                border-bottom: 2px solid @sky_400@;
            }
        """))

        # --- Tab 1: 体征与成长 ---
        tab_vitals = QWidget()
        v_layout = QVBoxLayout(tab_vitals)
        v_layout.setContentsMargins(6, 6, 6, 6)
        v_layout.setSpacing(8)

        growth_box = QVBoxLayout()
        growth_box.setSpacing(3)
        growth_h = QHBoxLayout()
        growth_title = QLabel("🌱 成长蜕变积累")
        growth_title.setStyleSheet(qss("font-size: 11px; font-weight: bold; color: @slate_400@;"))
        growth_h.addWidget(growth_title)

        target = stage_info["next_target"]
        curr_growth = int(model.growth)
        is_max = model.stage == "ULTIMATE" or curr_growth >= target
        display_growth = f"{curr_growth} (已达满阶 ✨)" if is_max else f"{curr_growth} / {target}"

        g_val = QLabel(display_growth)
        g_val.setStyleSheet(qss("color: @sky_400@; font-size: 11px; font-weight: bold;"))
        growth_h.addWidget(g_val, alignment=Qt.AlignmentFlag.AlignRight)
        growth_box.addLayout(growth_h)

        growth_bar = QProgressBar()
        growth_bar.setFixedHeight(8)
        growth_bar.setTextVisible(False)
        growth_bar.setMaximum(target)
        growth_bar.setValue(min(target, curr_growth))
        growth_bar.setStyleSheet(qss("""
            QProgressBar {
                border: 1px solid @slate_800@;
                background-color: @slate_900_80@;
                border-radius: 4px;
            }
            QProgressBar::chunk {
                border-radius: 4px;
                background: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 @emerald_500@, stop:1 @emerald_600@);
            }
        """))
        growth_box.addWidget(growth_bar)
        v_layout.addLayout(growth_box)

        exp_box = QVBoxLayout()
        exp_box.setSpacing(3)
        exp_header = QHBoxLayout()
        exp_title = QLabel("陪伴经验值")
        exp_title.setStyleSheet(qss("font-size: 11px; font-weight: bold; color: @slate_400@;"))
        exp_header.addWidget(exp_title)
        exp_val = QLabel(f"{int(model.exp)} / {model.max_exp}")
        exp_val.setStyleSheet(qss("color: @sky_400@; font-size: 11px; font-weight: bold;"))
        exp_header.addWidget(exp_val, alignment=Qt.AlignmentFlag.AlignRight)
        exp_box.addLayout(exp_header)

        exp_bar = QProgressBar()
        exp_bar.setFixedHeight(8)
        exp_bar.setTextVisible(False)
        exp_bar.setMaximum(model.max_exp)
        exp_bar.setValue(min(model.max_exp, int(model.exp)))
        exp_bar.setStyleSheet(qss("""
            QProgressBar {
                border: 1px solid @slate_800@;
                background-color: @slate_900_80@;
                border-radius: 4px;
            }
            QProgressBar::chunk {
                border-radius: 4px;
                background: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 @cyan_500@, stop:1 @blue_500@);
            }
        """))
        exp_box.addWidget(exp_bar)
        v_layout.addLayout(exp_box)

        self._add_stat_bar(v_layout, "🍗 饱食度", int(model.hunger), Palette.amber_500)
        self._add_stat_bar(v_layout, "💖 心情值", int(model.mood), Palette.pink_500)
        self._add_stat_bar(v_layout, "⚡ 精力值", int(model.energy), Palette.blue_500)
        self._add_stat_bar(v_layout, "🫧 清洁度", int(model.cleanliness), Palette.cyan_500)
        v_layout.addStretch()
        self.status_tabs.addTab(tab_vitals, "📊 体征成长")

        # --- Tab 2: 性格与专注 ---
        tab_pers = QWidget()
        tp_layout = QVBoxLayout(tab_pers)
        tp_layout.setContentsMargins(6, 6, 6, 6)
        tp_layout.setSpacing(10)

        pers_info = model.personality_info
        pers_card = QFrame()
        pers_card.setStyleSheet(qss("""
            QFrame {
                background: @slate_900_85@;
                border: 1.2px solid @sky_500@;
                border-radius: 12px;
            }
        """))
        pers_layout = QVBoxLayout(pers_card)
        pers_layout.setContentsMargins(10, 8, 10, 8)
        pers_layout.setSpacing(6)

        p_header = QHBoxLayout()
        p_badge = QLabel(f"🧬 主导性格: {pers_info['name']}")
        p_badge.setFont(QFont("Microsoft YaHei UI", 10, QFont.Weight.Bold))
        p_badge.setStyleSheet(f"color: {pers_info['color']}; background: transparent; border: none;")
        p_header.addWidget(p_badge)
        p_header.addStretch()
        p_coins = QLabel(f"🪙 赛博金币: {model.coins}")
        p_coins.setStyleSheet(qss("color: @amber_400@; font-size: 10px; font-weight: bold; background: transparent; border: none;"))
        p_header.addWidget(p_coins)
        pers_layout.addLayout(p_header)

        p_desc = QLabel(f"💡 {pers_info['desc']}\n✨ 特权: {pers_info['bonus']}")
        p_desc.setFont(QFont("Microsoft YaHei UI", 8))
        p_desc.setStyleSheet(qss("color: @slate_400@; background: transparent; border: none; line-height: 1.3;"))
        p_desc.setWordWrap(True)
        pers_layout.addWidget(p_desc)

        stats = model.personality_stats
        self._add_stat_bar(pers_layout, "⚡ 极客科技度 (Tech)", min(100, int(stats.get("tech", 0) * 2)), Palette.sky_500)
        self._add_stat_bar(pers_layout, "🏃 元气运动度 (Sport)", min(100, int(stats.get("sport", 0) * 2)), Palette.emerald_500)
        self._add_stat_bar(pers_layout, "🍵 佛系闲适度 (Lazy)", min(100, int(stats.get("lazy", 0) * 2)), Palette.amber_500)
        tp_layout.addWidget(pers_card)

        week_mins = sum(mins for _, mins in model.recent_focus_days(7))
        focus_card = QFrame()
        focus_card.setStyleSheet(qss("QFrame { background: @slate_900_85@; border: 1px solid @slate_700@; border-radius: 10px; }"))
        fc_layout = QVBoxLayout(focus_card)
        fc_layout.setContentsMargins(10, 8, 10, 8)
        focus_summary = QLabel(
            f"🍅 近7日番茄专注: {week_mins} 分钟\n📊 累计完成: {model.total_focus_sessions} 次 / {model.total_focus_minutes} 分钟"
        )
        focus_summary.setFont(QFont("Microsoft YaHei UI", 9))
        focus_summary.setStyleSheet(qss("color: @cyan_500@; background: transparent; border: none;"))
        fc_layout.addWidget(focus_summary)
        tp_layout.addWidget(focus_card)
        tp_layout.addStretch()
        self.status_tabs.addTab(tab_pers, "🧬 性格与专注")

        # --- Tab 3: 目标与手账 ---
        tab_quest = QWidget()
        tq_layout = QVBoxLayout(tab_quest)
        tq_layout.setContentsMargins(6, 6, 6, 6)
        tq_layout.setSpacing(8)

        quest_card = QFrame()
        quest_card.setStyleSheet(qss("""
            QFrame {
                background: @slate_900_85@;
                border: 1px solid @slate_700@;
                border-radius: 10px;
            }
        """))
        q_layout = QVBoxLayout(quest_card)
        q_layout.setContentsMargins(10, 8, 10, 8)
        q_layout.setSpacing(4)

        q_title = QLabel("🎯 今日元气小目标")
        q_title.setFont(QFont("Microsoft YaHei UI", 9, QFont.Weight.Bold))
        q_title.setStyleSheet(qss("color: @sky_400@; background: transparent; border: none;"))
        q_layout.addWidget(q_title)

        for qid, q in model.daily_quests.items():
            row_q = QHBoxLayout()
            row_q.setContentsMargins(0, 0, 0, 0)
            is_claimed = bool(q.get("claimed"))
            is_ready = (not is_claimed) and q.get("progress", 0) >= q.get("target", 1)
            done_mark = "✅" if is_claimed else ("🎁" if is_ready else "⬜")
            q_lbl = QLabel(f"{done_mark} {q['title']} ({q['progress']}/{q['target']})  +{q['reward']}🪙")
            q_lbl.setFont(QFont("Microsoft YaHei UI", 8))
            q_lbl.setStyleSheet(qss("color: @emerald_400@; background: transparent; border: none;" if is_claimed else "color: @slate_300@; background: transparent; border: none;"))
            row_q.addWidget(q_lbl)
            row_q.addStretch()
            if is_ready:
                claim_btn = QPushButton("领取")
                claim_btn.setFixedHeight(20)
                claim_btn.setCursor(Qt.CursorShape.PointingHandCursor)
                claim_btn.setStyleSheet(qss("QPushButton { background: @amber_500@; color: @slate_900@; border-radius: 5px; padding: 0 8px; font-size: 10px; font-weight: bold; }"))
                def _make_claim(target_qid=qid, btn=claim_btn, lbl=q_lbl, qobj=q):
                    def _do():
                        got = model.claim_quest(target_qid)
                        if got > 0:
                            btn.hide()
                            lbl.setText(f"✅ {qobj['title']} ({qobj['progress']}/{qobj['target']})  +{qobj['reward']}🪙")
                            lbl.setStyleSheet(qss("color: @emerald_400@; background: transparent; border: none;"))
                            p_coins.setText(f"🪙 赛博金币: {model.coins}")
                    return _do
                claim_btn.clicked.connect(_make_claim())
                row_q.addWidget(claim_btn)
            q_layout.addLayout(row_q)
        tq_layout.addWidget(quest_card)

        mem_title = QLabel(f"📖 成长手账 ({len(getattr(model, 'memories', []))} 条)")
        mem_title.setFont(QFont("Microsoft YaHei UI", 9, QFont.Weight.Bold))
        mem_title.setStyleSheet(qss("color: @amber_400@; background: transparent; border: none;"))
        tq_layout.addWidget(mem_title)

        mem_scroll = QScrollArea()
        mem_scroll.setWidgetResizable(True)
        mem_scroll.setFrameShape(QFrame.Shape.NoFrame)
        mem_scroll.setStyleSheet("border: none; background: transparent;")
        mem_box = QWidget()
        mem_box_layout = QVBoxLayout(mem_box)
        mem_box_layout.setContentsMargins(2, 2, 2, 2)
        mem_box_layout.setSpacing(4)
        if getattr(model, "memories", None):
            for m in model.memories[:25]:
                ml = QLabel(f"{m.get('emoji', '🐾')} {m.get('title', '')} — {m.get('desc', '')}")
                ml.setFont(QFont("Microsoft YaHei UI", 8))
                ml.setWordWrap(True)
                ml.setStyleSheet(qss("color: @slate_300@; background: transparent; border: none;"))
                mem_box_layout.addWidget(ml)
        else:
            empty_lbl = QLabel("还没有手账记录，快去投喂或互动解锁第一条成长纪念吧~ 🐾")
            empty_lbl.setFont(QFont("Microsoft YaHei UI", 8))
            empty_lbl.setStyleSheet(qss("color: @slate_400@;"))
            mem_box_layout.addWidget(empty_lbl)
        mem_box_layout.addStretch()
        mem_scroll.setWidget(mem_box)
        tq_layout.addWidget(mem_scroll)
        self.status_tabs.addTab(tab_quest, "🎯 目标与手账")

        layout.addWidget(self.status_tabs)

    def _add_stat_bar(self, layout, label_text, value, color_hex):
        box = QVBoxLayout()
        box.setSpacing(3)
        h = QHBoxLayout()
        lbl = QLabel(label_text)
        lbl.setStyleSheet(qss("font-size: 11px; font-weight: bold; color: @slate_400@;"))
        h.addWidget(lbl)
        val_lbl = QLabel(f"{value}%")
        val_lbl.setStyleSheet(qss("color: @slate_200@; font-size: 11px; font-weight: bold;"))
        h.addWidget(val_lbl, alignment=Qt.AlignmentFlag.AlignRight)
        box.addLayout(h)

        bar = QProgressBar()
        bar.setFixedHeight(10)
        bar.setTextVisible(False)
        bar.setMaximum(100)
        bar.setValue(value)
        bar.setStyleSheet(f"""
            QProgressBar {{
                border: 1px solid {Palette.slate_800};
                background-color: {Alpha.slate_900_80};
                border-radius: 5px;
            }}
            QProgressBar::chunk {{
                border-radius: 5px;
                background-color: {color_hex};
            }}
        """)
        box.addWidget(bar)
        layout.addLayout(box)

class SettingsDialog(ModernBaseDialog):
    """系统偏好设置面板"""
    def __init__(self, model, pet_window, parent=None):
        super().__init__(
            title="偏好设置 · 个性定制",
            subtitle="自定义体型大小、行为习惯与系统开机项",
            icon_emoji="⚙️",
            parent=pet_window or parent,
            fixed_width=460,
            fixed_height=560
        )
        self.model = model
        self.pet_window = pet_window
        self._initial_scale = model.user_scale_offset

        layout = self.content_layout
        layout.setSpacing(10)

        scroll = QScrollArea()
        scroll.setWidgetResizable(True)
        scroll.setFrameShape(QFrame.Shape.NoFrame)
        scroll.setStyleSheet("border: none; background: transparent;")
        body = QWidget()
        body_layout = QVBoxLayout(body)
        body_layout.setContentsMargins(0, 0, 4, 0)
        body_layout.setSpacing(10)

        card_qss = qss("""
            QFrame {
                background: @slate_900_80@;
                border: 1px solid @slate_700@;
                border-radius: 10px;
            }
        """)

        # 分组 1：基础行为与窗口
        basic_card = QFrame()
        basic_card.setStyleSheet(card_qss)
        b_layout = QVBoxLayout(basic_card)
        b_layout.setContentsMargins(10, 8, 10, 8)
        b_layout.setSpacing(7)

        b_title = QLabel("🐾 基础行为与窗口")
        b_title.setFont(QFont("Microsoft YaHei UI", 9, QFont.Weight.Bold))
        b_title.setStyleSheet(qss("color: @sky_400@; background: transparent; border: none;"))
        b_layout.addWidget(b_title)

        scale_box = QVBoxLayout()
        scale_box.setSpacing(4)
        scale_title_box = QHBoxLayout()
        scale_lbl = QLabel("宠物微调缩放比例:")
        scale_lbl.setFont(QFont("Microsoft YaHei UI", 9, QFont.Weight.Bold))
        scale_title_box.addWidget(scale_lbl)
        self.scale_val_lbl = QLabel(f"{int(model.user_scale_offset * 100)}%")
        self.scale_val_lbl.setFont(QFont("Microsoft YaHei UI", 9, QFont.Weight.Bold))
        self.scale_val_lbl.setStyleSheet(qss("color: @sky_400@;"))
        scale_title_box.addWidget(self.scale_val_lbl, alignment=Qt.AlignmentFlag.AlignRight)
        scale_box.addLayout(scale_title_box)

        self.scale_slider = QSlider(Qt.Orientation.Horizontal)
        self.scale_slider.setRange(75, 135)
        self.scale_slider.setValue(int(model.user_scale_offset * 100))
        self.scale_slider.valueChanged.connect(self._on_scale_change)
        scale_box.addWidget(self.scale_slider)
        b_layout.addLayout(scale_box)

        self.cb_ontop = QCheckBox("保持窗口置顶 (始终浮在桌面最前方)")
        self.cb_ontop.setChecked(model.always_on_top)
        b_layout.addWidget(self.cb_ontop)

        self.cb_gravity = QCheckBox("启用桌面物理重力 (关闭可自由悬停在屏幕任意位置)")
        self.cb_gravity.setChecked(model.enable_gravity)
        b_layout.addWidget(self.cb_gravity)

        self.cb_sound = QCheckBox("启用萌宠音效 (叫声、咀嚼、呼噜声)")
        self.cb_sound.setChecked(model.sound_enabled)
        b_layout.addWidget(self.cb_sound)

        self.cb_roam = QCheckBox("允许宠物在屏幕边缘自由漫步走动")
        self.cb_roam.setChecked(model.auto_roam)
        b_layout.addWidget(self.cb_roam)

        self.cb_health = QCheckBox("开启健康关怀 (定时提醒喝水、护眼、久坐伸展)")
        self.cb_health.setChecked(model.health_reminders)
        b_layout.addWidget(self.cb_health)

        self.cb_autostart = QCheckBox("Windows 开机自动启动桌面萌宠")
        self.cb_autostart.setChecked(model.auto_start)
        b_layout.addWidget(self.cb_autostart)

        self.cb_click_through = QCheckBox("启用鼠标穿透 (免打扰模式，点击直接穿透至下层窗口)")
        self.cb_click_through.setChecked(getattr(pet_window, "click_through", False))
        b_layout.addWidget(self.cb_click_through)
        body_layout.addWidget(basic_card)

        # 分组 2：AI 智能体配置
        ai_card = QFrame()
        ai_card.setStyleSheet(card_qss)
        ai_layout = QVBoxLayout(ai_card)
        ai_layout.setContentsMargins(10, 8, 10, 8)
        ai_layout.setSpacing(6)

        ai_title = QLabel("🤖 AI 智能体配置 (OpenAI / DeepSeek / MiniMax)")
        ai_title.setFont(QFont("Microsoft YaHei UI", 9, QFont.Weight.Bold))
        ai_title.setStyleSheet(qss("color: @sky_400@; background: transparent; border: none;"))
        ai_layout.addWidget(ai_title)

        ai_row = QHBoxLayout()
        ai_row.setSpacing(6)
        self.ai_key_edit = QLineEdit()
        self.ai_key_edit.setEchoMode(QLineEdit.EchoMode.Password)
        self.ai_key_edit.setPlaceholderText("可选 AI API Key（留空使用本地拟真对话）")
        self.ai_key_edit.setText(getattr(model, "ai_api_key", ""))
        self.ai_model_edit = QLineEdit()
        self.ai_model_edit.setFixedWidth(130)
        self.ai_model_edit.setPlaceholderText("模型名 (如 gpt-4o-mini)")
        self.ai_model_edit.setText(getattr(model, "ai_model", "gpt-4o-mini"))
        ai_row.addWidget(self.ai_key_edit)
        ai_row.addWidget(self.ai_model_edit)
        ai_layout.addLayout(ai_row)
        body_layout.addWidget(ai_card)

        # 分组 3：跨端存档迁移
        bk_card = QFrame()
        bk_card.setStyleSheet(card_qss)
        bk_layout = QVBoxLayout(bk_card)
        bk_layout.setContentsMargins(10, 8, 10, 8)
        bk_layout.setSpacing(6)

        bk_title = QLabel("📦 跨端存档迁移 (桌面端 ↔ 手机端)")
        bk_title.setFont(QFont("Microsoft YaHei UI", 9, QFont.Weight.Bold))
        bk_title.setStyleSheet(qss("color: @amber_400@; background: transparent; border: none;"))
        bk_layout.addWidget(bk_title)

        backup_row = QHBoxLayout()
        backup_row.setSpacing(8)
        btn_export = QPushButton("📤 复制跨端存档码")
        btn_export.setFixedHeight(30)
        btn_export.clicked.connect(self._export_portable_code)
        btn_import = QPushButton("📥 导入跨端存档码")
        btn_import.setFixedHeight(30)
        btn_import.clicked.connect(self._import_portable_code)
        backup_row.addWidget(btn_export)
        backup_row.addWidget(btn_import)
        bk_layout.addLayout(backup_row)
        body_layout.addWidget(bk_card)

        body_layout.addStretch()
        scroll.setWidget(body)
        layout.addWidget(scroll)

        # 底部保存应用
        btn_box = QHBoxLayout()
        btn_cancel = QPushButton("取消")
        btn_cancel.setFixedHeight(38)
        btn_cancel.clicked.connect(self.reject)
        btn_box.addWidget(btn_cancel)

        btn_apply = QPushButton("保存设置", self)
        btn_apply.setObjectName("PrimaryBtn")
        btn_apply.setFixedHeight(38)
        btn_apply.clicked.connect(self._apply_settings)
        btn_box.addWidget(btn_apply)
        layout.addLayout(btn_box)

    def _on_scale_change(self, val):
        self.scale_val_lbl.setText(f"{val}%")
        self.model.user_scale_offset = val / 100.0
        if self.pet_window:
            if hasattr(self.pet_window, "check_resize_for_growth"):
                self.pet_window.check_resize_for_growth()
            self.pet_window.update()

    def reject(self):
        # 取消时回滚缩放至打开面板前的初始尺寸
        self.model.user_scale_offset = getattr(self, "_initial_scale", 1.0)
        if self.pet_window:
            if hasattr(self.pet_window, "check_resize_for_growth"):
                self.pet_window.check_resize_for_growth()
            self.pet_window.update()
        super().reject()

    def _apply_settings(self):
        self.model.user_scale_offset = self.scale_slider.value() / 100.0
        self.model.always_on_top = self.cb_ontop.isChecked()
        self.model.enable_gravity = self.cb_gravity.isChecked()
        self.model.sound_enabled = self.cb_sound.isChecked()
        sound_manager.muted = not self.model.sound_enabled
        self.model.auto_roam = self.cb_roam.isChecked()
        self.model.health_reminders = self.cb_health.isChecked()
        self.model.ai_api_key = self.ai_key_edit.text().strip()
        self.model.ai_model = self.ai_model_edit.text().strip() or "gpt-4o-mini"

    def _export_portable_code(self):
        code = self.model.export_portable_backup(as_code=True)
        if QApplication.clipboard():
            QApplication.clipboard().setText(code)
        if self.pet_window:
            self.pet_window.dialogue.say("📤 跨端存档码已复制到剪贴板！可用于跨设备或备份恢复~ ✨", duration=4.0)

    def _import_portable_code(self):
        text, ok = QInputDialog.getMultiLineText(self, "导入跨端存档码", "请粘贴 POKO1:... 存档码或 JSON 备份文本：")
        if not ok or not text.strip():
            return
        res = self.model.import_portable_backup(text)
        if not res.get("ok"):
            if self.pet_window:
                self.pet_window.dialogue.say(f"⚠️ 导入失败：{res.get('error', '格式无效')}", duration=4.0)
            return
        if self.pet_window:
            self.pet_window.check_resize_for_growth()
            self.pet_window.dialogue.say(f"🎉 成功恢复档案【{res['name']} Lv.{res['level']}】！欢迎回来~ 🐾", duration=4.5)
        self.accept()
        
        auto_start = self.cb_autostart.isChecked()
        auto_ok = self._set_windows_autostart(auto_start)
        self.model.auto_start = auto_start

        new_ct = self.cb_click_through.isChecked()
        if self.pet_window and getattr(self.pet_window, "click_through", False) != new_ct:
            self.pet_window.set_click_through(new_ct)

        self.model.save_to_disk()
        self.accept()
        # 开机自启没写成功要明确告诉用户 —— 否则勾选框一打勾，
        # 用户就以为「开机自启已开启」，其实注册表里什么都没有。
        if not auto_ok and self.pet_window is not None:
            try:
                self.pet_window.dialogue.say(
                    "😿 开机自启没能设置成功（可能被系统权限拦住了），"
                    "可以稍后再试一次，或者手动把快捷方式放进启动文件夹~",
                    duration=5.0,
                )
            except Exception:
                pass
        # 弹窗完全关闭后异步应用设置，彻底避免 Windows 句柄重建冲突与卡死
        QTimer.singleShot(40, safe_slot(self._apply_settings_after_close))

    def _apply_settings_after_close(self):
        """弹窗关闭后再真正把设置应用到主窗口。

        ⚠️ 这一步是延时执行的，此刻主窗口可能已经被销毁（用户点完确定就退出应用）。
        调用绑定方法会抛 RuntimeError，而 PyQt6 里槽函数抛出的未捕获异常
        会直接 abort 掉整个进程 —— 所以外面必须包一层 safe_slot。
        """
        if not self.pet_window:
            return
        self.pet_window.apply_model_settings()

    def _set_windows_autostart(self, enable):
        """写入 / 删除开机自启注册表项。**返回是否成功**。

        ⚠️ 以前失败只 print 一句 —— 打包版 console=False 根本没有控制台，
        用户勾了「开机自启」却压根没生效，还以为自己设置成功了。
        """
        try:
            key = winreg.OpenKey(
                winreg.HKEY_CURRENT_USER,
                r"Software\Microsoft\Windows\CurrentVersion\Run",
                0, winreg.KEY_SET_VALUE
            )
            if getattr(sys, "frozen", False):
                app_path = f'"{sys.executable}"'
            else:
                main_py = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "main.py"))
                app_path = f'"{sys.executable}" "{main_py}"'
            if enable:
                winreg.SetValueEx(key, "DesktopElectricPet", 0, winreg.REG_SZ, app_path)
            else:
                try:
                    winreg.DeleteValue(key, "DesktopElectricPet")
                except FileNotFoundError:
                    pass
            winreg.CloseKey(key)
            return True
        except Exception as e:
            log_exception("SettingsDialog._set_windows_autostart", e)
            return False
