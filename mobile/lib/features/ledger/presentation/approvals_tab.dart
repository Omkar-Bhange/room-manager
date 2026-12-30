import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/bucket_style.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/status_pill.dart';
import '../data/ledger_repository.dart';
import '../state/ledger_controller.dart';
import 'payment_refund_sheets.dart';

class ApprovalsTab extends StatelessWidget {
  const ApprovalsTab({super.key, required this.roomId, required this.onRefresh});

  final String roomId;
  final Future<void> Function() onRefresh;

  Future<void> _handleAction(BuildContext context, Future<void> Function() action, String okMsg) async {
    try {
      await action();
      await onRefresh();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(okMsg)));
      }
    } on ApiException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ledger = context.watch<LedgerController>();
    final repo = context.read<LedgerRepository>();
    final payments = ledger.pendingPayments;
    final refunds = ledger.pendingRefunds;

    if (payments.isEmpty && refunds.isEmpty) {
      return RefreshIndicator(
        onRefresh: onRefresh,
        child: ListView(
          children: const [
            SizedBox(height: 80),
            EmptyState(
              icon: Icons.verified_outlined,
              title: 'All caught up',
              message: 'No pending payments or advance withdrawal requests waiting for approval.',
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 100),
            children: [
              if (payments.isNotEmpty) ...[
                Text('Pending payments (${payments.length})', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 10),
                ...payments.map(
                  (p) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SectionCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(p.memberName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                              ),
                              Text(
                                Money.formatPaise(p.amountPaise),
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.settled,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              StatusPill.warning('PAYMENT'),
                              StatusPill.neutral(p.method),
                              StatusPill.brand(BucketStyle.of(p.bucket).label),
                              if (p.billingMonth != null && p.billingMonth!.isNotEmpty)
                                StatusPill.neutral('For ${BucketStyle.formatMonth(p.billingMonth)}'),
                              if (BucketStyle.isFutureMonth(p.billingMonth))
                                StatusPill.advance('ADVANCE'),
                            ],
                          ),
                          if (p.transactionRef != null) ...[
                            const SizedBox(height: 6),
                            Text('Ref: ${p.transactionRef}', style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                          ],
                          if (p.note != null) ...[
                            const SizedBox(height: 4),
                            Text(p.note!, style: const TextStyle(fontSize: 13)),
                          ],
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () async {
                                    final reason = await promptRequiredReason(
                                      context,
                                      title: 'Reject payment',
                                      hint: 'e.g. Not received in bank yet',
                                      confirmLabel: 'Reject',
                                    );
                                    if (reason != null && context.mounted) {
                                      await _handleAction(
                                        context,
                                        () => repo.rejectPayment(roomId, p.id, reason),
                                        'Payment rejected',
                                      );
                                    }
                                  },
                                  icon: const Icon(Icons.close_rounded, size: 17, color: AppColors.due),
                                  label: const Text('Reject', style: TextStyle(color: AppColors.due)),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: FilledButton.icon(
                                  onPressed: () => _handleAction(
                                    context,
                                    () => repo.verifyPayment(roomId, p.id),
                                    'Payment verified!',
                                  ),
                                  style: FilledButton.styleFrom(backgroundColor: AppColors.settled),
                                  icon: const Icon(Icons.check_rounded, size: 17),
                                  label: const Text('Verify'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              if (refunds.isNotEmpty) ...[
                Text('Advance withdrawals (${refunds.length})', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 10),
                ...refunds.map(
                  (r) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: SectionCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(r.memberName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                              ),
                              Text(
                                Money.formatPaise(r.amountPaise),
                                style: const TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.advance,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              StatusPill.advance('TAKE BACK'),
                              StatusPill.brand(BucketStyle.of(r.bucket).label),
                              if (r.billingMonth != null && r.billingMonth!.isNotEmpty)
                                StatusPill.neutral('For ${BucketStyle.formatMonth(r.billingMonth)}'),
                              StatusPill.neutral(r.method),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text('Reason: ${r.reason}', style: const TextStyle(fontSize: 13)),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: () async {
                                    final reason = await promptRequiredReason(
                                      context,
                                      title: 'Reject withdrawal',
                                      hint: 'e.g. Pending rent adjustment',
                                      confirmLabel: 'Reject',
                                    );
                                    if (reason != null && context.mounted) {
                                      await _handleAction(
                                        context,
                                        () => repo.rejectRefund(roomId, r.id, reason),
                                        'Withdrawal rejected',
                                      );
                                    }
                                  },
                                  icon: const Icon(Icons.close_rounded, size: 17, color: AppColors.due),
                                  label: const Text('Reject', style: TextStyle(color: AppColors.due)),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: FilledButton.icon(
                                  onPressed: () => _handleAction(
                                    context,
                                    () => repo.verifyRefund(roomId, r.id),
                                    'Refund verified!',
                                  ),
                                  style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
                                  icon: const Icon(Icons.check_rounded, size: 17),
                                  label: const Text('Approve'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
