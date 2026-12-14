import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class DebtListPage extends StatelessWidget {
  const DebtListPage({super.key, required this.themeController});

  final AppThemeController themeController;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppTheme.colorsOf(context);

    return Scaffold(
      appBar: FloatingAppHeader(
        title: 'Catatan Utang Piutang',
        isDarkMode: themeController.isDarkMode,
        onToggleTheme: themeController.toggleThemeMode,
      ),
      body: SafeArea(
        top: false,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: colors.pill,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.receipt_long_outlined,
                    color: colors.textSecondary,
                    size: 28,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Belum ada catatan',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
