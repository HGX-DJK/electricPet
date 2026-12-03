import os
import json
import time
import random
from pet.audio import sound_manager
from pet.console_safe import safe_print
from pet.diagnostics import log_exception

# ---- 扭卡奖池（唯一真源）----
#
# 界面上的「图鉴」面板也读这份表，避免奖池在模型和界面里各写一份、
# 改一处漏一处。字段：稀有度, 插槽类型, 物品代号, 物品名称, 图标, 权重
GACHA_POOL = [
    # 稀有度, 插槽类型, 物品代号, 物品名称, 图标, 权重
    ("UR", "habitat", "neon_matrix", "暗夜霓虹极客房", "🌃", 4),
    ("UR", "habitat", "retro_arcade", "复古像素游戏机房", "🕹️", 4),
    ("UR", "back", "wings", "反重力光子羽翼", "🪽", 5),
    ("UR", "head", "crown", "黄金华贵王冠", "👑", 5),
    ("SSR", "face", "hacker_viser", "赛博战术目镜", "🥽", 10),
    ("SSR", "head", "band_sport", "热血运动发带", "🥊", 10),
    ("SSR", "back", "cushion_zen", "禅意榻榻米软垫", "🍵", 10),
    ("SSR", "hand", "keyboard", "RGB机械键盘", "⌨️", 12),
    ("SSR", "hand", "gamepad", "8-bit 复古掌机", "🎮", 12),
    ("SSR", "habitat", "summer_beach", "夏日阳光海滩", "🏖️", 10),
    ("SSR", "habitat", "zen_tatami", "佛系禅意蒲团室", "🌸", 10),
    ("SR", "hand", "fish_wand", "全息光纤逗猫棒", "🪄", 18),
    ("SR", "hand", "coffee", "极客外带咖啡", "☕", 18),
    ("SR", "hand", "dumbbell", "能量健身哑铃", "🏋️", 18),
    ("SR", "face", "sunglasses", "酷炫战术黑超", "🕶️", 20),
    ("SR", "head", "hat_wizard", "魔法巫师尖帽", "🧙", 20),
    ("R", "neck", "bow", "优雅赤红蝴蝶结", "🎀", 25),
    ("R", "neck", "bell", "招财金小挂铃", "🔔", 25),
    ("R", "face", "blush_hearts", "心动爱心面贴", "💖", 25)
]

class PetModel:
    """
    电子宠物核心数据模型与状态仿真器
    支持成长进化阶段 (幼崽期 -> 成长期 -> 成熟期 -> 究极体)、
    多部位自由装扮与丰富皮肤毛色切换
    """

    # 重复抽到的退款（与 Flutter 端 pet_model.dart 的 gachaDuplicateRefund 同值）
    GACHA_DUPLICATE_REFUND = 15
    def __init__(self, app_dir=None):
        if app_dir is None:
            app_dir = os.path.join(os.environ.get("APPDATA", os.path.expanduser("~")), "ElectricPet")
        self.app_dir = app_dir
        os.makedirs(self.app_dir, exist_ok=True)
        self.save_file = os.path.join(self.app_dir, "save_data.json")

        # 基础属性
        self.name = "波可 (Poko)"
        self.skin_id = "cat_calico"  # 默认三花猫
        self.pet_type = "cat"        # 基础骨骼大类: "cat", "dog", "slime", "penguin"
        self.hunger = 85.0           # 饱食度 (0-100)
        self.mood = 90.0             # 心情值 (0-100)
        self.energy = 95.0           # 精力值 (0-100)
        self.cleanliness = 90.0      # 清洁度 (0-100)
        self.level = 1               # 陪伴等级 (1-99)
        self.exp = 0.0               # 经验值
        self.intimacy = 10           # 亲密度
        self.total_days = 1          # 陪伴天数
        # 「已领取每日陪伴津贴的最后一天」—— 每日奖励的**幂等凭据**。
        # ⚠️ 千万不能用 total_days 当凭据：load_from_disk 末尾会把 total_days
        # 覆盖成"按出生时间推算的当前天数"，于是「关掉程序、明天再打开」
        # 这条最常见的路径永远拿不到每日奖励。
        self.last_daily_claim_day = 1
        # 首次运行引导（只播一次）
        self.first_run = True
        self.birth_time = time.time()
        self.last_tick_time = time.time()

        # 成长与进化系统 (喂食累积成长值，体型逐渐变大并进化形态)
        self.growth = 0.0            # 成长值 (0 ~ 1000+)
        self.weight = 1.20           # 体重 (kg)
        self.total_fed_count = 0     # 累计投喂次数

        # 多部位个性化自由装扮 (5大插槽: 头、面、颈、背、手持道具)
        self.decorations = {
            "head": "none",   # none, crown, halo, hat_wizard, horns, hat_party, chef, band_sport
            "face": "none",   # none, hacker_viser, sunglasses, glasses, blush_hearts
            "neck": "none",   # none, bow, scarf, bell, tie
            "back": "none",   # none, wings, balloon, cushion_zen
            "hand": "none"    # none, keyboard, fish_wand, coffee, gamepad, dumbbell
        }

        # 赛博家园与小窝场景 (none, neon_matrix, retro_arcade, summer_beach, zen_tatami)
        self.habitat = "none"

        # 性格树与行为塑造积分 (tech: 极客黑客, sport: 元气运动, lazy: 佛系大懒)
        self.personality_stats = {"tech": 0, "sport": 0, "lazy": 0}

        # 赛博扭蛋与物品图鉴
        self.coins = 150
        # 上一次抽取实际抵扣的经验值 / 付不起时的原因（UI 用来给用户一个明确交代）
        self.last_draw_exp_cost = 0.0
        self.last_draw_error = ""
        self.unlocked_items = [
            "cat_calico", "crown", "glasses", "bow", "wings", "keyboard", "neon_matrix"
        ]

        # 状态标志
        self.is_sleeping = False
        self.is_studying = False
        self.study_duration = 25 * 60
        self.study_time_left = 25 * 60

        # 系统设置
        self.user_scale_offset = 1.0  # 用户自定义缩放调节 (0.8 ~ 1.3)
        self.always_on_top = True
        self.sound_enabled = True
        self.auto_roam = True
        self.health_reminders = True
        self.auto_start = False
        self.enable_gravity = False  # 桌面物理重力 (False: 自由悬停立在任意高度; True: 贴地下落)
        self.last_pos_x = None       # 上次桌面停靠 X 坐标
        self.last_pos_y = None       # 上次桌面停靠 Y 坐标

        # 回调通知
        self.on_state_change = None
        self.on_level_up = None
        self.on_evolve = None
        self.on_focus_finish = None
        self.on_personality_change = None
        self.on_daily_milestone = None
        self.on_quest_complete = None

        # 脏标记与自动落盘节流（避免异常退出丢数据）
        self._dirty = False
        self._auto_save_accum = 0.0

        # 每日元气小目标（每日重置）
        self.quest_day = 1
        self.daily_quests = self._default_daily_quests()

        # 成长手账 / 时光纪念（按 id 去重，最多保留 100 条）
        self.memories = []

        # 最近一次投喂反馈元数据（偏爱美食 / 饱腹提醒）
        self.last_feed_meta = {"is_favorite": False, "is_full": False, "intimacy_bonus": 0}

        # 番茄钟专注统计（近 14 天每日分钟数 + 累计次数/分钟）
        self.focus_history = {}
        self.total_focus_sessions = 0
        self.total_focus_minutes = 0

        # 桌面端可选 AI 对话配置（OpenAI / DeepSeek / MiniMax 兼容接口）
        self.ai_api_key = ""
        self.ai_base_url = "https://api.openai.com/v1/chat/completions"
        self.ai_model = "gpt-4o-mini"

        self.load_from_disk()

    @staticmethod
    def _default_daily_quests():
        return {
            "feed_1": {"title": "投喂 1 次美食", "progress": 0, "target": 1, "reward": 15, "claimed": False},
            "pet_5": {"title": "连摸触发 1 次贴贴", "progress": 0, "target": 1, "reward": 15, "claimed": False},
            "play_1": {"title": "互动玩耍或专注 1 次", "progress": 0, "target": 1, "reward": 20, "claimed": False},
        }

    def record_quest_progress(self, quest_id: str, delta: int = 1):
        """推进每日小目标进度；首次达成时通知外部（奖励由 claim_quest 领取）。"""
        q = self.daily_quests.get(quest_id)
        if not q or q.get("claimed"):
            return False
        was_done = q.get("progress", 0) >= q.get("target", 1)
        q["progress"] = min(q["target"], int(q.get("progress", 0)) + delta)
        self._dirty = True
        if not was_done and q["progress"] >= q["target"]:
            sound_manager.play("sparkle")
            if self.on_quest_complete:
                self.on_quest_complete(q["title"], int(q.get("reward", 10)))
            self._notify_change()
            return True
        return False

    def claim_quest(self, quest_id: str) -> int:
        """领取已达成的每日小目标金币奖励，返回实际到账金币数。"""
        q = self.daily_quests.get(quest_id)
        if not q or q.get("claimed") or q.get("progress", 0) < q.get("target", 1):
            return 0
        q["claimed"] = True
        reward = int(q.get("reward", 10))
        self.coins += reward
        sound_manager.play("sparkle")
        self.save_to_disk()
        self._notify_change()
        return reward

    def record_memory(self, mem_id: str, title: str, desc: str, emoji: str = "🐾"):
        """记录一条成长手账里程碑（按 mem_id 去重）。"""
        if any(m.get("id") == mem_id for m in self.memories):
            return False
        self.memories.insert(0, {
            "id": mem_id,
            "title": title,
            "desc": desc,
            "emoji": emoji,
            "time": time.time(),
        })
        if len(self.memories) > 100:
            self.memories = self.memories[:100]
        self._dirty = True
        return True

    def record_focus_session(self, minutes: int):
        """记录一次番茄钟专注完成（保留最近 14 天每日专注分钟数）。"""
        mins = max(1, int(minutes))
        today = time.strftime("%Y-%m-%d", time.localtime())
        self.focus_history[today] = int(self.focus_history.get(today, 0)) + mins
        if len(self.focus_history) > 14:
            for old_key in sorted(self.focus_history.keys())[:-14]:
                self.focus_history.pop(old_key, None)
        self.total_focus_sessions += 1
        self.total_focus_minutes += mins
        self._dirty = True

    def recent_focus_days(self, days: int = 7) -> list:
        """返回最近 N 天的 (YYYY-MM-DD, minutes) 列表，按日期升序。"""
        now = time.time()
        out = []
        for offset in range(days - 1, -1, -1):
            d = time.strftime("%Y-%m-%d", time.localtime(now - offset * 86400))
            out.append((d, int(self.focus_history.get(d, 0))))
        return out

    @property
    def bond_info(self) -> dict:
        """亲密度 5 阶羁绊等级与专属特权。"""
        val = int(self.intimacy)
        tiers = [
            (700, 5, "永恒守护 🌟", "专注与玩耍经验 +20%，解锁最高守护称号", 700),
            (350, 4, "灵魂伴侣 💖", "投喂与玩耍额外 +3 亲密度", 700),
            (150, 3, "默契挚友 ✨", "每日陪伴津贴金币 +50%", 350),
            (50, 2, "贴心玩伴 💕", "摸头与玩耍额外 +1 赛博金币", 150),
            (0, 1, "初识伙伴 🤝", "基础陪伴成长，多多互动提升羁绊吧", 50),
        ]
        for threshold, tier, title, bonus, next_target in tiers:
            if val >= threshold:
                return {
                    "tier": tier,
                    "title": title,
                    "bonus": bonus,
                    "threshold": threshold,
                    "next_target": next_target,
                }
        return tiers[-1]

    @property
    def is_well_cared(self) -> bool:
        """四维均 >= 80 时激活「元气满分」状态光环。"""
        return (
            self.hunger >= 80.0
            and self.mood >= 80.0
            and self.energy >= 80.0
            and self.cleanliness >= 80.0
        )

    DAILY_FAVORITE_POOL = (
        ("milk", "幼宠温热奶粉", "🍼"),
        ("cake", "草莓鲜奶蛋糕", "🍰"),
        ("fish", "深海极品烤鱼", "🐟"),
        ("steak", "极品多汁厚牛排", "🥩"),
        ("cyber_chip", "赛博能量芯片", "⚡"),
        ("hacker_coffee", "极客黑客冷萃", "☕"),
        ("boba", "珍珠温奶茶", "🧋"),
    )

    @property
    def favorite_food(self) -> dict:
        """今日随机轮换的最爱美食（按 quest_day 确定性轮换）。"""
        idx = (max(1, int(self.quest_day)) - 1) % len(self.DAILY_FAVORITE_POOL)
        code, name, icon = self.DAILY_FAVORITE_POOL[idx]
        return {"code": code, "name": name, "icon": icon}

    def use_nurturing_item(self, item_code: str) -> dict:
        """使用金币购买并使用养成道具（打通金币消费循环）。"""
        shop = {
            "growth_candy": {"name": "奇迹成长糖果", "cost": 30},
            "energy_drink": {"name": "元气活力饮", "cost": 15},
            "personality_potion": {"name": "性格重塑药水", "cost": 50},
        }
        info = shop.get(item_code)
        if not info:
            return {"ok": False, "error": "未知道具"}
        if self.coins < info["cost"]:
            return {"ok": False, "error": f"赛博金币不足（需要 {info['cost']} 枚）"}

        self.coins -= info["cost"]
        if item_code == "growth_candy":
            old_stage = self.stage
            self.growth += 45.0
            self.weight = round(self.weight + 0.15, 2)
            self.mood = min(100.0, self.mood + 20.0)
            self.add_exp(15.0)
            sound_manager.play("sparkle")
            if self.stage != old_stage:
                sound_manager.play("level_up")
                self.record_memory(
                    f"evolve_{self.stage}",
                    f"奇迹蜕变：{self.stage_info['name']}",
                    self.stage_info["desc"],
                    "🌟",
                )
                if self.on_evolve:
                    self.on_evolve(self.stage, self.stage_info["name"])
            msg = "吃下奇迹成长糖果！成长 +45，心情 +20 ✨"
        elif item_code == "energy_drink":
            self.energy = min(100.0, self.energy + 45.0)
            self.mood = min(100.0, self.mood + 15.0)
            sound_manager.play("pop")
            msg = "喝下元气活力饮！精力 +45，心情 +15 ⚡"
        else:  # personality_potion
            self.personality_stats = {"tech": 0, "sport": 0, "lazy": 0}
            sound_manager.play("sparkle")
            msg = "性格重塑药水生效！性格积分已重置，可以重新培养啦 🧪"

        self._dirty = True
        self.save_to_disk()
        self._notify_change()
        return {"ok": True, "name": info["name"], "cost": info["cost"], "msg": msg}

    @property
    def stage(self):
        """当前成长进化阶段"""
        if self.growth < 100:
            return "BABY"      # 幼崽期
        elif self.growth < 300:
            return "CHILD"     # 成长期
        elif self.growth < 700:
            return "ADULT"     # 成熟期
        else:
            return "ULTIMATE"  # 究极觉醒体

    @property
    def stage_info(self):
        """阶段名称与信息"""
        stages = {
            "BABY": {
                "name": "幼崽期 🍼",
                "title": "软糯初生幼宠",
                "next_target": 100,
                "base_scale": 0.85,
                "desc": "小巧圆滚滚的幼崽，大脑袋小短腿，充满稚气与好奇！"
            },
            "CHILD": {
                "name": "成长期 🐾",
                "title": "活泼元气伙伴",
                "next_target": 300,
                "base_scale": 1.00,
                "desc": "身体逐渐抽条，步履敏捷欢快，喜欢在桌面四处溜达！"
            },
            "ADULT": {
                "name": "成熟期 👑",
                "title": "威风忠诚守护",
                "next_target": 700,
                "base_scale": 1.15,
                "desc": "毛发丰盈体态优雅，亲和度满分，最贴心的工作伴侣！"
            },
            "ULTIMATE": {
                "name": "究极星辉体 ✨",
                "title": "天界星辉神宠",
                "next_target": 1500,
                "base_scale": 1.28,
                "desc": "觉醒神圣星辉光环，通体流转星尘粒子，拥有最强守护力！"
            }
        }
        return stages[self.stage]

    @property
    def visual_scale(self):
        """综合体型缩放 = 阶段基础缩放 * 用户微调缩放"""
        stage_base = self.stage_info["base_scale"]
        # 在同一个阶段内部，随着成长值积累也会有微微的长大平滑过渡
        stage_prog = 0.0
        if self.stage == "BABY":
            stage_prog = (self.growth / 100.0) * 0.06
        elif self.stage == "CHILD":
            stage_prog = ((self.growth - 100.0) / 200.0) * 0.06
        elif self.stage == "ADULT":
            stage_prog = ((self.growth - 300.0) / 400.0) * 0.06
        else:
            stage_prog = min(0.06, (self.growth - 700.0) / 1000.0 * 0.06)

        return (stage_base + stage_prog) * self.user_scale_offset

    @property
    def personality(self) -> str:
        """主导性格判定: HACKER (极客黑客喵), ATHLETE (元气运动喵), LAZY (佛系大懒喵), BALANCED (纯萌平衡喵)"""
        tech = self.personality_stats.get("tech", 0)
        sport = self.personality_stats.get("sport", 0)
        lazy = self.personality_stats.get("lazy", 0)

        scores = [("HACKER", tech), ("ATHLETE", sport), ("LAZY", lazy)]
        scores.sort(key=lambda x: x[1], reverse=True)
        top_name, top_score = scores[0]
        second_name, second_score = scores[1]

        # 门槛设定：单项至少达到 15 点，且领先其他项至少 3 点
        if top_score >= 15 and (top_score - second_score >= 3):
            return top_name
        return "BALANCED"

    @property
    def personality_info(self) -> dict:
        """性格详细特征、加成档案与专属装备"""
        traits = {
            "HACKER": {
                "name": "极客黑客喵 ⚡",
                "badge": "⚡ 极客黑客喵",
                "title": "赛博算力核心 · 极客黑客喵",
                "desc": "常食能量芯片与冷萃咖啡，精通各种语言代码，警报 Bug 灵敏度 100%！",
                "bonus": "专注模式算力效率提升 +20%，周围伴随矩阵代码流",
                "color": "#0EA5E9",
                "exclusive_item": "hacker_viser",
                "exclusive_item_name": "战术全息目镜"
            },
            "ATHLETE": {
                "name": "元气运动喵 🏃",
                "badge": "🏃 元气运动喵",
                "title": "桌面闪电飞人 · 元气运动喵",
                "desc": "热爱追逐玩耍与敏捷翻滚，身手矫健活力四射，浑身充满热血能量！",
                "bonus": "漫步移动速度提升 +25%，互动兴奋度翻倍",
                "color": "#10B981",
                "exclusive_item": "band_sport",
                "exclusive_item_name": "热血运动发带"
            },
            "LAZY": {
                "name": "佛系大懒喵 🍵",
                "badge": "🍵 佛系大懒喵",
                "title": "躺平禅意宗师 · 佛系大懒喵",
                "desc": "随遇而安发呆大师，享受温暖日光与软垫小憩，万物皆空小鱼干独尊！",
                "bonus": "睡眠精力恢复加速 +30%，更持久的心情稳定度",
                "color": "#F59E0B",
                "exclusive_item": "cushion_zen",
                "exclusive_item_name": "禅意榻榻米软垫"
            },
            "BALANCED": {
                "name": "纯真软萌体 🐾",
                "badge": "🐾 纯真萌宠",
                "title": "元气初生伙伴 · 纯真萌体",
                "desc": "性格均衡可爱，对桌面上的一切新鲜事物保持着天真好奇与探索欲。",
                "bonus": "均衡成长，各项属性消耗平缓",
                "color": "#EC4899",
                "exclusive_item": "none",
                "exclusive_item_name": "无"
            }
        }
        return traits[self.personality]

    def add_personality_point(self, category: str, pts: int = 1):
        """累积性格积分并检测性格觉醒演进"""
        if category not in self.personality_stats:
            self.personality_stats[category] = 0
        old_personality = self.personality
        self.personality_stats[category] += pts
        self._dirty = True
        new_personality = self.personality
        if new_personality != old_personality and new_personality != "BALANCED":
            sound_manager.play("level_up")
            self.record_memory(
                f"personality_{new_personality}",
                f"性格觉醒：{self.personality_info['name']}",
                self.personality_info["desc"],
                "🎭",
            )
            if self.on_personality_change:
                self.on_personality_change(new_personality, self.personality_info["name"])
        self._notify_change()

    def set_habitat(self, habitat_id: str):
        """切换赛博小窝家园主题"""
        self.habitat = habitat_id
        self._dirty = True
        sound_manager.play("pop")
        self._notify_change()

    def draw_gacha(self, count=1):
        """
        赛博盲盒扭蛋抽奖
        单抽消耗 30 金币，十连抽消耗 270 金币
        返回: list of won items dict（余额不足时返回空列表）

        ⚠️ 支付规则（以前这里是两个实打实的坑）：

        1. **静默扣经验**：金币不够时以前直接 ``exp = max(0, exp - cost*2)``，
           不告诉用户任何事 —— 金币纹丝不动、经验却凭空少一大截，
           用户只知道自己「莫名其妙亏了」。
        2. **白嫖漏洞**：因为扣经验后不校验是否付得起，
           0 金币 + 30 EXP 就能抽走一整发十连（十连本该扣 540 EXP）。
           也就是说「付费不足也能拿到满额奖品」。

        现在：金币优先付，不足部分按 1 金币 = 2 EXP 用经验补齐；
        **全额付不起就不抽**（返回空列表），UI 会明确告诉他差多少。
        """

        pool = GACHA_POOL

        cost = 30 if count == 1 else 270
        # 本次抽取实际抵扣的经验值（0 = 全额用金币支付）。
        # UI 靠它把「你被扣了多少 EXP」摆到明面上。
        self.last_draw_exp_cost = 0.0
        # 付不起时的原因（给 UI 提示用）
        self.last_draw_error = ""

        if self.coins >= cost:
            self.coins -= cost
        else:
            # 金币不足 → 经验值兜底（1 金币 = 2 EXP）
            exp_needed = (cost - self.coins) * 2
            if self.exp < exp_needed:
                # ⚠️ 以前这里是「exp 扣到 0 就算数，照样抽满 count 次」——
                # 0 金币 + 30 EXP 能白嫖一整发十连。现在付不起就不抽。
                self.last_draw_error = (
                    "金币不足：本次需要 %d 金币，你只有 %d 枚，"
                    "还差 %d 枚（或 %d EXP）"
                    % (cost, self.coins, cost - self.coins, exp_needed)
                )
                return []
            self.last_draw_exp_cost = exp_needed
            self.coins = 0
            self.exp = max(0.0, self.exp - exp_needed)

        results = []
        total_weight = sum(item[5] for item in pool)

        for i in range(count):
            # 十连抽第 10 发保底 SSR 以上
            if count >= 10 and i == count - 1:
                high_pool = [x for x in pool if x[0] in ("SSR", "UR")]
                high_weight = sum(x[5] for x in high_pool)
                r = random.uniform(0, high_weight)
                upto = 0
                chosen = high_pool[0]
                for item in high_pool:
                    if upto + item[5] >= r:
                        chosen = item
                        break
                    upto += item[5]
            else:
                r = random.uniform(0, total_weight)
                upto = 0
                chosen = pool[0]
                for item in pool:
                    if upto + item[5] >= r:
                        chosen = item
                        break
                    upto += item[5]

            rarity, slot, code, name, icon, _ = chosen
            is_new = code not in self.unlocked_items
            if is_new:
                self.unlocked_items.append(code)
            # 重复件的退钱不在模型里兑现，而是写进结果里由 UI 统一兑现
            # （与 Flutter 端 gacha_dialog.dart 同构）。模型层保持确定性，
            # 否则「抽一次金币减多少」会随机而变。

            results.append({
                "rarity": rarity,
                "slot": slot,
                "code": code,
                "name": name,
                "icon": icon,
                "is_new": is_new,
                "refund_coins": 0 if is_new else self.GACHA_DUPLICATE_REFUND,
            })

        sound_manager.play("sparkle")
        self.save_to_disk()
        self._notify_change()
        return results

    def credit_refund(self, amount):
        """兑现重复件退款：加币，并**立刻落盘**。

        ⚠ 为什么要单独一个方法：draw_gacha() 自己在返回前已经 save_to_disk() 过，
        而退款是在它**之后**由界面兑现的 —— 不补这一次落盘，
        App 被强杀就会变成「币扣了、退款没了」，玩家资产被静默吞掉。

        Flutter 端 PetModel.creditRefund() 是同一套语义。
        """
        if not amount:
            return self.coins
        self.coins += int(amount)
        self.save_to_disk()
        self._notify_change()
        return self.coins

    @property
    def max_exp(self):
        return 50 + (self.level - 1) * 35

    def add_exp(self, amount):
        self.exp += amount
        self.intimacy += int(amount * 0.8)
        leveled_up = False
        while self.exp >= self.max_exp and self.level < 99:
            self.exp -= self.max_exp
            self.level += 1
            leveled_up = True

        if self.level >= 99:
            self.exp = min(self.exp, self.max_exp)

        if leveled_up:
            sound_manager.play("level_up")
            if self.level in (5, 10, 20, 50, 99):
                self.record_memory(
                    f"level_{self.level}",
                    f"突破 Lv.{self.level} 里程碑",
                    f"和主人一起成长到了 {self.level} 级！",
                    "⭐",
                )
            if self.on_level_up:
                self.on_level_up(self.level)
        self._dirty = True
        self._notify_change()

    def feed(self, food_code):
        """投喂食物并获得营养与成长值"""
        old_stage = self.stage

        foods = {
            "milk": {
                "name": "幼宠温热奶粉", "hunger": 20, "mood": 15, "exp": 10,
                "growth": 12.0, "weight_add": 0.06, "desc": "温润细腻，促进幼宠骨骼发育", "sound": "chew",
                "personality": ("lazy", 2)
            },
            "cake": {
                "name": "草莓鲜奶蛋糕", "hunger": 25, "mood": 25, "exp": 15,
                "growth": 18.0, "weight_add": 0.08, "desc": "香甜松软，心情大悦", "sound": "chew"
            },
            "fish": {
                "name": "深海极品烤鱼", "hunger": 35, "mood": 20, "exp": 20,
                "growth": 26.0, "weight_add": 0.12, "desc": "富含深海鱼油，毛发油亮顺滑", "sound": "chew",
                "personality": ("sport", 2)
            },
            "steak": {
                "name": "极品多汁厚牛排", "hunger": 45, "mood": 25, "exp": 25,
                "growth": 35.0, "weight_add": 0.18, "desc": "肉香四溢，大块长肉肉！", "sound": "chew",
                "personality": ("sport", 3)
            },
            "cyber_chip": {
                "name": "⚡ 赛博能量芯片", "hunger": 25, "mood": 25, "exp": 25,
                "growth": 28.0, "weight_add": 0.04, "desc": "超导量子能量芯片，注入纯净极客算力！", "sound": "sparkle",
                "personality": ("tech", 4)
            },
            "hacker_coffee": {
                "name": "☕ 极客黑客冷萃", "hunger": 15, "mood": 30, "exp": 20,
                "growth": 15.0, "weight_add": 0.02, "desc": "零度冰滴冷萃，思维敏锐警报 Bug！", "sound": "chew",
                "personality": ("tech", 3)
            },
            "elixir": {
                "name": "神奇仙灵仙果", "hunger": 30, "mood": 35, "exp": 40,
                "growth": 55.0, "weight_add": 0.10, "desc": "蕴含天地灵气，快速激活进化潜能！", "sound": "sparkle"
            },
            "boba": {
                "name": "珍珠温奶茶", "hunger": 18, "mood": 22, "exp": 12,
                "growth": 14.0, "weight_add": 0.07, "desc": "Q弹软糯，快乐加倍", "sound": "chew",
                "personality": ("lazy", 2)
            }
        }

        resolved_code = food_code if food_code in foods else "milk"
        item = foods[resolved_code]
        was_full = (self.hunger >= 95.0 and resolved_code in ("milk", "fish", "steak"))
        is_fav = (food_code in foods and resolved_code == self.favorite_food["code"])
        mood_add = item["mood"] * (1.5 if is_fav else 1.0)

        self.hunger = min(100.0, self.hunger + item["hunger"])
        self.mood = min(100.0, self.mood + mood_add)
        self.growth += item["growth"]
        self.weight = round(self.weight + item["weight_add"], 2)
        self.total_fed_count += 1
        self.coins += 5  # 每次投喂奖励 5 枚赛博金币

        fav_intimacy = int(round(item["exp"] * 0.5)) if is_fav else 0
        bond_intimacy = 3 if self.bond_info["tier"] >= 4 else 0
        extra_intimacy = fav_intimacy + bond_intimacy
        if extra_intimacy > 0:
            self.intimacy += extra_intimacy
        self.last_feed_meta = {
            "is_favorite": is_fav,
            "is_full": was_full,
            "intimacy_bonus": extra_intimacy,
        }

        # 触发性格倾向积分积累
        pers = item.get("personality")
        if pers:
            self.add_personality_point(pers[0], pers[1])

        sound_manager.play(item["sound"])
        self.add_exp(item["exp"])
        if self.total_fed_count == 1:
            self.record_memory("first_feed", "第一顿美味大餐", f"尝到了人生第一份「{item['name']}」！", "🍼")
        self.record_quest_progress("feed_1", 1)

        # 检查是否触发进化！
        new_stage = self.stage
        if new_stage != old_stage:
            sound_manager.play("level_up")
            self.record_memory(
                f"evolve_{new_stage}",
                f"奇迹蜕变：{self.stage_info['name']}",
                self.stage_info["desc"],
                "🌟",
            )
            if self.on_evolve:
                self.on_evolve(new_stage, self.stage_info["name"])

        self._dirty = True
        self._notify_change()
        return item["name"], item["growth"]

    def set_skin(self, skin_id):
        """更换宠物皮肤"""
        self.skin_id = skin_id
        # 同步骨骼大类
        if skin_id.startswith("dog"):
            self.pet_type = "dog"
        elif skin_id.startswith("slime"):
            self.pet_type = "slime"
        elif skin_id.startswith("penguin"):
            self.pet_type = "penguin"
        else:
            self.pet_type = "cat"
        self._dirty = True
        self._notify_change()

    def set_decoration(self, slot, item_code):
        """装备或卸下特定部位的装饰配件"""
        if slot in self.decorations:
            self.decorations[slot] = item_code
            self._dirty = True
            sound_manager.play("pop")
            self._notify_change()

    # 摸头的固定收益（UI 用它组装数值反馈）
    PET_MOOD_GAIN = 8.0
    PET_EXP_GAIN = 5.0

    def pet_head(self):
        """摸头。返回本次的数值增量。

        ⚠为什么要返回值：推进进度条“只增长不可见”。
        之前摸头只有视觉 + 音效 + 台词，**数值增量从不显示**；
        用户挤了十次头也不知道自己拿到了多少经验。
        Flutter 端每一次交互都有「+X 饱腹 / +Y 经验」飘字，
        桌面端这一环是空白的 —— 现在补上。
        """
        mood_before = self.mood
        mood_gain = self.PET_MOOD_GAIN * (2.0 if self.personality == "ATHLETE" else 1.0)
        self.mood = min(100.0, self.mood + mood_gain)
        sound_manager.play("purr")
        self.add_exp(self.PET_EXP_GAIN)
        bonus_coins = 1 if self.bond_info["tier"] >= 2 else 0
        if bonus_coins:
            self.coins += bonus_coins
        self._dirty = True
        return {
            # 返回**实际**增量而不是标称值：心情已经 99 时只能加 1 点，
            # 台词里写「+8 心情」就是说假话。Flutter 端 petHead() 同理。
            "mood": round(self.mood - mood_before, 1),
            "exp": self.PET_EXP_GAIN,
            "intimacy": int(self.PET_EXP_GAIN * 0.8),
            "bonus_coins": bonus_coins,
        }

    def play_minigame(self, game_type="rps"):
        mood_gain = 25.0 * (2.0 if self.personality == "ATHLETE" else 1.0)
        self.mood = min(100.0, self.mood + mood_gain)
        self.energy = max(10.0, self.energy - 12.0)
        sound_manager.play("sparkle")
        exp_gain = 20
        if self.is_well_cared:
            exp_gain += 4
        if self.bond_info["tier"] >= 5:
            exp_gain += 4
        if self.bond_info["tier"] >= 2:
            self.coins += 1
        if self.bond_info["tier"] >= 4:
            self.intimacy += 3
        self.add_exp(exp_gain)
        self.record_quest_progress("play_1", 1)
        self._dirty = True

    def bath(self):
        self.cleanliness = 100.0
        self.mood = min(100.0, self.mood + 15.0)
        sound_manager.play("pop")
        self.add_exp(15)
        self._dirty = True

    def toggle_sleep(self):
        self.is_sleeping = not self.is_sleeping
        if self.is_sleeping:
            self.add_personality_point("lazy", 2)
            sound_manager.play("snore")
        else:
            sound_manager.play("meow")
        self._notify_change()
        return self.is_sleeping

    def wake_up(self):
        """唤醒宠物"""
        if self.is_sleeping:
            self.is_sleeping = False
            sound_manager.play("meow")
            self._notify_change()

    def stop_focus_timer(self):
        """停止专注计时器（cancel_focus_timer 别名）"""
        self.cancel_focus_timer()

    def start_focus_timer(self, minutes=25):
        self.is_studying = True
        self.study_duration = minutes * 60
        self.study_time_left = self.study_duration
        self.is_sleeping = False
        sound_manager.play("focus_chime")
        self._notify_change()

    def cancel_focus_timer(self):
        self.is_studying = False
        self._notify_change()

    def tick(self, delta_seconds):
        if delta_seconds <= 0:
            return

        # 每日跨天陪伴里程碑自动检测与签到奖励
        #
        # ⚠️ 幂等凭据必须是**独立的** last_daily_claim_day，不能用 total_days：
        # load_from_disk 末尾会把 total_days 直接覆盖成"按出生时间推算的当前天数"
        # （用户关掉程序、明天再打开，走的正是这条路径），于是
        # `current_days > self.total_days` 永远不成立 ——
        # 「关掉再开」这种最常见的用法，**永远拿不到每日陪伴津贴**，
        # 产品最核心的「明天再来」钩子就这么哑了。
        current_days = max(1, int((time.time() - self.birth_time) / 86400) + 1)
        if current_days > self.total_days:
            self.total_days = current_days
        if current_days > self.quest_day:
            self.quest_day = current_days
            self.daily_quests = self._default_daily_quests()
            self._dirty = True
        if current_days > self.last_daily_claim_day:
            self.last_daily_claim_day = current_days
            self.add_exp(30.0)
            daily_coins = int(round(20 * (1.5 if self.bond_info["tier"] >= 3 else 1.0)))
            self.coins += daily_coins
            sound_manager.play("level_up")
            if current_days in (7, 30, 100, 365):
                self.record_memory(
                    f"day_{current_days}",
                    f"陪伴满 {current_days} 天",
                    f"波可已经陪伴主人走过 {current_days} 个日夜啦！",
                    "🎂",
                )
            if self.on_daily_milestone:
                self.on_daily_milestone(current_days)
            self.save_to_disk()

        pers = self.personality
        if self.is_sleeping:
            sleep_rate = 0.12 * (1.30 if pers == "LAZY" else 1.0)
            self.energy = min(100.0, self.energy + delta_seconds * sleep_rate)
            self.hunger = max(0.0, self.hunger - delta_seconds * 0.005)
            self._sleep_seconds = getattr(self, "_sleep_seconds", 0.0) + delta_seconds
            if self._sleep_seconds >= 20.0:
                self._sleep_seconds = 0.0
                self.add_personality_point("lazy", 1)
        else:
            self.energy = max(0.0, self.energy - delta_seconds * 0.008)
            self.hunger = max(0.0, self.hunger - delta_seconds * 0.012)
            self.cleanliness = max(0.0, self.cleanliness - delta_seconds * 0.004)

        if self.hunger < 20 or self.cleanliness < 20:
            mood_decay = 0.015 * (0.65 if pers == "LAZY" else 1.0)
            self.mood = max(0.0, self.mood - delta_seconds * mood_decay)
        else:
            mood_rec = 0.005 if self.is_well_cared else 0.002
            self.mood = min(100.0, self.mood + delta_seconds * mood_rec)

        if self.is_studying:
            self.study_time_left -= delta_seconds
            if self.study_time_left <= 0:
                self.is_studying = False
                sound_manager.play("alarm")
                coin_mult = 1.20 if pers == "HACKER" else 1.0
                exp_mult = coin_mult + (0.20 if self.is_well_cared else 0.0) + (0.20 if self.bond_info["tier"] >= 5 else 0.0)
                self.add_exp(int(round(50 * exp_mult)))
                self.mood = min(100.0, self.mood + 30.0)
                self.add_personality_point("tech", 5)
                self.coins += int(round(10 * coin_mult))
                self.record_focus_session(max(1, int(round(self.study_duration / 60))))
                self.record_quest_progress("play_1", 1)
                self.save_to_disk()
                if self.on_focus_finish:
                    self.on_focus_finish()

        if self._dirty:
            self._auto_save_accum += delta_seconds
            if self._auto_save_accum >= 30.0:
                self.save_to_disk()

        self._notify_change()

    def _notify_change(self):
        if self.on_state_change:
            self.on_state_change()

    def check_system_autostart(self) -> bool:
        """从 Windows 注册表检测当前是否实际配置了开机自启"""
        try:
            import winreg
            key = winreg.OpenKey(
                winreg.HKEY_CURRENT_USER,
                r"Software\Microsoft\Windows\CurrentVersion\Run",
                0, winreg.KEY_READ
            )
            try:
                winreg.QueryValueEx(key, "DesktopElectricPet")
                winreg.CloseKey(key)
                return True
            except FileNotFoundError:
                winreg.CloseKey(key)
                return False
        except Exception:
            return getattr(self, "auto_start", False)

    def toggle_gravity(self):
        """切换自由悬停 / 物理重力模式"""
        self.enable_gravity = not self.enable_gravity
        self.save_to_disk()
        return self.enable_gravity

    def save_to_disk(self):
        data = {
            "name": self.name,
            "skin_id": self.skin_id,
            "pet_type": self.pet_type,
            "hunger": self.hunger,
            "mood": self.mood,
            "energy": self.energy,
            "cleanliness": self.cleanliness,
            "level": self.level,
            "exp": self.exp,
            "intimacy": self.intimacy,
            "total_days": self.total_days,
            "last_daily_claim_day": self.last_daily_claim_day,
            "first_run": self.first_run,
            "birth_time": self.birth_time,
            "last_tick_time": time.time(),
            "growth": self.growth,
            "weight": self.weight,
            "total_fed_count": self.total_fed_count,
            "decorations": self.decorations,
            "habitat": self.habitat,
            "personality_stats": self.personality_stats,
            "coins": self.coins,
            "unlocked_items": self.unlocked_items,
            "user_scale_offset": self.user_scale_offset,
            "always_on_top": self.always_on_top,
            "sound_enabled": self.sound_enabled,
            "auto_roam": self.auto_roam,
            "health_reminders": self.health_reminders,
            "auto_start": self.auto_start,
            "enable_gravity": self.enable_gravity,
            "last_pos_x": self.last_pos_x,
            "last_pos_y": self.last_pos_y,
            "quest_day": self.quest_day,
            "daily_quests": self.daily_quests,
            "memories": self.memories,
            "focus_history": self.focus_history,
            "total_focus_sessions": self.total_focus_sessions,
            "total_focus_minutes": self.total_focus_minutes,
            "ai_api_key": self.ai_api_key,
            "ai_base_url": self.ai_base_url,
            "ai_model": self.ai_model,
        }
        tmp_file = self.save_file + ".tmp"
        try:
            with open(tmp_file, "w", encoding="utf-8") as f:
                json.dump(data, f, ensure_ascii=False, indent=2)
            os.replace(tmp_file, self.save_file)
            self._dirty = False
            self._auto_save_accum = 0.0
        except Exception as e:
            # ⚠️ 打包版是 console=False，print 根本不输出 ——
            # 写盘失败对用户来说就是「改了没保存」，却没有任何提示。
            log_exception("PetModel.save_to_disk", e)
            if os.path.exists(tmp_file):
                try:
                    os.remove(tmp_file)
                except Exception:
                    pass

    @staticmethod
    def _to_num(value, default, lo=None, hi=None, field=""):
        """把存档字段安全地转成数字；**单个字段坏掉只影响它自己**。

        ⚠️ 为什么必须逐字段兜底：
        以前整个 load_from_disk 是一块 try，任何一个字段被写成 "85%" 这类脏值，
        float() 抛 ValueError → 整块中止 → except 里只 print 一句。
        结果是**整份存档被丢弃**、模型退回默认值；
        而打包版 DesktopPet.spec 是 console=False，这句 print 根本不输出 ——
        用户零感知地丢掉等级 / 金币 / 衣柜，
        随后任意一次 save_to_disk() 再用默认值把原文件盖掉，原始数据不可恢复。

        现在：坏字段单独跳过并留日志，其余字段照常生效。
        """
        try:
            num = float(value)
        except (TypeError, ValueError):
            safe_print(f"[PetModel] 存档字段 {field!r} 不是合法数字，已忽略: {value!r}")
            return default
        if lo is not None:
            num = max(lo, num)
        if hi is not None:
            num = min(hi, num)
        return num

    @classmethod
    def _to_int(cls, value, default, lo=None, hi=None, field=""):
        """整数字段的安全兜底（走 _to_num，"12.5" 这类也能吃下）。"""
        if value is None:
            return default
        return int(cls._to_num(value, default, lo=lo, hi=hi, field=field))

    def load_from_disk(self):
        if not os.path.exists(self.save_file):
            return
        try:
            with open(self.save_file, "r", encoding="utf-8") as f:
                data = json.load(f)
        except Exception as e:
            # JSON 本身都解不开 = 存档彻底损坏。
            # 这时绝不能「静默退回默认值」—— 退回默认值后随便一次保存
            # 就会把用户原本的存档盖掉。先把坏档备份成 .bak，再让用户知道。
            safe_print(f"[PetModel] 读取存档失败: {e}")
            self._backup_corrupted_save()
            return

        if not isinstance(data, dict):
            safe_print("[PetModel] 存档格式非法（顶层不是对象），已忽略")
            self._backup_corrupted_save()
            return

        # ---------- 以下全部逐字段兜底：坏字段只丢自己 ----------
        self.name = data.get("name", self.name)
        self.skin_id = data.get("skin_id", data.get("pet_type", "cat_calico"))
        self.set_skin(self.skin_id)
        self.hunger = self._to_num(data.get("hunger"), self.hunger, 0.0, 100.0, "hunger")
        self.mood = self._to_num(data.get("mood"), self.mood, 0.0, 100.0, "mood")
        self.energy = self._to_num(data.get("energy"), self.energy, 0.0, 100.0, "energy")
        self.cleanliness = self._to_num(data.get("cleanliness"), self.cleanliness, 0.0, 100.0, "cleanliness")
        self.level = self._to_int(data.get("level"), self.level, 1, 99, "level")
        self.exp = self._to_num(data.get("exp"), self.exp, 0.0, None, "exp")
        if self.level >= 99:
            self.exp = min(self.exp, self.max_exp)
        self.intimacy = self._to_int(data.get("intimacy"), self.intimacy, None, None, "intimacy")
        self.total_days = self._to_int(data.get("total_days"), self.total_days, 1, None, "total_days")
        # 老存档没有 last_daily_claim_day，就以存档里的 total_days 当基准
        # （意思是"之前已经领到这一天了"，不重复发奖）。
        self.last_daily_claim_day = self._to_int(
            data.get("last_daily_claim_day"), self.total_days, 0, None, "last_daily_claim_day"
        )
        self.first_run = bool(data.get("first_run", False))
        self.birth_time = self._to_num(data.get("birth_time"), self.birth_time, 0.0, None, "birth_time")
        self.growth = self._to_num(data.get("growth"), 0.0, 0.0, None, "growth")
        self.weight = self._to_num(data.get("weight"), 1.20, 0.1, None, "weight")
        self.total_fed_count = self._to_int(data.get("total_fed_count"), 0, 0, None, "total_fed_count")

        loaded_decs = data.get("decorations", {})
        if isinstance(loaded_decs, dict):
            for k in self.decorations:
                if k in loaded_decs:
                    self.decorations[k] = loaded_decs[k]
        # 兼容旧版本单饰品
        old_acc = data.get("current_accessory", "none")
        if old_acc != "none" and self.decorations["head"] == "none":
            if old_acc in ("glasses",):
                self.decorations["face"] = old_acc
            elif old_acc in ("bow", "scarf"):
                self.decorations["neck"] = old_acc
            else:
                self.decorations["head"] = old_acc

        self.habitat = data.get("habitat", "none")
        loaded_personality = data.get("personality_stats", None)
        if isinstance(loaded_personality, dict):
            self.personality_stats = loaded_personality
        self.coins = self._to_int(data.get("coins"), 150, 0, None, "coins")
        loaded_unlocked = data.get("unlocked_items", None)
        if loaded_unlocked and isinstance(loaded_unlocked, list):
            self.unlocked_items = loaded_unlocked

        self.user_scale_offset = self._to_num(
            data.get("user_scale_offset", data.get("scale", 1.0)), 1.0, 0.75, 1.35, "user_scale_offset"
        )
        self.always_on_top = bool(data.get("always_on_top", self.always_on_top))
        self.sound_enabled = bool(data.get("sound_enabled", self.sound_enabled))
        sound_manager.muted = not self.sound_enabled
        self.auto_roam = bool(data.get("auto_roam", self.auto_roam))
        self.health_reminders = bool(data.get("health_reminders", self.health_reminders))
        self.auto_start = self.check_system_autostart()
        self.enable_gravity = bool(data.get("enable_gravity", False))
        self.last_pos_x = data.get("last_pos_x", None)
        self.last_pos_y = data.get("last_pos_y", None)

        days_passed = max(1, int((time.time() - self.birth_time) / 86400) + 1)
        self.total_days = days_passed

        self.quest_day = self._to_int(data.get("quest_day"), self.total_days, 1, None, "quest_day")
        loaded_quests = data.get("daily_quests")
        if isinstance(loaded_quests, dict) and self.quest_day >= self.total_days:
            defaults = self._default_daily_quests()
            for qid, qdef in defaults.items():
                saved_q = loaded_quests.get(qid)
                if isinstance(saved_q, dict):
                    qdef["progress"] = self._to_int(saved_q.get("progress"), 0, 0, qdef["target"], f"daily_quests.{qid}.progress")
                    qdef["claimed"] = bool(saved_q.get("claimed", False))
            self.daily_quests = defaults
        else:
            self.quest_day = self.total_days
            self.daily_quests = self._default_daily_quests()

        loaded_memories = data.get("memories")
        if isinstance(loaded_memories, list):
            self.memories = [m for m in loaded_memories if isinstance(m, dict) and "id" in m][:100]

        loaded_focus = data.get("focus_history")
        if isinstance(loaded_focus, dict):
            self.focus_history = {
                str(k): self._to_int(v, 0, 0, 1440, f"focus_history.{k}")
                for k, v in list(loaded_focus.items())[-14:]
            }
        self.total_focus_sessions = self._to_int(data.get("total_focus_sessions"), 0, 0, None, "total_focus_sessions")
        self.total_focus_minutes = self._to_int(data.get("total_focus_minutes"), 0, 0, None, "total_focus_minutes")

        self.ai_api_key = str(data.get("ai_api_key") or "")
        self.ai_base_url = str(data.get("ai_base_url") or self.ai_base_url)
        self.ai_model = str(data.get("ai_model") or self.ai_model)

    def _backup_corrupted_save(self):
        """存档彻底损坏时留一份 .bak，别让默认值把原始数据盖掉。

        用户至少还能手动把 .bak 改回 save_data.json 找回大部分养成数据。
        """
        try:
            import shutil
            bak = self.save_file + ".bak"
            shutil.copy2(self.save_file, bak)
            safe_print(f"[PetModel] 存档已损坏，已备份到 {bak}")
        except Exception as e:
            safe_print(f"[PetModel] 存档备份失败: {e}")

    def export_portable_backup(self, as_code: bool = True) -> str:
        """导出跨端通用存档（POKO_PUBLIC_BACKUP v2 JSON 或 POKO1: Base64 存档码）。"""
        import base64
        payload = {
            "version": 2,
            "format": "POKO_PUBLIC_BACKUP",
            "savedAt": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
            "pet": {
                "name": self.name,
                "skin_id": self.skin_id,
                "skinId": self.skin_id,
                "pet_type": self.pet_type,
                "hunger": self.hunger,
                "mood": self.mood,
                "energy": self.energy,
                "cleanliness": self.cleanliness,
                "level": self.level,
                "exp": self.exp,
                "intimacy": self.intimacy,
                "total_days": self.total_days,
                "growth": self.growth,
                "weight": self.weight,
                "total_fed_count": self.total_fed_count,
                "decorations": self.decorations,
                "habitat": self.habitat,
                "personality_stats": self.personality_stats,
                "coins": self.coins,
                "unlocked_items": self.unlocked_items,
                "memories": self.memories,
                "focus_history": self.focus_history,
                "total_focus_sessions": self.total_focus_sessions,
                "total_focus_minutes": self.total_focus_minutes,
            },
        }
        raw_json = json.dumps(payload, ensure_ascii=False)
        if not as_code:
            return raw_json
        b64 = base64.urlsafe_b64encode(raw_json.encode("utf-8")).decode("ascii")
        return f"POKO1:{b64}"

    def import_portable_backup(self, raw_text: str) -> dict:
        """导入跨端存档码（POKO1:...）或 JSON 备份文本，安全校验后落盘。"""
        import base64
        txt = (raw_text or "").strip()
        if not txt:
            return {"ok": False, "error": "存档内容为空"}
        try:
            if txt.startswith("POKO1:"):
                b64_part = txt[6:].strip()
                txt = base64.urlsafe_b64decode(b64_part.encode("ascii")).decode("utf-8")
            parsed = json.loads(txt)
        except Exception as e:
            return {"ok": False, "error": f"存档解析失败: {e}"}

        if not isinstance(parsed, dict):
            return {"ok": False, "error": "存档格式无效"}

        pet_data = parsed.get("pet") if parsed.get("format") == "POKO_PUBLIC_BACKUP" else parsed
        if not isinstance(pet_data, dict):
            return {"ok": False, "error": "缺少 pet 存档字段"}

        self.name = str(pet_data.get("name") or self.name)
        skin = pet_data.get("skin_id") or pet_data.get("skinId")
        if isinstance(skin, str) and skin:
            self.set_skin(skin)
        self.hunger = self._to_num(pet_data.get("hunger"), self.hunger, 0.0, 100.0, "import.hunger")
        self.mood = self._to_num(pet_data.get("mood"), self.mood, 0.0, 100.0, "import.mood")
        self.energy = self._to_num(pet_data.get("energy"), self.energy, 0.0, 100.0, "import.energy")
        self.cleanliness = self._to_num(pet_data.get("cleanliness"), self.cleanliness, 0.0, 100.0, "import.cleanliness")
        self.level = self._to_int(pet_data.get("level"), self.level, 1, 99, "import.level")
        self.exp = self._to_num(pet_data.get("exp"), self.exp, 0.0, None, "import.exp")
        self.intimacy = self._to_int(pet_data.get("intimacy"), self.intimacy, 0, None, "import.intimacy")
        self.growth = self._to_num(pet_data.get("growth"), self.growth, 0.0, None, "import.growth")
        self.weight = self._to_num(pet_data.get("weight"), self.weight, 0.1, None, "import.weight")
        self.coins = self._to_int(pet_data.get("coins"), self.coins, 0, None, "import.coins")
        if isinstance(pet_data.get("decorations"), dict):
            for k in self.decorations:
                if k in pet_data["decorations"]:
                    self.decorations[k] = pet_data["decorations"][k]
        if isinstance(pet_data.get("unlocked_items"), list):
            self.unlocked_items = list(dict.fromkeys(list(self.unlocked_items) + pet_data["unlocked_items"]))
        if isinstance(pet_data.get("personality_stats"), dict):
            for k in ("tech", "sport", "lazy"):
                if k in pet_data["personality_stats"]:
                    self.personality_stats[k] = self._to_int(pet_data["personality_stats"][k], 0, 0, None, f"import.pers.{k}")
        self.save_to_disk()
        self._notify_change()
        return {"ok": True, "name": self.name, "level": self.level}
