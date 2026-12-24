import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/error_banner.dart';
import '../state/room_controller.dart';

class CreateRoomSheet extends StatefulWidget {
  const CreateRoomSheet({super.key});

  static Future<bool> show(BuildContext context) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const CreateRoomSheet(),
    );
    return result ?? false;
  }

  @override
  State<CreateRoomSheet> createState() => _CreateRoomSheetState();
}

class _CreateRoomSheetState extends State<CreateRoomSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _rentCtrl = TextEditingController(text: '9000');
  final _dueDayCtrl = TextEditingController(text: '1');
  final _parcelCtrl = TextEditingController(text: '90');
  bool _inCooking = true;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _rentCtrl.dispose();
    _dueDayCtrl.dispose();
    _parcelCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final rentPaise = Money.parseRupeesToPaise(_rentCtrl.text)!;
    final dueDay = int.parse(_dueDayCtrl.text.trim());
    final parcelPaise = _parcelCtrl.text.trim().isEmpty
        ? null
        : Money.parseRupeesToPaise(_parcelCtrl.text);

    final room = await context.read<RoomController>().createRoom(
          name: _nameCtrl.text,
          monthlyRentPaise: rentPaise,
          rentDueDay: dueDay,
          defaultParcelRatePaise: parcelPaise,
          managerInCookingGroup: _inCooking,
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
              Text('Create a room', style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 4),
              const Text(
                'You will be the room Manager and get an invite code to share with your roommates.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13.5),
              ),
              const SizedBox(height: 18),
              if (roomCtrl.error != null) ...[
                ErrorBanner(message: roomCtrl.error!),
                const SizedBox(height: 14),
              ],
              AppTextField(
                label: 'Room name',
                controller: _nameCtrl,
                hint: 'e.g. Room 302',
                prefixIcon: Icons.meeting_room_outlined,
                validator: (v) => (v ?? '').trim().length < 2 ? 'Enter a room name' : null,
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: AppTextField(
                      label: 'Monthly rent (₹)',
                      controller: _rentCtrl,
                      hint: '9000',
                      prefixIcon: Icons.currency_rupee_rounded,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      validator: (v) {
                        final p = Money.parseRupeesToPaise(v ?? '');
                        if (p == null || p < 0) return 'Invalid amount';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: AppTextField(
                      label: 'Due day (1–28)',
                      controller: _dueDayCtrl,
                      hint: '1',
                      keyboardType: TextInputType.number,
                      validator: (v) {
                        final d = int.tryParse((v ?? '').trim());
                        if (d == null || d < 1 || d > 28) return '1–28';
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              AppTextField(
                label: 'Default daily parcel rate (₹, optional)',
                controller: _parcelCtrl,
                hint: '90',
                prefixIcon: Icons.lunch_dining_outlined,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                validator: (v) {
                  if ((v ?? '').trim().isEmpty) return null;
                  if (Money.parseRupeesToPaise(v!) == null) return 'Invalid amount';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              SwitchListTile.adaptive(
                value: _inCooking,
                contentPadding: EdgeInsets.zero,
                title: const Text(
                  'Include me in the cooking group',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
                subtitle: const Text(
                  'You can change this anytime in Room Members.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.textMuted),
                ),
                activeTrackColor: AppColors.primary,
                onChanged: (v) => setState(() => _inCooking = v),
              ),
              const SizedBox(height: 16),
              AppButton(
                label: 'Create room',
                onPressed: _submit,
                isLoading: roomCtrl.isBusy,
                icon: Icons.add_home_work_outlined,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
