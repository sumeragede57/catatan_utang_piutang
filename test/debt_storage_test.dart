import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:catatan_utang_piutang/models/debt_record.dart';
import 'package:catatan_utang_piutang/services/debt_storage_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  group('DebtRecord (T02)', () {
    test('T02: Round-trip JSON mempertahankan semua field dan ID', () {
      const unpaidDebt = DebtRecord(
        id: 'rec_001',
        friendName: 'Made',
        type: DebtRecord.typeSayaBerutang,
        amount: 100000,
        date: '2026-12-14',
        note: 'Patungan makan siang',
      );
      const paidReceivable = DebtRecord(
        id: 'rec_002',
        friendName: 'Putu',
        type: DebtRecord.typeTemanBerutang,
        amount: 250000,
        date: '2026-12-10',
        note: 'Pinjam beli buku',
        isPaid: true,
      );

      final decodedDebt = DebtRecord.fromJson(unpaidDebt.toJson());
      final decodedReceivable = DebtRecord.fromJson(paidReceivable.toJson());

      expect(decodedDebt, equals(unpaidDebt));
      expect(decodedDebt.id, 'rec_001');
      expect(decodedDebt.isPaid, isFalse);
      expect(decodedDebt.isDebt, isTrue);

      expect(decodedReceivable, equals(paidReceivable));
      expect(decodedReceivable.id, 'rec_002');
      expect(decodedReceivable.isPaid, isTrue);
      expect(decodedReceivable.isReceivable, isTrue);

      final edited = unpaidDebt.copyWith(
        friendName: 'Made W.',
        amount: 125000,
        note: 'Patungan makan siang + minum',
      );
      expect(edited.id, unpaidDebt.id);
      expect(edited.isPaid, unpaidDebt.isPaid);
      expect(edited.amount, 125000);
    });

    test('fromJson menolak tipe atau nominal tidak valid', () {
      expect(
        () => DebtRecord.fromJson(<String, dynamic>{
          'id': 'rec_bad_1',
          'friendName': 'Budi',
          'type': 'Jenis Salah',
          'amount': 50000,
          'date': '2026-12-14',
          'note': 'Tes',
          'isPaid': false,
        }),
        throwsFormatException,
      );

      expect(
        () => DebtRecord.fromJson(<String, dynamic>{
          'id': 'rec_bad_2',
          'friendName': 'Budi',
          'type': DebtRecord.typeSayaBerutang,
          'amount': 0,
          'date': '2026-12-14',
          'note': 'Tes',
          'isPaid': false,
        }),
        throwsFormatException,
      );
    });
  });

  group('DebtStorageService (T03 & T04)', () {
    test(
      'T03: Penyimpanan kosong mengembalikan list kosong tanpa crash',
      () async {
        final service = DebtStorageService();

        final records = await service.loadRecords();

        expect(records, isEmpty);
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(DebtStorageService.storageKey), isNull);
      },
    );

    test('T04: Simpan lalu baca JSON mengembalikan catatan lengkap', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'app_theme_mode': 'dark',
      });
      final service = DebtStorageService();
      const input = <DebtRecord>[
        DebtRecord(
          id: 'rec_101',
          friendName: 'Kadek',
          type: DebtRecord.typeSayaBerutang,
          amount: 100000,
          date: '2026-12-14',
          note: 'Uang kas kelas',
        ),
        DebtRecord(
          id: 'rec_102',
          friendName: 'Komang',
          type: DebtRecord.typeTemanBerutang,
          amount: 250000,
          date: '2026-12-13',
          note: 'Talangan tiket',
          isPaid: true,
        ),
      ];

      await service.saveRecords(input);

      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(DebtStorageService.storageKey);
      expect(raw, isNotNull);
      expect(jsonDecode(raw!), isA<List<dynamic>>());
      expect(prefs.getString('app_theme_mode'), 'dark');

      // Simulasi instance baru membaca dari penyimpanan yang sama.
      final reloadedService = DebtStorageService();
      final loaded = await reloadedService.loadRecords();

      expect(loaded, equals(input));
    });

    test(
      'JSON rusak melempar DebtStorageException tanpa menimpa data lama',
      () async {
        const corruptRaw = '{bukan json valid';
        SharedPreferences.setMockInitialValues(<String, Object>{
          DebtStorageService.storageKey: corruptRaw,
        });
        final service = DebtStorageService();

        await expectLater(
          service.loadRecords(),
          throwsA(isA<DebtStorageException>()),
        );

        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString(DebtStorageService.storageKey), corruptRaw);
      },
    );

    test('generateUniqueId menghasilkan ID unik yang tidak bentrok', () {
      final service = DebtStorageService();
      const existing = <DebtRecord>[
        DebtRecord(
          id: 'rec_existing',
          friendName: 'Nengah',
          type: DebtRecord.typeSayaBerutang,
          amount: 50000,
          date: '2026-12-14',
          note: 'Fotokopi',
        ),
      ];

      final id1 = service.generateUniqueId(existing);
      final id2 = service.generateUniqueId(<DebtRecord>[
        ...existing,
        DebtRecord(
          id: id1,
          friendName: 'Nengah',
          type: DebtRecord.typeSayaBerutang,
          amount: 50000,
          date: '2026-12-14',
          note: 'Fotokopi',
        ),
      ]);

      expect(id1, isNotEmpty);
      expect(id1, isNot('rec_existing'));
      expect(id2, isNot(id1));
    });

    test('updateRecord menolak edit catatan lunas dan mengizinkan setelah setPaidStatus(false)', () async {
      final service = DebtStorageService();
      const paidRecord = DebtRecord(
        id: 'rec_paid_lock',
        friendName: 'Putu',
        type: DebtRecord.typeTemanBerutang,
        amount: 120000,
        date: '2026-12-12',
        note: 'Talangan buku',
        isPaid: true,
      );
      await service.saveRecords(const <DebtRecord>[paidRecord]);

      await expectLater(
        service.updateRecord(paidRecord.copyWith(amount: 200000)),
        throwsA(isA<DebtStorageException>()),
      );

      final unchanged = await service.loadRecords();
      expect(unchanged.single.amount, 120000);
      expect(unchanged.single.isPaid, isTrue);

      final unpaid = await service.setPaidStatus(paidRecord.id, isPaid: false);
      expect(unpaid.isPaid, isFalse);

      await service.updateRecord(unpaid.copyWith(amount: 200000));
      final afterEdit = await service.loadRecords();
      expect(afterEdit.single.id, 'rec_paid_lock');
      expect(afterEdit.single.amount, 200000);
      expect(afterEdit.single.isPaid, isFalse);
    });

    test(
      'updateRecord menolak edit catatan lunas dan mengizinkan setelah setPaidStatus(false)',
      () async {
        final service = DebtStorageService();
        const paidRecord = DebtRecord(
          id: 'rec_paid_lock',
          friendName: 'Putu',
          type: DebtRecord.typeTemanBerutang,
          amount: 120000,
          date: '2026-12-12',
          note: 'Talangan buku',
          isPaid: true,
        );
        await service.saveRecords(const <DebtRecord>[paidRecord]);

        await expectLater(
          service.updateRecord(paidRecord.copyWith(amount: 200000)),
          throwsA(isA<DebtStorageException>()),
        );

        final unchanged = await service.loadRecords();
        expect(unchanged.single.amount, 120000);
        expect(unchanged.single.isPaid, isTrue);

        final unpaid = await service.setPaidStatus(
          paidRecord.id,
          isPaid: false,
        );
        expect(unpaid.isPaid, isFalse);

        await service.updateRecord(unpaid.copyWith(amount: 200000));
        final afterEdit = await service.loadRecords();
        expect(afterEdit.single.id, 'rec_paid_lock');
        expect(afterEdit.single.amount, 200000);
        expect(afterEdit.single.isPaid, isFalse);
      },
    );
  });
}
