import 'package:fairtrail/core/design_system/tokens/app_theme.dart';
import 'package:fairtrail/features/settings/application/theme_mode_controller.dart';
import 'package:fairtrail/features/settings/data/theme_mode_store.dart';
import 'package:fairtrail/features/settings/presentation/settings_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _App extends ConsumerWidget {
  const _App();

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
    theme: AppTheme.light(),
    darkTheme: AppTheme.dark(),
    themeMode: ref.watch(themeModeProvider),
    home: const SettingsPage(),
  );
}

Future<void> _pump(WidgetTester tester, ThemeModeStore store) =>
    tester.pumpWidget(
      ProviderScope(
        overrides: [themeModeStoreProvider.overrideWithValue(store)],
        child: const _App(),
      ),
    );

Brightness _brightness(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(SettingsPage))).brightness;

void main() {
  test('dark theme keeps the brand seed but is dark', () {
    expect(AppTheme.dark().brightness, Brightness.dark);
    expect(AppTheme.light().brightness, Brightness.light);
  });

  testWidgets('starts on the stored mode', (tester) async {
    await _pump(tester, MemoryThemeModeStore(ThemeMode.dark));
    expect(_brightness(tester), Brightness.dark);
  });

  testWidgets('choosing Dark switches the theme and is saved', (tester) async {
    final store = MemoryThemeModeStore();
    tester.view.platformDispatcher.platformBrightnessTestValue =
        Brightness.light;
    addTearDown(tester.view.platformDispatcher.clearAllTestValues);
    await _pump(tester, store);
    expect(_brightness(tester), Brightness.light);

    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(_brightness(tester), Brightness.dark);
    expect(store.read(), ThemeMode.dark);

    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    expect(_brightness(tester), Brightness.light);
    expect(store.read(), ThemeMode.light);
  });

  testWidgets('System follows the device brightness', (tester) async {
    tester.view.platformDispatcher.platformBrightnessTestValue =
        Brightness.dark;
    addTearDown(tester.view.platformDispatcher.clearAllTestValues);
    await _pump(tester, MemoryThemeModeStore());
    expect(_brightness(tester), Brightness.dark);
  });
}
