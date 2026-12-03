# -*- coding: utf-8 -*-
"""针对性格加成、自动落盘、每日小目标、成长手账、场景识别与气泡布局缓存的回归测试。"""

import os
import tempfile
import unittest
from unittest.mock import patch

from pet.ai_client import local_fallback_reply, parse_ai_reply, request_ai_chat
from pet.audio import sound_manager
from pet.custom_skins import (
    clear_custom_skin_cache,
    get_custom_skins_dir,
    list_custom_skins,
    load_custom_skin_pack,
    resolve_custom_skin_image,
)
from pet.model import PetModel
from pet.system_monitor import classify_window_context
from pet.tts import sanitize_tts_text, speak_async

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


class TestDeepOptimizations(_IsolatedBase):
    def test_ai_client_parse_and_fallback(self):
        text, act = parse_ai_reply("主人好呀！转个圈~ [ACTION:SPIN]")
        self.assertEqual(text, "主人好呀！转个圈~")
        self.assertEqual(act, "HAPPY_SPIN")

        reply, act2, is_fb = request_ai_chat("今天写代码好累", api_key="")
        self.assertTrue(is_fb)
        self.assertTrue(len(reply) > 0)
        self.assertIsNotNone(act2)

        fb_text, fb_act = local_fallback_reply("来听歌跳舞吧")
        self.assertEqual(fb_act, "HEAD_BOB_MUSIC")
        self.assertTrue(len(fb_text) > 0)

    def test_focus_history_and_persistence(self):
        m = PetModel()
        m.record_focus_session(25)
        m.record_focus_session(15)
        self.assertEqual(m.total_focus_sessions, 2)
        self.assertEqual(m.total_focus_minutes, 40)
        days = m.recent_focus_days(7)
        self.assertEqual(len(days), 7)
        self.assertEqual(days[-1][1], 40)

        m.save_to_disk()
        m2 = PetModel()
        self.assertEqual(m2.total_focus_sessions, 2)
        self.assertEqual(m2.total_focus_minutes, 40)

    def test_custom_skins_discovery_and_resolution(self):
        m = PetModel()
        skins_root = get_custom_skins_dir(m.app_dir)
        sample_dir = os.path.join(skins_root, "cyber_fox")
        os.makedirs(sample_dir, exist_ok=True)
        idle_path = os.path.join(sample_dir, "idle.png")
        with open(idle_path, "wb") as f:
            f.write(b"\x89PNG\r\n\x1a\n")
        with open(os.path.join(sample_dir, "manifest.json"), "w", encoding="utf-8") as f:
            f.write('{"name": "赛博小狐", "icon": "🦊"}')

        found = list_custom_skins(m.app_dir)
        self.assertEqual(len(found), 1)
        self.assertEqual(found[0]["id"], "custom:cyber_fox")
        self.assertEqual(found[0]["name"], "赛博小狐")
        self.assertEqual(resolve_custom_skin_image("custom:cyber_fox", "IDLE", m.app_dir), idle_path)
        self.assertIsNone(resolve_custom_skin_image("custom:../escape", "IDLE", m.app_dir))

    def test_custom_skin_v2_sequence_parts_and_anchors(self):
        clear_custom_skin_cache()
        m = PetModel()
        skins_root = get_custom_skins_dir(m.app_dir)

        # 1. 多帧序列测试
        seq_dir = os.path.join(skins_root, "seq_cat")
        os.makedirs(seq_dir, exist_ok=True)
        for fn in ("idle_0.png", "idle_1.png"):
            with open(os.path.join(seq_dir, fn), "wb") as f:
                f.write(b"\x89PNG\r\n\x1a\n")
        with open(os.path.join(seq_dir, "manifest.json"), "w", encoding="utf-8") as f:
            f.write('{"name": "序列猫", "fps": 10}')

        seq_pack = load_custom_skin_pack("custom:seq_cat", m.app_dir)
        self.assertIsNotNone(seq_pack)
        self.assertEqual(seq_pack["mode"], "sequence")
        f0 = resolve_custom_skin_image("custom:seq_cat", "IDLE", m.app_dir, anim_time=0.0)
        f1 = resolve_custom_skin_image("custom:seq_cat", "IDLE", m.app_dir, anim_time=0.1)
        self.assertTrue(f0.endswith("idle_0.png"))
        self.assertTrue(f1.endswith("idle_1.png"))

        # 2. 分层 Paper-Doll 部件 + 配饰锚点测试
        parts_dir = os.path.join(skins_root, "doll_cat")
        os.makedirs(os.path.join(parts_dir, "parts"), exist_ok=True)
        for fn in ("body.png", "head.png", "tail.png", "eyes_open.png"):
            with open(os.path.join(parts_dir, "parts", fn), "wb") as f:
                f.write(b"\x89PNG\r\n\x1a\n")
        with open(os.path.join(parts_dir, "manifest.json"), "w", encoding="utf-8") as f:
            f.write('{"name": "手绘人偶猫", "anchors": {"head": [4, -12], "neck": [0, 8]}}')

        doll_pack = load_custom_skin_pack("custom:doll_cat", m.app_dir)
        self.assertIsNotNone(doll_pack)
        self.assertEqual(doll_pack["mode"], "parts")
        self.assertEqual(doll_pack["anchors"]["head"], (4.0, -12.0))
        self.assertEqual(doll_pack["anchors"]["neck"], (0.0, 8.0))


@unittest.skipUnless(HAS_QT, "需要 PyQt6")
class TestWindowDeepFeatures(_IsolatedBase):
    def test_file_drop_classification_and_idle_power_save(self):
        _ensure_app()
        m = PetModel()
        w = PetWindow(m)
        try:
            self.assertIn("代码小鱼干", PetWindow.classify_dropped_file("C:/tmp/app.py"))
            self.assertIn("纪念照", PetWindow.classify_dropped_file("C:/tmp/pic.png"))
            self.assertIn("文档", PetWindow.classify_dropped_file("C:/tmp/readme.md"))

            w._last_user_activity_time = 0.0
            w.state = "IDLE"
            m.is_sleeping = False
            self.assertEqual(w._desired_frame_ms(), PetWindow.IDLE_POWER_SAVE_MS)
        finally:
            w.close()

    def test_split_dialogs_reexport_from_menus(self):
        from pet.menus import (
            ActionShowDialog, ChatDialog, CyberGachaDialog, FeedingDialog,
            FocusDialog, PlayDialog, SettingsDialog, StatusDialog, WardrobeDialog,
        )
        for cls in (
            ActionShowDialog, ChatDialog, CyberGachaDialog, FeedingDialog,
            FocusDialog, PlayDialog, SettingsDialog, StatusDialog, WardrobeDialog,
        ):
            self.assertTrue(callable(cls))

    def test_body_part_touch_zones_and_circadian_ai(self):
        self.assertEqual(PetWindow.classify_touch_zone(0.5, 0.25), "head")
        self.assertEqual(PetWindow.classify_touch_zone(0.5, 0.50), "cheek")
        self.assertEqual(PetWindow.classify_touch_zone(0.5, 0.70), "belly")
        self.assertEqual(PetWindow.classify_touch_zone(0.1, 0.60), "paw_tail")
        self.assertEqual(PetWindow.classify_touch_zone(0.5, 0.90), "paw_tail")

        late_act = PetWindow.choose_autonomous_action(
            hour=2, energy=80.0, hunger=80.0, cleanliness=80.0, is_well_cared=False
        )
        self.assertIn(late_act, ("DOZE_OFF", "STRETCH_YAWN", "SIT_WAG_TAIL"))

        dirty_act = PetWindow.choose_autonomous_action(
            hour=14, energy=80.0, hunger=80.0, cleanliness=15.0, is_well_cared=False
        )
        self.assertIn(dirty_act, ("WASH_FACE", "TILT_HEAD", "SIT_WAG_TAIL"))

    def test_floating_text_particles_and_redesigned_layouts(self):
        from pet.menus import QuickActionMenu, SettingsDialog, StatusDialog
        _ensure_app()
        m = PetModel()
        w = PetWindow(m)
        try:
            before_n = len(w.renderer.particles)
            w.renderer.spawn_text_particle("心情 +8 · 经验 +5", (56, 189, 248))
            self.assertEqual(len(w.renderer.particles), before_n + 1)
            self.assertEqual(w.renderer.particles[-1].particle_type, "text")

            sd = StatusDialog(m)
            self.assertEqual(sd.status_tabs.count(), 3)
            sd.close()

            cfg = SettingsDialog(m, w)
            cfg.close()

            qm = QuickActionMenu(m, w)
            qm.close()

            self.assertTrue(hasattr(w.dock, "btn_chat"))
        finally:
            w.close()


class TestCrossEndBackupAndTts(_IsolatedBase):
    def test_portable_backup_roundtrip_code_and_json(self):
        m1 = PetModel()
        m1.name = "赛博波可"
        m1.level = 12
        m1.coins = 888
        m1.growth = 350.0
        m1.set_skin("dog_shiba")

        code = m1.export_portable_backup(as_code=True)
        self.assertTrue(code.startswith("POKO1:"))

        m2 = PetModel()
        res = m2.import_portable_backup(code)
        self.assertTrue(res["ok"])
        self.assertEqual(m2.name, "赛博波可")
        self.assertEqual(m2.level, 12)
        self.assertEqual(m2.coins, 888)
        self.assertEqual(m2.skin_id, "dog_shiba")

        raw_json = m1.export_portable_backup(as_code=False)
        m3 = PetModel()
        res3 = m3.import_portable_backup(raw_json)
        self.assertTrue(res3["ok"])
        self.assertEqual(m3.coins, 888)

        bad = m3.import_portable_backup("not-valid-backup")
        self.assertFalse(bad["ok"])

    def test_tts_sanitization_and_disabled_noop(self):
        self.assertEqual(sanitize_tts_text('你好"$`世界\n'), "你好世界")
        self.assertFalse(speak_async("hello", enabled=False))


if __name__ == "__main__":
    unittest.main()
