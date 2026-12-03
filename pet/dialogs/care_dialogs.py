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

class FeedingDialog(ModernBaseDialog):
    """美食投喂与成长进阶中心"""
    def __init__(self, model, pet_window, parent=None):
        super().__init__(
            title="投喂美食 · 培育成长",
            subtitle="丰富营养美食，加速萌宠发育与进阶蜕变",
            icon_emoji="🍼",
            parent=pet_window or parent,
            fixed_width=460,
            fixed_height=560
        )
        self.model = model
        self.pet_window = pet_window

        layout = self.content_layout
        layout.setSpacing(10)

        # 当前阶段与体重展示卡片 (使用精准 ID 作用域，彻底根治子标签样式污染)
        info_card = QFrame()
        info_card.setObjectName("FeedingInfoCard")
        info_card.setStyleSheet(qss("""
            QFrame#FeedingInfoCard {
                background: @slate_800_70@;
                border-radius: 16px;
                border: 1px solid @slate_700@;
            }
        """))
        info_layout = QVBoxLayout(info_card)
        info_layout.setContentsMargins(14, 12, 14, 12)
        info_layout.setSpacing(8)

        header_h = QHBoxLayout()
        stage_info = self.model.stage_info

        # 阶段与体重独立美化药丸
        self.stage_lbl = QLabel(f"🌟 当前阶梯: {stage_info['name']}")
        self.stage_lbl.setFont(QFont("Microsoft YaHei UI", 10, QFont.Weight.Bold))
        self.stage_lbl.setStyleSheet(qss("""
            background: @sky_500_15@;
            border: 1px solid @sky_500@;
            border-radius: 11px;
            padding: 3px 10px;
            color: @sky_400@;
        """))

        self.weight_lbl = QLabel(f"⚖️ 体重: {self.model.weight} kg")
        self.weight_lbl.setFont(QFont("Microsoft YaHei UI", 10, QFont.Weight.Bold))
        self.weight_lbl.setStyleSheet(qss("""
            background: @emerald_500_15@;
            border: 1px solid @emerald_500@;
            border-radius: 11px;
            padding: 3px 10px;
            color: @emerald_400@;
        """))

        header_h.addWidget(self.stage_lbl)
        header_h.addStretch()
        header_h.addWidget(self.weight_lbl)
        info_layout.addLayout(header_h)

        growth_h = QHBoxLayout()
        growth_title = QLabel("🌱 成长蜕变积累:")
        growth_title.setFont(QFont("Microsoft YaHei UI", 10, QFont.Weight.Bold))
        growth_title.setStyleSheet(qss("color: @slate_400@; background: transparent; border: none;"))
        growth_h.addWidget(growth_title)

        target = stage_info["next_target"]
        curr_growth = int(self.model.growth)
        is_max = self.model.stage == "ULTIMATE" or curr_growth >= target
        display_growth = f"{curr_growth} (已达满阶星辉体 ✨)" if is_max else f"{curr_growth} / {target}"

        self.growth_val_lbl = QLabel(display_growth)
        self.growth_val_lbl.setFont(QFont("Microsoft YaHei UI", 10, QFont.Weight.Bold))
        self.growth_val_lbl.setStyleSheet(qss("color: @sky_400@; background: transparent; border: none;"))
        growth_h.addWidget(self.growth_val_lbl, alignment=Qt.AlignmentFlag.AlignRight)
        info_layout.addLayout(growth_h)

        self.growth_bar = QProgressBar()
        self.growth_bar.setFixedHeight(12)
        self.growth_bar.setTextVisible(False)
        self.growth_bar.setMaximum(target)
        self.growth_bar.setValue(min(target, curr_growth))
        self.growth_bar.setStyleSheet(qss("""
            QProgressBar {
                border: 1px solid @slate_800@;
                background-color: @slate_900_80@;
                border-radius: 6px;
                height: 12px;
            }
            QProgressBar::chunk {
                border-radius: 6px;
                background: qlineargradient(x1:0, y1:0, x2:1, y2:0, stop:0 @cyan_500@, stop:1 @blue_500@);
            }
        """))
        info_layout.addWidget(self.growth_bar)

        desc_lbl = QLabel(stage_info["desc"])
        desc_lbl.setStyleSheet(qss("color: @slate_400@; font-size: 11px; background: transparent; border: none;"))
        desc_lbl.setWordWrap(True)
        info_layout.addWidget(desc_lbl)
        layout.addWidget(info_card)

        # 今日偏爱美食提示横幅
        fav = self.model.favorite_food
        self.fav_banner = QLabel(
            f"🌟 今日最爱美食：{fav['icon']} {fav['name']}（心情 +50% · 额外亲密度！）   |   🪙 金币: {self.model.coins}"
        )
        self.fav_banner.setFont(QFont("Microsoft YaHei UI", 9, QFont.Weight.Bold))
        self.fav_banner.setStyleSheet(qss(
            "color: @amber_400@; background: @slate_900_85@; border: 1px solid @amber_500@; border-radius: 8px; padding: 6px 10px;"
        ))
        self.fav_banner.setWordWrap(True)
        layout.addWidget(self.fav_banner)

        # 营养美食列表
        title = QLabel("选择给萌宠投喂的营养美食：")
        title.setFont(QFont("Microsoft YaHei UI", 11, QFont.Weight.Bold))
        title.setStyleSheet(qss("color: @slate_50@; margin-top: 4px; background: transparent; border: none;"))
        layout.addWidget(title)

        foods = [
            ("milk", "🍼", "幼宠温热奶粉", "成长 +12 · 饱食 +20 · 佛系大懒喵倾向 🍵"),
            ("cake", "🍰", "草莓鲜奶蛋糕", "成长 +18 · 饱食 +25 · 心情 +25 🍰"),
            ("cyber_chip", "⚡", "赛博能量芯片", "极客算力 +4 · 饱食 +25 · 极客黑客喵倾向 ⚡"),
            ("hacker_coffee", "☕", "极客黑客冷萃", "极客算力 +3 · 精力 +35 · 极客黑客喵倾向 💻"),
            ("fish", "🐟", "深海极品烤鱼", "成长 +26 · 饱食 +35 · 元气运动喵倾向 🏃"),
            ("steak", "🥩", "极品多汁厚牛排", "成长 +35 · 饱食 +45 · 元气运动喵倾向 🥩"),
            ("elixir", "🌟", "神奇仙灵仙果", "成长 +55 · 心情 +35 · 灵力爆发 ✨"),
            ("boba", "🧋", "珍珠温奶茶", "成长 +14 · 饱食 +18 · 佛系大懒喵倾向 🍵")
        ]

        scroll = QScrollArea()
        scroll.setWidgetResizable(True)
        scroll.setFrameShape(QFrame.Shape.NoFrame)
        scroll.setStyleSheet("border: none; background: transparent;")
        food_container = QWidget()
        food_layout = QVBoxLayout(food_container)
        food_layout.setContentsMargins(0, 0, 6, 0)
        food_layout.setSpacing(6)

        for code, emoji, name, desc in foods:
            display_name = f"{name} 🌟今日最爱" if code == fav["code"] else name
            btn = ActionCardButton(emoji, display_name, desc)
            btn.clicked.connect(lambda checked, c=code: self._feed_item(c))
            food_layout.addWidget(btn)

        # 金币特供养成道具
        shop_lbl = QLabel("🪙 金币养成特供商店：")
        shop_lbl.setFont(QFont("Microsoft YaHei UI", 10, QFont.Weight.Bold))
        shop_lbl.setStyleSheet(qss("color: @amber_400@; margin-top: 6px; background: transparent; border: none;"))
        food_layout.addWidget(shop_lbl)

        shop_items = [
            ("growth_candy", "🍬", "奇迹成长糖果 (30🪙)", "成长 +45 · 心情 +20 · 经验 +15"),
            ("energy_drink", "⚡", "元气活力饮 (15🪙)", "精力 +45 · 心情 +15"),
            ("personality_potion", "🧪", "性格重塑药水 (50🪙)", "重置性格积分，重新培养路线"),
        ]
        for scode, semoji, sname, sdesc in shop_items:
            sbtn = ActionCardButton(semoji, sname, sdesc)
            sbtn.clicked.connect(lambda checked, c=scode: self._buy_nurturing_item(c))
            food_layout.addWidget(sbtn)

        scroll.setWidget(food_container)
        layout.addWidget(scroll)

    def _refresh_growth_header(self):
        stage_info = self.model.stage_info
        self.stage_lbl.setText(f"🌟 当前阶梯: {stage_info['name']}")
        self.weight_lbl.setText(f"⚖️ 体重: {self.model.weight} kg")

        target = stage_info["next_target"]
        curr_growth = int(self.model.growth)
        is_max = self.model.stage == "ULTIMATE" or curr_growth >= target
        display_growth = f"{curr_growth} (已达满阶星辉体 ✨)" if is_max else f"{curr_growth} / {target}"

        self.growth_val_lbl.setText(display_growth)
        self.growth_bar.setMaximum(target)
        self.growth_bar.setValue(min(target, curr_growth))
        fav = self.model.favorite_food
        self.fav_banner.setText(
            f"🌟 今日最爱美食：{fav['icon']} {fav['name']}（心情 +50% · 额外亲密度！）   |   🪙 金币: {self.model.coins}"
        )

    def _feed_item(self, food_code):
        food_name, growth_add = self.model.feed(food_code)
        self.pet_window.renderer.trigger_eat(food_code)
        self.pet_window.check_resize_for_growth()
        self._refresh_growth_header()

        meta = getattr(self.model, "last_feed_meta", {})
        if meta.get("is_favorite"):
            self.pet_window.dialogue.say(
                f"🌟 哇！是波可今天最爱的【{food_name}】！幸福感爆棚，亲密度额外 +{meta.get('intimacy_bonus', 0)}！💕"
            )
        elif meta.get("is_full"):
            self.pet_window.dialogue.say(
                f"嗝~ 波可已经很饱啦，【{food_name}】吃得肚皮圆滚滚！下次可以试试点心或去运动一下~ (๑´ڡ`๑)"
            )
        else:
            self.pet_window.dialogue.say(f"啊呜！好香的【{food_name}】！成长值 +{int(growth_add)}，身体又长大啦~ (๑´ڡ`๑)")

    def _buy_nurturing_item(self, item_code):
        res = self.model.use_nurturing_item(item_code)
        if not res.get("ok"):
            self.pet_window.dialogue.say(f"🪙 {res.get('error', '金币不足')}，快去互动、专注或完成每日小目标赚金币吧~")
            return
        self.pet_window.check_resize_for_growth()
        self._refresh_growth_header()
        self.pet_window.dialogue.say(res.get("msg", "使用成功！✨"))

class PlayDialog(ModernBaseDialog):
    """趣味小游戏互动"""
    def __init__(self, model, pet_window, parent=None):
        super().__init__(
            title="趣味玩耍 · 互动游乐",
            subtitle="猜拳对决、掷骰子比大小与逗趣互动",
            icon_emoji="🎲",
            parent=pet_window or parent,
            fixed_width=440,
            fixed_height=490
        )
        self.model = model
        self.pet_window = pet_window

        layout = self.content_layout
        layout.setSpacing(10)

        title = QLabel("选择好玩的娱乐活动：")
        title.setFont(QFont("Microsoft YaHei UI", 11, QFont.Weight.Bold))
        title.setStyleSheet(qss("color: @slate_50@; background: transparent; border: none;"))
        layout.addWidget(title)

        # 猜拳游戏模块 (使用专用 ID 选择器，杜绝子标签边框污染)
        rps_group = QFrame()
        rps_group.setObjectName("RpsGroup")
        rps_group.setStyleSheet(qss("""
            QFrame#RpsGroup {
                background: @slate_800_70@;
                border-radius: 14px;
                border: 1px solid @slate_700@;
                padding: 10px;
            }
        """))
        rps_layout = QVBoxLayout(rps_group)
        rps_layout.setContentsMargins(10, 8, 10, 8)
        rps_layout.setSpacing(8)

        rps_lbl = QLabel("✂️ 猜拳大对决 (石头剪刀布)")
        rps_lbl.setFont(QFont("Microsoft YaHei UI", 11, QFont.Weight.Bold))
        rps_lbl.setStyleSheet(qss("color: @sky_400@; background: transparent; border: none;"))
        rps_layout.addWidget(rps_lbl)

        btn_box = QHBoxLayout()
        btn_box.setSpacing(8)
        for choice, emoji in [("rock", "✊ 石头"), ("scissors", "✌️ 剪刀"), ("paper", "🖐️ 布")]:
            btn = QPushButton(emoji)
            btn.setFixedHeight(36)
            btn.clicked.connect(lambda checked, c=choice: self._play_rps(c))
            btn_box.addWidget(btn)
        rps_layout.addLayout(btn_box)
        layout.addWidget(rps_group)

        # 掷骰子
        btn_dice = ActionCardButton("🎲", "掷骰子比大小", "看看谁的点数更高更有运气")
        btn_dice.clicked.connect(self._play_dice)
        layout.addWidget(btn_dice)

        # 逗宠棒
        btn_wand = ActionCardButton("🪄", "晃动逗宠棒", "欢快扑腾与追逐逗趣")
        btn_wand.clicked.connect(self._play_wand)
        layout.addWidget(btn_wand)

        # 桌面激光笔追逐
        btn_laser = ActionCardButton("🔴", "桌面激光笔追逐", "波可追着你的鼠标满屏幕飞扑（12秒）")
        btn_laser.clicked.connect(self._play_laser)
        layout.addWidget(btn_laser)

        # 动作才艺大赏入口
        btn_talents = ActionCardButton("🎭", "动作才艺大赏", "点播展示全部 14 项专属动作")
        btn_talents.clicked.connect(self._open_talents)
        layout.addWidget(btn_talents)

        # 实时对决结果徽章展示卡片
        self.result_lbl = QLabel("")
        self.result_lbl.setWordWrap(True)
        self.result_lbl.setAlignment(Qt.AlignmentFlag.AlignCenter)
        self.result_lbl.setStyleSheet(qss("color: @sky_400@; font-size: 12px; font-weight: bold; background: @sky_500_15@; border: 1.5px solid @sky_500@; border-radius: 10px; padding: 10px;"))
        self.result_lbl.hide()
        layout.addWidget(self.result_lbl)

    def _open_talents(self):
        sound_manager.play("click")
        self.accept()
        dialog = ActionShowDialog(self.model, self.pet_window)
        dialog.exec()

    def _play_rps(self, user_choice):
        choices = ["rock", "scissors", "paper"]
        names = {"rock": "石头 ✊", "scissors": "剪刀 ✌️", "paper": "布 🖐️"}
        pet_choice = random.choice(choices)

        if user_choice == pet_choice:
            msg = f"波可出了【{names[pet_choice]}】，主人也出了【{names[user_choice]}】！平局，太有默契啦~"
            sound_manager.play("pop")
        elif (user_choice == "rock" and pet_choice == "scissors") or \
             (user_choice == "scissors" and pet_choice == "paper") or \
             (user_choice == "paper" and pet_choice == "rock"):
            msg = f"波可出了【{names[pet_choice]}】，主人出了【{names[user_choice]}】！太厉害了，主人获胜！🎉"
            sound_manager.play("sparkle")
        else:
            msg = f"波可出了【{names[pet_choice]}】！嘿嘿，这局是波可赢啦~ 耶！✨"
            sound_manager.play("pop")

        self.result_lbl.setText(msg)
        self.result_lbl.show()
        self.model.play_minigame("rps")
        self.pet_window.dialogue.say(f"【猜拳】{msg}")
        self._schedule_close(1400)

    def _play_dice(self):
        user_num = random.randint(1, 6)
        pet_num = random.randint(1, 6)
        dice_emojis = ["⚀", "⚁", "⚂", "⚃", "⚄", "⚅"]
        msg = f"主人掷出 {dice_emojis[user_num-1]} ({user_num}点)，波可掷出 {dice_emojis[pet_num-1]} ({pet_num}点)！"
        if user_num > pet_num:
            msg += " 主人获胜！🎉"
            sound_manager.play("sparkle")
        elif pet_num > user_num:
            msg += " 波可点数更大，嘿嘿！✨"
            sound_manager.play("pop")
        else:
            msg += " 心有灵犀平局！🤝"
            sound_manager.play("pop")
        self.result_lbl.setText(msg)
        self.result_lbl.show()
        self.model.play_minigame("dice")
        self.pet_window.dialogue.say(msg)
        self._schedule_close(1400)

    def _play_wand(self):
        self.result_lbl.setText("🪄 飞身扑击！波可欢快抓住了逗宠棒！(ฅ'ω'ฅ)")
        self.result_lbl.show()
        sound_manager.play("meow")
        self.model.play_minigame("wand")
        self.pet_window.renderer.trigger_pet()
        self.pet_window.dialogue.say("哇！看波可的飞身扑击！捉到逗宠棒啦！(扑腾🐾)")
        self._schedule_close(1200)

    def _play_laser(self):
        sound_manager.play("click")
        self.accept()
        self.pet_window.start_laser_chase(12.0)

class ActionShowDialog(ModernBaseDialog):
    """
    萌宠动作才艺大赏交互面板
    支持 14 种高精度专属动作随时点播与趣味演练
    """
    def __init__(self, model, pet_window, parent=None):
        super().__init__(
            title="才艺秀场 · 动作大赏",
            subtitle="点击任意卡片，波可将立即在桌面表演绝活",
            icon_emoji="🎭",
            parent=pet_window or parent,
            fixed_width=460,
            fixed_height=560
        )
        self.model = model
        self.pet_window = pet_window

        layout = self.content_layout
        layout.setSpacing(8)

        scroll = QScrollArea()
        scroll.setWidgetResizable(True)
        scroll.setFrameShape(QFrame.Shape.NoFrame)
        scroll.setStyleSheet("background: transparent; border: none;")

        container = QWidget()
        box = QVBoxLayout(container)
        box.setContentsMargins(0, 0, 6, 0)
        box.setSpacing(8)

        actions = [
            ("CARDBOARD_BOX", "📦", "纸箱藏猫猫 (新绝活)", "快递空纸箱是猫咪快乐老家，钻进箱子探头暗中观察"),
            ("PEEK_EDGE", "👀", "贴边探头偷看 (新技能)", "敏捷滑到屏幕最近边缘，两只小肉垫扒住边框探头暗中偷看"),
            ("CATCH_MOUSE", "🐭", "敏捷扑抓小老鼠", "机械发条小老鼠欢快乱窜，波可敏捷飞扑擒拿"),
            ("PLAY_YARN", "🧶", "欢快拨玩毛线球", "粉嫩毛线球弹跳滚动，左右肉垫欢畅轻拍玩耍"),
            ("STRETCH_YAWN", "🐱", "伸个懒腰打哈欠", "拉伸舒展身子骨，张开萌萌大口打哈欠"),
            ("WASH_FACE", "🐾", "萌爪洗脸理毛", "举起粉嫩小肉垫，规律轻揉脸颊胡须"),
            ("CHASE_BUTTERFLY", "🦋", "欢快抓扑彩蝶", "荧光彩蝶绕身飞舞，波可轻快挥爪扑腾"),
            ("HEAD_BOB_MUSIC", "🎧", "佩戴耳机律动", "佩戴酷潮头戴耳机，随动感音乐节奏摇摆"),
            ("TILT_HEAD", "❓", "歪头好奇卖萌", "大眼睛扑闪扑闪，歪头好奇观察主人的工作"),
            ("HAPPY_SPIN", "🌀", "追尾狂欢大回旋", "兴奋地原地追逐自己的尾巴狂转圈圈，眼神锁定尾尖小爪飞扑"),
            ("DOZE_OFF", "🥱", "站立打瞌睡点头", "困意悄悄袭来，小脑袋一点一点犯迷糊"),
            ("DIZZY", "💫", "晕头转向小星星", "眼花缭乱，金色螺旋小星星在头顶旋转环绕"),
            ("LOOK_AROUND", "👀", "四处好奇张望", "东瞅瞅西看看，扑闪大眼睛警惕巡视桌面"),
            ("SIT_WAG_TAIL", "🐾", "乖巧蹲坐摇尾", "乖巧在脚边蹲坐，轻快欢畅摇晃蓬松小尾巴")
        ]

        for code, icon, name, desc_text in actions:
            btn = ActionCardButton(icon, name, desc_text)
            btn.clicked.connect(lambda checked, c=code: self._trigger_action(c))
            box.addWidget(btn)

        scroll.setWidget(container)
        layout.addWidget(scroll)

    def _trigger_action(self, action_code):
        sound_manager.play("click")
        self.accept()
        if action_code == "PEEK_EDGE":
            if hasattr(self.pet_window, "trigger_edge_peek"):
                self.pet_window.trigger_edge_peek()
            return
        self.pet_window.play_action(action_code)

