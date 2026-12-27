import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/upload_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/error_banner.dart';
import '../../../core/widgets/section_card.dart';
import '../../auth/state/auth_controller.dart';
import '../../ledger/data/room_life_repository.dart';
import '../../rooms/state/room_controller.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  String? _avatarUrl;
  bool _isBusy = false;
  bool _uploadingAvatar = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final user = context.read<AuthController>().user;
    _nameCtrl = TextEditingController(text: user?.name ?? '');
    _phoneCtrl = TextEditingController(text: user?.phone ?? '');
    _avatarUrl = user?.avatarUrl;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  String _fullUrl(String url) => url.startsWith('http') ? url : '${AppConfig.apiBaseUrl}$url';

  Future<void> _pickAndUploadAvatar() async {
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 75);
    if (picked == null || !mounted) return;
    final uploadService = context.read<UploadService>();
    setState(() {
      _uploadingAvatar = true;
      _error = null;
    });
    try {
      final url = await uploadService.uploadProofImage(picked);
      if (mounted) setState(() => _avatarUrl = url);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _uploadingAvatar = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final lifeRepo = context.read<RoomLifeRepository>();
    final auth = context.read<AuthController>();
    final roomCtrl = context.read<RoomController>();
    setState(() {
      _isBusy = true;
      _error = null;
    });
    try {
      await lifeRepo.updateProfile(
        name: _nameCtrl.text.trim(),
        phone: _phoneCtrl.text.trim(),
        avatarUrl: _avatarUrl,
      );
      await auth.bootstrap();
      await roomCtrl.refreshActiveRoom();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile saved!')),
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _showChangePasswordDialog() async {
    final currCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final lifeRepo = context.read<RoomLifeRepository>();
    final auth = context.read<AuthController>();
    final roomCtrl = context.read<RoomController>();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Change password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: currCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Current password'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: newCtrl,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'New password (8+ chars, A-Z, a-z, 0-9)'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            child: const Text('Update'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        await lifeRepo.changePassword(
          currentPassword: currCtrl.text,
          newPassword: newCtrl.text,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Password changed. Please sign in again.')),
          );
          roomCtrl.reset();
          await auth.logout();
          if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
        }
      } on ApiException catch (e) {
        if (mounted) setState(() => _error = e.message);
      }
    }
    currCtrl.dispose();
    newCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthController>().user;
    final initial = (user?.name ?? 'U').isNotEmpty ? user!.name[0].toUpperCase() : 'U';

    return Scaffold(
      appBar: AppBar(title: const Text('My profile')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              if (_error != null) ...[
                ErrorBanner(message: _error!, onDismiss: () => setState(() => _error = null)),
                const SizedBox(height: 14),
              ],
              Center(
                child: Stack(
                  children: [
                    CircleAvatar(
                      radius: 48,
                      backgroundColor: AppColors.primarySoft,
                      backgroundImage: _avatarUrl != null ? NetworkImage(_fullUrl(_avatarUrl!)) : null,
                      child: _uploadingAvatar
                          ? const CircularProgressIndicator(strokeWidth: 2.5)
                          : (_avatarUrl == null
                              ? Text(
                                  initial,
                                  style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: AppColors.primaryDark),
                                )
                              : null),
                    ),
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: InkWell(
                        onTap: _uploadingAvatar ? null : _pickAndUploadAvatar,
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.camera_alt_rounded, size: 17, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                user?.email ?? '',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13.5, color: AppColors.textMuted),
              ),
              const SizedBox(height: 22),
              SectionCard(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppTextField(
                        label: 'Display name',
                        controller: _nameCtrl,
                        prefixIcon: Icons.person_outline_rounded,
                        validator: (v) => (v ?? '').trim().length < 2 ? 'Enter your name' : null,
                      ),
                      const SizedBox(height: 14),
                      AppTextField(
                        label: 'WhatsApp / phone number',
                        controller: _phoneCtrl,
                        hint: 'e.g. 9876543210',
                        prefixIcon: Icons.phone_outlined,
                        keyboardType: TextInputType.phone,
                      ),
                      const SizedBox(height: 18),
                      AppButton(
                        label: 'Save profile',
                        onPressed: _save,
                        isLoading: _isBusy,
                        icon: Icons.check_rounded,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SectionCard(
                onTap: _showChangePasswordDialog,
                child: const ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.lock_reset_rounded, color: AppColors.primary),
                  title: Text('Change password', style: TextStyle(fontWeight: FontWeight.w700)),
                  subtitle: Text('Updates password & signs out other devices'),
                  trailing: Icon(Icons.chevron_right_rounded),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
