import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/error_banner.dart';
import '../../rooms/data/room_models.dart';
import '../data/opening_balance_models.dart';
import '../data/opening_balance_repository.dart';

class OpeningBalanceSheet extends StatefulWidget {
  const OpeningBalanceSheet({
    super.key,
    required this.roomId,
    required this.members,
    required this.repository,
    this.existing,
  });

  final String roomId;
  final List<RoomMember> members;
  final OpeningBalanceRepository repository;
  final OpeningBalanceEntry? existing;

  static Future<bool> show(
    BuildContext context, {
    required String roomId,
    required List<RoomMember> members,
    required OpeningBalanceRepository repository,
    OpeningBalanceEntry? existing,
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => OpeningBalanceSheet(
        roomId: roomId,
        members: members,
        repository: repository,
        existing: existing,
      ),
    );
    return result ?? false;
  }

  @override
  State<OpeningBalanceSheet> createState() => _OpeningBalanceSheetState();
}

class _OpeningBalanceSheetState extends State<OpeningBalanceSheet> {
  static const _categories = ['GENERAL', 'RENT', 'ELECTRICITY', 'COOKING', 'PARCEL'];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountCtrl;
  late final TextEditingController _noteCtrl;

  late String _selectedMemberId;
  late String _category;
  late bool _isAdvance;
  late DateTime _asOfDate;
  bool _isBusy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    _selectedMemberId = ex?.memberId ?? widget.members.first.id;
    _category = ex?.category ?? 'GENERAL';
    _isAdvance = ex != null && ex.amountPaise < 0;
    _asOfDate = ex?.asOfDate ?? DateTime.now();
    _amountCtrl = TextEditingController(
      text: ex == null ? '' : (ex.amountPaise.abs() / 100.0).toStringAsFixed(2),
    );
    _noteCtrl = TextEditingController(text: ex?.note ?? '');
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _asOfDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) {
      setState(() => _asOfDate = picked);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final absPaise = Money.parseRupeesToPaise(_amountCtrl.text);
    if (absPaise == null || absPaise <= 0) return;

    final signedPaise = _isAdvance ? -absPaise : absPaise;
    setState(() {
      _isBusy = true;
      _error = null;
    });

    try {
      if (widget.existing == null) {
        await widget.repository.create(
          roomId: widget.roomId,
          memberId: _selectedMemberId,
          category: _category,
          amountPaise: signedPaise,
          asOfDate: _asOfDate,
          note: _noteCtrl.text,
        );
      } else {
        await widget.repository.update(
          roomId: widget.roomId,
          id: widget.existing!.id,
          category: _category,
          amountPaise: signedPaise,
          asOfDate: _asOfDate,
          note: _noteCtrl.text,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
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
              const SizedBox(height: 18),
              Text(
                isEdit ? 'Edit opening balance' : 'Set opening balance',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 4),
              const Text(
                'Carry over existing dues or advance deposits from before starting the app.',
                style: TextStyle(fontSize: 13.5, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              if (_error != null) ...[
                ErrorBanner(message: _error!),
                const SizedBox(height: 12),
              ],
              if (!isEdit) ...[
                const Text(
                  'Member',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  initialValue: _selectedMemberId,
                  items: widget.members
                      .map((m) => DropdownMenuItem(value: m.id, child: Text(m.name)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _selectedMemberId = v);
                  },
                ),
                const SizedBox(height: 14),
              ],
              Row(
                children: [
                  Expanded(
                    child: _DirectionButton(
                      label: '+ Member owes',
                      selected: !_isAdvance,
                      color: AppColors.due,
                      bg: AppColors.dueSoft,
                      onTap: () => setState(() => _isAdvance = false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _DirectionButton(
                      label: '− Advance credit',
                      selected: _isAdvance,
                      color: AppColors.advance,
                      bg: AppColors.advanceSoft,
                      onTap: () => setState(() => _isAdvance = true),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              AppTextField(
                label: 'Amount (₹)',
                controller: _amountCtrl,
                hint: 'e.g. 2400',
                prefixIcon: Icons.currency_rupee_rounded,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: (v) {
                  final p = Money.parseRupeesToPaise(v ?? '');
                  if (p == null || p <= 0) return 'Enter a valid amount greater than 0';
                  return null;
                },
              ),
              const SizedBox(height: 14),
              const Text(
                'Category',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _categories.map((cat) {
                  final selected = cat == _category;
                  return ChoiceChip(
                    label: Text(cat),
                    selected: selected,
                    selectedColor: AppColors.primarySoft,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: selected ? AppColors.primaryDark : AppColors.textSecondary,
                    ),
                    onSelected: (_) => setState(() => _category = cat),
                  );
                }).toList(),
              ),
              const SizedBox(height: 14),
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(14),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.calendar_today_outlined, size: 18, color: AppColors.textMuted),
                      const SizedBox(width: 10),
                      Text(
                        'As of ${Money.formatDate(_asOfDate)}',
                        style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              AppTextField(
                label: 'Audit note',
                controller: _noteCtrl,
                hint: 'e.g. Pending Nov cooking + Dec rent advance',
                maxLines: 2,
                validator: (v) => (v ?? '').trim().isEmpty ? 'Add a short note for clarity' : null,
              ),
              const SizedBox(height: 18),
              AppButton(
                label: isEdit ? 'Save changes' : 'Save opening balance',
                onPressed: _submit,
                isLoading: _isBusy,
                icon: Icons.check_rounded,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DirectionButton extends StatelessWidget {
  const _DirectionButton({
    required this.label,
    required this.selected,
    required this.color,
    required this.bg,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color color;
  final Color bg;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: selected ? bg : AppColors.surfaceMuted,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? color : Colors.transparent, width: 1.4),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: selected ? color : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
