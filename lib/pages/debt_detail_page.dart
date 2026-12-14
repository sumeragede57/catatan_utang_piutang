import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/debt_record.dart';
import '../services/debt_storage_service.dart';
import '../theme/app_theme.dart';
import 'debt_form_page.dart';

class DebtDetailPage extends StatefulWidget {
  const DebtDetailPage({
    super.key,
    required this.record,
    required this.themeController,
    this.storageService,
  });

  final DebtRecord record;
  final AppThemeController themeController;
  final DebtStorageService? storageService;

  @override
  State<DebtDetailPage> createState() => _DebtDetailPageState();
}

class _DebtDetailPageState extends State<DebtDetailPage> {
  static final NumberFormat _rupiahNumberFormat = NumberFormat(
    '#,##0',
    'id_ID',
  );
  static const List<String> _indonesianMonths = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  late final DebtStorageService _storageService;
  late DebtRecord _record;
  bool _hasChanges = false;
  bool _isBusy = false;
  bool _isConfirmDialogOpen = false;

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? DebtStorageService();
    _record = widget.record;
  }

  String _formatAmount(int amount) => _rupiahNumberFormat.format(amount);

  String _formatDate(String isoDate) {
    final parsed = DateTime.tryParse(isoDate);
    if (parsed == null) {
      return isoDate;
    }
    final month = _indonesianMonths[parsed.month - 1];
    return '${parsed.day} $month ${parsed.year}';
  }

  Future<void> _reloadRecord() async {
    try {
      final records = await _storageService.loadRecords();
      if (!mounted) {
        return;
      }
      final matchIndex = records.indexWhere((item) => item.id == _record.id);
      if (matchIndex != -1) {
        setState(() {
          _record = records[matchIndex];
        });
      }
    } on DebtStorageException catch (error) {
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  Future<void> _openEditForm() async {
    if (_isBusy || _record.isPaid) {
      return;
    }
    setState(() {
      _isBusy = true;
    });

    try {
      final changed = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => DebtFormPage(
            themeController: widget.themeController,
            storageService: _storageService,
            initialRecord: _record,
          ),
        ),
      );
      if (changed == true && mounted) {
        _hasChanges = true;
        await _reloadRecord();
      }
    } finally {
      if (mounted) {
        setState(() {
          _isBusy = false;
        });
      }
    }
  }

  Future<void> _recordPayment() async {
    if (_isBusy || _isConfirmDialogOpen || _record.isPaid) {
      return;
    }

    final remaining = _record.remainingAmount;
    _isConfirmDialogOpen = true;
    final draft = await showDialog<({int amount, String date})>(
      context: context,
      builder: (_) => _RecordPaymentDialog(
        remainingAmount: remaining,
        formattedRemaining: _formatAmount(remaining),
      ),
    );
    _isConfirmDialogOpen = false;

    if (draft == null || !mounted) {
      return;
    }

    final remainingAfter = remaining - draft.amount;
    _isConfirmDialogOpen = true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Konfirmasi Pembayaran?'),
          content: Text(
            'Simpan pembayaran sebesar Rp${_formatAmount(draft.amount)} '
            'pada tanggal ${draft.date}?\n'
            'Sisa tagihan setelah pembayaran: Rp${_formatAmount(remainingAfter)}.',
          ),
          actions: [
            TextButton(
              key: const Key('confirm_cancel_payment_button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              key: const Key('confirm_save_payment_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Simpan'),
            ),
          ],
        );
      },
    );
    _isConfirmDialogOpen = false;

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() {
      _isBusy = true;
    });

    try {
      final updatedRecord = await _storageService.addPayment(
        _record.id,
        amount: draft.amount,
        date: draft.date,
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _record = updatedRecord;
        _hasChanges = true;
        _isBusy = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              updatedRecord.isPaid
                  ? 'Pembayaran tersimpan. Catatan kini lunas.'
                  : 'Pembayaran sebesar Rp${_formatAmount(draft.amount)} berhasil dicatat.',
            ),
          ),
        );
    } on DebtStorageException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Terjadi kesalahan saat menyimpan pembayaran.'),
          ),
        );
    }
  }

  Future<void> _payRemaining() async {
    if (_isBusy || _isConfirmDialogOpen || _record.isPaid) {
      return;
    }

    final remaining = _record.remainingAmount;
    _isConfirmDialogOpen = true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Bayar Seluruhnya?'),
          content: Text(
            'Catat pembayaran penuh sebesar sisa tagihan '
            'Rp${_formatAmount(remaining)} untuk ${_record.friendName}?',
          ),
          actions: [
            TextButton(
              key: const Key('confirm_cancel_paid_button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              key: const Key('confirm_mark_paid_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Bayar Seluruhnya'),
            ),
          ],
        );
      },
    );
    _isConfirmDialogOpen = false;

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() {
      _isBusy = true;
    });

    try {
      final updatedRecord = await _storageService.payRemaining(_record.id);
      if (!mounted) {
        return;
      }
      setState(() {
        _record = updatedRecord;
        _hasChanges = true;
        _isBusy = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Catatan berhasil ditandai lunas.')),
        );
    } on DebtStorageException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Terjadi kesalahan saat melunasi catatan.'),
          ),
        );
    }
  }

  Future<void> _cancelLastPayment({required bool isCancellingFullPaid}) async {
    if (_isBusy || _isConfirmDialogOpen || !_record.hasPayments) {
      return;
    }

    final lastPayment = _record.effectivePayments.last;
    _isConfirmDialogOpen = true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text(
            isCancellingFullPaid
                ? 'Batalkan Pelunasan?'
                : 'Batalkan Pembayaran Terakhir?',
          ),
          content: Text(
            isCancellingFullPaid
                ? 'Pembayaran terakhir sebesar Rp${_formatAmount(lastPayment.amount)} '
                      'akan dibatalkan tanpa menghapus riwayat pembayaran sebelumnya. '
                      'Status dan ringkasan akan dihitung ulang.'
                : 'Pembayaran terakhir sebesar Rp${_formatAmount(lastPayment.amount)} '
                      'akan dibatalkan dan sisa tagihan akan bertambah kembali.',
          ),
          actions: [
            TextButton(
              key: Key(
                isCancellingFullPaid
                    ? 'confirm_cancel_unpaid_button'
                    : 'confirm_cancel_last_payment_cancel',
              ),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              key: Key(
                isCancellingFullPaid
                    ? 'confirm_unpaid_button'
                    : 'confirm_cancel_last_payment_ok',
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(
                isCancellingFullPaid ? 'Batalkan Pelunasan' : 'Batalkan',
              ),
            ),
          ],
        );
      },
    );
    _isConfirmDialogOpen = false;

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() {
      _isBusy = true;
    });

    try {
      final updatedRecord = await _storageService.cancelLastPayment(_record.id);
      if (!mounted) {
        return;
      }
      setState(() {
        _record = updatedRecord;
        _hasChanges = true;
        _isBusy = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              isCancellingFullPaid
                  ? 'Pelunasan catatan berhasil dibatalkan.'
                  : 'Pembayaran terakhir berhasil dibatalkan.',
            ),
          ),
        );
    } on DebtStorageException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Terjadi kesalahan saat membatalkan pembayaran.'),
          ),
        );
    }
  }

  Future<void> _deleteRecord() async {
    if (_isBusy || _isConfirmDialogOpen) {
      return;
    }

    _isConfirmDialogOpen = true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final colors = AppTheme.colorsOf(dialogContext);
        return AlertDialog(
          title: const Text('Hapus Catatan?'),
          content: Text(
            'Catatan ${_record.friendName} sebesar '
            'Rp${_formatAmount(_record.amount)} akan dihapus permanen.',
          ),
          actions: [
            TextButton(
              key: const Key('confirm_cancel_delete_button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              key: const Key('confirm_delete_button'),
              style: ElevatedButton.styleFrom(
                backgroundColor: colors.debtBackground,
                foregroundColor: colors.debtForeground,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );
    _isConfirmDialogOpen = false;

    if (confirmed != true || !mounted) {
      return;
    }

    setState(() {
      _isBusy = true;
    });

    try {
      final records = await _storageService.loadRecords();
      final updatedRecords = records
          .where((item) => item.id != _record.id)
          .toList(growable: false);
      await _storageService.saveRecords(updatedRecords);
      if (!mounted) {
        return;
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text('Catatan berhasil dihapus.')),
        );
      Navigator.of(context).pop(true);
    } on DebtStorageException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isBusy = false;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Terjadi kesalahan saat menghapus catatan.'),
          ),
        );
    }
  }

  void _popWithResult() {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    Navigator.of(context).pop(_hasChanges);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppTheme.colorsOf(context);
    final isPaid = _record.isPaid;
    final payments = _record.effectivePayments;

    final String typeBadgeLabel;
    final Color typeBadgeForeground;
    final Color typeBadgeBackground;
    if (isPaid) {
      typeBadgeLabel = 'Lunas';
      typeBadgeForeground = colors.textSecondary;
      typeBadgeBackground = colors.pill;
    } else if (_record.isDebt) {
      typeBadgeLabel = 'Utang';
      typeBadgeForeground = colors.debtForeground;
      typeBadgeBackground = colors.debtBackground;
    } else {
      typeBadgeLabel = 'Piutang';
      typeBadgeForeground = colors.receivableForeground;
      typeBadgeBackground = colors.receivableBackground;
    }

    return PopScope<bool>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _popWithResult();
        }
      },
      child: Scaffold(
        appBar: FloatingAppHeader(
          title: 'Detail Catatan',
          showBackButton: true,
          onBack: _popWithResult,
          isDarkMode: widget.themeController.isDarkMode,
          onToggleTheme: widget.themeController.toggleThemeMode,
        ),
        body: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: isPaid ? colors.paidSurface : colors.surface,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: colors.divider),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: typeBadgeBackground,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              typeBadgeLabel,
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: typeBadgeForeground,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          if (_record.isPartiallyPaid) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: colors.pill,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                'Dibayar Sebagian',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colors.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                          const Spacer(),
                          Text(
                            _formatDate(_record.date),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        isPaid ? 'Nominal Awal (Lunas)' : 'Sisa Tagihan',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Rp',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: colors.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          _formatAmount(
                            isPaid ? _record.amount : _record.remainingAmount,
                          ),
                          key: const Key('detail_hero_amount'),
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: isPaid
                                ? colors.textSecondary
                                : colors.textPrimary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _PaymentMetricTile(
                              tileKey: const Key('detail_original_amount'),
                              label: 'Nominal Awal',
                              value: 'Rp${_formatAmount(_record.amount)}',
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _PaymentMetricTile(
                              tileKey: const Key('detail_total_paid'),
                              label: 'Sudah Dibayar',
                              value: 'Rp${_formatAmount(_record.totalPaid)}',
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _PaymentMetricTile(
                              tileKey: const Key('detail_remaining_amount'),
                              label: 'Sisa Tagihan',
                              value:
                                  'Rp${_formatAmount(_record.remainingAmount)}',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Progress Pembayaran',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colors.textSecondary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            '${_record.paymentPercentage}%',
                            key: const Key('detail_payment_percentage'),
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: colors.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          key: const Key('detail_payment_progress'),
                          value: _record.paymentProgress,
                          minHeight: 8,
                          backgroundColor: colors.pill,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            theme.colorScheme.primary,
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Divider(
                          height: 1,
                          thickness: 1,
                          color: colors.divider,
                        ),
                      ),
                      _DetailInfoRow(
                        label: 'Nama Teman',
                        value: _record.friendName,
                      ),
                      const SizedBox(height: 12),
                      _DetailInfoRow(label: 'Jenis', value: _record.type),
                      const SizedBox(height: 12),
                      _DetailInfoRow(
                        label: 'Tanggal',
                        value: '${_formatDate(_record.date)} (${_record.date})',
                      ),
                      const SizedBox(height: 12),
                      _DetailInfoRow(
                        label: 'Status Pembayaran',
                        value: _record.statusLabel,
                      ),
                      const SizedBox(height: 12),
                      _DetailInfoRow(label: 'Keterangan', value: _record.note),
                    ],
                  ),
                ),
                if (isPaid) ...[
                  const SizedBox(height: 12),
                  Container(
                    key: const Key('detail_paid_readonly_banner'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: colors.pill,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.lock_outline_rounded,
                          size: 16,
                          color: colors.textSecondary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Catatan lunas bersifat hanya-baca. Batalkan pelunasan untuk mengedit.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                if (!isPaid) ...[
                  Row(
                    key: const Key('detail_payment_action_row'),
                    children: [
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: ElevatedButton(
                            key: const Key('detail_record_payment_button'),
                            onPressed: _isBusy ? null : _recordPayment,
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                            ),
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.payments_outlined, size: 18),
                                  SizedBox(width: 6),
                                  Text(
                                    'Catat Pembayaran',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: OutlinedButton(
                            key: const Key('detail_mark_paid_button'),
                            onPressed: _isBusy ? null : _payRemaining,
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                            ),
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.check_circle_outline_rounded,
                                    size: 18,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Bayar Seluruhnya',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  key: const Key('detail_action_row'),
                  children: [
                    if (!isPaid)
                      Expanded(
                        child: SizedBox(
                          height: 48,
                          child: OutlinedButton(
                            key: const Key('detail_edit_button'),
                            onPressed: _isBusy ? null : _openEditForm,
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                            ),
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.edit_outlined, size: 18),
                                  SizedBox(width: 6),
                                  Text(
                                    'Edit',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      )
                    else
                      Expanded(
                        flex: 2,
                        child: SizedBox(
                          height: 48,
                          child: OutlinedButton(
                            key: const Key('detail_cancel_paid_button'),
                            onPressed: _isBusy
                                ? null
                                : () => _cancelLastPayment(
                                    isCancellingFullPaid: true,
                                  ),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                            ),
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.undo_rounded, size: 18),
                                  SizedBox(width: 6),
                                  Text(
                                    'Batalkan Pelunasan',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: OutlinedButton(
                          key: const Key('detail_delete_button'),
                          onPressed: _isBusy ? null : _deleteRecord,
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            foregroundColor: colors.debtForeground,
                            backgroundColor: colors.debtBackground,
                            side: BorderSide(
                              color: colors.debtForeground.withValues(
                                alpha: 0.3,
                              ),
                            ),
                          ),
                          child: const FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.delete_outline_rounded, size: 18),
                                SizedBox(width: 6),
                                Text(
                                  'Hapus',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(
                  key: const Key('detail_payment_history_card'),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: colors.divider),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Riwayat Pembayaran',
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: colors.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: colors.pill,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '${payments.length}x',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: colors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (payments.isEmpty)
                        Text(
                          'Belum ada pembayaran tercatat.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.textSecondary,
                          ),
                        )
                      else ...[
                        for (var i = 0; i < payments.length; i++) ...[
                          _PaymentHistoryRow(
                            index: i + 1,
                            amountText:
                                'Rp${_formatAmount(payments[i].amount)}',
                            dateText: payments[i].hasDate
                                ? _formatDate(payments[i].date!)
                                : 'Tanggal historis tidak tercatat',
                          ),
                          if (i != payments.length - 1)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Divider(
                                height: 1,
                                thickness: 1,
                                color: colors.divider,
                              ),
                            ),
                        ],
                        if (!isPaid) ...[
                          const SizedBox(height: 16),
                          SizedBox(
                            height: 44,
                            child: OutlinedButton.icon(
                              key: const Key(
                                'detail_cancel_last_payment_button',
                              ),
                              onPressed: _isBusy
                                  ? null
                                  : () => _cancelLastPayment(
                                      isCancellingFullPaid: false,
                                    ),
                              icon: const Icon(Icons.undo_rounded, size: 18),
                              label: const Text(
                                'Batalkan Pembayaran Terakhir',
                                style: TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ],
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

class _RecordPaymentDialog extends StatefulWidget {
  const _RecordPaymentDialog({
    required this.remainingAmount,
    required this.formattedRemaining,
  });

  final int remainingAmount;
  final String formattedRemaining;

  @override
  State<_RecordPaymentDialog> createState() => _RecordPaymentDialogState();
}

class _RecordPaymentDialogState extends State<_RecordPaymentDialog> {
  static final DateFormat _isoDateFormat = DateFormat('yyyy-MM-dd');

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _amountController = TextEditingController();
  late final TextEditingController _dateController;
  DateTime _selectedDate = DateTime.now();

  @override
  void initState() {
    super.initState();
    _dateController = TextEditingController(
      text: _isoDateFormat.format(_selectedDate),
    );
  }

  @override
  void dispose() {
    _amountController.dispose();
    _dateController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Pilih Tanggal Pembayaran',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (picked == null || !mounted) {
      return;
    }
    setState(() {
      _selectedDate = picked;
      _dateController.text = _isoDateFormat.format(picked);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Catat Pembayaran'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Sisa tagihan: Rp${widget.formattedRemaining}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('payment_amount_field'),
                controller: _amountController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Nominal Pembayaran',
                  hintText: 'Contoh: 50000',
                  prefixText: 'Rp ',
                ),
                validator: (value) {
                  final trimmed = value?.trim() ?? '';
                  if (trimmed.isEmpty) {
                    return 'Nominal pembayaran wajib diisi.';
                  }
                  final parsed = int.tryParse(trimmed);
                  if (parsed == null) {
                    return 'Nominal harus berupa angka bulat.';
                  }
                  if (parsed <= 0) {
                    return 'Nominal harus lebih dari 0.';
                  }
                  if (parsed > widget.remainingAmount) {
                    return 'Nominal melebihi sisa tagihan (Rp${widget.formattedRemaining}).';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                key: const Key('payment_date_field'),
                controller: _dateController,
                readOnly: true,
                onTap: _pickDate,
                decoration: const InputDecoration(
                  labelText: 'Tanggal Pembayaran',
                  suffixIcon: Icon(Icons.calendar_today_outlined),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          key: const Key('payment_dialog_cancel_button'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        ElevatedButton(
          key: const Key('payment_dialog_next_button'),
          onPressed: () {
            if (!(_formKey.currentState?.validate() ?? false)) {
              return;
            }
            Navigator.of(context).pop((
              amount: int.parse(_amountController.text.trim()),
              date: _dateController.text.trim(),
            ));
          },
          child: const Text('Lanjut'),
        ),
      ],
    );
  }
}

class _PaymentMetricTile extends StatelessWidget {
  const _PaymentMetricTile({
    required this.tileKey,
    required this.label,
    required this.value,
  });

  final Key tileKey;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppTheme.colorsOf(context);

    return Container(
      key: tileKey,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: colors.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: theme.textTheme.labelLarge?.copyWith(
                color: colors.textPrimary,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PaymentHistoryRow extends StatelessWidget {
  const _PaymentHistoryRow({
    required this.index,
    required this.amountText,
    required this.dateText,
  });

  final int index;
  final String amountText;
  final String dateText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppTheme.colorsOf(context);

    return Row(
      children: [
        Container(
          width: 28,
          height: 28,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: colors.pill, shape: BoxShape.circle),
          child: Text(
            '$index',
            style: theme.textTheme.labelSmall?.copyWith(
              color: colors.textPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Pembayaran #$index',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                dateText,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          amountText,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: colors.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _DetailInfoRow extends StatelessWidget {
  const _DetailInfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppTheme.colorsOf(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: colors.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: theme.textTheme.bodyLarge?.copyWith(
            color: colors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
