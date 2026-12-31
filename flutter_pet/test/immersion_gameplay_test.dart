import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:flutter_pet/models/immersion_model.dart';
import 'package:flutter_pet/views/dialogs/daily_quest_sheet.dart';
import 'package:flutter_pet/views/dialogs/expedition_sheet.dart';
import 'package:flutter_pet/views/habitat/room_event_layer.dart';
import 'package:flutter_pet/views/habitat/room_layout.dart';
import 'package:flutter_pet/views/play/bubble_bath_overlay.dart';
import 'package:flutter_pet/views/play/feather_wand_overlay.dart';
import 'package:flutter_pet/views/play/fish_catch_overlay.dart';
import 'package:flutter_pet/views/widgets/wish_quest_hud.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('ImmersionModel 逻辑与持久化', () {
    test('每日任务按天生成 3 项，推进与领取闭环正确', () async {
      final model = ImmersionModel();
      await model.load();

      expect(model.dailyQuests.length, 3);
      expect(model.completedQuestCount, 0);
      expect(model.canClaimDailyChest, isFalse);

      // 完成全部 3 项
      for (final q in model.dailyQuests) {
        model.recordAction(q.actionKey, amount: q.target);
      }
      expect(model.completedQuestCount, 3);
      expect(model.canClaimDailyChest, isTrue);

      final qReward = model.claimQuest(model.dailyQuests.first.id);
      expect(qReward, isNotNull);
      expect(qReward!['coins'], greaterThan(0));
      expect(model.claimQuest(model.dailyQuests.first.id), isNull);

      final chest = model.claimDailyChest();
      expect(chest, isNotNull);
      expect(chest!['coins'], ImmersionModel.dailyChestCoins);
      expect(model.canClaimDailyChest, isFalse);
      expect(model.dailyChestClaimed, isTrue);

      await model.flush();
      final reloaded = ImmersionModel();
      await reloaded.load();
      expect(reloaded.dailyChestClaimed, isTrue);
      expect(reloaded.completedQuestCount, 3);
      model.dispose();
      reloaded.dispose();
    });

    test('波可小心愿达成后自动切换下一个且不重复', () async {
      final model = ImmersionModel();
      await model.load();

      final firstWish = model.activeWish;
      final out = model.recordAction(firstWish.actionKey, amount: firstWish.target);
      expect(out.completedWish, isNotNull);
      expect(out.completedWish!.id, firstWish.id);
      expect(model.activeWish.id, isNot(equals(firstWish.id)));
      model.dispose();
    });

    test('外出探险：出发、倒计时、抵达拆明信片与纪念品收藏', () async {
      final model = ImmersionModel();
      await model.load();

      const startMs = 1700000000000;
      final started = model.startExpedition(
        routeId: 'sunlit_bakery',
        snackId: 'dry_fish',
        charmId: 'lucky_bell',
        nowMs: startMs,
      );
      expect(started, isTrue);
      expect(model.isExpeditionActive, isTrue);
      // 尚未抵达不能完整领取
      expect(model.claimArrivedExpedition(nowMs: startMs + 10000), isNull);

      // 60 秒后抵达并领取明信片
      final card = model.claimArrivedExpedition(nowMs: startMs + 61000);
      expect(card, isNotNull);
      expect(card!.isNewSouvenir, isTrue);
      expect(model.isExpeditionActive, isFalse);
      expect(model.postcards.length, 1);
      expect(model.collectedSouvenirs.contains(card.souvenirId), isTrue);
      expect(model.unreadPostcards, 1);

      // 再次出发并提前召回
      model.startExpedition(
        routeId: 'sakura_alley',
        snackId: 'berry_puff',
        charmId: 'teru_doll',
        nowMs: startMs + 100000,
      );
      final early = model.claimArrivedExpedition(
        earlyRecall: true,
        markRead: true,
        nowMs: startMs + 105000,
      );
      expect(early, isNotNull);
      expect(early!.isNewSouvenir, isFalse);
      expect(model.postcards.length, 2);

      // 最佳接鱼干纪录
      expect(model.updateBestFishScore(12), isTrue);
      expect(model.updateBestFishScore(8), isFalse);
      await model.flush();

      final reloaded = ImmersionModel();
      await reloaded.load();
      expect(reloaded.postcards.length, 2);
      expect(reloaded.bestFishScore, 12);
      expect(reloaded.collectedSouvenirs.length, 1);
      model.dispose();
      reloaded.dispose();
    });
  });

  group('沉浸玩法 UI 组件在 360x780 无溢出可交互', () {
    void setPhoneViewport(WidgetTester tester) {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
    }

    testWidgets('WishQuestHud 正常渲染并响应三个入口点击', (tester) async {
      setPhoneViewport(tester);
      final model = ImmersionModel();
      var wishTapped = false;
      var questTapped = false;
      var expTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                WishQuestHud(
                  immersion: model,
                  isNight: false,
                  focusTimerVisible: false,
                  onWishTap: (_) => wishTapped = true,
                  onOpenQuests: () => questTapped = true,
                  onOpenExpedition: () => expTapped = true,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('wish_hud_pill')));
      await tester.tap(find.byKey(const ValueKey('daily_quest_hud_btn')));
      await tester.tap(find.byKey(const ValueKey('expedition_hud_btn')));
      expect(wishTapped, isTrue);
      expect(questTapped, isTrue);
      expect(expTapped, isTrue);
      model.dispose();
    });

    testWidgets('WishQuestHud 与专注计时同行渲染无溢出且不遮挡夜间拍立得', (tester) async {
      setPhoneViewport(tester);
      final model = ImmersionModel();
      var focusTapped = false;
      var wishTapped = false;
      var questTapped = false;
      var expTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                WishQuestHud(
                  immersion: model,
                  isNight: true,
                  focusTimerVisible: true,
                  focusClockText: '14:45',
                  onFocusTap: () => focusTapped = true,
                  onWishTap: (_) => wishTapped = true,
                  onOpenQuests: () => questTapped = true,
                  onOpenExpedition: () => expTapped = true,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      final hudBox = tester.renderObject<RenderBox>(find.byType(Row).first);
      final hudRect = hudBox.localToGlobal(Offset.zero) & hudBox.size;
      final nightLayout = RoomLayout.of(
        screen: const Size(360, 780),
        habitat: 'none',
        isNight: true,
        illustratedSkin: true,
      );
      expect(hudRect.bottom, lessThan(nightLayout.polaroid.dy));

      await tester.tap(find.byKey(const ValueKey('focus_timer_hud_pill')));
      await tester.tap(find.byKey(const ValueKey('wish_hud_pill')));
      await tester.tap(find.byKey(const ValueKey('daily_quest_hud_btn')));
      await tester.tap(find.byKey(const ValueKey('expedition_hud_btn')));
      expect(focusTapped, isTrue);
      expect(wishTapped, isTrue);
      expect(questTapped, isTrue);
      expect(expTapped, isTrue);
      model.dispose();
    });

    testWidgets('DailyQuestSheet 展示清单并支持领取奖励', (tester) async {
      setPhoneViewport(tester);
      final model = ImmersionModel();
      for (final q in model.dailyQuests) {
        model.recordAction(q.actionKey, amount: q.target);
      }
      var grantedCoins = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: DailyQuestSheet(
                immersion: model,
                isNight: false,
                onGrantReward: (coins, _, __) => grantedCoins += coins,
                onJumpToAction: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('claim_daily_chest_btn')));
      await tester.pump();
      expect(grantedCoins, ImmersionModel.dailyChestCoins);
      model.dispose();
    });

    testWidgets('ExpeditionSheet 三个页签均可流畅切换无溢出', (tester) async {
      setPhoneViewport(tester);
      final model = ImmersionModel();
      String? startedRoute;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: ExpeditionSheet(
                immersion: model,
                isNight: false,
                onPostcardClaimed: (_) {},
                onExpeditionStarted: (route) => startedRoute = route.id,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.textContaining('明信片('));
      await tester.pump();
      expect(find.textContaining('还没有收到明信片'), findsOneWidget);

      await tester.tap(find.textContaining('纪念('));
      await tester.pump();
      expect(find.text('未收集'), findsWidgets);

      await tester.tap(find.textContaining('出发'));
      await tester.pump();
      await tester.ensureVisible(find.byKey(const ValueKey('start_expedition_btn')));
      await tester.tap(find.byKey(const ValueKey('start_expedition_btn')));
      await tester.pump();
      expect(startedRoute, 'sunlit_bakery');
      model.dispose();
    });

    testWidgets('FeatherWandOverlay / BubbleBathOverlay / FishCatchOverlay / RoomEventLayer 可正常渲染', (tester) async {
      setPhoneViewport(tester);
      final layout = RoomLayout.of(
        screen: const Size(360, 780),
        habitat: 'none',
        isNight: false,
        illustratedSkin: true,
      );

      var wandClosed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FeatherWandOverlay(
              isNight: false,
              petPosition: const Offset(180, 480),
              screenSize: const Size(360, 780),
              onWandFeatherMove: (_, __) {},
              onPounce: (_, __) {},
              onClose: (_, __) => wandClosed = true,
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byKey(const ValueKey('feather_wand_close')));
      expect(wandClosed, isTrue);

      var bathFinished = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BubbleBathOverlay(
              isNight: false,
              petPosition: const Offset(180, 480),
              onScrubTick: () {},
              onComplete: ({required manualScrub}) => bathFinished = true,
              onCancel: () {},
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byKey(const ValueKey('bubble_bath_quick_finish')));
      expect(bathFinished, isTrue);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FishCatchOverlay(
              isNight: false,
              floorY: 500,
              initialPetX: 180,
              bestScore: 5,
              onMovePetX: (_, __) {},
              onCatchItem: (_, __, ___, ____) {},
              onRoundFinish: (_, __) {},
              onClose: () {},
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.textContaining('左右拖动波可接小鱼干'), findsOneWidget);

      RoomEncounterType? tappedType;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                RoomEventLayer(
                  roomLayout: layout,
                  isNight: false,
                  enabled: true,
                  debugForcedType: RoomEncounterType.cardboardBox,
                  onEncounterTap: (t, _) => tappedType = t,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byKey(const ValueKey('room_encounter_cardboardBox')));
      expect(tappedType, RoomEncounterType.cardboardBox);
    });
  });
}
