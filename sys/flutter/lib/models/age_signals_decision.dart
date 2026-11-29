/// Play Age Signals API による起動ゲート判定結果
enum AgeGateAction {
  /// 通常起動を許可
  allow,

  /// 起動ブロック（Google Play ストアで年齢確認が必要）
  blockVerificationRequired,

  /// 起動ブロック（保護者の承認が却下または保留）
  blockParentalApprovalRequired,
}

extension AgeGateActionX on AgeGateAction {
  /// 起動をブロックすべき状態かどうか
  bool get isBlocked => this != AgeGateAction.allow;
}

/// AdMob へ適用する抽象化された年齢制限区分（TFAT マッピング用）
///
/// 生の年齢範囲データではなく、コンプライアンス保護用の抽象フラグのみを
/// Google Mobile Ads SDK の RequestConfiguration へ渡すために使用する。
enum AdAgeTreatment {
  /// 18歳以上または対象地域外・エラー時（標準の広告配信）
  unspecified,

  /// 13歳未満、または必須共有地域で未共有・境界値不明（TFAT = CHILD, MaxAdContentRating = G）
  child,

  /// 13〜17歳（TFAT = TEEN, MaxAdContentRating = T）
  teen,
}

/// 起動ゲート判定と広告年齢制限区分をまとめた不変モデル
class AgeSignalsDecision {
  final AgeGateAction gateAction;
  final AdAgeTreatment adAgeTreatment;

  const AgeSignalsDecision({
    required this.gateAction,
    required this.adAgeTreatment,
  });

  static const AgeSignalsDecision allowDefault = AgeSignalsDecision(
    gateAction: AgeGateAction.allow,
    adAgeTreatment: AdAgeTreatment.unspecified,
  );

  bool get isBlocked => gateAction.isBlocked;

  @override
  bool operator ==(Object other) {
    return other is AgeSignalsDecision &&
        other.gateAction == gateAction &&
        other.adAgeTreatment == adAgeTreatment;
  }

  @override
  int get hashCode => Object.hash(gateAction, adAgeTreatment);

  @override
  String toString() =>
      'AgeSignalsDecision(gateAction: $gateAction, adAgeTreatment: $adAgeTreatment)';
}

/// Android ネイティブ層（AgeSignalsBridge）から受け取る生データ
///
/// データ最小化の原則に従い、判定に不要な識別子（installId 等）は保持しない。
class AgeSignalsRawResult {
  /// 必須共有地域（MANDATORY_SHARING）に該当するかどうか
  final bool applicable;

  /// `requestAgeSignalsAccess` のステータス
  /// ('SHARED' | 'NOT_SHARED' | 'VERIFICATION_REQUIRED' | 'UNSPECIFIED')
  final String? accessStatus;

  /// 年齢範囲の下限（含む）。18+ は 18、0-12 は 0、取得不可は null
  final int? ageLower;

  /// 年齢範囲の上限（含む）。18+ や取得不可は null、0-12 は 12
  final int? ageUpper;

  /// `checkAgeSignals` の保護者承認ステータス
  /// ('APPROVED' | 'PENDING' | 'DECLINED' | null)
  final String? significantChangeStatus;

  /// ネイティブ側でエラーが発生した場合のメッセージ
  final String? errorMessage;

  const AgeSignalsRawResult({
    required this.applicable,
    this.accessStatus,
    this.ageLower,
    this.ageUpper,
    this.significantChangeStatus,
    this.errorMessage,
  });

  bool get hasError => errorMessage != null && errorMessage!.isNotEmpty;

  factory AgeSignalsRawResult.fromMap(Map<Object?, Object?> map) {
    return AgeSignalsRawResult(
      applicable: map['applicable'] == true,
      accessStatus: map['accessStatus'] as String?,
      ageLower: (map['ageLower'] as num?)?.toInt(),
      ageUpper: (map['ageUpper'] as num?)?.toInt(),
      significantChangeStatus: map['significantChangeStatus'] as String?,
      errorMessage: map['errorMessage'] as String?,
    );
  }
}

/// ネイティブから取得した年齢シグナル応答を起動ゲート＋広告制限判定へ変換する純関数
AgeSignalsDecision evaluateAgeSignals(AgeSignalsRawResult raw) {
  // 対象地域外、または通信/SDK エラー時はフェイルオープン（通常起動・標準広告）
  if (!raw.applicable || raw.hasError) {
    return AgeSignalsDecision.allowDefault;
  }

  // 法令上、年齢確認が必須の地域で未確認の場合
  if (raw.accessStatus == 'VERIFICATION_REQUIRED') {
    return const AgeSignalsDecision(
      gateAction: AgeGateAction.blockVerificationRequired,
      adAgeTreatment: AdAgeTreatment.unspecified,
    );
  }

  // 共有済みの場合：保護者承認状態と年齢区分を評価
  if (raw.accessStatus == 'SHARED') {
    final status = raw.significantChangeStatus;
    if (status == 'DECLINED' || status == 'PENDING') {
      return const AgeSignalsDecision(
        gateAction: AgeGateAction.blockParentalApprovalRequired,
        adAgeTreatment: AdAgeTreatment.unspecified,
      );
    }

    final lower = raw.ageLower;
    final upper = raw.ageUpper;

    // 境界値が取得できない場合は安全側（子ども扱い）へ倒す
    if (lower == null && upper == null) {
      return const AgeSignalsDecision(
        gateAction: AgeGateAction.allow,
        adAgeTreatment: AdAgeTreatment.child,
      );
    }

    // 13歳未満（例: 0-12）
    if (upper != null && upper <= 12) {
      return const AgeSignalsDecision(
        gateAction: AgeGateAction.allow,
        adAgeTreatment: AdAgeTreatment.child,
      );
    }

    // 13〜17歳（例: 13-15, 16-17）
    if (upper != null && upper < 18) {
      return const AgeSignalsDecision(
        gateAction: AgeGateAction.allow,
        adAgeTreatment: AdAgeTreatment.teen,
      );
    }

    // 18歳以上（例: ageLower >= 18, ageUpper == null）
    if (lower != null && lower >= 18) {
      return AgeSignalsDecision.allowDefault;
    }

    // 上限不明かつ下限が 18 未満の想定外レンジは安全側で判定
    if (lower != null && lower < 13) {
      return const AgeSignalsDecision(
        gateAction: AgeGateAction.allow,
        adAgeTreatment: AdAgeTreatment.child,
      );
    }
    return const AgeSignalsDecision(
      gateAction: AgeGateAction.allow,
      adAgeTreatment: AdAgeTreatment.teen,
    );
  }

  // 必須共有地域で NOT_SHARED / UNSPECIFIED の場合は成人扱いせず安全側（子ども向け広告制限）
  return const AgeSignalsDecision(
    gateAction: AgeGateAction.allow,
    adAgeTreatment: AdAgeTreatment.child,
  );
}
