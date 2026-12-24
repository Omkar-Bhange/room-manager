import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/error_banner.dart';
import '../state/room_controller.dart';

class JoinRoomSheet extends StatefulWidget {
  const JoinRoomSheet({super.key});

  static Future<bool> show(BuildContext context) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const JoinRoomSheet(),
    );
    return result ?? false;
  }

  @override
  State<JoinRoomSheet> createState() => _JoinRoomSheetState();
}

class _JoinRoomSheetState extends State<JoinRoomSheet> {
  final _formKey = GlobalKey<FormState>();
  final _codeCtrl = TextEditingController();
  final _claimIdCtrl = TextEditingController();

  @override
  void dispose() {
    _codeCtrl.dispose();
    _claimIdCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final room = await context.read<RoomController>().joinRoom(
          inviteCode: _codeCtrl.text,
          claimMemberId: _claimIdCtrl.text.trim().isEmpty ? null : _claimIdCtrl.text.trim(),
        );
    if (room != null && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final roomCtrl = context.watch<RoomController>();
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
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text('Join with invite code', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 4),
              const Text(
                'Enter the 8-character code shared by your room Manager.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13.5),
              ),
              const SizedBox(height: 18),
              if (roomCtrl.error != null) ...[
                ErrorBanner(message: roomCtrl.error!),
                const SizedBox(height: 14),
              ],
              AppTextField(
                label: 'Invite code',
                controller: _codeCtrl,
                hint: 'e.g. AB3K9P2Q',
                prefixIcon: Icons.vpn_key_outlined,
                validator: (v) {
                  if ((v ?? '').trim().length < 4) return 'Enter a valid invite code';
                  return null;
                },
              ),
              const SizedBox(height: 14),
              AppTextField(
                label: 'Member Slot ID (optional)',
                controller: _claimIdCtrl,
                hint: 'Only if Manager pre-created your profile',
                prefixIcon: Icons.badge_outlined,
              ),
              const SizedBox(height: 20),
              AppButton(
                label: 'Join room',
                onPressed: _submit,
                isLoading: roomCtrl.isBusy,
                icon: Icons.login_rounded,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
