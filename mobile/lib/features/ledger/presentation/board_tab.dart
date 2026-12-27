import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/status_pill.dart';
import '../../rooms/data/room_models.dart';
import '../data/room_life_models.dart';
import '../data/room_life_repository.dart';

class NoticeBoardAndPollsScreen extends StatefulWidget {
  const NoticeBoardAndPollsScreen({super.key, required this.room});
  final RoomDetail room;

  @override
  State<NoticeBoardAndPollsScreen> createState() => _NoticeBoardAndPollsScreenState();
}

class _NoticeBoardAndPollsScreenState extends State<NoticeBoardAndPollsScreen> {
  List<RoomNotice> _notices = const [];
  List<RoomPoll> _polls = const [];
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
      final repo = context.read<RoomLifeRepository>();
      final results = await Future.wait([
        repo.listNotices(widget.room.id),
        repo.listPolls(widget.room.id),
      ]);
      if (mounted) {
        setState(() {
          _notices = results[0] as List<RoomNotice>;
          _polls = results[1] as List<RoomPoll>;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _remainingLabel(DateTime expiresAt) {
    final diff = expiresAt.difference(DateTime.now());
    if (diff.isNegative) return 'Expired';
    if (diff.inHours >= 1) return 'Expires in ${diff.inHours}h';
    return 'Expires in ${diff.inMinutes.clamp(1, 59)}m';
  }

  Future<void> _showPostNoticeDialog() async {
    final ctrl = TextEditingController();
    final repo = context.read<RoomLifeRepository>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Post 24-hour notice'),
        content: TextField(
          controller: ctrl,
          maxLines: 3,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'e.g. Going home till Tuesday / Gas almost over'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text('Post'),
          ),
        ],
      ),
    );
    final text = ctrl.text.trim();
    ctrl.dispose();
    if (ok == true && text.isNotEmpty) {
      try {
        await repo.postNotice(widget.room.id, text);
        await _load();
      } on ApiException catch (e) {
        if (mounted) setState(() => _error = e.message);
      }
    }
  }

  Future<void> _showCreatePollDialog() async {
    final qCtrl = TextEditingController();
    final opt1 = TextEditingController(text: 'Yes / Coming');
    final opt2 = TextEditingController(text: 'No / Not coming');
    final opt3 = TextEditingController();
    final repo = context.read<RoomLifeRepository>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create room poll'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: qCtrl,
                decoration: const InputDecoration(labelText: 'Question', hintText: 'e.g. Cricket at 5 PM?'),
              ),
              const SizedBox(height: 10),
              TextField(controller: opt1, decoration: const InputDecoration(labelText: 'Option 1')),
              const SizedBox(height: 8),
              TextField(controller: opt2, decoration: const InputDecoration(labelText: 'Option 2')),
              const SizedBox(height: 8),
              TextField(controller: opt3, decoration: const InputDecoration(labelText: 'Option 3 (optional)')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text('Create'),
          ),
        ],
      ),
    );
    final question = qCtrl.text.trim();
    final options = [opt1.text.trim(), opt2.text.trim(), opt3.text.trim()]
        .where((s) => s.isNotEmpty)
        .toList();
    qCtrl.dispose();
    opt1.dispose();
    opt2.dispose();
    opt3.dispose();
    if (ok == true && question.isNotEmpty && options.length >= 2) {
      try {
        await repo.createPoll(
          roomId: widget.room.id,
          question: question,
          options: options,
          allowMultiple: false,
        );
        await _load();
      } on ApiException catch (e) {
        if (mounted) setState(() => _error = e.message);
      }
    }
  }

  Future<void> _vote(RoomPoll poll, String optionId) async {
    try {
      await context.read<RoomLifeRepository>().votePoll(widget.room.id, poll.id, [optionId]);
      await _load();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Board & polls'),
          bottom: const TabBar(
            labelColor: AppColors.primary,
            indicatorColor: AppColors.primary,
            tabs: [
              Tab(text: '24h Notices'),
              Tab(text: 'Polls'),
            ],
          ),
        ),
        floatingActionButton: Builder(
          builder: (ctx) => FloatingActionButton.extended(
            onPressed: () {
              final tab = DefaultTabController.of(ctx).index;
              if (tab == 0) {
                _showPostNoticeDialog();
              } else {
                _showCreatePollDialog();
              }
            },
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.add_rounded),
            label: const Text('New', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(
                children: [
                  RefreshIndicator(
                    onRefresh: _load,
                    child: _notices.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 80),
                              EmptyState(
                                icon: Icons.campaign_outlined,
                                title: 'No active notices',
                                message: 'Anyone in the room can post a quick message — it automatically disappears after 24 hours.',
                              ),
                            ],
                          )
                        : Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 680),
                              child: ListView(
                                padding: const EdgeInsets.fromLTRB(18, 12, 18, 100),
                                children: [
                                  if (_error != null) ...[
                                    ErrorBanner(message: _error!),
                                    const SizedBox(height: 12),
                                  ],
                                  ..._notices.map(
                                    (n) => Padding(
                                      padding: const EdgeInsets.only(bottom: 12),
                                      child: SectionCard(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Expanded(
                                                  child: Text(n.authorName, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700)),
                                                ),
                                                StatusPill.warning(_remainingLabel(n.expiresAt)),
                                                if (n.canDelete)
                                                  IconButton(
                                                    icon: const Icon(Icons.delete_outline_rounded, size: 18, color: AppColors.textMuted),
                                                    onPressed: () async {
                                                      await context.read<RoomLifeRepository>().deleteNotice(widget.room.id, n.id);
                                                      await _load();
                                                    },
                                                  ),
                                              ],
                                            ),
                                            const SizedBox(height: 6),
                                            Text(n.message, style: const TextStyle(fontSize: 14.5, height: 1.4)),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                  ),
                  RefreshIndicator(
                    onRefresh: _load,
                    child: _polls.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 80),
                              EmptyState(
                                icon: Icons.poll_outlined,
                                title: 'No polls yet',
                                message: 'Start a WhatsApp-style poll for cricket, dinner plans, or room decisions.',
                              ),
                            ],
                          )
                        : Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 680),
                              child: ListView(
                                padding: const EdgeInsets.fromLTRB(18, 12, 18, 100),
                                children: _polls.map((poll) {
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 12),
                                    child: SectionCard(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(poll.question, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                                              ),
                                              if (poll.closed) StatusPill.neutral('Closed'),
                                            ],
                                          ),
                                          const SizedBox(height: 3),
                                          Text(
                                            'By ${poll.createdByName} · ${poll.totalVotes} vote(s)',
                                            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                                          ),
                                          const SizedBox(height: 12),
                                          ...poll.options.map((opt) {
                                            final selected = poll.myVotedOptionIds.contains(opt.id);
                                            final ratio = poll.totalVotes > 0 ? opt.voteCount / poll.totalVotes : 0.0;
                                            return Padding(
                                              padding: const EdgeInsets.only(bottom: 8),
                                              child: InkWell(
                                                onTap: poll.closed ? null : () => _vote(poll, opt.id),
                                                borderRadius: BorderRadius.circular(12),
                                                child: Container(
                                                  padding: const EdgeInsets.all(10),
                                                  decoration: BoxDecoration(
                                                    borderRadius: BorderRadius.circular(12),
                                                    border: Border.all(
                                                      color: selected ? AppColors.primary : AppColors.border,
                                                      width: selected ? 1.5 : 1,
                                                    ),
                                                  ),
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Row(
                                                        children: [
                                                          Icon(
                                                            selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                                                            size: 18,
                                                            color: selected ? AppColors.primary : AppColors.textMuted,
                                                          ),
                                                          const SizedBox(width: 8),
                                                          Expanded(
                                                            child: Text(opt.text, style: const TextStyle(fontWeight: FontWeight.w600)),
                                                          ),
                                                          Text('${opt.voteCount}', style: const TextStyle(fontWeight: FontWeight.w800)),
                                                        ],
                                                      ),
                                                      const SizedBox(height: 6),
                                                      ClipRRect(
                                                        borderRadius: BorderRadius.circular(999),
                                                        child: LinearProgressIndicator(
                                                          value: ratio,
                                                          minHeight: 6,
                                                          backgroundColor: AppColors.surfaceMuted,
                                                          color: selected ? AppColors.primary : AppColors.textMuted.withValues(alpha: 0.45),
                                                        ),
                                                      ),
                                                      if (opt.voterNames.isNotEmpty) ...[
                                                        const SizedBox(height: 4),
                                                        Text(
                                                          opt.voterNames.join(', '),
                                                          style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted),
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            );
                                          }),
                                        ],
                                      ),
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ),
                  ),
                ],
              ),
      ),
    );
  }
}
