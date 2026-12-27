import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens WhatsApp chat directly with [phone] and pre-filled [message].
/// Defaults 10-digit numbers to India (+91). Falls back to share sheet if no phone is saved.
Future<void> openWhatsAppDirect({
  required String? phone,
  required String message,
}) async {
  final digits = (phone ?? '').replaceAll(RegExp(r'\D'), '');
  String? waPhone;
  if (digits.length == 10) {
    waPhone = '91$digits';
  } else if (digits.length >= 11 && digits.length <= 15) {
    waPhone = digits;
  }

  if (waPhone != null) {
    final uri = Uri.parse(
      'https://wa.me/$waPhone?text=${Uri.encodeComponent(message)}',
    );
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
      return;
    }
  }

  await SharePlus.instance.share(ShareParams(text: message));
}
