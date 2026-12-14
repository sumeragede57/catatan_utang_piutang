import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'pages/debt_list_page.dart';
import 'services/debt_storage_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final themeController = AppThemeController();
  await themeController.loadThemeMode();
  runApp(CatatanUtangPiutangApp(themeController: themeController));
}

class CatatanUtangPiutangApp extends StatelessWidget {
  const CatatanUtangPiutangApp({
    super.key,
    required this.themeController,
    this.storageService,
  });

  final AppThemeController themeController;
  final DebtStorageService? storageService;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: themeController,
      builder: (context, _) {
        return MaterialApp(
          title: 'Catatan Utang Piutang',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeController.themeMode,
          builder: (context, child) {
            final brightness = Theme.of(context).brightness;
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: AppTheme.systemOverlayStyle(brightness),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: DebtListPage(
            themeController: themeController,
            storageService: storageService,
          ),
        );
      },
    );
  }
}
