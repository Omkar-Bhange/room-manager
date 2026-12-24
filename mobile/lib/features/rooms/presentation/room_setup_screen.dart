import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/section_card.dart';
import '../../../core/widgets/status_pill.dart';
import '../data/room_models.dart';
import '../state/room_controller.dart';

class RoomSetupScreen extends StatelessWidget {
  const RoomSetupScreen({super.key});

  Future<void> _showAddMemberSheet(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _AddMemberSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final roomCtrl = context.watch<RoomController>();
    final room = roomCtrl.activeRoom;
    if (room == null) {
      return const Scaffold(body: Center(child: Text('No room selected')));
    }

    final cookingCount = room.members.where((m) => m.inCookingGroup).length;
    final parcelCount = room.members.where((m) => m.usesDailyParcel).length;

    return Scaffold(
      appBar: AppBar(title: const Text('Room members')),
      floatingActionButton: room.isManager
          ? FloatingActionButton.extended(
              onPressed: () => _showAddMemberSheet(context),
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('Add member', style: TextStyle(fontWeight: FontWeight.w700)),
            )
          : null,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: RefreshIndicator(
            onRefresh: roomCtrl.refreshActiveRoom,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 100),
              children: [
                if (roomCtrl.error != null) ...[
                  ErrorBanner(message: roomCtrl.error!),
                  const SizedBox(height: 14),
                ],
                if (room.isManager && room.inviteCode != null) ...[
                  _InviteCodeCard(inviteCode: room.inviteCode!),
                  const SizedBox(height: 16),
                ],
                Row(
                  children: [
                    Expanded(
                      child: SectionCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Total members', style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
                            const SizedBox(height: 4),
                            Text('${room.members.length}', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SectionCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Cooking group', style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
                            const SizedBox(height: 4),
                            Text('$cookingCount', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.cooking)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SectionCard(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Daily parcel', style: TextStyle(fontSize: 12, color: AppColors.textMuted)),
                            const SizedBox(height: 4),
                            Text('$parcelCount', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.parcel)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  'Members',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 10),
                ...room.members.map(
                  (m) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _MemberTile(
                      member: m,
                      canManage: room.isManager,
                    ),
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

class _InviteCodeCard extends StatelessWidget {
  const _InviteCodeCard({required this.inviteCode});

  final String inviteCode;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.midnight, AppColors.primaryDark],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'ROOM INVITE CODE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFB5D6D6),
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  inviteCode,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: 3,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Share with your 5 roommates to join.',
                  style: TextStyle(fontSize: 12.5, color: Color(0xFFD2E5E5)),
                ),
              ],
            ),
          ),
          IconButton.filled(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: inviteCode));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Invite code copied!')),
              );
            },
            style: IconButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.16),
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.copy_rounded),
          ),
        ],
      ),
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({required this.member, required this.canManage});

  final RoomMember member;
  final bool canManage;

  @override
  Widget build(BuildContext context) {
    final roomCtrl = context.read<RoomController>();
    final initial = member.name.isNotEmpty ? member.name[0].toUpperCase() : '?';

    return SectionCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: member.isManager ? AppColors.primarySoft : AppColors.surfaceMuted,
                child: Text(
                  initial,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: member.isManager ? AppColors.primaryDark : AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            member.name,
                            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (member.isManager) StatusPill.brand('MANAGER'),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        member.linkedToAccount
                            ? StatusPill.settled('Joined')
                            : StatusPill.warning('Pending invite'),
                        if (member.inCookingGroup)
                          StatusPill.brand('Cooking', icon: Icons.restaurant_outlined),
                        if (member.usesDailyParcel)
                          StatusPill.advance('Daily Parcel'),
                      ],
                    ),
                  ],
                ),
              ),
              if (!member.linkedToAccount && canManage)
                IconButton(
                  tooltip: 'Copy Slot ID for roommate to claim',
                  icon: const Icon(Icons.badge_outlined, size: 20, color: AppColors.textSecondary),
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: member.id));
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Copied Slot ID for ${member.name}')),
                    );
                  },
                ),
            ],
          ),
          if (canManage) ...[
            const SizedBox(height: 10),
            const Divider(),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: _MiniToggleChip(
                    label: 'Cooking group',
                    selected: member.inCookingGroup,
                    onTap: () => roomCtrl.updateMemberFlags(
                      memberId: member.id,
                      inCookingGroup: !member.inCookingGroup,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _MiniToggleChip(
                    label: 'Daily parcel',
                    selected: member.usesDailyParcel,
                    onTap: () => roomCtrl.updateMemberFlags(
                      memberId: member.id,
                      usesDailyParcel: !member.usesDailyParcel,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _MiniToggleChip extends StatelessWidget {
  const _MiniToggleChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppColors.primarySoft : AppColors.surfaceMuted,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? AppColors.primary.withValues(alpha: 0.35) : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              selected ? Icons.check_circle_rounded : Icons.circle_outlined,
              size: 16,
              color: selected ? AppColors.primary : AppColors.textMuted,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: selected ? AppColors.primaryDark : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddMemberSheet extends StatefulWidget {
  const _AddMemberSheet();

  @override
  State<_AddMemberSheet> createState() => _AddMemberSheetState();
}

class _AddMemberSheetState extends State<_AddMemberSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  bool _inCooking = true;
  bool _usesParcel = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final ok = await context.read<RoomController>().addMember(
          name: _nameCtrl.text,
          phone: _phoneCtrl.text,
          inCookingGroup: _inCooking,
          usesDailyParcel: _usesParcel,
        );
    if (ok && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = context.watch<RoomController>().isBusy;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 14, 20, 24 + bottomInset),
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
            Text('Add roommate slot', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 4),
            const Text(
              'Pre-create their profile so you can set opening balances right away. They can claim it using your invite code.',
              style: TextStyle(fontSize: 13.5, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            AppTextField(
              label: 'Roommate name',
              controller: _nameCtrl,
              hint: 'e.g. Rahul Sharma',
              prefixIcon: Icons.person_outline_rounded,
              validator: (v) => (v ?? '').trim().length < 2 ? 'Enter a name' : null,
            ),
            const SizedBox(height: 12),
            AppTextField(
              label: 'Phone (optional)',
              controller: _phoneCtrl,
              hint: '+91 98765 43210',
              prefixIcon: Icons.phone_outlined,
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 10),
            SwitchListTile.adaptive(
              value: _inCooking,
              contentPadding: EdgeInsets.zero,
              title: const Text('In cooking group', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              subtitle: const Text('Turn off for Member #6 (parcel only)', style: TextStyle(fontSize: 12)),
              activeTrackColor: AppColors.primary,
              onChanged: (v) => setState(() => _inCooking = v),
            ),
            SwitchListTile.adaptive(
              value: _usesParcel,
              contentPadding: EdgeInsets.zero,
              title: const Text('Uses daily parcel', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
              subtitle: const Text('Quick-add parcels target this member', style: TextStyle(fontSize: 12)),
              activeTrackColor: AppColors.parcel,
              onChanged: (v) => setState(() => _usesParcel = v),
            ),
            const SizedBox(height: 14),
            AppButton(
              label: 'Add roommate',
              onPressed: _submit,
              isLoading: busy,
              icon: Icons.check_rounded,
            ),
          ],
        ),
      ),
    );
  }
}
