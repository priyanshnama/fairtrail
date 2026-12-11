import 'package:shared_preferences/shared_preferences.dart';

/// Keys for the one-time intro, tips and guide banner. Device-level: they
/// survive sign-out and never leave the phone.
class SeenKeys {
  const SeenKeys._();

  static const intro = 'intro';
  static const tipBalance = 'tip.balance';
  static const tipAdd = 'tip.add';
  static const tipInvite = 'tip.invite';
  static const tipProfile = 'tip.profile';
  static const tipExpenseActions = 'tip.expense_actions';
  static const guideDismissedBanner = 'guide.dismissed_banner';
  static const joinedWelcome = 'joined_welcome';

  static const tips = {
    tipBalance,
    tipAdd,
    tipInvite,
    tipProfile,
    tipExpenseActions,
  };

  static const all = {intro, ...tips, guideDismissedBanner, joinedWelcome};
}

/// Remembers which one-time things the user has already seen.
abstract class SeenFlagsStore {
  bool isSeen(String key);
  Future<void> markSeen(String key);

  /// Forgets [keys], or every flag when null.
  Future<void> reset([Set<String>? keys]);
}

/// Stored in SharedPreferences under `seen.<key>`.
class SharedPrefsSeenFlagsStore implements SeenFlagsStore {
  SharedPrefsSeenFlagsStore(this._prefs);

  static const prefix = 'seen.';

  final SharedPreferences _prefs;

  @override
  bool isSeen(String key) => _prefs.getBool('$prefix$key') ?? false;

  @override
  Future<void> markSeen(String key) async {
    await _prefs.setBool('$prefix$key', true);
  }

  @override
  Future<void> reset([Set<String>? keys]) async {
    final stored = keys == null
        ? _prefs.getKeys().where((k) => k.startsWith(prefix)).toList()
        : [for (final k in keys) '$prefix$k'];
    for (final k in stored) {
      await _prefs.remove(k);
    }
  }
}

/// For tests and as the provider default.
class InMemorySeenFlagsStore implements SeenFlagsStore {
  InMemorySeenFlagsStore([Iterable<String> seen = const []])
    : _seen = {...seen};

  final Set<String> _seen;

  @override
  bool isSeen(String key) => _seen.contains(key);

  @override
  Future<void> markSeen(String key) async => _seen.add(key);

  @override
  Future<void> reset([Set<String>? keys]) async =>
      keys == null ? _seen.clear() : _seen.removeAll(keys);
}
