from pet.theme import Alpha, Palette, qss
import os
import sys
import copy
import random
try:
    import winreg
except ImportError:
    winreg = None
import math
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
from pet.dialogs import ChatDialog
from pet.model import GACHA_POOL
from pet.renderer import PetRenderer
from pet.renderer import _color, _pen, _solid_brush, _grad_brush
from pet.qt_safe import safe_slot
from pet.diagnostics import log_exception

# 赛博高科技全息毛玻璃与霓虹全局 QSS
MODERN_STYLE = qss("""
QDialog {
    background: transparent;
}
QScrollArea {
    background: transparent;
    border: none;
}
/* 赛博极窄霓虹青半透明滚动条 */
QScrollBar:vertical {
    border: none;
    background: @slate_900_60@;
    width: 6px;
    margin: 0px 0px 0px 0px;
    border-radius: 3px;
}
QScrollBar::handle:vertical {
    background: @sky_500@;
    min-height: 24px;
    border-radius: 3px;
}
QScrollBar::handle:vertical:hover {
    background: @sky_400@;
}
QScrollBar::add-line:vertical, QScrollBar::sub-line:vertical {
    height: 0px;
}
QScrollBar::add-page:vertical, QScrollBar::sub-page:vertical {
    background: transparent;
}
QScrollBar:horizontal {
    border: none;
    background: @slate_900_60@;
    height: 6px;
    margin: 0px 0px 0px 0px;
    border-radius: 3px;
}
QScrollBar::handle:horizontal {
    background: @sky_500@;
    min-width: 24px;
    border-radius: 3px;
}
QScrollBar::handle:horizontal:hover {
    background: @sky_400@;
}
QScrollBar::add-line:horizontal, QScrollBar::sub-line:horizontal {
    width: 0px;
}
QScrollBar::add-page:horizontal, QScrollBar::sub-page:horizontal {
    background: transparent;
}
QLabel {
    font-family: "Microsoft YaHei UI", sans-serif;
    color: @slate_100@;
}
QPushButton {
    font-family: "Microsoft YaHei UI", sans-serif;
    background-color: @slate_800_70@;
    border: 1px solid @slate_700_80@;
    border-radius: 12px;
    padding: 8px 16px;
    font-size: 13px;
    color: @slate_100@;
    font-weight: 500;
}
QPushButton:hover {
    background-color: @slate_700_95@;
    border-color: @sky_400@;
    color: @white@;
}
QPushButton:pressed {
    background-color: @sky_500_25@;
}
QPushButton#PrimaryBtn {
    background: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 @sky_600@, stop:1 @sky_500@);
    color: @white@;
    border: 1px solid @sky_400@;
    font-weight: bold;
    border-radius: 12px;
}
QPushButton#PrimaryBtn:hover {
    background: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 @sky_700@, stop:1 @sky_400@);
}
QPushButton#PrimaryBtn:pressed {
    background: @sky_800@;
}
QPushButton#SelectedBtn {
    background: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 @sky_500_25@, stop:1 @slate_900_85@);
    border: 1.5px solid @sky_400@;
    color: @white@;
    font-weight: bold;
}
QProgressBar {
    border: 1px solid @slate_800@;
    background-color: @slate_900_80@;
    border-radius: 6px;
    height: 12px;
    text-align: center;
    font-size: 9px;
    color: @slate_400@;
    font-weight: bold;
}
QProgressBar::chunk {
    border-radius: 6px;
    background: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 @cyan_500@, stop:1 @blue_500@);
}
QTabWidget::pane {
    border: 1px solid @slate_800@;
    border-radius: 16px;
    background: transparent;
    top: -1px;
}
QTabBar::tab {
    background: @slate_800_60@;
    border: 1px solid @slate_700_60@;
    padding: 8px 18px;
    margin-right: 6px;
    border-top-left-radius: 10px;
    border-top-right-radius: 10px;
    font-family: "Microsoft YaHei UI";
    font-size: 12px;
    color: @slate_400@;
}
QTabBar::tab:selected {
    background: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 @sky_600@, stop:1 @sky_500@);
    border-bottom: 2px solid @sky_400@;
    color: @white@;
    font-weight: bold;
}
QTabBar::tab:hover:!selected {
    background: @slate_700_80@;
    color: @slate_100@;
    border: 1px solid @sky_500@;
}
QSlider::groove:horizontal {
    height: 6px;
    background: @slate_800@;
    border-radius: 3px;
}
QSlider::sub-page:horizontal {
    background: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 @sky_600@, stop:1 @sky_500@);
    border-radius: 3px;
}
QSlider::handle:horizontal {
    background: @slate_50@;
    border: 2px solid @sky_500@;
    width: 18px;
    margin-top: -6px;
    margin-bottom: -6px;
    border-radius: 9px;
}
QCheckBox {
    font-family: "Microsoft YaHei UI", sans-serif;
    font-size: 13px;
    color: @slate_200@;
    spacing: 8px;
}
QCheckBox::indicator {
    width: 16px;
    height: 16px;
    border: 1.5px solid @slate_600@;
    border-radius: 4px;
    background-color: @slate_800_80@;
}
QCheckBox::indicator:hover {
    border-color: @sky_400@;
}
QCheckBox::indicator:checked {
    background-color: @sky_500@;
    border-color: @sky_400@;
    width: 16px;
    height: 16px;
}
""")

PASTEL_PALETTE = {
    "🍼": (Palette.amber_100, Palette.amber_200),
    "🍰": (Palette.pink_100, Palette.pink_200),
    "🐟": (Palette.sky_100, Palette.sky_200),
    "🥩": (Palette.red_100, Palette.red_200),
    "🌟": (Palette.yellow_100, Palette.yellow_200),
    "🧋": (Palette.orange_100, Palette.orange_200),
    "👗": (Palette.indigo_50, Palette.indigo_100),
    "🎭": (Palette.violet_100, Palette.violet_200),
    "🎮": (Palette.rose_100, Palette.rose_200),
    "🛁": (Palette.cyan_100, Palette.cyan_200),
    "☀️": (Palette.yellow_100, Palette.yellow_200),
    "💤": (Palette.blue_100, Palette.blue_200),
    "🍅": (Palette.red_100, Palette.red_200),
    "📊": (Palette.emerald_100, Palette.emerald_200),
    "⚙️": (Palette.slate_100, Palette.slate_200),
    "🎲": (Palette.amber_100, Palette.amber_200),
    "🪄": (Palette.violet_50, Palette.indigo_200),
    "🐱": (Palette.amber_100, Palette.amber_200),
    "🐾": (Palette.indigo_50, Palette.indigo_100),
    "🦋": (Palette.sky_100, Palette.sky_200),
    "🎧": (Palette.violet_100, Palette.violet_200),
    "❓": (Palette.yellow_100, Palette.yellow_200),
    "💃": (Palette.pink_100, Palette.pink_200),
    "🥱": (Palette.blue_100, Palette.blue_200),
    "💫": (Palette.yellow_100, Palette.yellow_200),
    "👀": (Palette.sky_100, Palette.sky_200),
    "🐭": (Palette.slate_100, Palette.slate_300),
    "🧶": (Palette.rose_100, Palette.rose_300),
}

# ---- 皮肤目录（唯一真源）----
#
# 界面上的「N 款」文案一律从这里取长度 —— 以前写死"11 款"，
# 实际有 21 款，用户打开衣橱数一遍就发现数字对不上。
SKIN_CATALOG = [
    ("cat_golden_shaded", "👑 金渐层英短 (Ny25)", "暖金发腮包子脸与祖母绿宝石眸，尊贵优雅", "👑", "SSR"),
    ("cat_silver_shaded", "💎 银渐层英短 (Ns11)", "如银霜覆顶，天然纯黑眼线与薄荷碧玉眸", "💎", "SSR"),
    ("cat_ragdoll", "🌸 蓝双布偶仙女猫", "丝滑雪白被毛，柔雾蓝灰面具与海蓝宝石眸", "🌸", "SSR"),
    ("cat_tuxedo", "🎩 燕尾服奶牛警长", "经典黑白燕尾服、白围脖八字开脸、四蹄踏雪", "🎩", "SR"),
    ("cat_maine_coon", "🦁 霸气森林缅因", "猞猁耳尖羽、霸气狮鬃领圈与野生虎斑", "🦁", "SSR"),
    ("cat_sakura_peach", "🍡 樱花蜜桃粉晶猫", "春日梦幻柔粉渐变、樱花肉垫与玫瑰晶眸", "🍡", "UR"),
    ("cat_calico", "萌萌日系三花猫", "柔和杏色加墨灰花斑，粉嫩软萌肉垫", "🐱", "BASE"),
    ("cat_orange", "温暖大头橘猫", "金橘温暖虎斑毛色，圆润治愈", "🐱", "R"),
    ("cat_black", "暗夜黑曜猫", "玄黑优雅皮毛与明亮金黄大眼", "🐱", "SR"),
    ("cat_white", "纯白雪球猫", "纯白底色与梦幻异色双瞳 (左冰蓝/右翠绿)", "🐱", "SSR"),
    ("cat_british_blue", "经典英短蓝猫", "蓝灰缎面毛发，肉嘟嘟大包子脸与暖金琥珀眼", "🍊", "SSR"),
    ("cat_american_tabby", "美短银虎斑", "银白底色配灵动黑灰鱼骨斑，额头 M 纹活泼敏捷", "🐯", "SR"),
    ("cat_persian_white", "异瞳临清狮子猫", "雪白丝绸长毛配自带仙气的金银双色鸳鸯异瞳", "❄️", "SSR"),
    ("cat_siamese", "焦糖拿铁暹罗", "贵族重点色大尖耳与电光天青蓝宝石双眸", "☕", "SSR"),
    ("dog_shiba", "阳光赤柴", "元气金橙赤柴，经典白眉点", "🐶", "SR"),
    ("dog_black", "帅气黑柴", "俊俏黑柴，系着帅气蓝色领巾", "🐶", "SR"),
    ("dog_corgi", "软萌柯基", "暖金白领胸毛与呆萌大耳朵", "🐶", "R"),
    ("slime_blue", "海蓝果冻史莱姆", "清透海蓝通透渐变与星芒天线", "🫧", "SSR"),
    ("slime_pink", "草莓甜心史莱姆", "粉嫩果冻身躯与爱心天线", "🌸", "SR"),
    ("slime_gold", "欧皇黄金史莱姆", "金光闪闪尊贵身躯，吸金转运", "🌟", "UR"),
    ("penguin_tux", "燕尾服小企鹅", "呆萌企鹅幼崽，摇晃小脚丫", "🐧", "SSR"),
]


class ActionCardButton(QPushButton):
    """具有赛博高科技微光质感的交互卡片按钮"""
    def __init__(self, icon_str, title, subtitle="", bg_color=None, border_color=None, parent=None):
        super().__init__(parent)
        self.setCursor(Qt.CursorShape.PointingHandCursor)
        self.setMinimumHeight(54)

        if not bg_color or not border_color:
            bg_c, brd_c = PASTEL_PALETTE.get(icon_str, (Alpha.slate_900_70, Palette.sky_500))
            bg_color = bg_color or bg_c
            border_color = border_color or brd_c

        self.setStyleSheet(qss("""
            QPushButton {
                background-color: @slate_800_70@;
                border: 1px solid @slate_700_80@;
                border-radius: 14px;
                padding: 0px;
                text-align: left;
            }
            QPushButton:hover {
                background-color: @slate_700_95@;
                border: 1.5px solid @sky_400@;
            }
            QPushButton:pressed {
                background-color: @sky_500_25@;
            }
        """))

        layout = QHBoxLayout(self)
        layout.setContentsMargins(10, 6, 10, 6)
        layout.setSpacing(10)

        # 全息高科技图标徽章容器
        icon_box = QFrame()
        icon_box.setFixedSize(38, 38)
        icon_box.setStyleSheet(qss("""
            QFrame {
                background-color: @slate_900_70@;
                border: 1.5px solid @sky_500@;
                border-radius: 11px;
            }
        """))
        icon_box_layout = QVBoxLayout(icon_box)
        icon_box_layout.setContentsMargins(0, 0, 0, 0)
        icon_lbl = QLabel(icon_str)
        icon_lbl.setFont(QFont("Segoe UI Emoji", 16))
        icon_lbl.setAlignment(Qt.AlignmentFlag.AlignCenter)
        icon_lbl.setStyleSheet("background: transparent; border: none;")
        icon_box_layout.addWidget(icon_lbl)
        layout.addWidget(icon_box)

        # 标题与副标题纵向排列
        text_layout = QVBoxLayout()
        text_layout.setContentsMargins(0, 0, 0, 0)
        text_layout.setSpacing(2)
        text_layout.setAlignment(Qt.AlignmentFlag.AlignVCenter)

        title_lbl = QLabel(title)
        title_lbl.setFont(QFont("Microsoft YaHei UI", 11, QFont.Weight.Bold))
        title_lbl.setStyleSheet(qss("color: @slate_50@; background: transparent; border: none;"))
        text_layout.addWidget(title_lbl)

        if subtitle:
            sub_lbl = QLabel(subtitle)
            sub_lbl.setFont(QFont("Microsoft YaHei UI", 9))
            sub_lbl.setWordWrap(True)
            sub_lbl.setStyleSheet(qss("color: @slate_400@; background: transparent; border: none;"))
            text_layout.addWidget(sub_lbl)

        layout.addLayout(text_layout, stretch=1)

class QuickActionMenu(QWidget):
    """
    全新升级的灵动岛 / 毛玻璃悬浮快捷控制中心 (macOS / Fluent 风格)
    拥有 Bento 风格高清晰度状态卡片网格、柔和高光投影、动态自适应布局与全面防遮挡置顶
    """
    def __init__(self, model, pet_window, parent=None):
        super().__init__(parent, Qt.WindowType.FramelessWindowHint | Qt.WindowType.Tool | Qt.WindowType.WindowStaysOnTopHint)
        self.setAttribute(Qt.WidgetAttribute.WA_TranslucentBackground, True)
        self.model = model
        self.pet_window = pet_window
        self.setFixedWidth(410)

        # 主卡片背景容器
        outer_layout = QVBoxLayout(self)
        outer_layout.setContentsMargins(14, 14, 14, 14)

        card = QFrame()
        card.setObjectName("MainCard")
        card.setStyleSheet(qss("""
            QFrame#MainCard {
                background: qlineargradient(x1:0, y1:0, x2:0, y2:1, stop:0 @ink@, stop:1 @gray_900@);
                border: 1.5px solid @sky_500@;
                border-radius: 22px;
            }
        """))

        # 赛博天青全息多阶环境阴影
        shadow = QGraphicsDropShadowEffect(self)
        shadow.setBlurRadius(36)
        shadow.setColor(QColor(14, 165, 233, 50))
        shadow.setOffset(0, 10)
        card.setGraphicsEffect(shadow)

        layout = QVBoxLayout(card)
        layout.setContentsMargins(16, 16, 16, 16)
        layout.setSpacing(12)

        # 1. 顶部角色档案与微型状态卡片
        profile_box = QHBoxLayout()
        profile_box.setSpacing(12)

        avatar_frame = QFrame()
        avatar_frame.setFixedSize(50, 50)
        avatar_frame.setStyleSheet(qss("""
            QFrame {
                background: qlineargradient(x1:0, y1:0, x2:1, y2:1, stop:0 @sky_700@, stop:1 @sky_600@);
                border-radius: 25px;
                border: 2px solid @sky_400@;
            }
        """))
        av_layout = QVBoxLayout(avatar_frame)
        av_layout.setContentsMargins(0, 0, 0, 0)
        avatar = QLabel("🐱" if model.pet_type == "cat" else ("🐶" if model.pet_type == "dog" else ("🫧" if model.pet_type == "slime" else "🐧")))
        avatar.setFont(QFont("Segoe UI Emoji", 26))
        avatar.setAlignment(Qt.AlignmentFlag.AlignCenter)
        avatar.setStyleSheet("background: transparent; border: none;")
        av_layout.addWidget(avatar)
        profile_box.addWidget(avatar_frame)

        mode_text = "🧲 重力" if model.enable_gravity else "📌 悬停"
        self.btn_mode_pill = QPushButton(mode_text)
        self.btn_mode_pill.setFont(QFont("Microsoft YaHei UI", 8, QFont.Weight.Bold))
        self.btn_mode_pill.setCursor(Qt.CursorShape.PointingHandCursor)
        self.btn_mode_pill.setToolTip("点击切换定位模式：\n【悬停】自由停靠屏幕任意位置\n【重力】落回底部任务栏")
        self.btn_mode_pill.setStyleSheet(qss("""
            QPushButton {
                background: @slate_800_80@;
                color: @slate_400@;
                padding: 1px 7px;
                border-radius: 6px;
                border: 1px solid @slate_700@;
            }
            QPushButton:hover {
                background: @sky_500_20@;
                color: @sky_400@;
                border-color: @sky_400@;
            }
        """))
        self.btn_mode_pill.clicked.connect(self._toggle_gravity_mode)

        name_box = QVBoxLayout()
        name_box.setSpacing(4)
        top_name = QHBoxLayout()
        top_name.setSpacing(6)
        name_lbl = QLabel(model.name)
        name_lbl.setFont(QFont("Microsoft YaHei UI", 13, QFont.Weight.Bold))
        name_lbl.setStyleSheet(qss("color: @slate_50@; background: transparent; border: none;"))

        stage_pill = QLabel(f"✨ {model.stage_info['name']}")
        stage_pill.setFont(QFont("Microsoft YaHei UI", 8, QFont.Weight.Bold))
        stage_pill.setStyleSheet(qss("""
            background: @sky_500_15@;
            color: @sky_400@;
            padding: 2px 7px;
            border-radius: 8px;
            border: 1px solid @sky_500@;
        """))
        top_name.addWidget(name_lbl)
        top_name.addWidget(stage_pill)

        pers_pill = QLabel(model.personality_info["name"])
        pers_pill.setFont(QFont("Microsoft YaHei UI", 8, QFont.Weight.Bold))
        pers_pill.setStyleSheet(f"""
            background: {Alpha.slate_900_80};
            color: {model.personality_info['color']};
            padding: 2px 7px;
            border-radius: 8px;
            border: 1px solid {model.personality_info['color']};
        """)
        top_name.addWidget(pers_pill)
        top_name.addWidget(self.btn_mode_pill)
        top_name.addStretch()
        name_box.addLayout(top_name)

        # 档案信息与系统硬件 HUD
        sub_row = QHBoxLayout()
        sub_row.setSpacing(8)
        sub_info = QLabel(f"Lv.{model.level} · {model.weight}kg · 第{model.total_days}天")
        sub_info.setStyleSheet(qss("color: @slate_400@; font-size: 11px; background: transparent; border: none;"))
        sub_row.addWidget(sub_info)

        # 硬件性能 HUD 状态药丸
        try:
            from pet.system_monitor import get_system_stats
            hw_stats = get_system_stats()
            # 读数失败时显示「不可用」而不是 0% ——
            # 「CPU 0%」和「读不到 CPU」在用户眼里是两回事。
            cpu_txt = f"{hw_stats['cpu']}%" if hw_stats.get("cpu_ok") else "不可用"
            mem_txt = f"{hw_stats['memory']}%" if hw_stats.get("memory_ok") else "不可用"
            hw_pill = QLabel(f"💻 {cpu_txt} | 🧠 {mem_txt}")
            hw_pill.setFont(QFont("Consolas", 8, QFont.Weight.Bold))
            hw_pill.setStyleSheet(qss("""
                background: @slate_900_80@;
                color: @emerald_400@;
                padding: 1px 6px;
                border-radius: 6px;
                border: 1px solid @emerald_400_35@;
            """))
            uptime_txt = hw_stats.get("uptime", "0m") if hw_stats.get("uptime_ok") else "不可用"
            hw_pill.setToolTip(f"开机运行: {uptime_txt} · 物理内存: {hw_stats['mem_total_gb']}GB")
            sub_row.addWidget(hw_pill)
        except Exception as e:
            # ⚠️ 以前整颗药丸直接消失 —— 用户不知道是「读不到」还是「没有这功能」。
            # 失败时也要留一个「不可用」的占位。
            log_exception("Menus.StatusDialog.HardwarePill", e)
            hw_pill = QLabel("💻 硬件读数不可用")
            hw_pill.setFont(QFont("Consolas", 8, QFont.Weight.Bold))
            hw_pill.setStyleSheet(qss("""
                background: @slate_900_80@;
                color: @slate_400@;
                padding: 1px 6px;
                border-radius: 6px;
                border: 1px solid @slate_400_35@;
            """))
            sub_row.addWidget(hw_pill)

        sub_row.addStretch()
        name_box.addLayout(sub_row)
        profile_box.addLayout(name_box)

        # 关闭按钮
        btn_close = QPushButton("✕")
        btn_close.setFixedSize(26, 26)
        btn_close.setCursor(Qt.CursorShape.PointingHandCursor)
        btn_close.setStyleSheet(qss("""
            QPushButton {
                background: @slate_800_80@;
                border: 1px solid @slate_700@;
                border-radius: 13px;
                color: @slate_400@;
                font-size: 11px;
                font-weight: bold;
                padding: 0px;
            }
            QPushButton:hover {
                background: @red_500@;
                color: @white@;
                border-color: @red_400@;
            }
        """))
        btn_close.clicked.connect(self.close)
        profile_box.addWidget(btn_close, alignment=Qt.AlignmentFlag.AlignTop)
        layout.addLayout(profile_box)

        # 2. Bento 状态卡片网格 (2 列 x 2 行，解决截断与模糊问题)
        status_grid = QGridLayout()
        status_grid.setSpacing(8)
        status_grid.addWidget(self._create_status_bento_item(
            "🍗", "饱食度", int(model.hunger), Palette.amber_500,
            f"qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 {Palette.amber_500}, stop:1 {Palette.amber_600})"
        ), 0, 0)
        status_grid.addWidget(self._create_status_bento_item(
            "💖", "心情值", int(model.mood), Palette.pink_500,
            f"qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 {Palette.rose_400}, stop:1 {Palette.rose_600})"
        ), 0, 1)
        status_grid.addWidget(self._create_status_bento_item(
            "⚡", "精力值", int(model.energy), Palette.sky_400,
            f"qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 {Palette.sky_400}, stop:1 {Palette.sky_600})"
        ), 1, 0)
        status_grid.addWidget(self._create_status_bento_item(
            "🫧", "清洁度", int(model.cleanliness), Palette.emerald_400,
            f"qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 {Palette.emerald_400}, stop:1 {Palette.emerald_600})"
        ), 1, 1)
        layout.addLayout(status_grid)

        # 分割线
        line = QFrame()
        line.setFrameShape(QFrame.Shape.HLine)
        line.setStyleSheet(qss("border: none; background-color: @slate_800@; max-height: 1px;"))
        layout.addWidget(line)

        # 3. 核心功能卡片网格 (2 列 x 4 行)
        grid = QGridLayout()
        grid.setSpacing(8)

        btn_feed = ActionCardButton("🍼", "喂食成长", "投喂长身体")
        btn_feed.clicked.connect(self._on_feed)
        grid.addWidget(btn_feed, 0, 0)

        btn_wardrobe = ActionCardButton(
            "👗", "萌宠衣橱", f"{len(SKIN_CATALOG)}款换装"
        )
        btn_wardrobe.clicked.connect(self._on_wardrobe)
        grid.addWidget(btn_wardrobe, 0, 1)

        btn_talent = ActionCardButton("🎭", "动作才艺", "8大特技秀")
        btn_talent.clicked.connect(self._on_talents)
        grid.addWidget(btn_talent, 0, 2)

        btn_play = ActionCardButton("🎮", "互动玩耍", "激光/猜拳")
        btn_play.clicked.connect(self._on_play)
        grid.addWidget(btn_play, 1, 0)

        btn_bath = ActionCardButton("🛁", "香香沐浴", "泡泡浴焕新")
        btn_bath.clicked.connect(self._on_bath)
        grid.addWidget(btn_bath, 1, 1)

        sleep_icon = "☀️" if model.is_sleeping else "💤"
        sleep_title = "唤醒波可" if model.is_sleeping else "哄睡就寝"
        btn_sleep = ActionCardButton(sleep_icon, sleep_title, "恢复活力")
        btn_sleep.clicked.connect(self._on_sleep)
        grid.addWidget(btn_sleep, 1, 2)

        focus_title = "停止专注" if model.is_studying else "番茄专注"
        btn_focus = ActionCardButton("🍅", focus_title, "伴学番茄钟")
        btn_focus.clicked.connect(self._on_focus)
        grid.addWidget(btn_focus, 2, 0)

        btn_stats = ActionCardButton("📊", "状态档案", "成长与手账")
        btn_stats.clicked.connect(self._on_stats)
        grid.addWidget(btn_stats, 2, 1)

        btn_memo = ActionCardButton("📝", "随手便签", "待办灵感")
        btn_memo.clicked.connect(self._on_memo)
        grid.addWidget(btn_memo, 2, 2)

        btn_peek = ActionCardButton("👀", "贴边偷看", "暗中观察")
        btn_peek.clicked.connect(self._on_peek)
        grid.addWidget(btn_peek, 3, 0)

        btn_chat = ActionCardButton("💬", "AI 聊两句", "智能对话 · 剪贴板 · 语音")
        btn_chat.clicked.connect(self._on_chat)
        grid.addWidget(btn_chat, 3, 1, 1, 2)

        layout.addLayout(grid)

        # 4. 底部系统偏好设置条 (整条通栏，赛博操作卡片)
        btn_settings = QPushButton()
        btn_settings.setCursor(Qt.CursorShape.PointingHandCursor)
        btn_settings.setFixedHeight(46)
        btn_settings.setStyleSheet(qss("""
            QPushButton {
                background-color: @slate_800_60@;
                border: 1px solid @slate_700@;
                border-radius: 14px;
                padding: 0px 12px;
            }
            QPushButton:hover {
                background-color: @slate_700_85@;
                border: 1.5px solid @sky_400@;
            }
            QPushButton:pressed {
                background-color: @slate_900_95@;
            }
        """))
        s_layout = QHBoxLayout(btn_settings)
        s_layout.setContentsMargins(10, 0, 12, 0)
        s_layout.setSpacing(10)

        s_icon_box = QFrame()
        s_icon_box.setFixedSize(30, 30)
        s_icon_box.setStyleSheet(qss("background-color: @sky_500_20@; border-radius: 8px; border: 1px solid @sky_500@;"))
        s_ib_layout = QVBoxLayout(s_icon_box)
        s_ib_layout.setContentsMargins(0, 0, 0, 0)
        s_icon = QLabel("⚙️")
        s_icon.setFont(QFont("Segoe UI Emoji", 14))
        s_icon.setAlignment(Qt.AlignmentFlag.AlignCenter)
        s_icon.setStyleSheet("background: transparent; border: none;")
        s_ib_layout.addWidget(s_icon)
        s_layout.addWidget(s_icon_box)

        s_title_box = QVBoxLayout()
        s_title_box.setContentsMargins(0, 0, 0, 0)
        s_title_box.setSpacing(1)
        s_title = QLabel("偏好设置")
        s_title.setFont(QFont("Microsoft YaHei UI", 11, QFont.Weight.Bold))
        s_title.setStyleSheet(qss("color: @slate_50@; background: transparent; border: none;"))
        s_title_box.addWidget(s_title)

        s_sub = QLabel("缩放调节 · 保持置顶 · 开机自启 · 音效")
        s_sub.setFont(QFont("Microsoft YaHei UI", 9))
        s_sub.setStyleSheet(qss("color: @slate_400@; background: transparent; border: none;"))
        s_title_box.addWidget(s_sub)
        s_layout.addLayout(s_title_box)

        s_layout.addStretch()

        s_arrow = QLabel("›")
        s_arrow.setFont(QFont("Microsoft YaHei UI", 16, QFont.Weight.Bold))
        s_arrow.setStyleSheet(qss("color: @sky_400@; background: transparent; border: none;"))
        s_layout.addWidget(s_arrow)

        btn_settings.clicked.connect(self._on_settings)
        layout.addWidget(btn_settings)

        outer_layout.addWidget(card)

    def keyPressEvent(self, event):
        """支持 Esc 键极速收起控制中心"""
        if event.key() == Qt.Key.Key_Escape:
            self.close()
            event.accept()
        else:
            super().keyPressEvent(event)

    def changeEvent(self, event):
        """点击窗口外部失去焦点时自动平滑关闭"""
        if event.type() == QEvent.Type.ActivationChange and not self.isActiveWindow():
            self.close()
        super().changeEvent(event)

    def _create_status_bento_item(self, icon, label, val_int, color_hex, track_gradient):
        card = QFrame()
        card.setFixedHeight(46)
        card.setStyleSheet(qss("""
            QFrame {
                background-color: @slate_900_75@;
                border: 1px solid @slate_800@;
                border-radius: 12px;
            }
            QFrame:hover {
                border: 1px solid @sky_500@;
            }
        """))
        layout = QVBoxLayout(card)
        layout.setContentsMargins(10, 6, 10, 6)
        layout.setSpacing(4)

        top_h = QHBoxLayout()
        top_h.setContentsMargins(0, 0, 0, 0)

        lbl = QLabel(f"{icon} {label}")
        lbl.setFont(QFont("Microsoft YaHei UI", 9, QFont.Weight.Bold))
        lbl.setStyleSheet(qss("color: @slate_400@; background: transparent; border: none;"))
        top_h.addWidget(lbl)
        top_h.addStretch()

        val_lbl = QLabel(f"{val_int}%")
        val_lbl.setFont(QFont("Microsoft YaHei UI", 9, QFont.Weight.Bold))
        val_lbl.setStyleSheet(f"color: {color_hex}; background: transparent; border: none;")
        top_h.addWidget(val_lbl)
        layout.addLayout(top_h)

        bar = QProgressBar()
        bar.setMaximum(100)
        bar.setValue(min(100, max(0, val_int)))
        bar.setFixedHeight(5)
        bar.setTextVisible(False)
        bar.setStyleSheet(f"""
            QProgressBar {{
                background-color: {Alpha.slate_800_80};
                border: none;
                border-radius: 2px;
            }}
            QProgressBar::chunk {{
                background: {track_gradient};
                border-radius: 2px;
            }}
        """)
        layout.addWidget(bar)
        return card

    def _on_feed(self):
        sound_manager.play("click")
        self.close()
        QTimer.singleShot(30, safe_slot(lambda: FeedingDialog(self.model, self.pet_window).exec()))

    def _on_wardrobe(self):
        sound_manager.play("click")
        self.close()
        QTimer.singleShot(30, safe_slot(lambda: WardrobeDialog(self.model, self.pet_window).exec()))

    def _on_talents(self):
        sound_manager.play("click")
        self.close()
        QTimer.singleShot(30, safe_slot(lambda: ActionShowDialog(self.model, self.pet_window).exec()))

    def _on_play(self):
        sound_manager.play("click")
        self.close()
        QTimer.singleShot(30, safe_slot(lambda: PlayDialog(self.model, self.pet_window).exec()))

    def _on_bath(self):
        sound_manager.play("click")
        self.close()
        self.model.bath()
        self.pet_window.renderer.trigger_bath()
        self.pet_window.dialogue.say("哇！泡泡浴好舒服呀~ 波可现在香喷喷哒！🧼✨")

    def _on_sleep(self):
        sound_manager.play("click")
        self.close()
        is_sleeping = self.model.toggle_sleep()
        if hasattr(self.pet_window, "dock"):
            self.pet_window.dock.update_sleep_icon()
        if is_sleeping:
            self.pet_window.dialogue.say("晚安啦主人，波可去梦里捉小鱼干啦~ 呼呼💤")
        else:
            self.pet_window.dialogue.say("伸个懒腰~ 充满能量啦！今天也要加油哦！☀️")

    def _on_focus(self):
        sound_manager.play("click")
        self.close()
        QTimer.singleShot(30, safe_slot(lambda: FocusDialog(self.model, self.pet_window).exec()))

    def _on_stats(self):
        sound_manager.play("click")
        self.close()
        QTimer.singleShot(30, safe_slot(lambda: StatusDialog(self.model).exec()))

    def _on_memo(self):
        sound_manager.play("click")
        self.close()
        if hasattr(self.pet_window, "toggle_memo"):
            self.pet_window.toggle_memo()

    def _on_peek(self):
        sound_manager.play("click")
        self.close()
        if hasattr(self.pet_window, "trigger_edge_peek"):
            self.pet_window.trigger_edge_peek()

    def _on_chat(self):
        sound_manager.play("click")
        self.close()
        QTimer.singleShot(30, safe_slot(lambda: ChatDialog(self.model, self.pet_window).exec()))

    def _on_settings(self):
        sound_manager.play("click")
        self.close()
        QTimer.singleShot(30, safe_slot(lambda: SettingsDialog(self.model, self.pet_window).exec()))

    def _toggle_gravity_mode(self):
        sound_manager.play("pop")
        new_state = self.model.toggle_gravity()
        if new_state:
            self.btn_mode_pill.setText("🧲 贴地重力")
            self.pet_window.dialogue.say("已开启【贴地重力模式】！我会受重力降落到底部任务栏哦~ 🧲")
        else:
            self.btn_mode_pill.setText("📌 任意悬停")
            self.pet_window.dialogue.say("已开启【任意悬停模式】！现在把我拖到屏幕中间或顶部，就能稳稳立在那里啦~ ✨")
        self.pet_window.apply_model_settings()

class CyberHoloChamberWidget(QWidget):
    """
    赛博全息试衣舱 (Cyber Holographic Chamber)
    - 具有透视投影地台网格、双层流光粒子全息发射环、HUD 高科技角标与状态读数
    - 具有视线跟随、点击触发欢庆与语音气泡互动
    """
    def __init__(self, model, parent=None):
        super().__init__(parent)
        self.setFixedSize(240, 245)
        self.setMouseTracking(True)
        self.model = model
        self.preview_model = copy.copy(model)
        self.preview_model.decorations = dict(model.decorations)
        self.preview_model.habitat = getattr(model, "habitat", "none")
        self.renderer = PetRenderer(self.preview_model)

        self.ring_angle = 0.0
        self.speech_text = "✨ 试衣舱全息链路已就绪！"
        self.speech_timer = 3.0

        # 「每帧都一样」的画笔与字体：提前建好复用，别在 paintEvent 里反复构造。
        # _ring_pen 是本控件**独占**的一支（虚线偏移每帧在转），
        # 所以它绝不能来自 pet/renderer.py 的共享缓存 —— 改了会污染缓存里的同款笔。
        self._ring_pen = QPen(QColor(56, 189, 248, 160), 1.5, Qt.PenStyle.DashLine)
        self._ring_pen.setDashPattern([6, 6])
        self._font_hud = QFont("Consolas", 8, QFont.Weight.Bold)
        self._font_bubble = QFont("Microsoft YaHei UI", 9, QFont.Weight.Bold)

        # 30 FPS 刷新
        self.timer = QTimer(self)
        self.timer.timeout.connect(self._on_tick)
        self.timer.start(33)

    def set_speech(self, text, duration=3.0):
        self.speech_text = text
        self.speech_timer = duration
        self.update()

    def update_skin(self, skin_id):
        self.preview_model.set_skin(skin_id)
        self.set_speech(f"🧬 基因重组完成: {skin_id}")
        self.update()

    def update_decoration(self, slot, code):
        self.preview_model.set_decoration(slot, code)
        slot_names = {"head": "头部装配", "face": "面部目镜", "neck": "核心项圈", "back": "背部推进", "hand": "手持道具"}
        s_name = slot_names.get(slot, "装扮")
        if code == "none":
            self.set_speech(f"🚫 已卸下 {s_name}")
        else:
            self.set_speech(f"⚡ {s_name} 模块装载完毕！")
        self.update()

    def update_habitat(self, habitat_id):
        self.preview_model.set_habitat(habitat_id)
        hab_names = {
            "none": "默认无小窝", "neon_matrix": "暗夜霓虹极客房",
            "retro_arcade": "复古像素游戏机房", "summer_beach": "夏日阳光海滩",
            "zen_tatami": "佛系禅意蒲团室"
        }
        self.set_speech(f"🏠 小窝切换为: {hab_names.get(habitat_id, habitat_id)}")
        self.update()

    def _on_tick(self):
        self.ring_angle = (self.ring_angle + 2.5) % 360
        if self.speech_timer > 0:
            self.speech_timer -= 0.033
        self.renderer.update_animation(0.033, "IDLE")
        self.update()

    def mouseMoveEvent(self, event):
        cx = self.width() / 2.0
        cy = 135.0
        dx = (event.position().x() - cx) / cx
        dy = (event.position().y() - cy) / cy
        dist = math.hypot(event.position().x() - cx, event.position().y() - cy)
        self.renderer.set_cursor_gaze(max(-1.0, min(1.0, dx)), max(-1.0, min(1.0, dy)), dist)
        super().mouseMoveEvent(event)

    def mousePressEvent(self, event):
        self.renderer.anim_time = 0.0
        self.renderer.trigger_landing_bounce()
        quotes = [
            "✨ 喵呜！这套赛博装甲超合身~",
            "⚡ 萌力共鸣率 120% 突破！",
            "🐾 主人选的搭配永远最帅！",
            "🚀 推进系统全速运转中！",
            "🌟 能量过载，随时准备出击！"
        ]
        self.set_speech(random.choice(quotes), duration=3.5)
        sound_manager.play("sparkle")
        super().mousePressEvent(event)

    def paintEvent(self, event):
        painter = QPainter(self)
        try:
            painter.setRenderHint(QPainter.RenderHint.Antialiasing, True)
            w = self.width()
            h = self.height()

            # 1. 舱体深邃科技渐变背景
            # ⚠️ 这里的画刷/画笔/字体都是**每帧都一样**的常量，
            # 以前每帧都要现造一遍（实测这个弹窗单帧要新建 27 个 QColor、
            # 13 个 QPen、7 个 QBrush、2 个 QFont），白白烧掉一个核的近两成。
            # 现在统一走 pet/renderer.py 里现成的缓存助手，建一次一直复用。
            painter.setBrush(_grad_brush(QLinearGradient, (0, 0, 0, h), [
                (0.0, _color(Palette.glow_ink)),
                (0.7, _color(Palette.slate_900)),
                (1.0, _color(Palette.glow_deep)),
            ]))
            painter.setPen(_pen(Palette.slate_800, 1.5))
            painter.drawRoundedRect(QRectF(3, 3, w - 6, h - 6), 18, 18)

            # 2. 绘制全息透视网格地台 (Perspective Hologram Floor)
            pedestal_y = 178.0
            pedestal_w = 170.0
            pedestal_h = 52.0

            # 地台网格发射线
            painter.setPen(_pen((14, 165, 233, 40), 1))
            for i in range(-4, 5):
                fx = w / 2.0 + i * 22
                painter.drawLine(int(w / 2.0 + i * 10), int(pedestal_y - 12), int(fx), int(pedestal_y + 28))

            # 3. 动态旋转全息投影环 (Holographic Emitter Rings)
            painter.setBrush(_grad_brush(QRadialGradient, (w / 2.0, pedestal_y + 4, pedestal_w / 2.0), [
                (0.0, _color(6, 182, 212, 70)),
                (0.6, _color(14, 165, 233, 25)),
                (1.0, _color(14, 165, 233, 0)),
            ]))
            painter.setPen(Qt.PenStyle.NoPen)
            painter.drawEllipse(QPointF(w / 2.0, pedestal_y + 4), pedestal_w / 2.0, pedestal_h / 2.0)

            # 外圈全息刻度光环
            # ⚠️ 这支笔的虚线偏移每帧都在转 —— 所以不能进共享缓存
            # （改了会污染缓存里的同款笔）。改成**本控件独占一支**，
            # 每帧只改 dashOffset，不重新构造 QPen/QColor。
            self._ring_pen.setDashOffset(self.ring_angle / 10.0)
            painter.setPen(self._ring_pen)
            painter.setBrush(Qt.BrushStyle.NoBrush)
            painter.drawEllipse(QPointF(w / 2.0, pedestal_y + 4), pedestal_w / 2.0 - 4, pedestal_h / 2.0 - 2)

            # 内圈能量核心环
            painter.setPen(_pen((168, 85, 247, 180), 1.2))
            painter.drawEllipse(QPointF(w / 2.0, pedestal_y + 4), pedestal_w / 3.0, pedestal_h / 3.0)

            # 4. 绘制 HUD 高科技角标
            painter.setPen(_pen((56, 189, 248, 160), 1.5))
            # 左上
            painter.drawLine(12, 18, 12, 12)
            painter.drawLine(12, 12, 18, 12)
            # 右上
            painter.drawLine(w - 18, 12, w - 12, 12)
            painter.drawLine(w - 12, 12, w - 12, 18)
            # 左下
            painter.drawLine(12, h - 18, 12, h - 12)
            painter.drawLine(12, h - 12, 18, h - 12)
            # 右下
            painter.drawLine(w - 18, h - 12, w - 12, h - 12)
            painter.drawLine(w - 12, h - 12, w - 12, h - 18)

            # 5. 顶部高科技读数
            painter.setFont(self._font_hud)
            painter.setPen(_color(Palette.cyan_500))
            painter.drawText(QRectF(16, 10, 110, 16), Qt.AlignmentFlag.AlignLeft | Qt.AlignmentFlag.AlignVCenter, "● HOLO-POD v3.2")
            painter.setPen(_color(Palette.slate_400))
            painter.drawText(QRectF(w - 95, 10, 80, 16), Qt.AlignmentFlag.AlignRight | Qt.AlignmentFlag.AlignVCenter, "SYNC 99.8%")

            # 6. 绘制高精度萌宠本体
            painter.save()
            scale = 0.95
            painter.translate((w - 220 * scale) / 2.0, (h - 220 * scale) / 2.0 - 4)
            painter.scale(scale, scale)
            self.renderer.render(painter, 220, 220, "IDLE", False)
            painter.restore()

            # 7. 语音气泡/互动反馈胶囊
            if self.speech_timer > 0 and self.speech_text:
                painter.setFont(self._font_bubble)
                fm = painter.fontMetrics()
                text_w = fm.horizontalAdvance(self.speech_text) + 20
                bubble_rect = QRectF((w - text_w) / 2.0, 32, text_w, 24)
                painter.setBrush(_solid_brush(15, 23, 42, 220))
                painter.setPen(_pen(Palette.sky_400, 1))
                painter.drawRoundedRect(bubble_rect, 12, 12)
                painter.setPen(_color(Palette.sky_100))
                painter.drawText(bubble_rect, Qt.AlignmentFlag.AlignCenter, self.speech_text)
        finally:
            painter.end()

# 保持类名兼容
PetLivePreviewWidget = CyberHoloChamberWidget


class ModernBaseDialog(QDialog):
    """
    全新升级的赛博全息科技无边框模态弹窗基类 (Cyber-Holo HUD)
    - 深邃太空微透渐变外壳与 22px 圆角
    - 赛博极光多阶微光阴影 (Cyan Glow & Deep Shadow)
    - 全息控制中枢 Header：全息晶片徽章、版本药丸、实时跳动的绿色脉冲信号灯、霓虹珊瑚红关闭按钮
    - 支持顶部按住拖拽、全键盘 Esc 极速关闭、活跃屏幕自动居中
    """
    def __init__(self, title="桌面萌宠", subtitle="", icon_emoji="🐾", parent=None, fixed_width=420, fixed_height=520, version_tag=""):
        super().__init__(parent, Qt.WindowType.FramelessWindowHint | Qt.WindowType.WindowStaysOnTopHint)
        self.setAttribute(Qt.WidgetAttribute.WA_TranslucentBackground, True)
        self.setStyleSheet(MODERN_STYLE)
        self.setFixedSize(fixed_width, fixed_height)
        self.is_dragging = False
        self.drag_start = QPoint()

        # 居中在主屏幕或当前关联窗口所在屏幕
        screen = QApplication.primaryScreen()
        if parent:
            screen = QApplication.screenAt(parent.geometry().center()) or screen
        if screen:
            avail = screen.availableGeometry()
            x = avail.center().x() - fixed_width // 2
            y = avail.center().y() - fixed_height // 2
            self.move(int(x), int(y))

        # 外层阴影容器 (预留 12px 边缘供柔和外发光阴影完整渲染)
        outer_layout = QVBoxLayout(self)
        outer_layout.setContentsMargins(12, 12, 12, 12)

        self.main_card = QFrame()
        self.main_card.setObjectName("ModernDialogCard")
        self.main_card.setStyleSheet(qss("""
            QFrame#ModernDialogCard {
                background: qlineargradient(x1:0, y1:0, x2:0, y2:1, stop:0 @ink@, stop:1 @gray_900@);
                border: 1.5px solid @slate_800@;
                border-radius: 20px;
            }
        """))

        # 赛博多阶深邃阴影
        shadow = QGraphicsDropShadowEffect(self)
        shadow.setBlurRadius(28)
        shadow.setColor(QColor(0, 0, 0, 160))
        shadow.setOffset(0, 6)
        self.main_card.setGraphicsEffect(shadow)

        self.card_layout = QVBoxLayout(self.main_card)
        self.card_layout.setContentsMargins(18, 14, 18, 16)
        self.card_layout.setSpacing(10)

        # 1. 顶部 Header 标题栏 (支持拖拽移动)
        self.header_bar = QWidget()
        self.header_bar.setObjectName("DialogHeaderBar")
        header_layout = QHBoxLayout(self.header_bar)
        header_layout.setContentsMargins(0, 0, 0, 0)
        header_layout.setSpacing(10)
        header_layout.setAlignment(Qt.AlignmentFlag.AlignVCenter)

        # 左侧全息晶片徽章
        self.header_icon_frame = QFrame()
        self.header_icon_frame.setFixedSize(38, 38)
        self.header_icon_frame.setStyleSheet(qss("""
            QFrame {
                background: qlineargradient(x1:0, y1:0, x2:1, y2:1, stop:0 @sky_700@, stop:1 @sky_600@);
                border: 1.5px solid @sky_400@;
                border-radius: 12px;
            }
        """))
        icon_layout = QVBoxLayout(self.header_icon_frame)
        icon_layout.setContentsMargins(0, 0, 0, 0)
        icon_layout.setAlignment(Qt.AlignmentFlag.AlignCenter)
        self.header_icon_lbl = QLabel(icon_emoji)
        self.header_icon_lbl.setFont(QFont("Segoe UI Emoji", 17))
        self.header_icon_lbl.setAlignment(Qt.AlignmentFlag.AlignCenter)
        self.header_icon_lbl.setStyleSheet("background: transparent; border: none;")
        icon_layout.addWidget(self.header_icon_lbl)
        header_layout.addWidget(self.header_icon_frame)

        # 标题与副标题
        title_box = QVBoxLayout()
        title_box.setSpacing(1)
        title_box.setAlignment(Qt.AlignmentFlag.AlignVCenter)

        title_row = QHBoxLayout()
        title_row.setSpacing(8)
        self.header_title_lbl = QLabel(title)
        self.header_title_lbl.setFont(QFont("Microsoft YaHei UI", 12, QFont.Weight.Bold))
        self.header_title_lbl.setStyleSheet(qss("color: @slate_50@; background: transparent; border: none;"))
        title_row.addWidget(self.header_title_lbl)

        if version_tag:
            self.header_ver_pill = QLabel(version_tag)
            self.header_ver_pill.setFont(QFont("Consolas", 8, QFont.Weight.Bold))
            self.header_ver_pill.setStyleSheet(qss("""
                background: @sky_500_15@;
                color: @sky_400@;
                border: 1px solid @sky_500@;
                border-radius: 4px;
                padding: 1px 6px;
            """))
            title_row.addWidget(self.header_ver_pill)
        title_row.addStretch()
        title_box.addLayout(title_row)

        if subtitle:
            self.header_sub_lbl = QLabel(subtitle)
            self.header_sub_lbl.setFont(QFont("Microsoft YaHei UI", 9))
            self.header_sub_lbl.setStyleSheet(qss("color: @slate_400@; background: transparent; border: none;"))
            title_box.addWidget(self.header_sub_lbl)
        header_layout.addLayout(title_box, stretch=1)

        # 脉冲绿色链路在线状态
        status_box = QHBoxLayout()
        status_box.setSpacing(5)
        dot_lbl = QLabel("●")
        dot_lbl.setFont(QFont("Microsoft YaHei UI", 8))
        dot_lbl.setStyleSheet(qss("color: @emerald_500@; background: transparent; border: none;"))
        status_box.addWidget(dot_lbl)
        online_lbl = QLabel("量子链路")
        online_lbl.setFont(QFont("Microsoft YaHei UI", 9))
        online_lbl.setStyleSheet(qss("color: @slate_500@; background: transparent; border: none;"))
        status_box.addWidget(online_lbl)
        header_layout.addLayout(status_box)

        # 右上角圆形关闭按钮
        self.btn_close = QPushButton("✕")
        self.btn_close.setFixedSize(28, 28)
        self.btn_close.setCursor(Qt.CursorShape.PointingHandCursor)
        self.btn_close.setToolTip("关闭窗口 (Esc)")
        self.btn_close.setStyleSheet(qss("""
            QPushButton {
                background: @slate_800_80@;
                color: @slate_400@;
                border: 1px solid @slate_700@;
                border-radius: 14px;
                font-size: 13px;
                font-weight: bold;
                padding: 0px;
            }
            QPushButton:hover {
                background: @red_500@;
                color: @white@;
                border: 1px solid @red_400@;
            }
            QPushButton:pressed {
                background: @red_600@;
                color: @white@;
            }
        """))
        self.btn_close.clicked.connect(self.reject)
        header_layout.addWidget(self.btn_close)

        self.card_layout.addWidget(self.header_bar)

        # 标题栏下方细分隔线
        sep = QFrame()
        sep.setFixedHeight(1)
        sep.setStyleSheet(qss("background-color: @slate_800@; border: none;"))
        self.card_layout.addWidget(sep)

        # 内容容器区域 (子类向 content_layout 中添加具体控件)
        self.content_widget = QWidget()
        self.content_widget.setStyleSheet("background: transparent;")
        self.content_layout = QVBoxLayout(self.content_widget)
        self.content_layout.setContentsMargins(0, 4, 0, 0)
        self.content_layout.setSpacing(10)
        self.card_layout.addWidget(self.content_widget)

        outer_layout.addWidget(self.main_card)

    def mousePressEvent(self, event):
        if event.button() == Qt.MouseButton.LeftButton:
            if event.position().y() <= 65:
                self.is_dragging = True
                self.drag_start = event.globalPosition().toPoint() - self.frameGeometry().topLeft()
        super().mousePressEvent(event)

    def mouseMoveEvent(self, event):
        if self.is_dragging and event.buttons() & Qt.MouseButton.LeftButton:
            self.move(event.globalPosition().toPoint() - self.drag_start)
        super().mouseMoveEvent(event)

    def mouseReleaseEvent(self, event):
        if event.button() == Qt.MouseButton.LeftButton:
            self.is_dragging = False
        super().mouseReleaseEvent(event)

    def keyPressEvent(self, event):
        if event.key() == Qt.Key.Key_Escape:
            self.reject()
            event.accept()
        else:
            super().keyPressEvent(event)

    # ------------------------------------------------------------------
    #  关闭时的定时器收口
    # ------------------------------------------------------------------

    def done(self, result):
        """关闭的统一收口点：停掉本对话框持有的所有定时器。

        ⚠️ QDialog 的三条关闭路径（accept / reject / close）最终都会走到
        done()，所以停表只需要在这一处做一次。

        以前每个对话框得自己记得停表，而 FocusDialog 根本没停：
        它的 1 秒刷新定时器在关闭后还在跑，每秒重建一遍整个**已经隐藏**的 UI。
        而且这些对话框是以 ``FocusDialog(...).exec()`` 这种临时对象打开的，
        父对象是主窗口 —— 临时 Python 对象被回收后，C++ 对象还活着，
        于是每开一次专注面板就漏一个隐藏对话框 + 一个 1Hz 定时器。

        基类统一收口之后，子类只要把定时器挂在对话框下（``QTimer(self)``）
        就自动安全，不需要各自记得停。
        """
        for timer in self.findChildren(QTimer):
            timer.stop()
        super().done(result)

    def _schedule_close(self, msec):
        """延时自动关闭本对话框。

        ⚠️ 不用 ``QTimer.singleShot(ms, self.accept)``：
        singleShot 建的定时器**没有父对象**，对话框销毁后它照样会触发，
        回调到已删除的 C++ 对象上会抛 RuntimeError，
        而 PyQt6 里槽函数抛出的未捕获异常会直接 abort 掉整个进程。

        这里用挂在对话框下的成员 QTimer，关闭时会被 done() 统一停掉。
        """
        timer = QTimer(self)
        timer.setSingleShot(True)
        timer.timeout.connect(self.accept)
        timer.start(msec)
        return timer


class CyberGearCard(QFrame):
    """
    赛博装备卡片 (网格化矩阵架构)
    包含稀有度徽章、全息图标芯片、中英品质标签、装配状态与悬停霓虹流光
    """
    def __init__(self, code, name, desc, icon, rarity="SR", is_active=False, on_select=None):
        super().__init__()
        self.code = code
        self.on_select = on_select
        self.is_active = is_active
        self.setFixedHeight(68)
        self.setCursor(Qt.CursorShape.PointingHandCursor)

        rarity_colors = {
            "UR": (Palette.amber_500, Alpha.amber_500_15, Palette.amber_100, "UR·神话"),
            "SSR": (Palette.violet_500, Alpha.violet_500_15, Palette.violet_100, "SSR·幻彩"),
            "SR": (Palette.sky_500, Alpha.sky_500_15, Palette.sky_100, "SR·稀有"),
            "R": (Palette.emerald_500, Alpha.emerald_500_15, Palette.emerald_100, "R·特装"),
            "BASE": (Palette.slate_500, Alpha.slate_500_15, Palette.slate_100, "原生")
        }
        self.border_color, self.badge_bg, self.badge_text, self.rarity_label = rarity_colors.get(
            rarity, rarity_colors["SR"]
        )

        layout = QHBoxLayout(self)
        layout.setContentsMargins(10, 8, 10, 8)
        layout.setSpacing(10)

        # 1. 左侧：全息图标芯片 (42x42)
        self.icon_frame = QFrame()
        self.icon_frame.setFixedSize(42, 42)
        icon_layout = QVBoxLayout(self.icon_frame)
        icon_layout.setContentsMargins(0, 0, 0, 0)
        icon_layout.setAlignment(Qt.AlignmentFlag.AlignCenter)
        lbl_icon = QLabel(icon)
        lbl_icon.setFont(QFont("Segoe UI Emoji", 18))
        lbl_icon.setAlignment(Qt.AlignmentFlag.AlignCenter)
        lbl_icon.setStyleSheet("background: transparent; border: none;")
        icon_layout.addWidget(lbl_icon)
        layout.addWidget(self.icon_frame)

        # 2. 中间：标题 + 稀有度标签 + 描述
        mid_box = QVBoxLayout()
        mid_box.setSpacing(2)
        mid_box.setAlignment(Qt.AlignmentFlag.AlignVCenter)

        top_row = QHBoxLayout()
        top_row.setSpacing(6)
        lbl_name = QLabel(name)
        lbl_name.setFont(QFont("Microsoft YaHei UI", 10, QFont.Weight.Bold))
        lbl_name.setStyleSheet(qss("color: @slate_50@; background: transparent; border: none;"))
        top_row.addWidget(lbl_name)

        lbl_rarity = QLabel(self.rarity_label)
        lbl_rarity.setFont(QFont("Microsoft YaHei UI", 8, QFont.Weight.Bold))
        lbl_rarity.setStyleSheet(f"""
            background-color: {self.badge_bg};
            color: {self.border_color};
            border: 1px solid {self.border_color};
            border-radius: 4px;
            padding: 1px 5px;
        """)
        top_row.addWidget(lbl_rarity)
        top_row.addStretch()
        mid_box.addLayout(top_row)

        lbl_desc = QLabel(desc)
        lbl_desc.setFont(QFont("Microsoft YaHei UI", 8))
        lbl_desc.setStyleSheet(qss("color: @slate_300@; background: transparent; border: none;"))
        mid_box.addWidget(lbl_desc)
        layout.addLayout(mid_box, stretch=1)

        # 3. 右侧：状态指示胶囊
        self.lbl_status = QLabel("✔ 已装配" if is_active else "试穿")
        self.lbl_status.setFont(QFont("Microsoft YaHei UI", 9, QFont.Weight.Bold))
        self.lbl_status.setAlignment(Qt.AlignmentFlag.AlignCenter)
        self.lbl_status.setFixedWidth(64)
        layout.addWidget(self.lbl_status)

        self.update_style()

    def set_active(self, active):
        self.is_active = active
        self.lbl_status.setText("✔ 已装配" if active else "试穿")
        self.update_style()

    def update_style(self):
        if self.is_active:
            self.setStyleSheet(qss("""
                CyberGearCard {
                    background: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 @sky_500_25@, stop:1 @slate_900_85@);
                    border: 1.5px solid @sky_400@;
                    border-radius: 12px;
                }
            """))
            self.icon_frame.setStyleSheet(qss("""
                QFrame {
                    background: @sky_500_20@;
                    border: 1.5px solid @sky_400@;
                    border-radius: 10px;
                }
            """))
            self.lbl_status.setStyleSheet(qss("""
                background: @sky_600@;
                color: @white@;
                border-radius: 10px;
                padding: 4px 0px;
            """))
        else:
            self.setStyleSheet(qss("""
                CyberGearCard {
                    background: @slate_800_70@;
                    border: 1px solid @slate_700_80@;
                    border-radius: 12px;
                }
                CyberGearCard:hover {
                    background: @slate_700_85@;
                    border: 1.5px solid @sky_400@;
                }
            """))
            self.icon_frame.setStyleSheet(f"""
                QFrame {{
                    background: {Alpha.slate_900_60};
                    border: 1px solid {self.border_color};
                    border-radius: 10px;
                }}
            """)
            self.lbl_status.setStyleSheet(qss("""
                background: @slate_900_60@;
                color: @slate_400@;
                border: 1px solid @slate_600@;
                border-radius: 10px;
                padding: 4px 0px;
            """))

    def mousePressEvent(self, event):
        if event.button() == Qt.MouseButton.LeftButton and self.on_select:
            sound_manager.play("pop")
            self.on_select(self.code)
        super().mousePressEvent(event)


class CyberTabButton(QPushButton):
    """赛博科技导航选项卡按钮"""
    def __init__(self, text, icon_str="", is_selected=False, parent=None):
        super().__init__(parent)
        self.setText(f"{icon_str} {text}" if icon_str else text)
        self.is_selected = is_selected
        self.setCursor(Qt.CursorShape.PointingHandCursor)
        self.setFixedHeight(36)
        self.setFont(QFont("Microsoft YaHei UI", 10, QFont.Weight.Bold))
        self.update_style()

    def set_selected(self, selected):
        self.is_selected = selected
        self.update_style()

    def update_style(self):
        if self.is_selected:
            self.setStyleSheet(qss("""
                QPushButton {
                    background: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 @sky_600@, stop:1 @sky_500@);
                    color: @white@;
                    border: 1px solid @sky_400@;
                    border-radius: 8px;
                    padding: 0 12px;
                }
            """))
        else:
            self.setStyleSheet(qss("""
                QPushButton {
                    background: @slate_800_60@;
                    color: @slate_400@;
                    border: 1px solid @slate_700_60@;
                    border-radius: 8px;
                    padding: 0 12px;
                }
                QPushButton:hover {
                    background: @slate_700_80@;
                    color: @slate_100@;
                    border: 1px solid @sky_500@;
                }
            """))




# 向后兼容重导出：所有弹窗已拆分至 pet/dialogs/，外部仍可继续从 pet.menus 导入
from pet.dialogs.wardrobe_gacha import CyberGachaDialog, WardrobeDialog  # noqa: E402,F401
from pet.dialogs.care_dialogs import FeedingDialog, PlayDialog, ActionShowDialog  # noqa: E402,F401
from pet.dialogs.system_dialogs import FocusDialog, StatusDialog, SettingsDialog  # noqa: E402,F401
