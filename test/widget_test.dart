import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:catatan_utang_piutang/main.dart';
import 'package:catatan_utang_piutang/pages/debt_list_page.dart';
import 'package:catatan_utang_piutang/theme/app_theme.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
    'T01: Buka aplikasi menampilkan header Catatan Utang Piutang dan daftar awal tanpa crash',
    (WidgetTester tester) async {
      final controller = AppThemeController();
      await controller.loadThemeMode();

      await tester.pumpWidget(
        CatatanUtangPiutangApp(themeController: controller),
      );
      await tester.pumpAndSettle();

      expect(find.byType(FloatingAppHeader), findsOneWidget);
      expect(find.byType(DebtListPage), findsOneWidget);
      expect(find.text('Catatan Utang Piutang'), findsOneWidget);
      expect(find.byIcon(Icons.dark_mode_outlined), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(FloatingAppHeader),
          matching: find.byIcon(Icons.add),
        ),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(FloatingAppHeader),
          matching: find.byIcon(Icons.refresh),
        ),
        findsNothing,
      );
      expect(find.byType(FloatingActionButton), findsOneWidget);

      final theme = Theme.of(tester.element(find.byType(DebtListPage)));
      expect(theme.brightness, Brightness.light);
      expect(theme.scaffoldBackgroundColor, AppColors.light.background);
      expect(theme.colorScheme.primary, AppTheme.lightPrimary);
    },
  );

  testWidgets(
    'T23: Toggle light/dark tersimpan pada app_theme_mode dan bertahan saat dibuka ulang',
    (WidgetTester tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'debt_records': '[]',
      });

      final controller = AppThemeController();
      await controller.loadThemeMode();
      expect(controller.themeMode, ThemeMode.light);

      await tester.pumpWidget(
        CatatanUtangPiutangApp(themeController: controller),
      );
      await tester.pumpAndSettle();

      final lightOverlay = tester
          .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
            find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first,
          )
          .value;
      expect(lightOverlay.statusBarIconBrightness, Brightness.dark);

      await tester.tap(find.byKey(const Key('theme_toggle_button')));
      await tester.pumpAndSettle();

      expect(controller.themeMode, ThemeMode.dark);
      expect(find.byIcon(Icons.light_mode_outlined), findsOneWidget);

      final darkTheme = Theme.of(tester.element(find.byType(DebtListPage)));
      expect(darkTheme.brightness, Brightness.dark);
      expect(darkTheme.scaffoldBackgroundColor, AppColors.dark.background);
      expect(darkTheme.colorScheme.primary, AppTheme.darkPrimary);

      final darkOverlay = tester
          .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
            find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first,
          )
          .value;
      expect(darkOverlay.statusBarIconBrightness, Brightness.light);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(AppThemeController.themeModeKey), 'dark');
      expect(prefs.getString('debt_records'), '[]');

      // Simulasi aplikasi ditutup penuh lalu dibuka ulang.
      final reopenedController = AppThemeController();
      await reopenedController.loadThemeMode();
      expect(reopenedController.themeMode, ThemeMode.dark);

      await tester.pumpWidget(
        CatatanUtangPiutangApp(themeController: reopenedController),
      );
      await tester.pumpAndSettle();

      final reopenedTheme = Theme.of(tester.element(find.byType(DebtListPage)));
      expect(reopenedTheme.brightness, Brightness.dark);
      expect(reopenedTheme.scaffoldBackgroundColor, AppColors.dark.background);
      expect(find.byIcon(Icons.light_mode_outlined), findsOneWidget);

      // Toggle kembali ke mode terang dan pastikan tersimpan.
      await tester.tap(find.byKey(const Key('theme_toggle_button')));
      await tester.pumpAndSettle();

      expect(reopenedController.themeMode, ThemeMode.light);
      expect(prefs.getString(AppThemeController.themeModeKey), 'light');
      expect(prefs.getString('debt_records'), '[]');
    },
  );
}
