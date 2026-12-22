import 'package:cgm_core/cgm_core.dart';
import 'package:test/test.dart';

void main() {
  test('confirmation covers the pairing scope and the host cleanup mode', () {
    const scope = CgmBondTransferScope.requestingDeviceLe;
    const automatic = CgmBondTransferPlan(scope);
    const manual = CgmBondTransferPlan(scope, requiresManualCleanup: true);
    const all = CgmBondTransferPlan(
      CgmBondTransferScope.allLe,
      requiresManualCleanup: true,
    );

    expect(automatic.requiresManualCleanup, isFalse);
    expect(manual.removesAllLeBonds, isFalse);
    expect({automatic, manual, all}, hasLength(3));
    expect(
      manual,
      equals(CgmBondTransferPlan(scope, requiresManualCleanup: true)),
    );
  });
}
