class PaymentRecord {
  const PaymentRecord({required this.id, required this.amount, this.date});

  static final RegExp _datePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  final String id;
  final int amount;
  final String? date;

  bool get hasDate => date != null && date!.isNotEmpty;

  Map<String, dynamic> toJson() {
    return <String, dynamic>{'id': id, 'amount': amount, 'date': date};
  }

  factory PaymentRecord.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final amount = json['amount'];
    final date = json['date'];

    if (id is! String || id.trim().isEmpty) {
      throw const FormatException('Field payment id tidak valid.');
    }
    if (amount is! int || amount <= 0) {
      throw const FormatException(
        'Field payment amount harus bilangan bulat > 0.',
      );
    }
    if (date != null && (date is! String || !_datePattern.hasMatch(date))) {
      throw const FormatException(
        'Field payment date harus null atau berformat yyyy-MM-dd.',
      );
    }

    return PaymentRecord(id: id, amount: amount, date: date as String?);
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is PaymentRecord &&
        other.id == id &&
        other.amount == amount &&
        other.date == date;
  }

  @override
  int get hashCode => Object.hash(id, amount, date);

  @override
  String toString() => 'PaymentRecord(id: $id, amount: $amount, date: $date)';
}

class DebtRecord {
  const DebtRecord({
    required this.id,
    required this.friendName,
    required this.type,
    required this.amount,
    required this.date,
    required this.note,
    bool isPaid = false,
    this.payments = const <PaymentRecord>[],
  }) : _legacyIsPaid = isPaid;

  static const String typeSayaBerutang = 'Saya Berutang';
  static const String typeTemanBerutang = 'Teman Berutang';
  static const Set<String> validTypes = <String>{
    typeSayaBerutang,
    typeTemanBerutang,
  };

  static final RegExp _datePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  final String id;
  final String friendName;
  final String type;
  final int amount;
  final String date;
  final String note;
  final bool _legacyIsPaid;
  final List<PaymentRecord> payments;

  List<PaymentRecord> get effectivePayments {
    if (payments.isNotEmpty) {
      return List<PaymentRecord>.unmodifiable(payments);
    }
    if (_legacyIsPaid) {
      return List<PaymentRecord>.unmodifiable(<PaymentRecord>[
        PaymentRecord(id: 'migrated_${id}_full', amount: amount, date: null),
      ]);
    }
    return const <PaymentRecord>[];
  }

  int get totalPaid =>
      effectivePayments.fold<int>(0, (sum, item) => sum + item.amount);

  int get remainingAmount {
    final remaining = amount - totalPaid;
    return remaining <= 0 ? 0 : remaining;
  }

  bool get isPaid => remainingAmount == 0;
  bool get isPartiallyPaid => totalPaid > 0 && remainingAmount > 0;
  bool get hasPayments => effectivePayments.isNotEmpty;

  double get paymentProgress =>
      amount <= 0 ? 0.0 : (totalPaid / amount).clamp(0.0, 1.0);

  int get paymentPercentage => (paymentProgress * 100).round();

  String get statusLabel {
    if (isPaid) {
      return 'Lunas';
    }
    if (isPartiallyPaid) {
      return 'Dibayar Sebagian';
    }
    return 'Belum Lunas';
  }

  bool get isDebt => type == typeSayaBerutang;
  bool get isReceivable => type == typeTemanBerutang;

  DebtRecord copyWith({
    String? friendName,
    String? type,
    int? amount,
    String? date,
    String? note,
    bool? isPaid,
    List<PaymentRecord>? payments,
  }) {
    final nextAmount = amount ?? this.amount;
    final List<PaymentRecord> nextPayments;
    final bool nextLegacyIsPaid;

    if (payments != null) {
      nextPayments = List<PaymentRecord>.unmodifiable(payments);
      nextLegacyIsPaid = false;
    } else if (isPaid != null) {
      if (isPaid) {
        if (this.isPaid) {
          nextPayments = effectivePayments;
          nextLegacyIsPaid = false;
        } else {
          nextPayments = List<PaymentRecord>.unmodifiable(<PaymentRecord>[
            ...effectivePayments,
            PaymentRecord(
              id: 'migrated_${id}_full',
              amount: nextAmount - totalPaid,
              date: null,
            ),
          ]);
          nextLegacyIsPaid = false;
        }
      } else {
        nextPayments = const <PaymentRecord>[];
        nextLegacyIsPaid = false;
      }
    } else {
      nextPayments = this.payments;
      nextLegacyIsPaid = _legacyIsPaid;
    }

    return DebtRecord(
      id: id,
      friendName: friendName ?? this.friendName,
      type: type ?? this.type,
      amount: nextAmount,
      date: date ?? this.date,
      note: note ?? this.note,
      isPaid: nextLegacyIsPaid,
      payments: nextPayments,
    );
  }

  Map<String, dynamic> toJson() {
    final currentPayments = effectivePayments;
    return <String, dynamic>{
      'id': id,
      'friendName': friendName,
      'type': type,
      'amount': amount,
      'date': date,
      'note': note,
      'isPaid': isPaid,
      'payments': currentPayments
          .map((payment) => payment.toJson())
          .toList(growable: false),
    };
  }

  factory DebtRecord.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final friendName = json['friendName'];
    final type = json['type'];
    final amount = json['amount'];
    final date = json['date'];
    final note = json['note'];
    final isPaidRaw = json['isPaid'];
    final paymentsRaw = json['payments'];

    if (id is! String || id.trim().isEmpty) {
      throw const FormatException('Field id tidak valid.');
    }
    if (friendName is! String) {
      throw const FormatException('Field friendName tidak valid.');
    }
    if (type is! String || !validTypes.contains(type)) {
      throw const FormatException('Field type tidak valid.');
    }
    if (amount is! int || amount <= 0) {
      throw const FormatException('Field amount harus bilangan bulat > 0.');
    }
    if (date is! String || !_datePattern.hasMatch(date)) {
      throw const FormatException('Field date harus berformat yyyy-MM-dd.');
    }
    if (note is! String) {
      throw const FormatException('Field note tidak valid.');
    }
    if (isPaidRaw != null && isPaidRaw is! bool) {
      throw const FormatException('Field isPaid tidak valid.');
    }

    final List<PaymentRecord> parsedPayments;
    if (paymentsRaw != null) {
      if (paymentsRaw is! List<dynamic>) {
        throw const FormatException('Field payments harus berupa list.');
      }
      final list = <PaymentRecord>[];
      var paidSum = 0;
      for (final item in paymentsRaw) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('Item pembayaran bukan objek JSON.');
        }
        final payment = PaymentRecord.fromJson(item);
        paidSum += payment.amount;
        list.add(payment);
      }
      if (paidSum > amount) {
        throw const FormatException(
          'Total pembayaran melebihi nominal awal catatan.',
        );
      }
      parsedPayments = List<PaymentRecord>.unmodifiable(list);
    } else if (isPaidRaw == true) {
      // Migrasi catatan lama yang sudah lunas tanpa mengarang tanggal historis.
      parsedPayments = List<PaymentRecord>.unmodifiable(<PaymentRecord>[
        PaymentRecord(id: 'migrated_${id}_full', amount: amount, date: null),
      ]);
    } else {
      parsedPayments = const <PaymentRecord>[];
    }

    return DebtRecord(
      id: id,
      friendName: friendName,
      type: type,
      amount: amount,
      date: date,
      note: note,
      isPaid: false,
      payments: parsedPayments,
    );
  }

  static bool _paymentsEqual(List<PaymentRecord> a, List<PaymentRecord> b) {
    if (identical(a, b)) {
      return true;
    }
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) {
        return false;
      }
    }
    return true;
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) {
      return true;
    }
    return other is DebtRecord &&
        other.id == id &&
        other.friendName == friendName &&
        other.type == type &&
        other.amount == amount &&
        other.date == date &&
        other.note == note &&
        other.isPaid == isPaid &&
        _paymentsEqual(effectivePayments, other.effectivePayments);
  }

  @override
  int get hashCode => Object.hash(
    id,
    friendName,
    type,
    amount,
    date,
    note,
    isPaid,
    Object.hashAll(effectivePayments),
  );

  @override
  String toString() {
    return 'DebtRecord(id: $id, friendName: $friendName, type: $type, '
        'amount: $amount, date: $date, note: $note, isPaid: $isPaid, '
        'payments: $effectivePayments)';
  }
}
