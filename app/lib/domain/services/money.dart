/// Currencies offered in V1. All have two decimal places, so amounts are whole
/// numbers of 1/100 (cents, pence, paise) everywhere in the app.
const supportedCurrencies = ['USD', 'EUR', 'GBP', 'CAD', 'AUD', 'INR'];

const _symbols = {
  'USD': r'$',
  'EUR': '€',
  'GBP': '£',
  'CAD': r'CA$',
  'AUD': r'A$',
  'INR': '₹',
};

/// Parses what a person typed ("12", "12.5", "1,200.50") into minor units
/// (1200, 1250, 120050). Returns null if it is not a positive amount with at
/// most two decimals. Never uses floating point.
int? parseAmountMinor(String input) {
  final text = input.trim().replaceAll(',', '');
  final match = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(text);
  if (match == null) return null;
  final whole = int.parse(match.group(1)!);
  final fraction = (match.group(2) ?? '').padRight(2, '0');
  final minor = whole * 100 + int.parse(fraction);
  return minor > 0 ? minor : null;
}

/// "$1,250.50" style text for [minor] units of [currency].
String formatMinor(int minor, String currency) {
  final negative = minor < 0;
  final abs = minor.abs();
  final whole = (abs ~/ 100).toString();
  final grouped = whole.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  final cents = (abs % 100).toString().padLeft(2, '0');
  final symbol = _symbols[currency] ?? '$currency ';
  return '${negative ? '-' : ''}$symbol$grouped.$cents';
}
