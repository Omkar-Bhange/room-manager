import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/upload_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/bucket_style.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/error_banner.dart';
import '../../rooms/data/room_models.dart';
import '../data/ledger_models.dart';
import '../data/ledger_repository.dart';
import '../state/ledger_controller.dart';

class RecordPaymentSheet extends StatefulWidget {
  const RecordPaymentSheet({
    super.key,
    required this.room,
    this.initialBucket = 'RENT',
    this.initialMemberId,
  });

  final RoomDetail room;
  final String initialBucket;
  final String? initialMemberId;

  static Future<bool> show(
    BuildContext context, {
    required RoomDetail room,
    String initialBucket = 'RENT',
    String? initialMemberId,
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => RecordPaymentSheet(
        room: room,
        initialBucket: initialBucket,
        initialMemberId: initialMemberId,
      ),
    );
    return result ?? false;
  }

  @override
  State<RecordPaymentSheet> createState() => _RecordPaymentSheetState();
}

class _RecordPaymentSheetState extends State<RecordPaymentSheet> {
  static const _methods = ['UPI', 'CASH', 'BANK'];

  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _refCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  late String _memberId;
  late String _bucket;
  String _billingMonth = BucketStyle.currentMonth();
  String _method = 'UPI';
  bool _autoVerify = true;
  XFile? _proofFile;
  bool _isBusy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _memberId = widget.initialMemberId ?? widget.room.myMemberId;
    _bucket = BucketStyle.normalize(widget.initialBucket);
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _refCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickProof() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 80);
    if (picked != null && mounted) setState(() => _proofFile = picked);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final amountPaise = Money.parseRupeesToPaise(_amountCtrl.text)!;
    setState(() {
      _isBusy = true;
      _error = null;
    });
    final uploadService = context.read<UploadService>();
    final repo = context.read<LedgerRepository>();
    try {
      String? proofUrl;
      if (_proofFile != null) {
        proofUrl = await uploadService.uploadProofImage(_proofFile!);
      }
      await repo.submitPayment(
        roomId: widget.room.id,
        memberId: widget.room.isManager ? _memberId : null,
        amountPaise: amountPaise,
        bucket: _bucket,
        billingMonth: _billingMonth,
        method: _method,
        transactionRef: _refCtrl.text.trim().isEmpty ? null : _refCtrl.text.trim(),
        proofUrl: proofUrl,
        note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
        autoVerify: widget.room.isManager ? _autoVerify : null,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  BucketBalanceSummary? _currentBucketBalance(RoomBalanceDashboard? dash) {
    if (dash == null) return null;
    for (final m in dash.members) {
      if (m.memberId == _memberId) {
        return m.summary.bucketOf(_bucket);
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final dash = context.watch<LedgerController>().dashboard;
    final bucketBal = _currentBucketBalance(dash);
    final meta = BucketStyle.of(_bucket);
    final isAdv = BucketStyle.isFutureMonth(_billingMonth);

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 24 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(999)),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                widget.room.isManager ? 'Record payment' : 'Pay / record payment',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              const Text(
                'Each payment updates ONLY its chosen account — advance rent will never cut into cooking or electricity.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 14),
              if (_error != null) ...[
                ErrorBanner(message: _error!),
                const SizedBox(height: 12),
              ],
              if (widget.room.isManager) ...[
                const Text('Member', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  initialValue: _memberId,
                  items: widget.room.members
                      .map((m) => DropdownMenuItem(value: m.id, child: Text(m.name)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _memberId = v);
                  },
                ),
                const SizedBox(height: 14),
              ],
              const Text('Which account is this payment for?', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: BucketStyle.allKeys.map((key) {
                  final bMeta = BucketStyle.of(key);
                  final sel = key == _bucket;
                  return ChoiceChip(
                    avatar: Icon(bMeta.icon, size: 16, color: sel ? bMeta.color : AppColors.textMuted),
                    label: Text(bMeta.label),
                    selected: sel,
                    selectedColor: bMeta.softColor,
                    side: BorderSide(color: sel ? bMeta.color : AppColors.border),
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: sel ? bMeta.color : AppColors.textSecondary,
                    ),
                    onSelected: (_) => setState(() => _bucket = key),
                  );
                }).toList(),
              ),
              if (bucketBal != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: BoxDecoration(
                    color: meta.softColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: meta.color.withValues(alpha: 0.25)),
                  ),
                  child: Row(
                    children: [
                      Icon(meta.icon, size: 17, color: meta.color),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          switch (bucketBal.balanceStatus) {
                            'OWES' => 'Current ${meta.label} due: ${Money.formatPaise(bucketBal.amountDuePaise)}',
                            'ADVANCE_CREDIT' =>
                              'Current ${meta.label} advance credit: ${Money.formatPaise(bucketBal.advanceCreditPaise)}',
                            _ => '${meta.label} is currently settled (₹0.00)',
                          },
                          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: meta.color),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              BillingMonthSelector(
                selectedMonth: _billingMonth,
                onChanged: (m) => setState(() => _billingMonth = m),
              ),
              if (isAdv) ...[
                const SizedBox(height: 6),
                Text(
                  'Saved as advance ${meta.label.toLowerCase()} for ${BucketStyle.formatMonth(_billingMonth)}.',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.advance),
                ),
              ],
              const SizedBox(height: 14),
              AppTextField(
                label: 'Amount (₹)',
                controller: _amountCtrl,
                hint: 'e.g. 1700',
                prefixIcon: Icons.currency_rupee_rounded,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: (v) {
                  final p = Money.parseRupeesToPaise(v ?? '');
                  if (p == null || p <= 0) return 'Enter a valid amount';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: _methods.map((m) {
                  final sel = m == _method;
                  return ChoiceChip(
                    label: Text(m),
                    selected: sel,
                    selectedColor: AppColors.primarySoft,
                    onSelected: (_) => setState(() => _method = m),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              AppTextField(
                label: 'UPI / Transaction Ref (optional)',
                controller: _refCtrl,
                hint: 'e.g. UTR43219876',
              ),
              const SizedBox(height: 12),
              AppTextField(
                label: 'Note (optional)',
                controller: _noteCtrl,
                hint: isAdv
                    ? 'e.g. Advance ${meta.label.toLowerCase()} for ${BucketStyle.formatMonth(_billingMonth)}'
                    : 'e.g. Paid via PhonePe',
              ),
              if (widget.room.isManager) ...[
                const SizedBox(height: 8),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: _autoVerify,
                  title: const Text('Mark verified immediately', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  activeTrackColor: AppColors.settled,
                  onChanged: (v) => setState(() => _autoVerify = v),
                ),
              ],
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _pickProof,
                icon: Icon(_proofFile == null ? Icons.upload_file_rounded : Icons.check_circle_rounded),
                label: Text(_proofFile == null ? 'Attach payment screenshot (optional)' : 'Attached: ${_proofFile!.name}'),
              ),
              const SizedBox(height: 16),
              AppButton(
                label: widget.room.isManager ? 'Save to ${meta.shortLabel}' : 'Submit to ${meta.shortLabel}',
                onPressed: _submit,
                isLoading: _isBusy,
                icon: Icons.payments_outlined,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RefundPayoutSheet extends StatefulWidget {
  const RefundPayoutSheet({
    super.key,
    required this.room,
    required this.availableAdvancePaise,
    this.initialBucket = 'RENT',
    this.initialMemberId,
  });

  final RoomDetail room;
  final int availableAdvancePaise;
  final String initialBucket;
  final String? initialMemberId;

  static Future<bool> show(
    BuildContext context, {
    required RoomDetail room,
    required int availableAdvancePaise,
    String initialBucket = 'RENT',
    String? initialMemberId,
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => RefundPayoutSheet(
        room: room,
        availableAdvancePaise: availableAdvancePaise,
        initialBucket: initialBucket,
        initialMemberId: initialMemberId,
      ),
    );
    return result ?? false;
  }

  @override
  State<RefundPayoutSheet> createState() => _RefundPayoutSheetState();
}

class _RefundPayoutSheetState extends State<RefundPayoutSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _reasonCtrl = TextEditingController();

  late String _memberId;
  late String _bucket;
  String _billingMonth = BucketStyle.currentMonth();
  String _refundType = 'ADVANCE_WITHDRAWAL';
  String _method = 'UPI';
  bool _isBusy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _memberId = widget.initialMemberId ?? widget.room.myMemberId;
    _bucket = BucketStyle.normalize(widget.initialBucket);
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  BucketBalanceSummary? _bucketBal(RoomBalanceDashboard? dash) {
    if (dash == null) return null;
    for (final m in dash.members) {
      if (m.memberId == _memberId) return m.summary.bucketOf(_bucket);
    }
    return null;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final amountPaise = Money.parseRupeesToPaise(_amountCtrl.text)!;
    setState(() {
      _isBusy = true;
      _error = null;
    });
    try {
      await context.read<LedgerRepository>().submitRefund(
            roomId: widget.room.id,
            memberId: widget.room.isManager ? _memberId : null,
            amountPaise: amountPaise,
            refundType: _refundType,
            bucket: _bucket,
            billingMonth: _billingMonth,
            method: _method,
            reason: _reasonCtrl.text,
            autoVerify: widget.room.isManager ? true : null,
          );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final dash = context.watch<LedgerController>().dashboard;
    final bBal = _bucketBal(dash);
    final meta = BucketStyle.of(_bucket);
    final adv = bBal?.advanceCreditPaise ?? widget.availableAdvancePaise;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 24 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(999)),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                widget.room.isManager ? 'Refund / payout' : 'Take back advance',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              Text(
                'Available in ${meta.label}: ${Money.formatPaise(adv)}',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: meta.color),
              ),
              const SizedBox(height: 14),
              if (_error != null) ...[
                ErrorBanner(message: _error!),
                const SizedBox(height: 12),
              ],
              if (widget.room.isManager) ...[
                DropdownButtonFormField<String>(
                  initialValue: _memberId,
                  items: widget.room.members
                      .map((m) => DropdownMenuItem(value: m.id, child: Text(m.name)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _memberId = v);
                  },
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: ['ADVANCE_WITHDRAWAL', 'TEMPORARY_PAYOUT', 'CORRECTION'].map((t) {
                    final sel = t == _refundType;
                    return ChoiceChip(
                      label: Text(t.replaceAll('_', ' ')),
                      selected: sel,
                      selectedColor: AppColors.advanceSoft,
                      onSelected: (_) => setState(() => _refundType = t),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
              ],
              const Text('From account', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: BucketStyle.allKeys.map((key) {
                  final m = BucketStyle.of(key);
                  final sel = key == _bucket;
                  return ChoiceChip(
                    avatar: Icon(m.icon, size: 15, color: sel ? m.color : AppColors.textMuted),
                    label: Text(m.shortLabel),
                    selected: sel,
                    selectedColor: m.softColor,
                    onSelected: (_) => setState(() => _bucket = key),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              BillingMonthSelector(
                label: 'Month reference',
                selectedMonth: _billingMonth,
                onChanged: (m) => setState(() => _billingMonth = m),
              ),
              const SizedBox(height: 12),
              AppTextField(
                label: 'Amount (₹)',
                controller: _amountCtrl,
                hint: 'e.g. 500',
                prefixIcon: Icons.currency_rupee_rounded,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: (v) {
                  final p = Money.parseRupeesToPaise(v ?? '');
                  if (p == null || p <= 0) return 'Enter a valid amount';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: ['UPI', 'CASH', 'BANK'].map((m) {
                  return ChoiceChip(
                    label: Text(m),
                    selected: m == _method,
                    selectedColor: AppColors.primarySoft,
                    onSelected: (_) => setState(() => _method = m),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              AppTextField(
                label: 'Reason',
                controller: _reasonCtrl,
                hint: 'e.g. Need cash back for travel',
                validator: (v) => (v ?? '').trim().isEmpty ? 'Reason is required' : null,
              ),
              const SizedBox(height: 16),
              AppButton(
                label: widget.room.isManager ? 'Record refund' : 'Request withdrawal',
                onPressed: _submit,
                isLoading: _isBusy,
                icon: Icons.currency_exchange_rounded,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class TransferBucketSheet extends StatefulWidget {
  const TransferBucketSheet({
    super.key,
    required this.room,
    this.initialMemberId,
    this.initialFromBucket = 'RENT',
    this.initialToBucket = 'COOKING',
  });

  final RoomDetail room;
  final String? initialMemberId;
  final String initialFromBucket;
  final String initialToBucket;

  static Future<bool> show(
    BuildContext context, {
    required RoomDetail room,
    String? initialMemberId,
    String initialFromBucket = 'RENT',
    String initialToBucket = 'COOKING',
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => TransferBucketSheet(
        room: room,
        initialMemberId: initialMemberId,
        initialFromBucket: initialFromBucket,
        initialToBucket: initialToBucket,
      ),
    );
    return result ?? false;
  }

  @override
  State<TransferBucketSheet> createState() => _TransferBucketSheetState();
}

class _TransferBucketSheetState extends State<TransferBucketSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  late String _memberId;
  late String _fromBucket;
  late String _toBucket;
  String _fromMonth = BucketStyle.currentMonth();
  String _toMonth = BucketStyle.currentMonth();
  bool _isBusy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _memberId = widget.initialMemberId ?? widget.room.myMemberId;
    _fromBucket = BucketStyle.normalize(widget.initialFromBucket);
    _toBucket = BucketStyle.normalize(widget.initialToBucket);
    if (_fromBucket == _toBucket) {
      _toBucket = _fromBucket == 'COOKING' ? 'RENT' : 'COOKING';
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  MemberBalance? _memberBal(RoomBalanceDashboard? dash) {
    if (dash == null) return null;
    for (final m in dash.members) {
      if (m.memberId == _memberId) return m;
    }
    return null;
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_fromBucket == _toBucket) {
      setState(() => _error = 'Choose two different accounts to transfer between.');
      return;
    }
    final amountPaise = Money.parseRupeesToPaise(_amountCtrl.text)!;
    setState(() {
      _isBusy = true;
      _error = null;
    });
    try {
      await context.read<LedgerRepository>().createTransfer(
            roomId: widget.room.id,
            memberId: _memberId,
            fromBucket: _fromBucket,
            toBucket: _toBucket,
            amountPaise: amountPaise,
            fromMonth: _fromMonth,
            toMonth: _toMonth,
            note: _noteCtrl.text.trim(),
          );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final dash = context.watch<LedgerController>().dashboard;
    final mBal = _memberBal(dash);
    final fromMeta = BucketStyle.of(_fromBucket);
    final toMeta = BucketStyle.of(_toBucket);
    final fromB = mBal?.summary.bucketOf(_fromBucket);
    final toB = mBal?.summary.bucketOf(_toBucket);

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 24 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: AppColors.border, borderRadius: BorderRadius.circular(999)),
                ),
              ),
              const SizedBox(height: 16),
              Text('Transfer between accounts', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 4),
              const Text(
                'Move money inside one member\'s accounts (e.g., Room Rent advance → Cooking due). Total room cash stays unchanged.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 14),
              if (_error != null) ...[
                ErrorBanner(message: _error!),
                const SizedBox(height: 12),
              ],
              const Text('Member', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              DropdownButtonFormField<String>(
                initialValue: _memberId,
                items: widget.room.members
                    .map((m) => DropdownMenuItem(value: m.id, child: Text(m.name)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _memberId = v);
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('From account', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          initialValue: _fromBucket,
                          items: BucketStyle.allKeys
                              .map((k) => DropdownMenuItem(value: k, child: Text(BucketStyle.of(k).label)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _fromBucket = v);
                          },
                        ),
                      ],
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(left: 8, right: 8, top: 20),
                    child: Icon(Icons.arrow_forward_rounded, color: AppColors.primary),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('To account', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        DropdownButtonFormField<String>(
                          initialValue: _toBucket,
                          items: BucketStyle.allKeys
                              .map((k) => DropdownMenuItem(value: k, child: Text(BucketStyle.of(k).label)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _toBucket = v);
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              if (fromB != null && toB != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceMuted,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${fromMeta.shortLabel}: ${Money.formatPaise(fromB.netBalancePaise, showPlusSign: true)}  →  '
                    '${toMeta.shortLabel}: ${Money.formatPaise(toB.netBalancePaise, showPlusSign: true)}',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              BillingMonthSelector(
                label: 'Take from month (${fromMeta.shortLabel})',
                selectedMonth: _fromMonth,
                onChanged: (m) => setState(() => _fromMonth = m),
              ),
              const SizedBox(height: 10),
              BillingMonthSelector(
                label: 'Apply to month (${toMeta.shortLabel})',
                selectedMonth: _toMonth,
                onChanged: (m) => setState(() => _toMonth = m),
              ),
              const SizedBox(height: 12),
              AppTextField(
                label: 'Amount (₹)',
                controller: _amountCtrl,
                hint: 'e.g. 400',
                prefixIcon: Icons.currency_rupee_rounded,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                onChanged: (_) => setState(() {}),
                validator: (v) {
                  final p = Money.parseRupeesToPaise(v ?? '');
                  if (p == null || p <= 0) return 'Enter a valid amount';
                  return null;
                },
              ),
              if (fromB != null) ...[
                Builder(builder: (_) {
                  final typedPaise = Money.parseRupeesToPaise(_amountCtrl.text) ?? 0;
                  if (typedPaise <= 0 || typedPaise <= fromB.advanceCreditPaise) {
                    return const SizedBox.shrink();
                  }
                  final resultingDue = fromB.netBalancePaise + typedPaise;
                  return Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.warningSoft,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.warning.withValues(alpha: 0.35)),
                      ),
                      child: Text(
                        fromB.advanceCreditPaise > 0
                            ? '${fromMeta.label} only has ${Money.formatPaise(fromB.advanceCreditPaise)} advance. '
                              'Moving ${Money.formatPaise(typedPaise)} will leave ${Money.formatPaise(resultingDue)} Due in ${fromMeta.shortLabel}.'
                            : '${fromMeta.label} has no advance credit. '
                              'Moving ${Money.formatPaise(typedPaise)} out will make ${fromMeta.shortLabel} ${Money.formatPaise(resultingDue)} Due.',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.warning),
                      ),
                    ),
                  );
                }),
              ],
              const SizedBox(height: 12),
              AppTextField(
                label: 'Reason / Note',
                controller: _noteCtrl,
                hint: 'e.g. Adjust cooking due from room rent advance',
                validator: (v) => (v ?? '').trim().isEmpty ? 'Note is required' : null,
              ),
              const SizedBox(height: 16),
              AppButton(
                label: 'Transfer ${fromMeta.shortLabel} → ${toMeta.shortLabel}',
                onPressed: _submit,
                isLoading: _isBusy,
                icon: Icons.swap_horiz_rounded,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<String?> promptRequiredReason(
  BuildContext context, {
  required String title,
  required String hint,
  required String confirmLabel,
}) async {
  final ctrl = TextEditingController();
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctrl,
        maxLines: 2,
        autofocus: true,
        decoration: InputDecoration(hintText: hint),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            final text = ctrl.text.trim();
            if (text.isNotEmpty) Navigator.of(ctx).pop(text);
          },
          style: FilledButton.styleFrom(backgroundColor: AppColors.due),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  ctrl.dispose();
  return result;
}
