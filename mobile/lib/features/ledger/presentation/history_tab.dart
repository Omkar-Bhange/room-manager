import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/bucket_style.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/status_pill.dart';
import '../../rooms/data/room_models.dart';
import '../data/ledger_models.dart';
import '../data/ledger_repository.dart';
import '../state/ledger_controller.dart';
import 'payment_refund_sheets.dart';

class HistoryTab extends StatefulWidget {
  const HistoryTab({super.key, required this.room, required this.onRefresh});

  final RoomDetail room;
  final Future<void> Function() onRefresh;

  @override
  State<HistoryTab> createState() => _HistoryTabState();
}

class _HistoryTabState extends State<HistoryTab> {
  static const _filters = [null, 'EXPENSE', 'PAYMENT', 'TRANSFER', 'REFUND', 'OPENING_BALANCE'];
  late bool _onlyMine;
  String? _selectedType;

  @override
  void initState() {
    super.initState();
    // Roommates default to their own history; Manager defaults to full room history.
    _onlyMine = !widget.room.isManager;
    if (_onlyMine) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _applyFilter(_selectedType);
      });
    }
  }

  Future<void> _setScope(bool onlyMine) async {
    if (_onlyMine == onlyMine) return;
    setState(() => _onlyMine = onlyMine);
    await _applyFilter(_selectedType);
  }

  Future<void> _applyFilter(String? type) async {
    setState(() => _selectedType = type);
    await context.read<LedgerController>().loadTimelineFiltered(
          widget.room.id,
          memberId: _onlyMine ? widget.room.myMemberId : null,
          type: type,
        );
  }

  Future<void> _voidEntry(LedgerTimelineEntry entry) async {
    final reason = await promptRequiredReason(
      context,
      title: 'Void ${entry.entryType.toLowerCase()}',
      hint: 'e.g. Duplicate entry',
      confirmLabel: 'Void',
    );
    if (reason == null || !mounted) return;
    final repo = context.read<LedgerRepository>();
    try {
      switch (entry.entryType) {
        case 'EXPENSE':
          await repo.voidExpense(widget.room.id, entry.id, reason);
        case 'PAYMENT':
          await repo.voidPayment(widget.room.id, entry.id, reason);
        case 'REFUND':
          await repo.voidRefund(widget.room.id, entry.id, reason);
        case 'TRANSFER':
          await repo.voidTransfer(widget.room.id, entry.id, reason);
        default:
          return;
      }
      await widget.onRefresh();
      await _applyFilter(_selectedType);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Entry voided with audit log')));
      }
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = context.watch<LedgerController>().timeline;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 2),
              child: Row(
                children: [
                  Expanded(
                    child: SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment<bool>(
                          value: true,
                          label: Text('My History'),
                          icon: Icon(Icons.person_outline_rounded, size: 17),
                        ),
                        ButtonSegment<bool>(
                          value: false,
                          label: Text('All Room'),
                          icon: Icon(Icons.groups_outlined, size: 17),
                        ),
                      ],
                      selected: {_onlyMine},
                      onSelectionChanged: (s) => _setScope(s.first),
                    ),
                  ),
                ],
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 6),
              child: Row(
                children: _filters.map((type) {
                  final label = type == null ? 'All' : type.replaceAll('_', ' ');
                  final sel = type == _selectedType;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: sel,
                      selectedColor: AppColors.primarySoft,
                      onSelected: (_) => _applyFilter(type),
                    ),
                  );
                }).toList(),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  await widget.onRefresh();
                  await _applyFilter(_selectedType);
                },
                child: items.isEmpty
                    ? ListView(
                        children: const [
                          SizedBox(height: 80),
                          EmptyState(
                            icon: Icons.receipt_long_outlined,
                            title: 'No entries yet',
                            message: 'Opening balances, expenses, payments, transfers, and refunds will appear here chronologically.',
                          ),
                        ],
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(18, 8, 18, 100),
                        itemCount: items.length,
                        itemBuilder: (_, idx) {
                          final item = items[idx];
                          final isVoided = item.status == 'VOIDED' || item.status == 'REJECTED';
                          final isPayment = item.entryType == 'PAYMENT';
                          final isTransfer = item.entryType == 'TRANSFER';
                          final meta = isTransfer ? null : BucketStyle.of(item.categoryOrSubType);
                          final canVoid = widget.room.isManager &&
                              !isVoided &&
                              item.entryType != 'OPENING_BALANCE';

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: SectionCard(
                              padding: const EdgeInsets.all(14),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    width: 40,
                                    height: 40,
                                    decoration: BoxDecoration(
                                      color: isTransfer
                                          ? AppColors.primarySoft
                                          : isPayment
                                              ? AppColors.settledSoft
                                              : meta!.softColor,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Icon(
                                      switch (item.entryType) {
                                        'PAYMENT' => Icons.arrow_downward_rounded,
                                        'REFUND' => Icons.currency_exchange_rounded,
                                        'TRANSFER' => Icons.swap_horiz_rounded,
                                        'OPENING_BALANCE' => Icons.account_balance_outlined,
                                        _ => meta!.icon,
                                      },
                                      size: 20,
                                      color: isTransfer
                                          ? AppColors.primary
                                          : isPayment
                                              ? AppColors.settled
                                              : meta!.color,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          item.title,
                                          style: TextStyle(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w700,
                                            decoration: isVoided ? TextDecoration.lineThrough : null,
                                          ),
                                        ),
                                        const SizedBox(height: 3),
                                        Text(
                                          '${item.memberName ?? 'All selected'} · ${Money.formatDate(item.occurredAt.toLocal())}',
                                          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                                        ),
                                        if (item.note != null && item.note!.isNotEmpty) ...[
                                          const SizedBox(height: 4),
                                          Text(item.note!, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                                        ],
                                        const SizedBox(height: 6),
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 4,
                                          children: [
                                            StatusPill.neutral(
                                              isTransfer
                                                  ? 'TRANSFER'
                                                  : meta!.shortLabel,
                                            ),
                                            if (item.monthLabel != null && item.monthLabel!.isNotEmpty)
                                              StatusPill.neutral('For ${item.monthLabel}'),
                                            if (item.isAdvance) StatusPill.advance('ADVANCE'),
                                            if (item.status == 'PENDING')
                                              StatusPill.warning('PENDING')
                                            else if (isVoided)
                                              StatusPill.due(item.status)
                                            else
                                              StatusPill.settled(item.status),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        Money.formatPaise(item.amountPaise),
                                        style: TextStyle(
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w800,
                                          color: isVoided
                                              ? AppColors.textMuted
                                              : isTransfer
                                                  ? AppColors.primary
                                                  : (isPayment ? AppColors.settled : AppColors.textPrimary),
                                          fontFeatures: const [FontFeature.tabularFigures()],
                                        ),
                                      ),
                                      if (canVoid)
                                        TextButton(
                                          onPressed: () => _voidEntry(item),
                                          style: TextButton.styleFrom(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 0),
                                            minimumSize: const Size(0, 28),
                                            foregroundColor: AppColors.due,
                                          ),
                                          child: const Text('Void', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
