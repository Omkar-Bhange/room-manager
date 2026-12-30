import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/status_pill.dart';
import '../../rooms/data/room_models.dart';
import '../data/room_life_models.dart';
import '../data/room_life_repository.dart';

class DutiesScreen extends StatefulWidget {
  const DutiesScreen({super.key, required this.room});
  final RoomDetail room;

  @override
  State<DutiesScreen> createState() => _DutiesScreenState();
}

class _DutiesScreenState extends State<DutiesScreen> {
  DutyBoard? _water;
  DutyBoard? _garbage;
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
        repo.getDutyBoard(widget.room.id, 'WATER'),
        repo.getDutyBoard(widget.room.id, 'GARBAGE'),
      ]);
      if (mounted) {
        setState(() {
          _water = results[0];
          _garbage = results[1];
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _markDone(String dutyType) async {
    try {
      final updated = await context.read<RoomLifeRepository>().markDutyDone(widget.room.id, dutyType);
      if (mounted) {
        setState(() {
          if (dutyType == 'WATER') {
            _water = updated;
          } else {
            _garbage = updated;
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$dutyType duty marked done! Queue rotated.')),
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _skipAbsent(String dutyType) async {
    try {
      final updated = await context.read<RoomLifeRepository>().skipDutyAbsent(
            widget.room.id,
            dutyType,
            moveAbsentToBack: false,
          );
      if (mounted) {
        setState(() {
          if (dutyType == 'WATER') {
            _water = updated;
          } else {
            _garbage = updated;
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Next roommate covered today! Absent person stays next.')),
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Room duties')),
      body: RefreshIndicator(
        onRefresh: _load,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 36),
                    children: [
                      if (_error != null) ...[
                        ErrorBanner(message: _error!, onDismiss: () => setState(() => _error = null)),
                        const SizedBox(height: 14),
                      ],
                      if (_water != null) ...[
                        _DutyCard(
                          board: _water!,
                          title: 'Water Duty',
                          icon: Icons.water_drop_outlined,
                          accent: AppColors.advance,
                          canAct: widget.room.isManager ||
                              _water!.currentTurn?.memberId == widget.room.myMemberId,
                          isMyTurn: _water!.currentTurn?.memberId == widget.room.myMemberId,
                          onDone: () => _markDone('WATER'),
                          onSkip: () => _skipAbsent('WATER'),
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (_garbage != null)
                        _DutyCard(
                          board: _garbage!,
                          title: 'Garbage Cleaning',
                          icon: Icons.delete_outline_rounded,
                          accent: AppColors.cooking,
                          canAct: widget.room.isManager ||
                              _garbage!.currentTurn?.memberId == widget.room.myMemberId,
                          isMyTurn: _garbage!.currentTurn?.memberId == widget.room.myMemberId,
                          onDone: () => _markDone('GARBAGE'),
                          onSkip: () => _skipAbsent('GARBAGE'),
                        ),
                    ],
                  ),
                ),
              ),
      ),
    );
  }
}

class _DutyCard extends StatelessWidget {
  const _DutyCard({
    required this.board,
    required this.title,
    required this.icon,
    required this.accent,
    required this.canAct,
    required this.isMyTurn,
    required this.onDone,
    required this.onSkip,
  });

  final DutyBoard board;
  final String title;
  final IconData icon;
  final Color accent;
  final bool canAct;
  final bool isMyTurn;
  final VoidCallback onDone;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final current = board.currentTurn;

    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800)),
                    Text(
                      '${board.scheduleLabel} · Next: ${Money.formatDate(board.nextDueDate)}',
                      style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (current != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: accent,
                    child: Text(
                      current.name.isNotEmpty ? current.name[0].toUpperCase() : '?',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Text('CURRENT TURN', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
                            if (isMyTurn) ...[
                              const SizedBox(width: 6),
                              StatusPill.warning('YOUR TURN'),
                            ],
                          ],
                        ),
                        Text(current.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (canAct)
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: onDone,
                      style: FilledButton.styleFrom(backgroundColor: accent),
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: const Text('Mark Done', style: TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: board.queue.length >= 2 ? onSkip : null,
                      icon: const Icon(Icons.skip_next_rounded, size: 18),
                      label: const Text('Absent? Next'),
                    ),
                  ),
                ],
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.lock_outline_rounded, size: 15, color: AppColors.textMuted),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        'Only ${current.name} or the Manager can update this turn.',
                        style: const TextStyle(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 14),
          const Text('Queue order', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: board.queue.asMap().entries.map((entry) {
              final idx = entry.key;
              final m = entry.value;
              return idx == 0
                  ? StatusPill.brand('${idx + 1}. ${m.name}')
                  : StatusPill.neutral('${idx + 1}. ${m.name}');
            }).toList(),
          ),
          if (board.recentLogs.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Divider(),
            const SizedBox(height: 8),
            const Text('Recent log', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
            const SizedBox(height: 6),
            ...board.recentLogs.take(4).map((l) => Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          l.status == 'DONE'
                              ? '${l.actualMemberName ?? l.scheduledMemberName} completed'
                              : '${l.scheduledMemberName} absent → ${l.actualMemberName ?? 'next'}',
                          style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(Money.formatDate(l.dutyDate), style: const TextStyle(fontSize: 11.5, color: AppColors.textMuted)),
                    ],
                  ),
                )),
          ],
        ],
      ),
    );
  }
}
