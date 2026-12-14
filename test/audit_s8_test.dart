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

class _FailingWriteStorageService extends DebtStorageService {
  @override
  Future<void> saveRecords(List<DebtRecord> records) async {
    throw const DebtStorageException('Gagal menyimpan ke penyimpanan lokal.');
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets(
    'T19 & T22: Navigasi daftar/form/detail lengkap serta persistensi data, status lunas, dan total setelah buka ulang',
    (WidgetTester tester) async {
      final controller = AppThemeController();
      await controller.loadThemeMode();

      await tester.pumpWidget(
        CatatanUtangPiutangApp(themeController: controller),
      );
      await tester.pumpAndSettle();

      // Tambah utang Rp100.000 via FAB.
      await tester.tap(find.byKey(const Key('add_record_fab')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('form_friend_name')), 'Budi');
      await tester.enterText(find.byKey(const Key('form_amount')), '100000');
      await tester.enterText(
        find.byKey(const Key('form_note')),
        'Pinjam makan',
      );
      await tester.ensureVisible(find.byKey(const Key('form_submit_button')));
      await tester.tap(find.byKey(const Key('form_submit_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_save_button')));
      await tester.pumpAndSettle();

      // Tambah piutang Rp250.000 via FAB.
      await tester.tap(find.byKey(const Key('add_record_fab')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('form_friend_name')), 'Sari');
      await tester.tap(find.byKey(const Key('radio_teman_berutang')));
      await tester.enterText(find.byKey(const Key('form_amount')), '250000');
      await tester.enterText(find.byKey(const Key('form_note')), 'Beli buku');
      await tester.ensureVisible(find.byKey(const Key('form_submit_button')));
      await tester.tap(find.byKey(const Key('form_submit_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_save_button')));
      await tester.pumpAndSettle();

      // Tunggu snackbar selesai lalu buka detail Budi dan lunasi.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Budi'));
      await tester.pumpAndSettle();
      expect(find.byType(DebtDetailPage), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const Key('detail_mark_paid_button')),
      );
      await tester.tap(find.byKey(const Key('detail_mark_paid_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_mark_paid_button')));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      expect(find.byType(DebtListPage), findsOneWidget);

      // Simulasi tutup penuh dan buka ulang aplikasi (T19).
      final reopenedController = AppThemeController();
      await reopenedController.loadThemeMode();
      await tester.pumpWidget(
        CatatanUtangPiutangApp(
          key: const ValueKey<String>('reopened_t19'),
          themeController: reopenedController,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Budi'), findsOneWidget);
      expect(find.text('Sari'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('summary_debt_card')),
          matching: find.text('Rp0'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('summary_receivable_card')),
          matching: find.text('Rp250.000'),
        ),
        findsOneWidget,
      );

      final persisted = await DebtStorageService().loadRecords();
      expect(persisted, hasLength(2));
      expect(
        persisted.firstWhere((r) => r.friendName == 'Budi').isPaid,
        isTrue,
      );
      expect(
        persisted.firstWhere((r) => r.friendName == 'Sari').isPaid,
        isFalse,
      );
    },
  );

  testWidgets(
    'T20: Layar kecil 320x568 dengan keyboard terbuka tetap scrollable tanpa overflow',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final controller = AppThemeController();
      await controller.loadThemeMode();

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 568),
            viewInsets: EdgeInsets.only(bottom: 260),
          ),
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: DebtFormPage(themeController: controller),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(SingleChildScrollView), findsOneWidget);

      // Scroll ke tombol simpan di bawah saat keyboard terbuka.
      final submitButton = find.byKey(const Key('form_submit_button'));
      await tester.ensureVisible(submitButton);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(submitButton, findsOneWidget);
    },
  );

  testWidgets(
    'T27: Form, detail, dan dialog pada tema light & dark terbaca, hanya 1 FAB di daftar, tanpa aksen biru',
    (WidgetTester tester) async {
      const sample = DebtRecord(
        id: 'rec_theme_1',
        friendName: 'Agus',
        type: DebtRecord.typeSayaBerutang,
        amount: 120000,
        date: '2026-12-14',
        note: 'Uji konsistensi tema',
      );
      SharedPreferences.setMockInitialValues(<String, Object>{
        DebtStorageService.storageKey: jsonEncode(<Map<String, dynamic>>[
          sample.toJson(),
        ]),
      });

      final controller = AppThemeController();
      await controller.loadThemeMode();

      await tester.pumpWidget(
        CatatanUtangPiutangApp(themeController: controller),
      );
      await tester.pumpAndSettle();

      for (final expectedBrightness in <Brightness>[
        Brightness.light,
        Brightness.dark,
      ]) {
        if (expectedBrightness == Brightness.dark) {
          await tester.tap(find.byKey(const Key('theme_toggle_button')));
          await tester.pumpAndSettle();
        }

        // Daftar: tepat 1 FAB, tema & warna sesuai aturan tanpa aksen biru.
        final listTheme = Theme.of(tester.element(find.byType(DebtListPage)));
        expect(listTheme.brightness, expectedBrightness);
        expect(listTheme.colorScheme.primary, isNot(Colors.blue));
        expect(find.byType(FloatingActionButton), findsOneWidget);

        // Buka form: 0 FAB, header seragam, kontras sesuai tema.
        await tester.tap(find.byKey(const Key('add_record_fab')));
        await tester.pumpAndSettle();
        final formTheme = Theme.of(tester.element(find.byType(DebtFormPage)));
        expect(formTheme.brightness, expectedBrightness);
        expect(find.byType(FloatingActionButton), findsNothing);
        expect(formTheme.datePickerTheme.backgroundColor, isNotNull);
        await tester.tap(find.byTooltip('Kembali'));
        await tester.pumpAndSettle();

        // Buka detail & dialog hapus: 0 FAB, dialog mengikuti tema.
        await tester.tap(find.byKey(const Key('record_card_rec_theme_1')));
        await tester.pumpAndSettle();
        final detailTheme = Theme.of(
          tester.element(find.byType(DebtDetailPage)),
        );
        expect(detailTheme.brightness, expectedBrightness);
        expect(find.byType(FloatingActionButton), findsNothing);

        await tester.ensureVisible(
          find.byKey(const Key('detail_delete_button')),
        );
        await tester.tap(find.byKey(const Key('detail_delete_button')));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsOneWidget);
        await tester.tap(find.byKey(const Key('confirm_cancel_delete_button')));
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Kembali'));
        await tester.pumpAndSettle();
      }
    },
  );

  testWidgets(
    'T28: Simpan gagal di form menampilkan error jelas, tidak menimpa data lama, dan tidak mengklaim berhasil',
    (WidgetTester tester) async {
      const existing = DebtRecord(
        id: 'rec_safe_1',
        friendName: 'Nengah',
        type: DebtRecord.typeSayaBerutang,
        amount: 50000,
        date: '2026-12-10',
        note: 'Data lama aman',
      );
      SharedPreferences.setMockInitialValues(<String, Object>{
        DebtStorageService.storageKey: jsonEncode(<Map<String, dynamic>>[
          existing.toJson(),
        ]),
      });

      final controller = AppThemeController();
      await controller.loadThemeMode();

      await tester.pumpWidget(
        CatatanUtangPiutangApp(
          themeController: controller,
          storageService: _FailingWriteStorageService(),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('add_record_fab')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('form_friend_name')),
        'Gagal Simpan',
      );
      await tester.enterText(find.byKey(const Key('form_amount')), '90000');
      await tester.enterText(find.byKey(const Key('form_note')), 'Uji error');
      await tester.ensureVisible(find.byKey(const Key('form_submit_button')));
      await tester.tap(find.byKey(const Key('form_submit_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_save_button')));
      await tester.pumpAndSettle();

      // Tetap di form, tampil error jelas, tidak klaim berhasil, data lama utuh.
      expect(find.byType(DebtFormPage), findsOneWidget);
      expect(
        find.text('Gagal menyimpan ke penyimpanan lokal.'),
        findsOneWidget,
      );
      expect(find.text('Catatan berhasil ditambahkan.'), findsNothing);

      final stored = await DebtStorageService().loadRecords();
      expect(stored, equals(<DebtRecord>[existing]));
    },
  );
}
