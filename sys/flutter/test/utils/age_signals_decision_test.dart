import 'package:flutter_test/flutter_test.dart';
import 'package:darthack/models/age_signals_decision.dart';
import 'package:darthack/services/age_signals_service.dart';

class FakeAgeSignalsPlatformAdapter implements AgeSignalsPlatformAdapter {
  @override
  bool isAndroid;

  AgeSignalsRawResult nextResult;
  Duration delay;
  Object? errorToThrow;
  int checkCalls = 0;
  int openPlayStoreCalls = 0;
  int exitAppCalls = 0;

  FakeAgeSignalsPlatformAdapter({
    this.isAndroid = true,
    this.nextResult = const AgeSignalsRawResult(applicable: false),
    this.delay = Duration.zero,
    this.errorToThrow,
  });

  @override
  Future<AgeSignalsRawResult> checkAgeSignals() async {
    checkCalls++;
    if (delay > Duration.zero) {
      await Future<void>.delayed(delay);
    }
    if (errorToThrow != null) {
      throw errorToThrow!;
    }
    return nextResult;
  }

  @override
  Future<bool> openPlayStore() async {
    openPlayStoreCalls++;
    return true;
  }

  @override
  Future<void> exitApp() async {
    exitAppCalls++;
  }
}

void main() {
  group('evaluateAgeSignals', () {
    test('対象地域外（applicable=false）は allowDefault を返す', () {
      const raw = AgeSignalsRawResult(applicable: false);
      final decision = evaluateAgeSignals(raw);
      expect(decision, AgeSignalsDecision.allowDefault);
      expect(decision.isBlocked, isFalse);
      expect(decision.adAgeTreatment, AdAgeTreatment.unspecified);
    });

    test('エラー発生時（errorMessage あり）はフェイルオープンで allowDefault を返す', () {
      const raw = AgeSignalsRawResult(
        applicable: true,
        accessStatus: 'VERIFICATION_REQUIRED',
        errorMessage: 'NETWORK_ERROR',
      );
      expect(evaluateAgeSignals(raw), AgeSignalsDecision.allowDefault);
    });

    test('VERIFICATION_REQUIRED は blockVerificationRequired を返す', () {
      const raw = AgeSignalsRawResult(
        applicable: true,
        accessStatus: 'VERIFICATION_REQUIRED',
      );
      final decision = evaluateAgeSignals(raw);
      expect(decision.gateAction, AgeGateAction.blockVerificationRequired);
      expect(decision.isBlocked, isTrue);
    });

    test('必須共有地域の NOT_SHARED / UNSPECIFIED は起動許可＋安全側で child 広告制限を返す', () {
      final notShared = evaluateAgeSignals(
        const AgeSignalsRawResult(
          applicable: true,
          accessStatus: 'NOT_SHARED',
        ),
      );
      expect(notShared.gateAction, AgeGateAction.allow);
      expect(notShared.adAgeTreatment, AdAgeTreatment.child);

      final unspecified = evaluateAgeSignals(
        const AgeSignalsRawResult(
          applicable: true,
          accessStatus: 'UNSPECIFIED',
        ),
      );
      expect(unspecified.gateAction, AgeGateAction.allow);
      expect(unspecified.adAgeTreatment, AdAgeTreatment.child);
    });

    test('SHARED かつ significantChangeStatus=DECLINED / PENDING はブロックする', () {
      final declined = evaluateAgeSignals(
        const AgeSignalsRawResult(
          applicable: true,
          accessStatus: 'SHARED',
          ageLower: 0,
          ageUpper: 12,
          significantChangeStatus: 'DECLINED',
        ),
      );
      expect(declined.gateAction, AgeGateAction.blockParentalApprovalRequired);
      expect(declined.isBlocked, isTrue);

      final pending = evaluateAgeSignals(
        const AgeSignalsRawResult(
          applicable: true,
          accessStatus: 'SHARED',
          ageLower: 13,
          ageUpper: 15,
          significantChangeStatus: 'PENDING',
        ),
      );
      expect(pending.gateAction, AgeGateAction.blockParentalApprovalRequired);
      expect(pending.isBlocked, isTrue);
    });

    test('SHARED かつ 0〜12歳（13歳未満）は allow + child を返す', () {
      final decision = evaluateAgeSignals(
        const AgeSignalsRawResult(
          applicable: true,
          accessStatus: 'SHARED',
          ageLower: 0,
          ageUpper: 12,
          significantChangeStatus: 'APPROVED',
        ),
      );
      expect(decision.gateAction, AgeGateAction.allow);
      expect(decision.adAgeTreatment, AdAgeTreatment.child);
    });

    test('SHARED かつ 13〜15歳 / 16〜17歳は allow + teen を返す', () {
      final teen13 = evaluateAgeSignals(
        const AgeSignalsRawResult(
          applicable: true,
          accessStatus: 'SHARED',
          ageLower: 13,
          ageUpper: 15,
          significantChangeStatus: 'APPROVED',
        ),
      );
      expect(teen13.gateAction, AgeGateAction.allow);
      expect(teen13.adAgeTreatment, AdAgeTreatment.teen);

      final teen16 = evaluateAgeSignals(
        const AgeSignalsRawResult(
          applicable: true,
          accessStatus: 'SHARED',
          ageLower: 16,
          ageUpper: 17,
          significantChangeStatus: null,
        ),
      );
      expect(teen16.gateAction, AgeGateAction.allow);
      expect(teen16.adAgeTreatment, AdAgeTreatment.teen);
    });

    test('SHARED かつ 18歳以上（ageLower=18, ageUpper=null）は allowDefault を返す', () {
      final decision = evaluateAgeSignals(
        const AgeSignalsRawResult(
          applicable: true,
          accessStatus: 'SHARED',
          ageLower: 18,
          ageUpper: null,
          significantChangeStatus: null,
        ),
      );
      expect(decision, AgeSignalsDecision.allowDefault);
    });

    test('SHARED かつ 境界値が両方 null の場合は安全側で allow + child を返す', () {
      final decision = evaluateAgeSignals(
        const AgeSignalsRawResult(
          applicable: true,
          accessStatus: 'SHARED',
          ageLower: null,
          ageUpper: null,
          significantChangeStatus: null,
        ),
      );
      expect(decision.gateAction, AgeGateAction.allow);
      expect(decision.adAgeTreatment, AdAgeTreatment.child);
    });

    test('AgeSignalsRawResult.fromMap が ageLower / ageUpper 含め正常にパースできる', () {
      final parsed = AgeSignalsRawResult.fromMap({
        'applicable': true,
        'accessStatus': 'SHARED',
        'ageLower': 13,
        'ageUpper': 15,
        'significantChangeStatus': 'APPROVED',
      });
      expect(parsed.applicable, isTrue);
      expect(parsed.accessStatus, 'SHARED');
      expect(parsed.ageLower, 13);
      expect(parsed.ageUpper, 15);
      expect(parsed.significantChangeStatus, 'APPROVED');
      expect(parsed.hasError, isFalse);

      final decision = evaluateAgeSignals(parsed);
      expect(decision.gateAction, AgeGateAction.allow);
      expect(decision.adAgeTreatment, AdAgeTreatment.teen);
    });
  });

  group('AgeSignalsService', () {
    tearDown(() {
      AgeSignalsService.resetForTesting();
    });

    test('非 Android プラットフォームではネイティブ呼び出しを行わず allowDefault を返す', () async {
      final fake = FakeAgeSignalsPlatformAdapter(
        isAndroid: false,
        nextResult: const AgeSignalsRawResult(
          applicable: true,
          accessStatus: 'VERIFICATION_REQUIRED',
        ),
      );
      AgeSignalsService.setAdapterForTesting(fake);

      final decision = await AgeSignalsService.checkOnStartup();
      expect(decision, AgeSignalsDecision.allowDefault);
      expect(fake.checkCalls, 0);
    });

    test('Android でブロック判定が返った場合はそのまま返却する', () async {
      final fake = FakeAgeSignalsPlatformAdapter(
        isAndroid: true,
        nextResult: const AgeSignalsRawResult(
          applicable: true,
          accessStatus: 'SHARED',
          ageLower: 0,
          ageUpper: 12,
          significantChangeStatus: 'DECLINED',
        ),
      );
      AgeSignalsService.setAdapterForTesting(fake);

      final decision = await AgeSignalsService.checkOnStartup();
      expect(decision.gateAction, AgeGateAction.blockParentalApprovalRequired);
      expect(fake.checkCalls, 1);
    });

    test('Android でティーン年齢層が返った場合は allow + teen を返却する', () async {
      final fake = FakeAgeSignalsPlatformAdapter(
        isAndroid: true,
        nextResult: const AgeSignalsRawResult(
          applicable: true,
          accessStatus: 'SHARED',
          ageLower: 13,
          ageUpper: 15,
          significantChangeStatus: 'APPROVED',
        ),
      );
      AgeSignalsService.setAdapterForTesting(fake);

      final decision = await AgeSignalsService.checkOnStartup();
      expect(decision.gateAction, AgeGateAction.allow);
      expect(decision.adAgeTreatment, AdAgeTreatment.teen);
    });

    test('タイムアウト発生時はフェイルオープンで allowDefault を返す', () async {
      final fake = FakeAgeSignalsPlatformAdapter(
        isAndroid: true,
        delay: const Duration(milliseconds: 200),
        nextResult: const AgeSignalsRawResult(
          applicable: true,
          accessStatus: 'VERIFICATION_REQUIRED',
        ),
      );
      AgeSignalsService.setAdapterForTesting(
        fake,
        timeout: const Duration(milliseconds: 30),
      );

      final decision = await AgeSignalsService.checkOnStartup();
      expect(decision, AgeSignalsDecision.allowDefault);
    });

    test('例外発生時はフェイルオープンで allowDefault を返す', () async {
      final fake = FakeAgeSignalsPlatformAdapter(
        isAndroid: true,
        errorToThrow: StateError('Platform channel failure'),
      );
      AgeSignalsService.setAdapterForTesting(fake);

      final decision = await AgeSignalsService.checkOnStartup();
      expect(decision, AgeSignalsDecision.allowDefault);
    });

    test('openPlayStore と exitApp がアダプタへ委譲される', () async {
      final fake = FakeAgeSignalsPlatformAdapter(isAndroid: true);
      AgeSignalsService.setAdapterForTesting(fake);

      final opened = await AgeSignalsService.openPlayStore();
      await AgeSignalsService.exitApp();

      expect(opened, isTrue);
      expect(fake.openPlayStoreCalls, 1);
      expect(fake.exitAppCalls, 1);
    });
  });
}
