# -*- coding: utf-8 -*-
import copy
import math
import os
import random
import sys
import winreg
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

class CyberGachaDialog(ModernBaseDialog):
    """
    赛博盲盒扭蛋机 (Cyber Gacha Pod)
    消耗金币或经验抽取限定发光装扮、手持道具与稀有家园小窝场景
    """
    def __init__(self, model, pet_window=None, parent=None):
        super().__init__(
            title="赛博盲盒 · 全息扭蛋机",
            subtitle="探寻未知装备矩阵 · 绝品发光神装与全息小窝场景解锁",
            icon_emoji="🎰",
            parent=pet_window or parent,
            fixed_width=560,
            fixed_height=580,
            version_tag="LUCKY MATRIX v3.2"
        )
        self.model = model
        self.pet_window = pet_window
        
        self.stack = QStackedWidget(self)
        self.content_layout.addWidget(self.stack)

        self._init_pod_page()
        self._init_results_page()
        self._refresh_pod_wallet()

    # ---- 扭卡图鉴 ----
    #
    # ⚠️ 背景：此前扭卡面板只有钱包数字，玩家**看不到自己在收集什么** ——
    # 抽到什么是随机的、还差几件是未知的，整个收集循环没有目标感。
    # 而 unlocked_items 其实一直存在，只是从来没被展示过。
    # 现在把奖池一览和「已收集 X/N」摆到台面上：抽卡才第一次有了「追求」的样子。
    _RARITY_COLORS = {
        "UR": "@violet_400@",
        "SSR": "@amber_400@",
        "SR": "@sky_400@",
        "R": "@slate_400@",
    }

    def _build_gacha_codex(self):
        """构建扭卡图鉴控件：已收集进度 + 奖池一览。"""
        owned = set(getattr(self.model, "unlocked_items", []))
        total = len(GACHA_POOL)
        got = sum(1 for item in GACHA_POOL if item[2] in owned)

        box = QFrame()
        box.setObjectName("GachaCodex")
        box.setStyleSheet(qss("""
            QFrame {
                background: @slate_800_70@;
                border: 1px solid @slate_600@;
                border-radius: 12px;
            }
        """))
        outer = QVBoxLayout(box)
        outer.setContentsMargins(10, 8, 10, 8)
        outer.setSpacing(6)

        header = QLabel("🎖 扭蛋图鉴   已收集 %d / %d" % (got, total))
        header.setFont(QFont("Microsoft YaHei UI", 10, QFont.Weight.Bold))
        header.setStyleSheet(qss("color: @amber_400@; background: transparent; border: none;"))
        outer.addWidget(header)

        grid = QGridLayout()
        grid.setSpacing(4)
        for idx, (rarity, _slot, code, _name, icon, _weight) in enumerate(GACHA_POOL):
            is_owned = code in owned
            chip = QLabel(icon)
            chip.setFixedSize(30, 26)
            chip.setAlignment(Qt.AlignmentFlag.AlignCenter)
            chip.setFont(QFont("Segoe UI Emoji", 13))
            chip.setToolTip("%s %s\n%s" % (rarity, _name, "已收集 ✓" if is_owned else "尚未获得"))
            if is_owned:
                color = self._RARITY_COLORS.get(rarity, "@slate_400@")
                chip.setStyleSheet(qss("""
                    QLabel {
                        background: @slate_700@;
                        border: 1px solid %s;
                        border-radius: 6px;
                    }
                """ % color))
            else:
                # 未获得：压暗 + 虚线框，明确告诉玩家「这是在追的东西」
                chip.setStyleSheet(qss("""
                    QLabel {
                        background: @slate_900@;
                        border: 1px dashed @slate_600@;
                        border-radius: 6px;
                    }
                """))
            grid.addWidget(chip, idx // 10, idx % 10)
        outer.addLayout(grid)

        tip = QLabel("带框 = 已收集 · 虚线框 = 还没出 · 十连抽必中 SSR")
        tip.setFont(QFont("Microsoft YaHei UI", 8))
        tip.setStyleSheet(qss("color: @slate_400@; background: transparent; border: none;"))
        outer.addWidget(tip)
        return box

    def _init_pod_page(self):
        self.page_pod = QWidget()
        layout = QVBoxLayout(self.page_pod)
        layout.setContentsMargins(0, 0, 0, 0)
        layout.setSpacing(12)

        # 1. 顶部资产卡片
        wallet_bar = QHBoxLayout()
        self.coins_lbl = QLabel()
        self.coins_lbl.setFont(QFont("Microsoft YaHei UI", 10, QFont.Weight.Bold))
        self.coins_lbl.setStyleSheet(qss("""
            background: @amber_500_15@;
            color: @amber_400@;
            border: 1px solid @amber_500@;
            border-radius: 12px;
            padding: 4px 12px;
        """))
        self.exp_lbl = QLabel()
        self.exp_lbl.setFont(QFont("Microsoft YaHei UI", 10, QFont.Weight.Bold))
        self.exp_lbl.setStyleSheet(qss("""
            background: @sky_500_15@;
            color: @sky_400@;
            border: 1px solid @sky_500@;
            border-radius: 12px;
            padding: 4px 12px;
        """))
        wallet_bar.addWidget(self.coins_lbl)
        wallet_bar.addStretch()
        wallet_bar.addWidget(self.exp_lbl)
        layout.addLayout(wallet_bar)

        # 图鉴：把「在收集什么」和「还差几件」摆到台面上
        layout.addWidget(self._build_gacha_codex())

        # 2. 中间全息扭蛋仓展示区
        center_frame = QFrame()
        center_frame.setStyleSheet(qss("""
            QFrame {
                background: qlineargradient(x1:0, y1:0, x2:0, y2:1, stop:0 @slate_900@, stop:1 @ink@);
                border: 1.5px solid @sky_500@;
                border-radius: 18px;
            }
        """))
        c_layout = QVBoxLayout(center_frame)
        c_layout.setAlignment(Qt.AlignmentFlag.AlignCenter)
        c_layout.setSpacing(10)
        c_layout.setContentsMargins(20, 20, 20, 20)

        capsule_icon = QLabel("🔮")
        capsule_icon.setFont(QFont("Segoe UI Emoji", 48))
        capsule_icon.setAlignment(Qt.AlignmentFlag.AlignCenter)
        c_layout.addWidget(capsule_icon)

        banner = QLabel("CYBER REWARD MATRIX")
        banner.setFont(QFont("Consolas", 11, QFont.Weight.Bold))
        banner.setAlignment(Qt.AlignmentFlag.AlignCenter)
        banner.setStyleSheet(qss("color: @sky_400@; letter-spacing: 2px;"))
        c_layout.addWidget(banner)

        hint = QLabel("盲盒内含全套 5 插槽战术神装、手持道具及家园场景\n✨ 十连抽必得 SSR 或 UR 稀有配件！")
        hint.setFont(QFont("Microsoft YaHei UI", 10))
        hint.setAlignment(Qt.AlignmentFlag.AlignCenter)
        hint.setStyleSheet(qss("color: @slate_400@; line-height: 1.4;"))
        c_layout.addWidget(hint)

        layout.addWidget(center_frame, stretch=1)

        # 3. 抽奖控制按钮行
        btn_box = QHBoxLayout()
        btn_box.setSpacing(12)

        btn_single = QPushButton("🎲 单抽盲盒 (30 🪙)")
        btn_single.setFixedHeight(44)
        btn_single.setCursor(Qt.CursorShape.PointingHandCursor)
        btn_single.setStyleSheet(qss("""
            QPushButton {
                background: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 @sky_600@, stop:1 @sky_500@);
                color: @white@;
                border: 1px solid @sky_400@;
                border-radius: 12px;
                font-weight: bold;
                font-size: 12px;
            }
            QPushButton:hover {
                background: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 @sky_700@, stop:1 @sky_400@);
            }
        """))
        btn_single.clicked.connect(lambda: self._do_draw(1))
        btn_box.addWidget(btn_single, stretch=1)

        btn_ten = QPushButton("✨ 豪华十连抽 (270 🪙 必中SSR)")
        btn_ten.setFixedHeight(44)
        btn_ten.setCursor(Qt.CursorShape.PointingHandCursor)
        btn_ten.setStyleSheet(qss("""
            QPushButton {
                background: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 @violet_700@, stop:1 @pink_500@);
                color: @white@;
                border: 1px solid @pink_400@;
                border-radius: 12px;
                font-weight: bold;
                font-size: 12px;
            }
            QPushButton:hover {
                background: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 @violet_900@, stop:1 @pink_600@);
            }
        """))
        btn_ten.clicked.connect(lambda: self._do_draw(10))
        btn_box.addWidget(btn_ten, stretch=1)

        layout.addLayout(btn_box)
        self.stack.addWidget(self.page_pod)

    def _init_results_page(self):
        self.page_results = QWidget()
        layout = QVBoxLayout(self.page_results)
        layout.setContentsMargins(0, 0, 0, 0)
        layout.setSpacing(10)

        # 顶部提示
        top_h = QHBoxLayout()
        self.res_title = QLabel("🎉 成功解构赛博奖励！")
        self.res_title.setFont(QFont("Microsoft YaHei UI", 12, QFont.Weight.Bold))
        self.res_title.setStyleSheet(qss("color: @sky_400@;"))
        top_h.addWidget(self.res_title)
        top_h.addStretch()
        self.res_coins_info = QLabel()
        self.res_coins_info.setStyleSheet(qss("color: @amber_400@; font-weight: bold;"))
        top_h.addWidget(self.res_coins_info)
        layout.addLayout(top_h)

        # 卡片滚动区
        self.res_scroll = QScrollArea()
        self.res_scroll.setWidgetResizable(True)
        self.res_scroll.setStyleSheet("background: transparent; border: none;")
        self.res_container = QWidget()
        self.res_container.setStyleSheet("background: transparent;")
        self.res_cards_layout = QVBoxLayout(self.res_container)
        self.res_cards_layout.setSpacing(8)
        self.res_cards_layout.setContentsMargins(0, 0, 8, 0)
        self.res_scroll.setWidget(self.res_container)
        layout.addWidget(self.res_scroll, stretch=1)

        # 底部返回操作
        bot_h = QHBoxLayout()
        btn_back = QPushButton("🔄 再来一发")
        btn_back.setFixedHeight(36)
        btn_back.setCursor(Qt.CursorShape.PointingHandCursor)
        btn_back.setStyleSheet(qss("""
            QPushButton {
                background: @slate_800_80@;
                color: @slate_200@;
                border: 1px solid @slate_600@;
                border-radius: 10px;
                font-weight: bold;
            }
            QPushButton:hover {
                background: @slate_700_90@;
                border: 1px solid @sky_500@;
            }
        """))
        btn_back.clicked.connect(self._back_to_pod)
        bot_h.addWidget(btn_back)

        btn_close = QPushButton("✨ 收下奖励并返回")
        btn_close.setFixedHeight(36)
        btn_close.setCursor(Qt.CursorShape.PointingHandCursor)
        btn_close.setStyleSheet(qss("""
            QPushButton {
                background: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 @sky_600@, stop:1 @sky_500@);
                color: @white@;
                border: 1px solid @sky_400@;
                border-radius: 10px;
                font-weight: bold;
            }
        """))
        btn_close.clicked.connect(self.accept)
        bot_h.addWidget(btn_close, stretch=1)

        layout.addLayout(bot_h)
        self.stack.addWidget(self.page_results)

    def _refresh_pod_wallet(self):
        self.coins_lbl.setText(f"🪙 赛博金币: {self.model.coins} 枚")
        self.exp_lbl.setText(f"✨ 经验备用池: {int(self.model.exp)} EXP")

    def _back_to_pod(self):
        self._refresh_pod_wallet()
        self.stack.setCurrentWidget(self.page_pod)

    def _do_draw(self, count):
        results = self.model.draw_gacha(count)
        if not results:
            # 余额不足：以前这里会抽出一堆卡、同时静默扣掉经验，
            # 用户完全不知道发生了什么。现在明确告诉他差多少。
            self._show_draw_error()
            return
        self._show_results(results)

    def _show_draw_error(self):
        reason = getattr(self.model, "last_draw_error", "") or "余额不足"
        self.res_title.setText("😿 这次没能扭到呢...")
        self.res_coins_info.setText(reason)
        while self.res_cards_layout.count():
            item = self.res_cards_layout.takeAt(0)
            if item.widget():
                item.widget().deleteLater()
        self.stack.setCurrentWidget(self.page_results)

    def _show_results(self, results):
        # ⚠️ 重复件退钱在 **UI 层** 兑现（与 Flutter 端 gacha_dialog.dart 同构）：
        # 模型只负责算好「退多少」并写在结果里，兑现的事由界面做。
        # 这样两端的「抽一次实际花多少」才会一致。
        refund_total = sum(int(r.get("refund_coins", 0)) for r in results)
        if refund_total:
            # 退款由模型统一兑现（加币 + 立刻落盘），不能只改内存 ——
            # 否则 App 被强杀就是「扣了币、退款没了」。
            self.model.credit_refund(refund_total)
        self.res_title.setText(f"🎉 成功解构 {len(results)} 件赛博奖励！")
        # 金币不够时用经验值补齐了 —— 必须写出来，不能让资产无声流失
        exp_cost = getattr(self.model, "last_draw_exp_cost", 0.0)
        if exp_cost > 0:
            self.res_coins_info.setText(
                f"剩余金币: {self.model.coins} 🪙　|　金币不足，本次抵扣 {int(exp_cost)} EXP ✨"
            )
        else:
            if refund_total:
                self.res_coins_info.setText(
                    f"剩余金币: {self.model.coins} 🫰｜重复件退还 +{refund_total} 🫰"
                )
            else:
                self.res_coins_info.setText(f"剩余金币: {self.model.coins} 🪙")

        # 清空旧卡片
        while self.res_cards_layout.count():
            item = self.res_cards_layout.takeAt(0)
            if item.widget():
                item.widget().deleteLater()

        rarity_colors = {
            "UR": Palette.amber_500, "SSR": Palette.pink_500, "SR": Palette.sky_400, "R": Palette.emerald_500
        }

        slot_names = {
            "head": "头部装扮", "face": "面饰", "neck": "领饰",
            "back": "背饰神装", "hand": "手持道具", "habitat": "小窝背景"
        }

        for item in results:
            card = QFrame()
            card.setStyleSheet(f"""
                QFrame {{
                    background: {Alpha.slate_900_85};
                    border: 1.5px solid {rarity_colors.get(item['rarity'], Palette.sky_400)};
                    border-radius: 12px;
                }}
            """)
            card_h = QHBoxLayout(card)
            card_h.setContentsMargins(12, 8, 12, 8)
            card_h.setSpacing(10)

            icon_lbl = QLabel(item["icon"])
            icon_lbl.setFont(QFont("Segoe UI Emoji", 20))
            icon_lbl.setFixedSize(36, 36)
            icon_lbl.setAlignment(Qt.AlignmentFlag.AlignCenter)
            icon_lbl.setStyleSheet(f"background: {Alpha.slate_800_80}; border: 1px solid {rarity_colors.get(item['rarity'], Palette.sky_400)}; border-radius: 8px;")
            card_h.addWidget(icon_lbl)

            info_v = QVBoxLayout()
            info_v.setSpacing(2)
            name_h = QHBoxLayout()
            name_h.setSpacing(6)
            name_lbl = QLabel(f"{item['name']} [{item['rarity']}]")
            name_lbl.setFont(QFont("Microsoft YaHei UI", 10, QFont.Weight.Bold))
            name_lbl.setStyleSheet(f"color: {rarity_colors.get(item['rarity'], Palette.sky_400)};")
            name_h.addWidget(name_lbl)
            if item.get("is_new", False):
                new_badge = QLabel("NEW! ✨")
                new_badge.setFont(QFont("Microsoft YaHei UI", 8, QFont.Weight.Bold))
                new_badge.setStyleSheet(qss("color: @amber_500@; background: @amber_500_15@; border: 1px solid @amber_500@; border-radius: 4px; padding: 1px 4px;"))
                name_h.addWidget(new_badge)
            name_h.addStretch()
            info_v.addLayout(name_h)

            slot_str = slot_names.get(item["slot"], item["slot"])
            slot_lbl = QLabel(f"部位: {slot_str}")
            slot_lbl.setFont(QFont("Microsoft YaHei UI", 9))
            slot_lbl.setStyleSheet(qss("color: @slate_400@;"))
            info_v.addWidget(slot_lbl)
            card_h.addLayout(info_v, stretch=1)

            btn_equip = QPushButton("⚡ 立即穿戴/使用")
            btn_equip.setFixedHeight(28)
            btn_equip.setCursor(Qt.CursorShape.PointingHandCursor)
            btn_equip.setStyleSheet(qss("""
                QPushButton {
                    background: @sky_500_20@;
                    color: @sky_400@;
                    border: 1px solid @sky_500@;
                    border-radius: 6px;
                    padding: 0 10px;
                    font-size: 10px;
                    font-weight: bold;
                }
                QPushButton:hover {
                    background: @sky_500_40@;
                    color: @white@;
                }
            """))
            def _make_equip_func(slot=item['slot'], code=item['code'], b=btn_equip, nm=item['name']):
                def _eq():
                    if slot == "habitat":
                        self.model.set_habitat(code)
                    else:
                        self.model.set_decoration(slot, code)
                    self.model.save_to_disk()
                    sound_manager.play("sparkle")
                    if self.pet_window and hasattr(self.pet_window, "dialogue"):
                        self.pet_window.dialogue.say(f"✨ 已成功装备新获得的【{nm}】！")
                    b.setText("✓ 已装备")
                    b.setEnabled(False)
                return _eq
            btn_equip.clicked.connect(_make_equip_func())
            card_h.addWidget(btn_equip)

            self.res_cards_layout.addWidget(card)

        self.res_cards_layout.addStretch()
        self.stack.setCurrentWidget(self.page_results)


class WardrobeDialog(ModernBaseDialog):
    """
    全新赛博全息萌宠更衣舱与装备矩阵 (Cyber Holographic Wardrobe)
    左侧拥有旋转全息地台与视线追踪试衣舱，右侧平铺 7 大赛博分类导航与品质卡片矩阵
    """
    def __init__(self, model, pet_window=None, parent=None):
        super().__init__(
            title="萌宠衣橱 · 赛博换装舱",
            subtitle=(
                f"全息投影实时试衣 · {len(SKIN_CATALOG)} 款生物基因与 5 维微机甲装扮自由搭载"
                " · 家园场景DIY"
            ),
            icon_emoji="👗",
            parent=pet_window or parent,
            fixed_width=840,
            fixed_height=590,
            version_tag="CYBER ARSENAL v3.2"
        )
        self.model = model
        self.pet_window = pet_window

        # 暂存当前试穿配置
        self.temp_skin = model.skin_id
        self.temp_decs = dict(model.decorations)
        self.temp_habitat = getattr(model, "habitat", "none")

        main_layout = QHBoxLayout()
        main_layout.setContentsMargins(0, 0, 0, 0)
        main_layout.setSpacing(18)
        self.content_layout.addLayout(main_layout, stretch=1)

        # ================= 左侧：全息试衣舱与操作面板 =================
        left_box = QVBoxLayout()
        left_box.setSpacing(8)

        # 赛博全息试衣舱
        self.preview_widget = CyberHoloChamberWidget(model, self)
        left_box.addWidget(self.preview_widget)

        # 装配插槽全息指示器 (6 个迷你芯片分两行展示)
        slots_col = QVBoxLayout()
        slots_col.setSpacing(4)
        slots_row1 = QHBoxLayout()
        slots_row1.setSpacing(4)
        slots_row2 = QHBoxLayout()
        slots_row2.setSpacing(4)
        self.slot_pills = {}

        pills_config = [
            ("head", "头饰", slots_row1),
            ("face", "面饰", slots_row1),
            ("neck", "领饰", slots_row1),
            ("back", "背饰", slots_row2),
            ("hand", "手持", slots_row2),
            ("habitat", "小窝", slots_row2),
        ]
        for s_key, s_name, row_target in pills_config:
            if s_key == "habitat":
                val = self.temp_habitat
            else:
                val = self.temp_decs.get(s_key, "none")
            txt = f"{s_name}: {val}" if val != "none" else f"{s_name}: 空"
            pill = QLabel(txt)
            pill.setFont(QFont("Microsoft YaHei UI", 8))
            pill.setAlignment(Qt.AlignmentFlag.AlignCenter)
            pill.setFixedHeight(22)
            pill.setStyleSheet(qss("""
                background: @slate_900_70@;
                color: @sky_400@;
                border: 1px dashed @sky_600@;
                border-radius: 6px;
                padding: 0 4px;
            """))
            row_target.addWidget(pill)
            self.slot_pills[s_key] = pill
        slots_col.addLayout(slots_row1)
        slots_col.addLayout(slots_row2)
        left_box.addLayout(slots_col)

        # 🎲 赛博随机穿搭按钮 (Lucky Cyber Shuffle)
        btn_random = QPushButton("🎲 赛博随机混搭 (Cyber Shuffle)")
        btn_random.setFixedHeight(32)
        btn_random.setCursor(Qt.CursorShape.PointingHandCursor)
        btn_random.setStyleSheet(qss("""
            QPushButton {
                background: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 @indigo_600@, stop:1 @violet_700@);
                color: @white@;
                border: 1px solid @violet_500@;
                border-radius: 8px;
                font-weight: bold;
                font-size: 11px;
            }
            QPushButton:hover {
                background: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 @indigo_500@, stop:1 @violet_600@);
            }
        """))
        btn_random.clicked.connect(self._random_cyber_shuffle)
        left_box.addWidget(btn_random)

        # 🎰 赛博盲盒扭蛋抽奖入口
        btn_gacha = QPushButton("🎰 赛博盲盒扭蛋机 (Cyber Gacha)")
        btn_gacha.setFixedHeight(32)
        btn_gacha.setCursor(Qt.CursorShape.PointingHandCursor)
        btn_gacha.setStyleSheet(qss("""
            QPushButton {
                background: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 @pink_500@, stop:1 @violet_600@);
                color: @white@;
                border: 1px solid @pink_400@;
                border-radius: 8px;
                font-weight: bold;
                font-size: 11px;
            }
            QPushButton:hover {
                background: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 @pink_600@, stop:1 @violet_700@);
            }
        """))
        btn_gacha.clicked.connect(self._open_gacha_dialog)
        left_box.addWidget(btn_gacha)

        left_box.addStretch()

        # 底部操作栏
        action_row = QHBoxLayout()
        action_row.setSpacing(8)

        btn_clear = QPushButton("🚫 卸下全部")
        btn_clear.setFixedHeight(36)
        btn_clear.setCursor(Qt.CursorShape.PointingHandCursor)
        btn_clear.setStyleSheet(qss("""
            QPushButton {
                background: @slate_800_80@;
                color: @slate_400@;
                border: 1px solid @slate_700@;
                border-radius: 10px;
                font-size: 11px;
                font-weight: bold;
            }
            QPushButton:hover {
                background: @slate_700_90@;
                color: @red_400@;
                border: 1px solid @red_500@;
            }
        """))
        btn_clear.clicked.connect(self._clear_all_decorations)
        action_row.addWidget(btn_clear)

        btn_save = QPushButton("✨ 保存并同步装配")
        btn_save.setFixedHeight(36)
        btn_save.setCursor(Qt.CursorShape.PointingHandCursor)
        btn_save.setStyleSheet(qss("""
            QPushButton {
                background: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 @sky_600@, stop:1 @sky_500@);
                color: @white@;
                border: 1px solid @sky_400@;
                border-radius: 10px;
                font-size: 12px;
                font-weight: bold;
            }
            QPushButton:hover {
                background: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 @sky_700@, stop:1 @sky_400@);
            }
        """))
        btn_save.clicked.connect(self._apply_and_close)
        action_row.addWidget(btn_save, stretch=1)
        left_box.addLayout(action_row)

        main_layout.addLayout(left_box)

        # ================= 右侧：赛博装备陈列室 =================
        right_box = QVBoxLayout()
        right_box.setSpacing(10)

        # 7 大赛博选项卡导航 (全平铺，无挤压)
        tab_bar = QHBoxLayout()
        tab_bar.setSpacing(4)
        self.tabs_meta = [
            ("skin", "🧬 基因"),
            ("head", "🎩 头部"),
            ("face", "👓 面部"),
            ("neck", "🧣 领饰"),
            ("back", "🪽 背部"),
            ("hand", "🎮 手持"),
            ("habitat", "🏠 小窝")
        ]
        self.tab_buttons = {}
        for key, title in self.tabs_meta:
            btn = CyberTabButton(title, is_selected=(key == "skin"))
            btn.clicked.connect(lambda checked, k=key: self._switch_tab(k))
            self.tab_buttons[key] = btn
            tab_bar.addWidget(btn)
        right_box.addLayout(tab_bar)

        # 装备展示滚动区
        self.scroll = QScrollArea()
        self.scroll.setWidgetResizable(True)
        self.scroll.setStyleSheet("QScrollArea { background: transparent; border: none; }")
        self.container = QWidget()
        self.container.setStyleSheet("QWidget { background: transparent; }")
        self.cards_layout = QVBoxLayout(self.container)
        self.cards_layout.setSpacing(8)
        self.cards_layout.setContentsMargins(0, 0, 8, 0)
        self.scroll.setWidget(self.container)
        right_box.addWidget(self.scroll, stretch=1)

        main_layout.addLayout(right_box, stretch=1)

        self.current_tab = "skin"
        self.card_widgets = {}
        self._populate_tab(self.current_tab)

    def _open_gacha_dialog(self):
        sound_manager.play("click")
        dlg = CyberGachaDialog(self.model, self.pet_window, self)
        if dlg.exec():
            self.temp_skin = self.model.skin_id
            self.temp_decs = dict(self.model.decorations)
            self.temp_habitat = getattr(self.model, "habitat", "none")
            self.preview_widget.update_skin(self.temp_skin)
            for s, c in self.temp_decs.items():
                self.preview_widget.update_decoration(s, c)
            self.preview_widget.update_habitat(self.temp_habitat)
            self._update_slot_pills()
            self._populate_tab(self.current_tab)

    def _switch_tab(self, tab_key):
        sound_manager.play("click")
        self.current_tab = tab_key
        for k, btn in self.tab_buttons.items():
            btn.set_selected(k == tab_key)
        self._populate_tab(tab_key)

    def _populate_tab(self, tab_key):
        # 清空当前卡片
        while self.cards_layout.count():
            item = self.cards_layout.takeAt(0)
            if item.widget():
                item.widget().deleteLater()

        self.card_widgets = {}

        if tab_key == "skin":
            skins = list(SKIN_CATALOG)
            for cs in list_custom_skins(getattr(self.model, "app_dir", None)):
                skins.append((cs["id"], f"{cs['name']} (自定义)", cs["desc"], cs["icon"], "CUSTOM"))
            for code, name, desc, icon, rarity in skins:
                is_active = (self.temp_skin == code)
                card = CyberGearCard(
                    code, name, desc, icon, rarity, is_active,
                    on_select=lambda c: self._select_preview_skin(c)
                )
                self.card_widgets[code] = card
                self.cards_layout.addWidget(card)

        elif tab_key == "head":
            items = [
                ("none", "原生无头饰", "保持自然头顶，轻装无束缚", "🚫", "BASE"),
                ("crown", "黄金华贵王冠", "璀璨红宝石帝王冠，尊贵金辉", "👑", "UR"),
                ("halo", "金色天使光环", "头顶悬浮圣洁量子光晕", "😇", "SSR"),
                ("hat_wizard", "魔法巫师尖帽", "神秘紫罗兰尖顶帽，蕴含秘法", "🧙", "SSR"),
                ("band_sport", "热血运动发带", "元气红白绑带，燃起冲刺烈火", "🥊", "SSR"),
                ("horns", "俏皮小恶魔角", "火红可爱小尖角，捣蛋专属", "😈", "SR"),
                ("hat_party", "派对生日帽", "欢快粉色彩条毛绒球", "🥳", "R"),
                ("chef", "洁白厨师高帽", "米其林软萌主厨高帽", "👨‍🍳", "R")
            ]
            self._render_slot_items("head", items)

        elif tab_key == "face":
            items = [
                ("none", "清爽无面饰", "清澈大眼睛，纯粹灵动自然", "🚫", "BASE"),
                ("hacker_viser", "赛博战术全息目镜", "极客HUD准星与实时代码流透析", "🥽", "SSR"),
                ("sunglasses", "酷炫黑超战术墨镜", "街头潮牌霸气出街，边缘数据流", "🕶️", "SSR"),
                ("glasses", "金丝博士护目镜", "斯文博学圆框镜，搭载战术分析仪", "👓", "SR"),
                ("blush_hearts", "心动爱心面贴", "双颊粉红心动爱心，萌力迸发", "💖", "R")
            ]
            self._render_slot_items("face", items)

        elif tab_key == "neck":
            items = [
                ("none", "原生无领饰", "舒适自然脖颈", "🚫", "BASE"),
                ("bow", "优雅赤红蝴蝶结", "甜美艳红大蝴蝶结，绅士名媛典范", "🎀", "SSR"),
                ("tie", "绅士西装小领结", "优雅正式商务西装领结", "👔", "SR"),
                ("bell", "招财金小挂铃", "招财进宝叮咚小响铃，清脆动听", "🔔", "SR"),
                ("scarf", "温暖英伦围巾", "防寒保暖冬日毛线围巾", "🧣", "R")
            ]
            self._render_slot_items("neck", items)

        elif tab_key == "back":
            items = [
                ("none", "原生无背饰", "轻装出击，减免风阻零负荷", "🚫", "BASE"),
                ("wings", "反重力光子羽翼", "呼吸时伴随量子光辉轻颤扇动", "🪽", "UR"),
                ("cushion_zen", "禅意榻榻米软垫", "清香竹编蒲团，悠闲安歇发呆", "🍵", "SSR"),
                ("balloon", "浮动微引力爱心气球", "身后随风律动飘逸的粉红反物质气球", "🎈", "SR")
            ]
            self._render_slot_items("back", items)

        elif tab_key == "hand":
            items = [
                ("none", "空手无持物", "轻装上阵，双手保持自由", "🚫", "BASE"),
                ("keyboard", "赛博 RGB 机械键盘", "客制化发光按键，极客代码神器", "⌨️", "SSR"),
                ("fish_wand", "全息光纤逗猫棒", "超轻光纤握柄与发光激光游鱼", "🪄", "SR"),
                ("coffee", "极客外带纸杯咖啡", "天青芯片印花，杯口冒着温润热汽", "☕", "SR"),
                ("gamepad", "8-bit 复古荧光绿掌机", "经典掌上电玩，内置像素小游戏", "🎮", "SSR"),
                ("dumbbell", "能量健身哑铃", "高密度健身器材，元气力量充沛", "🏋️", "SR")
            ]
            self._render_slot_items("hand", items)

        elif tab_key == "habitat":
            habitats = [
                ("none", "原生透明小窝", "无多余背景，融入桌面原生工作流", "🖥️", "BASE"),
                ("neon_matrix", "暗夜霓虹极客房", "深蓝全息网格与自上而下的二进制流光代码雨", "🌃", "UR"),
                ("retro_arcade", "复古像素游戏机房", "Synthwave 霓虹洋红栅格与 8-bit 浮空星辰", "🕹️", "UR"),
                ("summer_beach", "夏日阳光海滩", "暖金落日余晖斜射光束与金色光斑光尘", "🏖️", "SSR"),
                ("zen_tatami", "佛系禅意蒲团室", "静谧抹茶清竹微光与徐徐慢速飘落的粉嫩樱花", "🌸", "SSR")
            ]
            for code, name, desc, icon, rarity in habitats:
                is_active = (self.temp_habitat == code)
                card = CyberGearCard(
                    code, name, desc, icon, rarity, is_active,
                    on_select=lambda c: self._select_preview_habitat(c)
                )
                self.card_widgets[code] = card
                self.cards_layout.addWidget(card)

        self.cards_layout.addStretch()

    def _render_slot_items(self, slot_name, items):
        current_val = self.temp_decs.get(slot_name, "none")
        for code, name, desc, icon, rarity in items:
            is_active = (current_val == code)
            card = CyberGearCard(
                code, name, desc, icon, rarity, is_active,
                on_select=lambda c, s=slot_name: self._select_preview_decoration(s, c)
            )
            self.card_widgets[code] = card
            self.cards_layout.addWidget(card)

    def _select_preview_skin(self, skin_id):
        self.temp_skin = skin_id
        for code, card in self.card_widgets.items():
            card.set_active(code == skin_id)
        self.preview_widget.update_skin(skin_id)

    def _select_preview_decoration(self, slot, code):
        self.temp_decs[slot] = code
        for c, card in self.card_widgets.items():
            card.set_active(c == code)
        self.preview_widget.update_decoration(slot, code)
        self._update_slot_pills()

    def _select_preview_habitat(self, code):
        self.temp_habitat = code
        for c, card in self.card_widgets.items():
            card.set_active(c == code)
        self.preview_widget.update_habitat(code)
        self._update_slot_pills()

    def _update_slot_pills(self):
        slot_names = {"head": "头饰", "face": "面饰", "neck": "领饰", "back": "背饰", "hand": "手持", "habitat": "小窝"}
        for s_key, pill in self.slot_pills.items():
            if s_key == "habitat":
                val = self.temp_habitat
            else:
                val = self.temp_decs.get(s_key, "none")
            pill.setText(f"{slot_names[s_key]}: {val}" if val != "none" else f"{slot_names[s_key]}: 空")

    def _random_cyber_shuffle(self):
        """赛博随机混搭"""
        all_skins = [
            "cat_calico", "cat_orange", "cat_black", "cat_white",
            "cat_golden_shaded", "cat_silver_shaded", "cat_ragdoll", "cat_tuxedo", "cat_maine_coon", "cat_sakura_peach",
            "cat_british_blue", "cat_american_tabby", "cat_persian_white", "cat_siamese",
            "dog_shiba", "dog_black", "dog_corgi",
            "slime_blue", "slime_pink", "slime_gold", "penguin_tux"
        ]
        head_items = ["none", "crown", "halo", "hat_wizard", "band_sport", "horns", "hat_party", "chef"]
        face_items = ["none", "hacker_viser", "sunglasses", "glasses", "blush_hearts"]
        neck_items = ["none", "bow", "tie", "bell", "scarf"]
        back_items = ["none", "wings", "balloon", "cushion_zen"]
        hand_items = ["none", "keyboard", "fish_wand", "coffee", "gamepad", "dumbbell"]
        habitat_items = ["none", "neon_matrix", "retro_arcade", "summer_beach", "zen_tatami"]

        self.temp_skin = random.choice(all_skins)
        self.temp_decs["head"] = random.choice(head_items)
        self.temp_decs["face"] = random.choice(face_items)
        self.temp_decs["neck"] = random.choice(neck_items)
        self.temp_decs["back"] = random.choice(back_items)
        self.temp_decs["hand"] = random.choice(hand_items)
        self.temp_habitat = random.choice(habitat_items)

        self.preview_widget.update_skin(self.temp_skin)
        for slot, code in self.temp_decs.items():
            self.preview_widget.update_decoration(slot, code)
        self.preview_widget.update_habitat(self.temp_habitat)

        self._update_slot_pills()
        self._populate_tab(self.current_tab)

        sound_manager.play("sparkle")
        self.preview_widget.set_speech("🎲 赛博算力为我混搭了全新装扮与小窝！", duration=3.5)

    def _clear_all_decorations(self):
        for slot in self.temp_decs:
            self.temp_decs[slot] = "none"
            self.preview_widget.update_decoration(slot, "none")
        self.temp_habitat = "none"
        self.preview_widget.update_habitat("none")
        self._update_slot_pills()
        self._populate_tab(self.current_tab)
        sound_manager.play("click")
        self.preview_widget.set_speech("🚫 已卸下所有外挂装配与小窝！", duration=3.0)

    def reject(self):
        if hasattr(self, "preview_widget") and hasattr(self.preview_widget, "timer"):
            self.preview_widget.timer.stop()
        super().reject()

    def closeEvent(self, event):
        if hasattr(self, "preview_widget") and hasattr(self.preview_widget, "timer"):
            self.preview_widget.timer.stop()
        super().closeEvent(event)

    def _apply_and_close(self):
        if hasattr(self, "preview_widget") and hasattr(self.preview_widget, "timer"):
            self.preview_widget.timer.stop()
        self.model.set_skin(self.temp_skin)
        for slot, code in self.temp_decs.items():
            self.model.set_decoration(slot, code)
        self.model.set_habitat(self.temp_habitat)
        self.model.save_to_disk()
        if self.pet_window and hasattr(self.pet_window, "dialogue"):
            self.pet_window.dialogue.say("⚡ 赛博装甲与小窝同步完毕！主人觉得帅气吗？(๑•̀ㅂ•́)و✧")
        self.accept()

