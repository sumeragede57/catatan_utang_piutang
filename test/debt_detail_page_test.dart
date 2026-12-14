import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:catatan_utang_piutang/main.dart';
import 'package:catatan_utang_piutang/models/debt_record.dart';
import 'package:catatan_utang_piutang/pages/debt_detail_page.dart';
import 'package:catatan_utang_piutang/pages/debt_form_page.dart';
import 'package:catatan_utang_piutang/pages/debt_list_page.dart';
import 'package:catatan_utang_piutang/services/debt_storage_service.dart';
import 'package:catatan_utang_piutang/theme/app_theme.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
    'T10: Tap card membuka detail benar, edit menyimpan perubahan dengan ID dan status lunas tetap serta refresh daftar',
    (WidgetTester tester) async {
      const original = DebtRecord(
        id: 'rec_fixed_001',
        friendName: 'Made',
        type: DebtRecord.typeSayaBerutang,
        amount: 100000,
        date: '2026-12-10',
        note: 'Patungan makan siang',
      );
      const paidRecord = DebtRecord(
        id: 'rec_paid_002',
        friendName: 'Putu',
        type: DebtRecord.typeTemanBerutang,
        amount: 50000,
        date: '2026-12-09',
        note: 'Beli pulpen',
        isPaid: true,
      );

      SharedPreferences.setMockInitialValues(<String, Object>{
        DebtStorageService.storageKey: jsonEncode(<Map<String, dynamic>>[
          original.toJson(),
          paidRecord.toJson(),
        ]),
      });

      final controller = AppThemeController();
      await controller.loadThemeMode();

      await tester.pumpWidget(
        CatatanUtangPiutangApp(themeController: controller),
      );
      await tester.pumpAndSettle();

      // Tap card pertama untuk membuka halaman detail.
      await tester.tap(find.byKey(const Key('record_card_rec_fixed_001')));
      await tester.pumpAndSettle();

      expect(find.byType(DebtDetailPage), findsOneWidget);
      expect(find.byKey(const Key('detail_action_row')), findsOneWidget);
      expect(find.text('Made'), findsOneWidget);
      expect(find.text('100.000'), findsOneWidget);
      expect(find.text('Patungan makan siang'), findsOneWidget);
      expect(find.text('Belum Lunas'), findsOneWidget);

      // Buka form edit dari detail.
      final editButton = find.byKey(const Key('detail_edit_button'));
      await tester.ensureVisible(editButton);
      await tester.tap(editButton);
      await tester.pumpAndSettle();

      expect(find.byType(DebtFormPage), findsOneWidget);
      expect(find.text('Ubah Catatan'), findsOneWidget);
      expect(find.text('Made'), findsOneWidget);
      expect(find.text('100000'), findsOneWidget);

      // Ubah data dan konfirmasi simpan.
      await tester.enterText(
        find.byKey(const Key('form_friend_name')),
        'Made Wijaya',
      );
      await tester.enterText(find.byKey(const Key('form_amount')), '175000');
      await tester.enterText(
        find.byKey(const Key('form_note')),
        'Patungan makan siang + kopi',
      );

      final submitButton = find.byKey(const Key('form_submit_button'));
      await tester.ensureVisible(submitButton);
      await tester.tap(submitButton);
      await tester.pumpAndSettle();

      expect(find.text('Simpan Perubahan?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('confirm_save_button')));
      await tester.pumpAndSettle();

      // Detail terbarui langsung dengan data baru.
      expect(find.byType(DebtDetailPage), findsOneWidget);
      expect(find.text('Perubahan catatan berhasil disimpan.'), findsOneWidget);
      expect(find.text('Made Wijaya'), findsOneWidget);
      expect(find.text('175.000'), findsOneWidget);
      expect(find.text('Patungan makan siang + kopi'), findsOneWidget);

      // Kembali ke daftar; daftar & ringkasan terbarui otomatis.
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();

      expect(find.byType(DebtListPage), findsOneWidget);
      expect(find.text('Made Wijaya'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('summary_debt_card')),
          matching: find.text('Rp175.000'),
        ),
        findsOneWidget,
      );

      // Pastikan ID dan status lunas tetap sama di penyimpanan.
      final stored = await DebtStorageService().loadRecords();
      final updated = stored.firstWhere((r) => r.id == 'rec_fixed_001');
      expect(updated.id, 'rec_fixed_001');
      expect(updated.friendName, 'Made Wijaya');
      expect(updated.amount, 175000);
      expect(updated.isPaid, isFalse);

      // Catatan lunas bersifat read-only: tombol Edit tersembunyi, tersedia Batalkan Pelunasan & Hapus.
      await tester.tap(find.byKey(const Key('record_card_rec_paid_002')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('detail_edit_button')), findsNothing);
      expect(
        find.byKey(const Key('detail_paid_readonly_banner')),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('detail_cancel_paid_button')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('detail_delete_button')), findsOneWidget);
    },
  );

  testWidgets(
    'Form edit mencegah pengeditan catatan lunas jika dibuka langsung pada level UI',
    (WidgetTester tester) async {
      const paidRecord = DebtRecord(
        id: 'rec_paid_direct',
        friendName: 'Putu',
        type: DebtRecord.typeTemanBerutang,
        amount: 50000,
        date: '2026-12-09',
        note: 'Beli pulpen',
        isPaid: true,
      );
      SharedPreferences.setMockInitialValues(<String, Object>{
        DebtStorageService.storageKey: jsonEncode(<Map<String, dynamic>>[
          paidRecord.toJson(),
        ]),
      });

      final controller = AppThemeController();
      await controller.loadThemeMode();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: DebtFormPage(
            themeController: controller,
            initialRecord: paidRecord,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(const Key('form_paid_readonly_banner')),
        findsOneWidget,
      );
      final submitButton = tester.widget<ElevatedButton>(
        find.byKey(const Key('form_submit_button')),
      );
      expect(submitButton.onPressed, isNull);
    },
  );

  testWidgets(
    'T11: Batal edit mempertahankan data lama di detail, daftar, dan penyimpanan',
    (WidgetTester tester) async {
      const original = DebtRecord(
        id: 'rec_keep_001',
        friendName: 'Komang',
        type: DebtRecord.typeTemanBerutang,
        amount: 200000,
        date: '2026-12-11',
        note: 'Talangan tiket bus',
      );
      SharedPreferences.setMockInitialValues(<String, Object>{
        DebtStorageService.storageKey: jsonEncode(<Map<String, dynamic>>[
          original.toJson(),
        ]),
      });

      final controller = AppThemeController();
      await controller.loadThemeMode();

      await tester.pumpWidget(
        CatatanUtangPiutangApp(themeController: controller),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('record_card_rec_keep_001')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('detail_edit_button')));
      await tester.tap(find.byKey(const Key('detail_edit_button')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('form_friend_name')),
        'Nama Baru Batal',
      );
      await tester.enterText(find.byKey(const Key('form_amount')), '999000');

      await tester.ensureVisible(find.byKey(const Key('form_submit_button')));
      await tester.tap(find.byKey(const Key('form_submit_button')));
      await tester.pumpAndSettle();

      // Batal pada dialog konfirmasi.
      expect(find.text('Simpan Perubahan?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('confirm_cancel_button')));
      await tester.pumpAndSettle();

      // Kembali dari form tanpa menyimpan.
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();

      // Detail masih menampilkan data lama.
      expect(find.byType(DebtDetailPage), findsOneWidget);
      expect(find.text('Komang'), findsOneWidget);
      expect(find.text('200.000'), findsOneWidget);

      // Kembali ke daftar; data lama tetap.
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      expect(find.text('Komang'), findsOneWidget);
      expect(find.text('Nama Baru Batal'), findsNothing);

      final stored = await DebtStorageService().loadRecords();
      expect(stored, equals(<DebtRecord>[original]));
    },
  );
}
