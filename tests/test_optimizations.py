# -*- coding: utf-8 -*-
"""针对性格加成、自动落盘、每日小目标、成长手账、场景识别与气泡布局缓存的回归测试。"""

import os
import tempfile
import unittest
from unittest.mock import patch

from pet.audio import sound_manager
from pet.model import PetModel
from pet.system_monitor import classify_window_context

try:
    from PyQt6.QtWidgets import QApplication
    from pet.window import PetWindow
    HAS_QT = True
except ImportError:  # pragma: no cover
    HAS_QT = False

_APP = None


def _ensure_app():
    global _APP
    app = QApplication.instance()
    if app is None:
        _APP = QApplication([])
        app = _APP
    return app


class _IsolatedBase(unittest.TestCase):
    def setUp(self):
        self._tmpdir = tempfile.TemporaryDirectory(prefix="poko_opt_")
        self._saved_appdata = os.environ.get("APPDATA")
        os.environ["APPDATA"] = self._tmpdir.name
        self._saved_muted = sound_manager.muted
        sound_manager.muted = True

    def tearDown(self):
        sound_manager.muted = self._saved_muted
        if self._saved_appdata is None:
            os.environ.pop("APPDATA", None)
        else:
            os.environ["APPDATA"] = self._saved_appdata
        self._tmpdir.cleanup()


class TestPersonalityBonuses(_IsolatedBase):
    def test_hacker_gets_20_percent_focus_bonus(self):
        m = PetModel()
        m.personality_stats = {"tech": 20, "sport": 0, "lazy": 0}
        self.assertEqual(m.personality, "HACKER")

        coins_before = m.coins
        m.start_focus_timer(25)
        m.tick(25 * 60 + 1)

        self.assertFalse(m.is_studying)
        # 专注奖励 10 * 1.2 = 12（每日任务 play_1 需通过 claim_quest 领取）
        self.assertEqual(m.coins, coins_before + 12)
        self.assertEqual(m.claim_quest("play_1"), 20)
        self.assertEqual(m.coins, coins_before + 12 + 20)

    def test_athlete_gets_double_mood_on_pet_and_play(self):
        m = PetModel()
        m.personality_stats = {"tech": 0, "sport": 20, "lazy": 0}
        self.assertEqual(m.personality, "ATHLETE")

        m.mood = 50.0
        gain = m.pet_head()
        self.assertAlmostEqual(gain["mood"], 16.0)
        self.assertAlmostEqual(m.mood, 66.0)

        m.mood = 20.0
        m.play_minigame("rps")
        self.assertAlmostEqual(m.mood, 70.0)

    def test_lazy_gets_30_percent_sleep_recovery_and_slower_mood_decay(self):
        m_lazy = PetModel()
        m_lazy.personality_stats = {"tech": 0, "sport": 0, "lazy": 20}
        self.assertEqual(m_lazy.personality, "LAZY")
        m_lazy.is_sleeping = True
        m_lazy.energy = 10.0
        m_lazy.tick(10.0)
        # 10.0 + 10 * 0.12 * 1.30 = 11.56
        self.assertAlmostEqual(m_lazy.energy, 11.56, places=4)

        m_lazy.is_sleeping = False
        m_lazy.hunger = 10.0
        m_lazy.mood = 50.0
        m_lazy.tick(10.0)
        # 50.0 - 10 * 0.015 * 0.65 = 49.9025
        self.assertAlmostEqual(m_lazy.mood, 49.9025, places=4)


class TestAutoSaveQuestsAndMemories(_IsolatedBase):
    def test_dirty_autosave_persists_feed_and_quests(self):
        m = PetModel()
        m.feed("milk")
        self.assertTrue(m._dirty)
        self.assertEqual(m.daily_quests["feed_1"]["progress"], 1)
        self.assertFalse(m.daily_quests["feed_1"]["claimed"])
        self.assertEqual(m.claim_quest("feed_1"), 15)
        self.assertTrue(m.daily_quests["feed_1"]["claimed"])
        self.assertTrue(any(mem["id"] == "first_feed" for mem in m.memories))

        # 模拟经过 30 秒触发自动保存
        m.bath()
        self.assertTrue(m._dirty)
        m.tick(30.0)
        self.assertFalse(m._dirty)

        # 重新从磁盘加载，验证数据完整保留
        m2 = PetModel()
        self.assertEqual(m2.total_fed_count, 1)
        self.assertTrue(m2.daily_quests["feed_1"]["claimed"])
        self.assertTrue(any(mem["id"] == "first_feed" for mem in m2.memories))

    def test_record_memory_deduplicates(self):
        m = PetModel()
        self.assertTrue(m.record_memory("custom_1", "初次见面", "hello", "🐾"))
        self.assertFalse(m.record_memory("custom_1", "初次见面", "hello", "🐾"))
        self.assertEqual(sum(1 for x in m.memories if x["id"] == "custom_1"), 1)


class TestWindowContextClassification(unittest.TestCase):
    def test_classify_window_context(self):
        self.assertEqual(classify_window_context("main.py - Visual Studio Code"), "coding")
        self.assertEqual(classify_window_context("bilibili - 热门视频"), "media")
        self.assertEqual(classify_window_context("设计文档.pdf - WPS"), "reading")
        self.assertEqual(classify_window_context("任务管理器"), "")
        self.assertEqual(classify_window_context(""), "")


@unittest.skipUnless(HAS_QT, "需要 PyQt6")
class TestBubbleSyncCaching(_IsolatedBase):
    def test_sync_position_skips_relayout_when_unchanged(self):
        _ensure_app()
        m = PetModel()
        w = PetWindow(m)
        try:
            w.show()
            bubble = w.dialogue.bubble
            bubble.show_message("测试缓存", duration=5.0)
            bubble.show()
            with patch.object(bubble, "adjustSize", wraps=bubble.adjustSize) as spy:
                bubble.sync_position(w, w.dock)
                first_calls = spy.call_count
                self.assertGreater(first_calls, 0)
                bubble.sync_position(w, w.dock)
                self.assertEqual(spy.call_count, first_calls, "位置与文本未变时不应重复 adjustSize")
        finally:
            w.close()


class TestNurturingUpgrades(_IsolatedBase):
    def test_bond_tiers_and_perks(self):
        m = PetModel()
        self.assertEqual(m.bond_info["tier"], 1)

        m.intimacy = 60
        self.assertEqual(m.bond_info["tier"], 2)
        coins_before = m.coins
        gain = m.pet_head()
        self.assertEqual(gain["bonus_coins"], 1)
        self.assertEqual(m.coins, coins_before + 1)

        m.intimacy = 750
        self.assertEqual(m.bond_info["tier"], 5)

    def test_well_cared_buff(self):
        m = PetModel()
        m.hunger = 85.0
        m.mood = 85.0
        m.energy = 85.0
        m.cleanliness = 85.0
        self.assertTrue(m.is_well_cared)

        m.hunger = 50.0
        self.assertFalse(m.is_well_cared)

    def test_favorite_food_and_fullness_meta(self):
        m = PetModel()
        fav_code = m.favorite_food["code"]
        m.mood = 50.0
        m.hunger = 96.0
        m.feed(fav_code)
        self.assertTrue(m.last_feed_meta["is_favorite"])
        self.assertGreater(m.last_feed_meta["intimacy_bonus"], 0)
        if fav_code in ("milk", "fish", "steak"):
            self.assertTrue(m.last_feed_meta["is_full"])

    def test_nurturing_shop_items(self):
        m = PetModel()
        m.coins = 10
        fail_res = m.use_nurturing_item("growth_candy")
        self.assertFalse(fail_res["ok"])

        m.coins = 100
        m.personality_stats = {"tech": 20, "sport": 0, "lazy": 0}
        candy_res = m.use_nurturing_item("growth_candy")
        self.assertTrue(candy_res["ok"])
        self.assertEqual(m.coins, 70)
        self.assertAlmostEqual(m.growth, 45.0)

        potion_res = m.use_nurturing_item("personality_potion")
        self.assertTrue(potion_res["ok"])
        self.assertEqual(m.coins, 20)
        self.assertEqual(m.personality_stats, {"tech": 0, "sport": 0, "lazy": 0})


@unittest.skipUnless(HAS_QT, "需要 PyQt6")
class TestLaserChase(_IsolatedBase):
    def test_start_laser_chase_sets_timer(self):
        _ensure_app()
        m = PetModel()
        w = PetWindow(m)
        try:
            w.show()
            w.start_laser_chase(10.0)
            self.assertGreater(w._laser_chase_until, 0.0)
        finally:
            w.close()


if __name__ == "__main__":
    unittest.main()
