import 'package:fairtrail/features/guide/data/seen_flags_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'prefs store persists across instances, with the seen. prefix',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final a = SharedPrefsSeenFlagsStore(prefs);
      expect(a.isSeen(SeenKeys.intro), isFalse);
      await a.markSeen(SeenKeys.intro);
      expect(prefs.getBool('seen.intro'), isTrue);
      expect(SharedPrefsSeenFlagsStore(prefs).isSeen(SeenKeys.intro), isTrue);
    },
  );

  test(
    'reset clears only the requested keys, or all when none given',
    () async {
      SharedPreferences.setMockInitialValues({'other': true});
      final prefs = await SharedPreferences.getInstance();
      final s = SharedPrefsSeenFlagsStore(prefs);
      for (final k in SeenKeys.all) {
        await s.markSeen(k);
      }
      await s.reset(SeenKeys.tips);
      expect(s.isSeen(SeenKeys.intro), isTrue);
      expect(s.isSeen(SeenKeys.guideDismissedBanner), isTrue);
      for (final k in SeenKeys.tips) {
        expect(s.isSeen(k), isFalse);
      }
      await s.reset();
      expect(SeenKeys.all.any(s.isSeen), isFalse);
      expect(prefs.getBool('other'), isTrue);
    },
  );

  test('in-memory store behaves the same', () async {
    final s = InMemorySeenFlagsStore();
    await s.markSeen(SeenKeys.tipAdd);
    await s.markSeen(SeenKeys.intro);
    expect(s.isSeen(SeenKeys.tipAdd), isTrue);
    await s.reset({SeenKeys.tipAdd});
    expect(s.isSeen(SeenKeys.tipAdd), isFalse);
    expect(s.isSeen(SeenKeys.intro), isTrue);
    await s.reset();
    expect(s.isSeen(SeenKeys.intro), isFalse);
  });
}
