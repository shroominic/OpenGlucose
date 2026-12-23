/// Transient package evidence. Never serialize, print or use as a credential.
final class SensorLabel {
  const SensorLabel._(this._serial, this._family);

  final String _serial;
  final String? _family;

  bool matches(String serial, String? family) =>
      _serial == serial && (_family == null || _family == family);

  static final _plain = RegExp(
    r'^(?:(AIDEX|LINX)-|(?:S/N|SN|SERIAL)[:= ] *)?([A-Z0-9]{10})$',
  );
  static final _serialField = RegExp(r'^[A-Z0-9]{10}$');
  static final _digits = RegExp(r'^[0-9]+$');
  static final _lot = RegExp(r'^[A-Z0-9./-]{1,20}$');

  /// Strict grammar, never a substring search. URLs, proprietary activations,
  /// nested payloads and unsupported application identifiers are rejected.
  static SensorLabel? parse(String data) {
    if (data.isEmpty ||
        data.length > 160 ||
        data.codeUnits.any((c) => c != 29 && (c < 32 || c > 126))) {
      return null;
    }
    final value = data.toUpperCase();
    final simple = _plain.firstMatch(value);
    if (simple != null) {
      final family = switch (simple[1]) {
        'AIDEX' => 'AiDEX',
        'LINX' => 'LinX',
        _ => null,
      };
      return SensorLabel._(simple[2]!, family);
    }
    // GS1 QR / Data Matrix. AI 21 is variable length. It ends at a group
    // separator, another parenthesized AI, or the end of the symbol.
    var rest = value;
    if (rest.startsWith(']D2') || rest.startsWith(']Q3')) {
      rest = rest.substring(3);
    }
    if (rest.startsWith('\x1d')) rest = rest.substring(1);
    final human = rest.startsWith('(');
    final seen = <String>{};
    String? serial;
    while (rest.isNotEmpty) {
      if (rest.length < (human ? 5 : 3)) return null;
      if (human && (rest[0] != '(' || rest[3] != ')')) return null;
      final ai = human ? rest.substring(1, 3) : rest.substring(0, 2);
      rest = rest.substring(human ? 4 : 2);
      if (!seen.add(ai)) return null;
      switch (ai) {
        case '01':
        case '11':
        case '17':
          final width = ai == '01' ? 14 : 6;
          if (rest.length < width ||
              !_digits.hasMatch(rest.substring(0, width))) {
            return null;
          }
          if (ai == '01') {
            var sum = 0;
            for (var i = 0; i < width; i++) {
              sum += (rest.codeUnitAt(i) - 48) * (i.isEven ? 3 : 1);
            }
            if (sum % 10 != 0) return null;
          }
          rest = rest.substring(width);
        case '10':
        case '21':
          final split = rest.indexOf(human ? '(' : '\x1d');
          final field = split < 0 ? rest : rest.substring(0, split);
          if (ai == '21') {
            if (!_serialField.hasMatch(field)) return null;
            serial = field;
          } else if (!_lot.hasMatch(field)) {
            return null;
          }
          rest = split < 0 ? '' : rest.substring(split + (human ? 0 : 1));
        default:
          return null;
      }
    }
    if (serial == null || (!human && !seen.contains('01'))) return null;
    return SensorLabel._(serial, null);
  }
}
