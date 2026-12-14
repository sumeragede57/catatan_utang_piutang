import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:catatan_utang_piutang/main.dart';
import 'package:catatan_utang_piutang/models/debt_record.dart';
import 'package:catatan_utang_piutang/pages/debt_form_page.dart';
import 'package:catatan_utang_piutang/pages/debt_list_page.dart';
import 'package:catatan_utang_piutang/services/debt_storage_service.dart';
import 'package:catatan_utang_piutang/theme/app_theme.dart';

class _DelayedSaveStorageService extends DebtStorageService {
  _DelayedSaveStorageService(this.saveCompleter);

  final Completer<void> saveCompleter;
  int saveCalls = 0;

  @override
  Future<void> saveRecords(List<DebtRecord> records) async {
    saveCalls++;
    await saveCompleter.future;
    await super.saveRecords(records);
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Future<void> openAddForm(
    WidgetTester tester, {
    DebtStorageService? storageService,
  }) async {
    final controller = AppThemeController();
    await controller.loadThemeMode();

    await tester.pumpWidget(
      CatatanUtangPiutangApp(
        themeController: controller,
        storageService: storageService,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('add_record_fab')));
    await tester.pumpAndSettle();
    expect(find.byType(DebtFormPage), findsOneWidget);
  }

  testWidgets(
    'T06: Tambah catatan valid menyimpan ke JSON dan memperbarui daftar setelah pop',
    (WidgetTester tester) async {
      await openAddForm(tester);

      await tester.enterText(find.byKey(const Key('form_friend_name')), 'Raka');
      await tester.tap(find.byKey(const Key('radio_teman_berutang')));
      await tester.enterText(find.byKey(const Key('form_amount')), '150000');
      await tester.enterText(
        find.byKey(const Key('form_note')),
        'Pinjam beli alat tulis',
      );

      final submitButton = find.byKey(const Key('form_submit_button'));
      await tester.ensureVisible(submitButton);
      await tester.tap(submitButton);
      await tester.pumpAndSettle();

      expect(find.text('Simpan Catatan?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('confirm_save_button')));
      await tester.pumpAndSettle();

      expect(find.byType(DebtFormPage), findsNothing);
      expect(find.byType(DebtListPage), findsOneWidget);
      expect(find.text('Catatan berhasil ditambahkan.'), findsOneWidget);
      expect(find.text('Raka'), findsOneWidget);
      expect(find.text('150.000'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const Key('summary_receivable_card')),
          matching: find.text('Rp150.000'),
        ),
        findsOneWidget,
      );

      final saved = await DebtStorageService().loadRecords();
      expect(saved, hasLength(1));
      expect(saved.first.id, isNotEmpty);
      expect(saved.first.friendName, 'Raka');
      expect(saved.first.type, DebtRecord.typeTemanBerutang);
      expect(saved.first.amount, 150000);
      expect(saved.first.note, 'Pinjam beli alat tulis');
      expect(saved.first.isPaid, isFalse);
    },
  );

  testWidgets(
    'T07: Form menolak nama/keterangan kosong serta jumlah kosong, bukan angka, nol, dan negatif',
    (WidgetTester tester) async {
      await openAddForm(tester);

      final submitButton = find.byKey(const Key('form_submit_button'));

      // Semua field wajib kosong.
      await tester.ensureVisible(submitButton);
      await tester.tap(submitButton);
      await tester.pumpAndSettle();
      expect(find.text('Simpan Catatan?'), findsNothing);
      expect(find.text('Nama teman wajib diisi.'), findsOneWidget);
      expect(find.text('Jumlah wajib diisi.'), findsOneWidget);
      expect(find.text('Keterangan wajib diisi.'), findsOneWidget);

      // Isi nama & keterangan, uji jumlah tidak valid: bukan angka, nol, negatif.
      await tester.enterText(find.byKey(const Key('form_friend_name')), 'Adi');
      await tester.enterText(
        find.byKey(const Key('form_note')),
        'Uji validasi',
      );

      for (final invalidAmount in <String>['abc', '0', '-5000']) {
        await tester.enterText(
          find.byKey(const Key('form_amount')),
          invalidAmount,
        );
        await tester.ensureVisible(submitButton);
        await tester.tap(submitButton);
        await tester.pumpAndSettle();
        expect(
          find.text('Simpan Catatan?'),
          findsNothing,
          reason: 'Jumlah "$invalidAmount" seharusnya ditolak',
        );
      }

      // Pastikan tidak ada data tersimpan.
      final saved = await DebtStorageService().loadRecords();
      expect(saved, isEmpty);
    },
  );

  testWidgets('T08: Batal konfirmasi tambah tidak menyimpan catatan baru', (
    WidgetTester tester,
  ) async {
    await openAddForm(tester);

    await tester.enterText(find.byKey(const Key('form_friend_name')), 'Bagus');
    await tester.enterText(find.byKey(const Key('form_amount')), '50000');
    await tester.enterText(find.byKey(const Key('form_note')), 'Patungan kopi');

    final submitButton = find.byKey(const Key('form_submit_button'));
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    expect(find.text('Simpan Catatan?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm_cancel_button')));
    await tester.pumpAndSettle();

    expect(find.byType(DebtFormPage), findsOneWidget);
    final saved = await DebtStorageService().loadRecords();
    expect(saved, isEmpty);
  });

  testWidgets('T09: Menekan simpan berulang hanya menyimpan satu catatan', (
    WidgetTester tester,
  ) async {
    final saveCompleter = Completer<void>();
    final delayedStorage = _DelayedSaveStorageService(saveCompleter);

    await openAddForm(tester, storageService: delayedStorage);

    await tester.enterText(find.byKey(const Key('form_friend_name')), 'Dewi');
    await tester.enterText(find.byKey(const Key('form_amount')), '75000');
    await tester.enterText(find.byKey(const Key('form_note')), 'Beli snack');

    final submitButton = find.byKey(const Key('form_submit_button'));
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('confirm_save_button')));
    await tester.pump();

    // Tekan tombol submit lagi beberapa kali saat proses penyimpanan belum selesai.
    await tester.tap(submitButton, warnIfMissed: false);
    await tester.tap(submitButton, warnIfMissed: false);
    await tester.pump();

    saveCompleter.complete();
    await tester.pumpAndSettle();

    expect(delayedStorage.saveCalls, 1);
    final saved = await DebtStorageService().loadRecords();
    expect(saved, hasLength(1));
    expect(saved.first.friendName, 'Dewi');
  });
}
