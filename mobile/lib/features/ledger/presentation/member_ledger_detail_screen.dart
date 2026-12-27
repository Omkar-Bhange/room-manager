import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/whatsapp.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/status_pill.dart';
import '../data/ledger_repository.dart';
import '../data/room_life_models.dart';
import '../data/room_life_repository.dart';

class MemberLedgerDetailScreen extends StatefulWidget {
  const MemberLedgerDetailScreen({
    super.key,
    required this.roomId,
    required this.memberId,
    required this.memberName,
  });

  final String roomId;
  final String memberId;
  final String memberName;

  @override
  State<MemberLedgerDetailScreen> createState() => _MemberLedgerDetailScreenState();
}

class _MemberLedgerDetailScreenState extends State<MemberLedgerDetailScreen> {
  MemberLedgerDetail? _detail;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    try {
      final d = await context.read<RoomLifeRepository>().getMemberLedgerDetail(
            widget.roomId,
            widget.memberId,
          );
      if (mounted) setState(() => _detail = d);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _sendWhatsApp() async {
    final detail = _detail;
    if (detail == null) return;
    try {
      final msg = await context
          .read<LedgerRepository>()
          .getMemberWhatsAppSummary(widget.roomId, widget.memberId);
      await openWhatsAppDirect(phone: detail.phone, message: msg);
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  String _resolveAvatarUrl(String url) =>
      url.startsWith('http') ? url : '${AppConfig.apiBaseUrl}$url';

  @override
  Widget build(BuildContext context) {
    final detail = _detail;

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(detail?.name ?? widget.memberName),
          actions: [
            if (detail != null)
              IconButton(
                tooltip: detail.phone != null ? 'Message on WhatsApp' : 'Share summary',
                icon: const Icon(Icons.chat_outlined, color: AppColors.settled),
                onPressed: _sendWhatsApp,
              ),
          ],
          bottom: const TabBar(
            labelColor: AppColors.primary,
            indicatorColor: AppColors.primary,
            tabs: [
              Tab(text: 'Summary'),
              Tab(text: 'Weekly'),
              Tab(text: 'Statement'),
            ],
          ),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Padding(
                    padding: const EdgeInsets.all(18),
                    child: ErrorBanner(message: _error!),
                  )
                : detail == null
                    ? const EmptyState(
                        icon: Icons.person_outline_rounded,
                        title: 'No ledger data',
                        message: 'Could not load this member ledger.',
                      )
                    : TabBarView(
                        children: [
                          _SummaryTab(
                            detail: detail,
                            avatarFullUrl: detail.avatarUrl != null
                                ? _resolveAvatarUrl(detail.avatarUrl!)
                                : null,
                            onWhatsApp: _sendWhatsApp,
                          ),
                          _WeeklyTab(weeks: detail.weeklyCooking),
                          _StatementTab(entries: detail.entries),
                        ],
                      ),
      ),
    );
  }
}

class _SummaryTab extends StatelessWidget {
  const _SummaryTab({
    required this.detail,
    this.avatarFullUrl,
    required this.onWhatsApp,
  });

  final MemberLedgerDetail detail;
  final String? avatarFullUrl;
  final VoidCallback onWhatsApp;

  @override
  Widget build(BuildContext context) {
    final s = detail.summary;
    final (accent, statusLabel) = switch (s.balanceStatus) {
      'OWES' => (AppColors.due, 'Owes Manager'),
      'ADVANCE_CREDIT' => (AppColors.advance, 'Advance Credit'),
      _ => (AppColors.settled, 'All Settled'),
    };

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [AppColors.midnight, accent],
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: Colors.white24,
                    backgroundImage: avatarFullUrl != null ? NetworkImage(avatarFullUrl!) : null,
                    child: avatarFullUrl == null
                        ? Text(
                            detail.name.isNotEmpty ? detail.name[0].toUpperCase() : '?',
                            style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800),
                          )
                        : null,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(statusLabel.toUpperCase(),
                            style: const TextStyle(color: Colors.white70, fontSize: 11, fontWeight: FontWeight.w700, letterSpacing: 1)),
                        const SizedBox(height: 4),
                        Text(
                          Money.formatPaise(s.netBalancePaise.abs()),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (detail.phone != null && detail.phone!.isNotEmpty)
                          Text(detail.phone!, style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SectionCard(
              child: Column(
                children: [
                  _LineItem(label: 'Opening balance', value: Money.formatPaise(s.openingBalancePaise, showPlusSign: true)),
                  const Divider(height: 18),
                  _LineItem(label: 'Room rent', value: Money.formatPaise(s.rentChargesPaise)),
                  const Divider(height: 18),
                  _LineItem(label: 'Electricity bill', value: Money.formatPaise(s.electricityChargesPaise)),
                  const Divider(height: 18),
                  _LineItem(label: 'Cooking group', value: Money.formatPaise(s.cookingChargesPaise)),
                  const Divider(height: 18),
                  _LineItem(label: 'Daily parcel', value: Money.formatPaise(s.parcelChargesPaise)),
                  if (s.otherChargesPaise > 0) ...[
                    const Divider(height: 18),
                    _LineItem(label: 'Other', value: Money.formatPaise(s.otherChargesPaise)),
                  ],
                  const Divider(height: 20),
                  _LineItem(
                    label: 'Total verified paid',
                    value: '-${Money.formatPaise(s.verifiedPaymentsPaise)}',
                    color: AppColors.settled,
                  ),
                  if (s.verifiedRefundsPaise > 0) ...[
                    const Divider(height: 18),
                    _LineItem(
                      label: 'Advance refunds / payouts',
                      value: '+${Money.formatPaise(s.verifiedRefundsPaise)}',
                      color: AppColors.advance,
                    ),
                  ],
                  if (s.pendingPaymentsPaise > 0) ...[
                    const Divider(height: 18),
                    _LineItem(
                      label: 'Pending approval',
                      value: Money.formatPaise(s.pendingPaymentsPaise),
                      color: AppColors.warning,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onWhatsApp,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.settled,
                minimumSize: const Size.fromHeight(50),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.chat_rounded),
              label: Text(
                detail.phone != null && detail.phone!.isNotEmpty
                    ? 'Send summary on WhatsApp'
                    : 'Share summary',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LineItem extends StatelessWidget {
  const _LineItem({required this.label, required this.value, this.color});
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 14, color: AppColors.textSecondary)),
        Text(
          value,
          style: TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w700,
            color: color ?? AppColors.textPrimary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

class _WeeklyTab extends StatelessWidget {
  const _WeeklyTab({required this.weeks});
  final List<MemberWeekSummary> weeks;

  @override
  Widget build(BuildContext context) {
    if (weeks.isEmpty) {
      return const EmptyState(
        icon: Icons.restaurant_outlined,
        title: 'No weekly cooking yet',
        message: 'Weekly cooking charges and out-of-pocket credits for this member will appear here.',
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: ListView.builder(
          padding: const EdgeInsets.all(18),
          itemCount: weeks.length,
          itemBuilder: (_, i) {
            final w = weeks[i];
            final range = '${DateFormat('d MMM').format(w.weekStart)} – ${DateFormat('d MMM').format(w.weekEnd)}';
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(range, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                        StatusPill.neutral('${w.itemCount} items'),
                      ],
                    ),
                    const SizedBox(height: 10),
                    _LineItem(label: 'Charged share', value: Money.formatPaise(w.chargedPaise)),
                    if (w.outOfPocketCreditPaise > 0) ...[
                      const SizedBox(height: 6),
                      _LineItem(
                        label: 'Bought out-of-pocket credit',
                        value: '-${Money.formatPaise(w.outOfPocketCreditPaise)}',
                        color: AppColors.settled,
                      ),
                    ],
                    const Divider(height: 16),
                    _LineItem(
                      label: 'Net this week',
                      value: Money.formatPaise(w.netWeekPaise, showPlusSign: true),
                      color: w.netWeekPaise > 0 ? AppColors.due : AppColors.advance,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _StatementTab extends StatelessWidget {
  const _StatementTab({required this.entries});
  final List<MemberStatementItem> entries;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return const EmptyState(
        icon: Icons.receipt_long_outlined,
        title: 'No transactions yet',
        message: 'Every opening balance, share, payment, and refund will appear here.',
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: ListView.builder(
          padding: const EdgeInsets.all(18),
          itemCount: entries.length,
          itemBuilder: (_, i) {
            final e = entries[i];
            final voided = e.status == 'VOIDED' || e.status == 'REJECTED';
            final isCredit = e.signedEffectPaise < 0;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SectionCard(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            e.title,
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              decoration: voided ? TextDecoration.lineThrough : null,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${Money.formatDate(e.date)} · ${e.category}'
                            '${e.entryType == 'EXPENSE' ? ' · Bill ${Money.formatPaise(e.totalBillPaise)} ÷ ${e.splitCount}' : ''}',
                            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                          ),
                          if (e.note != null && e.note!.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(e.note!, style: const TextStyle(fontSize: 12.2, color: AppColors.textSecondary)),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      Money.formatPaise(e.signedEffectPaise, showPlusSign: true),
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: voided
                            ? AppColors.textMuted
                            : (isCredit ? AppColors.settled : AppColors.textPrimary),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
