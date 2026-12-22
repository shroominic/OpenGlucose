import 'package:flutter_test/flutter_test.dart';
import 'package:openglucose/src/sensor_label.dart';

const _serial = 'SYNTHETIC1';
// Valid check digit, not an assigned product number.
const _gtin = '00000000000017';

void main() {
  test('accepts only a complete serial in a known label form', () {
    for (final data in [
      _serial,
      'synthetic1',
      'SN: $_serial',
      'S/N $_serial',
      '(01)$_gtin(17)271231(10)LOT-1(21)$_serial',
      ']d201${_gtin}1727123110LOT1\x1d21$_serial',
      '\x1d01${_gtin}21$_serial\x1d10LOT1',
    ]) {
      final label = SensorLabel.parse(data);
      expect(label, isNotNull, reason: data);
      expect(label!.matches(_serial, 'AiDEX'), isTrue);
      expect(label.matches(_serial, 'LinX'), isTrue);
      expect(label.matches('SYNTHETIC2', 'AiDEX'), isFalse);
    }
  });

  test('a printed family must agree with the transmitter', () {
    final aidex = SensorLabel.parse('AiDEX-$_serial')!;
    expect(aidex.matches(_serial, 'AiDEX'), isTrue);
    expect(aidex.matches(_serial, 'LinX'), isFalse);
    expect(
      SensorLabel.parse('LinX-$_serial')!.matches(_serial, 'LinX'),
      isTrue,
    );
  });

  test('rejects embedded, partial, duplicate and malformed identities', () {
    for (final data in [
      '',
      'SYNTHETIC',
      'SYNTHETIC12',
      'https://example.com/$_serial',
      'https://example.com/?sn=$_serial',
      '{"sn":"$_serial"}',
      '$_serial\n$_serial',
      '(21)$_serial(21)SYNTHETIC2',
      '(01)00000000000018(21)$_serial',
      '(01)$_gtin',
      '(99)X(21)$_serial',
      '21$_serial',
      '01${_gtin}10LOT1',
      'ＳYNTHETIC1',
      'X' * 161,
    ]) {
      expect(SensorLabel.parse(data), isNull, reason: data);
    }
  });

  test('never prints the serial', () {
    expect('${SensorLabel.parse(_serial)}', isNot(contains(_serial)));
  });
}
