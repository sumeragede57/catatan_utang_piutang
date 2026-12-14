class DebtRecord {
  const DebtRecord({
    required this.id,
    required this.friendName,
    required this.type,
    required this.amount,
    required this.date,
    required this.note,
    this.isPaid = false,
  });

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
  final bool isPaid;

  bool get isDebt => type == typeSayaBerutang;
  bool get isReceivable => type == typeTemanBerutang;

  DebtRecord copyWith({
    String? friendName,
    String? type,
    int? amount,
    String? date,
    String? note,
    bool? isPaid,
  }) {
    return DebtRecord(
      id: id,
      friendName: friendName ?? this.friendName,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      date: date ?? this.date,
      note: note ?? this.note,
      isPaid: isPaid ?? this.isPaid,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'friendName': friendName,
      'type': type,
      'amount': amount,
      'date': date,
      'note': note,
      'isPaid': isPaid,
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

    return DebtRecord(
      id: id,
      friendName: friendName,
      type: type,
      amount: amount,
      date: date,
      note: note,
      isPaid: isPaidRaw as bool? ?? false,
    );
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
        other.isPaid == isPaid;
  }

  @override
  int get hashCode =>
      Object.hash(id, friendName, type, amount, date, note, isPaid);

  @override
  String toString() {
    return 'DebtRecord(id: $id, friendName: $friendName, type: $type, '
        'amount: $amount, date: $date, note: $note, isPaid: $isPaid)';
  }
}
