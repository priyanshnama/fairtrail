import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Where the chosen theme mode is kept on this device.
///
/// Reads are synchronous so the first frame already has the right theme; the
/// store is loaded in `main()` before `runApp`.
abstract class ThemeModeStore {
  ThemeMode read();
  Future<void> write(ThemeMode mode);
}

/// Device-local preference. `shared_preferences` is the smallest standard
/// key-value store for one non-sensitive per-device setting; it must work
/// before sign-in, so it is not kept in Supabase.
class SharedPreferencesThemeModeStore implements ThemeModeStore {
  SharedPreferencesThemeModeStore(this._prefs);

  static const _key = 'theme_mode';
  final SharedPreferences _prefs;

  @override
  ThemeMode read() => ThemeMode.values.firstWhere(
    (m) => m.name == _prefs.getString(_key),
    orElse: () => ThemeMode.system,
  );

  @override
  Future<void> write(ThemeMode mode) => _prefs.setString(_key, mode.name);
}

/// Keeps the choice for the life of the process only. Default for tests.
class MemoryThemeModeStore implements ThemeModeStore {
  MemoryThemeModeStore([this._mode = ThemeMode.system]);

  ThemeMode _mode;

  @override
  ThemeMode read() => _mode;

  @override
  Future<void> write(ThemeMode mode) async => _mode = mode;
}
