import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/bucket_style.dart';
import '../../../core/utils/money.dart';
import '../../../core/utils/whatsapp.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/status_pill.dart';
import '../../rooms/data/room_models.dart';
import '../data/ledger_repository.dart';
import '../data/room_life_models.dart';
import '../data/room_life_repository.dart';
import 'payment_refund_sheets.dart';

class MemberLedgerDetailScreen extends StatefulWidget {
  const MemberLedgerDetailScreen({
    super.key,
    required this.roomId,
    required this.memberId,
    required this.memberName,
    this.room,
    this.initialTab = 0,
    this.initialCategory,
    this.onChanged,
  });

  final String roomId;
  final String memberId;
  final String memberName;
  final RoomDetail? room;
  final int initialTab;
  final String? initialCategory;
  final Future<void> Function()? onChanged;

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

  Future<void> _refreshBoth() async {
    await _load();
    if (widget.onChanged != null) {
      await widget.onChanged!();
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
      length: 4,
      initialIndex: widget.initialTab.clamp(0, 3),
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
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Accounts'),
              Tab(text: 'Weekly'),
              Tab(text: 'By Month'),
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
                          _AccountsTab(
                            detail: detail,
                            room: widget.room,
                            avatarFullUrl: detail.avatarUrl != null
                                ? _resolveAvatarUrl(detail.avatarUrl!)
                                : null,
                            onWhatsApp: _sendWhatsApp,
                            onRefresh: _refreshBoth,
                          ),
                          _WeeklyTab(weeks: detail.weeklyCooking),
                          _MonthlyTab(rows: detail.monthlyBreakdown),
                          _StatementTab(
                            entries: detail.entries,
                            initialCategory: widget.initialCategory,
                          ),
                        ],
                      ),
      ),
    );
  }
}

class _AccountsTab extends StatefulWidget {
  const _AccountsTab({
    required this.detail,
    this.room,
    this.avatarFullUrl,
    required this.onWhatsApp,
    required this.onRefresh,
  });

  final MemberLedgerDetail detail;
  final RoomDetail? room;
  final String? avatarFullUrl;
  final VoidCallback onWhatsApp;
  final Future<void> Function() onRefresh;

  @override
  State<_AccountsTab> createState() => _AccountsTabState();
}

class _AccountsViewBucket {
  const _AccountsViewBucket({
    required this.bucket,
    required this.openingPaise,
    required this.chargesPaise,
    required this.verifiedPaymentsPaise,
    required this.verifiedRefundsPaise,
    required this.transfersOutPaise,
    required this.transfersInPaise,
    required this.netPaise,
  });

  final String bucket;
  final int openingPaise;
  final int chargesPaise;
  final int verifiedPaymentsPaise;
  final int verifiedRefundsPaise;
  final int transfersOutPaise;
  final int transfersInPaise;
  final int netPaise;

  String get balanceStatus =>
      netPaise > 0 ? 'OWES' : (netPaise < 0 ? 'ADVANCE_CREDIT' : 'SETTLED');
}

class _AccountsTabState extends State<_AccountsTab> {
  /// null = All Time (default so older unpaid dues are never hidden).
  String? _selectedMonth;

  @override
  Widget build(BuildContext context) {
    final detail = widget.detail;
    final room = widget.room;
    final avatarFullUrl = widget.avatarFullUrl;
    final s = detail.summary;

    final availableMonths = detail.monthlyBreakdown
        .map((m) => m.billingMonth)
        .toSet()
        .toList()
      ..sort((a, b) => b.compareTo(a));

    if (_selectedMonth != null && !availableMonths.contains(_selectedMonth)) {
      _selectedMonth = null;
    }

    final List<_AccountsViewBucket> viewBuckets;
    int totalOpening = 0;
    int totalCharged = 0;
    int totalPaid = 0;
    int totalRefunds = 0;
    int totalBucketDue = 0;
    int totalBucketAdv = 0;
    int netBalance = 0;

    if (_selectedMonth == null) {
      viewBuckets = s.bucketBalances
          .map((b) => _AccountsViewBucket(
                bucket: b.bucket,
                openingPaise: b.openingBalancePaise,
                chargesPaise: b.chargesPaise,
                verifiedPaymentsPaise: b.verifiedPaymentsPaise,
                verifiedRefundsPaise: b.verifiedRefundsPaise,
                transfersOutPaise: b.transfersOutPaise,
                transfersInPaise: b.transfersInPaise,
                netPaise: b.netBalancePaise,
              ))
          .toList();
      totalOpening = s.openingBalancePaise;
      totalCharged = s.totalChargedPaise;
      totalPaid = s.verifiedPaymentsPaise;
      totalRefunds = s.verifiedRefundsPaise;
      totalBucketDue = s.totalBucketDuePaise;
      totalBucketAdv = s.totalBucketAdvancePaise;
      netBalance = s.netBalancePaise;
    } else {
      final monthMap = <String, MemberMonthBucketSummary>{};
      for (final r in detail.monthlyBreakdown) {
        if (r.billingMonth == _selectedMonth) {
          monthMap[r.bucket] = r;
        }
      }
      viewBuckets = BucketStyle.allKeys.map((key) {
        final r = monthMap[key];
        final net = r?.netPaise ?? 0;
        totalOpening += r?.openingPaise ?? 0;
        totalCharged += r?.chargesPaise ?? 0;
        totalPaid += r?.verifiedPaymentsPaise ?? 0;
        totalRefunds += r?.verifiedRefundsPaise ?? 0;
        if (net > 0) totalBucketDue += net;
        if (net < 0) totalBucketAdv += net.abs();
        netBalance += net;
        return _AccountsViewBucket(
          bucket: key,
          openingPaise: r?.openingPaise ?? 0,
          chargesPaise: r?.chargesPaise ?? 0,
          verifiedPaymentsPaise: r?.verifiedPaymentsPaise ?? 0,
          verifiedRefundsPaise: r?.verifiedRefundsPaise ?? 0,
          transfersOutPaise: r?.transfersOutPaise ?? 0,
          transfersInPaise: r?.transfersInPaise ?? 0,
          netPaise: net,
        );
      }).toList();
    }

    final hasMixed = totalBucketDue > 0 && totalBucketAdv > 0;
    final balanceStatus =
        netBalance > 0 ? 'OWES' : (netBalance < 0 ? 'ADVANCE_CREDIT' : 'SETTLED');
    final (accent, statusLabel) = hasMixed
        ? (const Color(0xFF0F4C5C), 'Split Accounts')
        : switch (balanceStatus) {
            'OWES' => (AppColors.due, 'Owes Manager'),
            'ADVANCE_CREDIT' => (AppColors.advance, 'Advance Credit'),
            _ => (AppColors.settled, 'All Settled'),
          };
    final isManager = room?.isManager ?? false;
    final isSelf = room?.myMemberId == detail.memberId;
    final selectedMonthLabel =
        _selectedMonth == null ? 'All Time' : BucketStyle.formatMonth(_selectedMonth);
    final isAdvanceSelected =
        _selectedMonth != null && BucketStyle.isFutureMonth(_selectedMonth);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            if (availableMonths.isNotEmpty) ...[
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        label: const Text('All Time'),
                        selected: _selectedMonth == null,
                        selectedColor: AppColors.primarySoft,
                        onSelected: (_) => setState(() => _selectedMonth = null),
                      ),
                    ),
                    ...availableMonths.map((m) {
                      final sel = _selectedMonth == m;
                      final adv = BucketStyle.isFutureMonth(m);
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(BucketStyle.formatMonth(m)),
                          selected: sel,
                          selectedColor: adv ? AppColors.advanceSoft : AppColors.primarySoft,
                          onSelected: (_) => setState(() => _selectedMonth = m),
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ],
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
                    backgroundImage: avatarFullUrl != null ? NetworkImage(avatarFullUrl) : null,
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
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              '$statusLabel · $selectedMonthLabel'.toUpperCase(),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.9,
                              ),
                            ),
                            if (isAdvanceSelected)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                decoration: BoxDecoration(
                                  color: Colors.white24,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: const Text(
                                  'ADVANCE',
                                  style: TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.w800),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          hasMixed
                              ? 'Due ${Money.formatPaise(totalBucketDue)}'
                              : Money.formatPaise(netBalance.abs()),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.w800,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (hasMixed)
                          Text(
                            'Advance held: ${Money.formatPaise(totalBucketAdv)} (separate)',
                            style: const TextStyle(color: Color(0xFFBFDBFE), fontSize: 12.2, fontWeight: FontWeight.w600),
                          ),
                        if (detail.phone != null && detail.phone!.isNotEmpty)
                          Text(detail.phone!, style: const TextStyle(color: Colors.white70, fontSize: 12.2)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (room != null && (isManager || isSelf)) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () async {
                        if (await RecordPaymentSheet.show(
                          context,
                          room: room,
                          initialMemberId: detail.memberId,
                        )) {
                          await widget.onRefresh();
                        }
                      },
                      icon: const Icon(Icons.payments_outlined, size: 17),
                      label: const Text('Record Pay', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                  if (isManager) ...[
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          if (await TransferBucketSheet.show(
                            context,
                            room: room,
                            initialMemberId: detail.memberId,
                          )) {
                            await widget.onRefresh();
                          }
                        },
                        icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                        label: const Text('Transfer', style: TextStyle(fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ],
                ],
              ),
            ],
            const SizedBox(height: 18),
            Text(
              _selectedMonth == null
                  ? 'Separate category accounts (All Time)'
                  : 'Accounts for $selectedMonthLabel',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              _selectedMonth == null
                  ? 'Each category keeps its own balance so advance rent never settles cooking or electricity automatically.'
                  : 'Showing only charges, payments, refunds, and transfers assigned to $selectedMonthLabel.',
              style: const TextStyle(fontSize: 12.2, color: AppColors.textMuted),
            ),
            const SizedBox(height: 10),
            ...viewBuckets.map((b) {
              if (b.bucket == 'GENERAL' &&
                  b.netPaise == 0 &&
                  b.chargesPaise == 0 &&
                  b.verifiedPaymentsPaise == 0 &&
                  b.openingPaise == 0 &&
                  b.transfersInPaise == 0 &&
                  b.transfersOutPaise == 0) {
                return const SizedBox.shrink();
              }
              final meta = BucketStyle.of(b.bucket);
              final (color, statusTag) = switch (b.balanceStatus) {
                'OWES' => (AppColors.due, 'Due ${Money.formatPaise(b.netPaise)}'),
                'ADVANCE_CREDIT' => (AppColors.advance, 'Advance ${Money.formatPaise(b.netPaise.abs())}'),
                _ => (AppColors.settled, 'Settled'),
              };
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SectionCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(7),
                            decoration: BoxDecoration(
                              color: meta.softColor,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(meta.icon, size: 18, color: meta.color),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(meta.label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                          ),
                          Text(
                            statusTag,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: color,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 12,
                        runSpacing: 4,
                        children: [
                          if (b.openingPaise != 0)
                            Text('Opening: ${Money.formatPaise(b.openingPaise, showPlusSign: true)}',
                                style: const TextStyle(fontSize: 11.8, color: AppColors.textMuted)),
                          Text('Charged: ${Money.formatPaise(b.chargesPaise)}',
                              style: const TextStyle(fontSize: 11.8, color: AppColors.textSecondary)),
                          Text('Paid: ${Money.formatPaise(b.verifiedPaymentsPaise)}',
                              style: const TextStyle(fontSize: 11.8, color: AppColors.settled)),
                          if (b.verifiedRefundsPaise > 0)
                            Text('Refund: ${Money.formatPaise(b.verifiedRefundsPaise)}',
                                style: const TextStyle(fontSize: 11.8, color: AppColors.advance)),
                          if (b.transfersOutPaise > 0)
                            Text('Sent out: ${Money.formatPaise(b.transfersOutPaise)}',
                                style: const TextStyle(fontSize: 11.8, color: AppColors.warning)),
                          if (b.transfersInPaise > 0)
                            Text('Moved in: ${Money.formatPaise(b.transfersInPaise)}',
                                style: const TextStyle(fontSize: 11.8, color: AppColors.primary)),
                        ],
                      ),
                    ],
                  ),
                ),
              );
            }),
            const SizedBox(height: 8),
            SectionCard(
              child: Column(
                children: [
                  _LineItem(
                    label: '$selectedMonthLabel opening balance',
                    value: Money.formatPaise(totalOpening, showPlusSign: true),
                  ),
                  const Divider(height: 18),
                  _LineItem(label: '$selectedMonthLabel charged', value: Money.formatPaise(totalCharged)),
                  const Divider(height: 18),
                  _LineItem(
                    label: '$selectedMonthLabel verified paid',
                    value: '-${Money.formatPaise(totalPaid)}',
                    color: AppColors.settled,
                  ),
                  if (totalRefunds > 0) ...[
                    const Divider(height: 18),
                    _LineItem(
                      label: '$selectedMonthLabel refunds / payouts',
                      value: '+${Money.formatPaise(totalRefunds)}',
                      color: AppColors.advance,
                    ),
                  ],
                  if (_selectedMonth == null && s.pendingPaymentsPaise > 0) ...[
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
              onPressed: widget.onWhatsApp,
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

class _MonthlyTab extends StatelessWidget {
  const _MonthlyTab({required this.rows});
  final List<MemberMonthBucketSummary> rows;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return const EmptyState(
        icon: Icons.calendar_month_outlined,
        title: 'No monthly data yet',
        message: 'Month-by-month rent, advance rent, cooking, electricity, and parcel entries will appear here.',
      );
    }

    final grouped = <String, List<MemberMonthBucketSummary>>{};
    for (final r in rows) {
      grouped.putIfAbsent(r.billingMonth, () => []).add(r);
    }
    final months = grouped.keys.toList()..sort((a, b) => b.compareTo(a));

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: ListView.builder(
          padding: const EdgeInsets.all(18),
          itemCount: months.length,
          itemBuilder: (_, idx) {
            final monthKey = months[idx];
            final items = grouped[monthKey]!;
            final label = items.first.monthLabel;
            final isAdvance = items.first.isAdvanceMonth;
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                        const SizedBox(width: 8),
                        if (isAdvance) StatusPill.advance('ADVANCE MONTH'),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ...items.map((item) {
                      final meta = BucketStyle.of(item.bucket);
                      final netColor = item.netPaise > 0
                          ? AppColors.due
                          : (item.netPaise < 0 ? AppColors.advance : AppColors.settled);
                      final netLabel = item.netPaise > 0
                          ? 'Due ${Money.formatPaise(item.netPaise)}'
                          : (item.netPaise < 0
                              ? 'Adv ${Money.formatPaise(item.netPaise.abs())}'
                              : 'Settled');
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(meta.icon, size: 16, color: meta.color),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(meta.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                                ),
                                Text(
                                  netLabel,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                    color: netColor,
                                    fontFeatures: const [FontFeature.tabularFigures()],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              'Charged ${Money.formatPaise(item.chargesPaise)} · '
                              'Paid ${Money.formatPaise(item.verifiedPaymentsPaise)}'
                              '${item.verifiedRefundsPaise > 0 ? ' · Refund ${Money.formatPaise(item.verifiedRefundsPaise)}' : ''}'
                              '${item.transfersInPaise > 0 ? ' · In ${Money.formatPaise(item.transfersInPaise)}' : ''}'
                              '${item.transfersOutPaise > 0 ? ' · Out ${Money.formatPaise(item.transfersOutPaise)}' : ''}',
                              style: const TextStyle(fontSize: 11.8, color: AppColors.textMuted),
                            ),
                            if (item != items.last) const Divider(height: 16),
                          ],
                        ),
                      );
                    }),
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

class _StatementTab extends StatefulWidget {
  const _StatementTab({required this.entries, this.initialCategory});
  final List<MemberStatementItem> entries;
  final String? initialCategory;

  @override
  State<_StatementTab> createState() => _StatementTabState();
}

class _StatementTabState extends State<_StatementTab> {
  String? _selectedCategory;

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory;
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _selectedCategory == null
        ? widget.entries
        : widget.entries.where((e) => e.category.contains(_selectedCategory!)).toList();

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 680),
        child: Column(
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 6),
              child: Row(
                children: [null, ...BucketStyle.allKeys].map((cat) {
                  final sel = cat == _selectedCategory;
                  final label = cat == null ? 'All' : BucketStyle.of(cat).shortLabel;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: sel,
                      selectedColor: cat == null ? AppColors.primarySoft : BucketStyle.of(cat).softColor,
                      onSelected: (_) => setState(() => _selectedCategory = cat),
                    ),
                  );
                }).toList(),
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? const EmptyState(
                      icon: Icons.receipt_long_outlined,
                      title: 'No transactions',
                      message: 'No entries match this account filter yet.',
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
                      itemCount: filtered.length,
                      itemBuilder: (_, i) {
                        final e = filtered[i];
                        final voided = e.status == 'VOIDED' || e.status == 'REJECTED';
                        final isCredit = e.signedEffectPaise < 0;
                        final isTransfer = e.entryType == 'TRANSFER';
                        final meta = isTransfer ? null : BucketStyle.of(e.category);

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: SectionCard(
                            padding: const EdgeInsets.all(14),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color: isTransfer ? AppColors.primarySoft : meta!.softColor,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    isTransfer ? Icons.swap_horiz_rounded : meta!.icon,
                                    size: 18,
                                    color: isTransfer ? AppColors.primary : meta!.color,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        e.title,
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          decoration: voided ? TextDecoration.lineThrough : null,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Wrap(
                                        spacing: 6,
                                        runSpacing: 4,
                                        crossAxisAlignment: WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            Money.formatDate(e.date),
                                            style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                                          ),
                                          if (e.monthLabel != null && e.monthLabel!.isNotEmpty)
                                            StatusPill.neutral('For ${e.monthLabel}'),
                                          if (e.isAdvance) StatusPill.advance('ADVANCE'),
                                          if (isTransfer) StatusPill.brand('TRANSFER'),
                                        ],
                                      ),
                                      if (e.note != null && e.note!.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        Text(e.note!, style: const TextStyle(fontSize: 12.2, color: AppColors.textSecondary)),
                                      ],
                                      if (e.runningBalanceSummary != null &&
                                          e.runningBalanceSummary!.isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                          decoration: BoxDecoration(
                                            color: AppColors.surfaceMuted,
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: Text(
                                            e.runningBalanceSummary!,
                                            style: const TextStyle(
                                              fontSize: 11.2,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.textSecondary,
                                              fontFeatures: [FontFeature.tabularFigures()],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  isTransfer
                                      ? Money.formatPaise(e.memberSharePaise)
                                      : Money.formatPaise(e.signedEffectPaise, showPlusSign: true),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: voided
                                        ? AppColors.textMuted
                                        : isTransfer
                                            ? AppColors.primary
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
          ],
        ),
      ),
    );
  }
}
