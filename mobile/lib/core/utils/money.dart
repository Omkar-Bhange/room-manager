import 'package:intl/intl.dart';

/// Integer-paise money helpers. Never performs floating-point arithmetic on balances.
class Money {
  const Money._();

  static final NumberFormat _inrFormat = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  static String formatPaise(int paise, {bool showPlusSign = false}) {
    final absPaise = paise.abs();
    final formatted = _inrFormat.format(absPaise / 100.0);
    if (paise < 0) return '-$formatted';
    if (paise > 0 && showPlusSign) return '+$formatted';
    return formatted;
  }

  /// Parses a rupee string like "1500", "1,500.50", or "-250" directly into integer paise.
  /// Returns null when invalid or out of format.
  static int? parseRupeesToPaise(String input, {bool allowNegative = false}) {
    var cleaned = input.trim().replaceAll(',', '').replaceAll('₹', '').replaceAll(' ', '');
    if (cleaned.isEmpty) return null;

    var negative = false;
    if (cleaned.startsWith('-')) {
      if (!allowNegative) return null;
      negative = true;
      cleaned = cleaned.substring(1);
    } else if (cleaned.startsWith('+')) {
      cleaned = cleaned.substring(1);
    }

    if (cleaned.isEmpty) return null;
    final match = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(cleaned);
    if (match == null) return null;

    final rupees = int.tryParse(match.group(1)!);
    if (rupees == null) return null;
    final fracStr = match.group(2) ?? '';
    final paisePart = int.parse(fracStr.padRight(2, '0'));
    final total = rupees * 100 + paisePart;
    return negative ? -total : total;
  }

  static String formatDate(DateTime date) => DateFormat('dd MMM yyyy').format(date);

  static String formatIsoDate(DateTime date) => DateFormat('yyyy-MM-dd').format(date);
}
