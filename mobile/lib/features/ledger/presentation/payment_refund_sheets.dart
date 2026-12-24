import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/upload_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/error_banner.dart';
import '../../rooms/data/room_models.dart';
import '../data/ledger_repository.dart';

class RecordPaymentSheet extends StatefulWidget {
  const RecordPaymentSheet({super.key, required this.room});

  final RoomDetail room;

  static Future<bool> show(BuildContext context, {required RoomDetail room}) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => RecordPaymentSheet(room: room),
    );
    return result ?? false;
  }

  @override
  State<RecordPaymentSheet> createState() => _RecordPaymentSheetState();
}

class _RecordPaymentSheetState extends State<RecordPaymentSheet> {
  static const _methods = ['UPI', 'CASH', 'BANK'];
  static const _buckets = ['GENERAL', 'RENT', 'ELECTRICITY', 'COOKING', 'PARCEL', 'ADVANCE'];

  final _formKey = GlobalKey<FormState>();
  final _amountCtrl = TextEditingController();
  final _refCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  late String _memberId;
  String _method = 'UPI';
  String _bucket = 'GENERAL';
  bool _autoVerify = true;
  XFile? _proofFile;
  bool _isBusy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _memberId = widget.room.myMemberId;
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

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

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
              Text(
                widget.room.isManager
                    ? 'Record cash/UPI received from a roommate.'
                    : 'Your payment will be marked Pending until the Manager verifies it.',
                style: const TextStyle(fontSize: 13.5, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 14),
              if (_error != null) ...[
                ErrorBanner(message: _error!),
                const SizedBox(height: 12),
              ],
              if (widget.room.isManager) ...[
                const Text('Member', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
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
              ],
              AppTextField(
                label: 'Amount (₹)',
                controller: _amountCtrl,
                hint: 'e.g. 1500',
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
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: _buckets.map((b) {
                  final sel = b == _bucket;
                  return ChoiceChip(
                    label: Text(b),
                    selected: sel,
                    selectedColor: AppColors.advanceSoft,
                    labelStyle: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: sel ? AppColors.advance : AppColors.textSecondary,
                    ),
                    onSelected: (_) => setState(() => _bucket = b),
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
                hint: 'e.g. Partial payment for cooking',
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
                label: widget.room.isManager ? 'Save payment' : 'Submit payment',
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
  });

  final RoomDetail room;
  final int availableAdvancePaise;

  static Future<bool> show(
    BuildContext context, {
    required RoomDetail room,
    required int availableAdvancePaise,
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => RefundPayoutSheet(
        room: room,
        availableAdvancePaise: availableAdvancePaise,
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
  String _refundType = 'ADVANCE_WITHDRAWAL';
  String _method = 'UPI';
  bool _isBusy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _memberId = widget.room.myMemberId;
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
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
                widget.room.isManager
                    ? 'Return advance money or record a temporary cash payout.'
                    : 'Available advance credit: ${Money.formatPaise(widget.availableAdvancePaise)}',
                style: const TextStyle(fontSize: 13.5, color: AppColors.textSecondary),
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
