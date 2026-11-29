import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/age_signals_decision.dart';

/// Play Age Signals プラットフォーム通信の抽象インターフェース（テスト DI 用）
abstract class AgeSignalsPlatformAdapter {
  bool get isAndroid;
  Future<AgeSignalsRawResult> checkAgeSignals();
  Future<bool> openPlayStore();
  Future<void> exitApp();
}

/// MethodChannel を使用する標準アダプタ実装
class MethodChannelAgeSignalsAdapter implements AgeSignalsPlatformAdapter {
  static const MethodChannel _channel =
      MethodChannel('jp.satokiyo.darthack/age_signals');

  @override
  bool get isAndroid => Platform.isAndroid;

  @override
  Future<AgeSignalsRawResult> checkAgeSignals() async {
    final dynamic raw = await _channel.invokeMethod('checkAgeSignals');
    if (raw is Map<Object?, Object?>) {
      return AgeSignalsRawResult.fromMap(raw);
    }
    return const AgeSignalsRawResult(applicable: false);
  }

  @override
  Future<bool> openPlayStore() async {
    final result = await _channel.invokeMethod<bool>('openPlayStore');
    return result ?? false;
  }

  @override
  Future<void> exitApp() async {
    await _channel.invokeMethod<void>('exitApp');
  }
}

/// Google Play Age Signals API を呼び出して起動可否および広告年齢制限を判定するサービス
///
/// 取得したシグナルは端末ストレージへ永続保存せず、セッション内判定のみに使用する。
class AgeSignalsService {
  static const Duration defaultTimeout = Duration(seconds: 3);

  static AgeSignalsPlatformAdapter _adapter = MethodChannelAgeSignalsAdapter();
  static Duration _timeout = defaultTimeout;

  @visibleForTesting
  static void setAdapterForTesting(
    AgeSignalsPlatformAdapter adapter, {
    Duration timeout = defaultTimeout,
  }) {
    _adapter = adapter;
    _timeout = timeout;
  }

  @visibleForTesting
  static void resetForTesting() {
    _adapter = MethodChannelAgeSignalsAdapter();
    _timeout = defaultTimeout;
  }

  /// 起動時の年齢シグナルチェックを実行する
  ///
  /// 非 Android 環境・タイムアウト・例外発生時はフェイルオープン（[AgeSignalsDecision.allowDefault]）を返す。
  static Future<AgeSignalsDecision> checkOnStartup() async {
    if (!_adapter.isAndroid) {
      return AgeSignalsDecision.allowDefault;
    }

    try {
      final raw = await _adapter.checkAgeSignals().timeout(_timeout);
      if (raw.hasError) {
        debugPrint(
          'AgeSignalsService: native returned error (fail-open): ${raw.errorMessage}',
        );
      }
      return evaluateAgeSignals(raw);
    } on TimeoutException catch (e, st) {
      debugPrint('AgeSignalsService: check timed out (fail-open): $e\n$st');
      return AgeSignalsDecision.allowDefault;
    } catch (e, st) {
      debugPrint('AgeSignalsService: check failed (fail-open): $e\n$st');
      return AgeSignalsDecision.allowDefault;
    }
  }

  /// Google Play ストアを開く（VERIFICATION_REQUIRED 時の誘導用）
  static Future<bool> openPlayStore() async {
    if (!_adapter.isAndroid) return false;
    try {
      return await _adapter.openPlayStore();
    } catch (e, st) {
      debugPrint('AgeSignalsService: openPlayStore failed: $e\n$st');
      return false;
    }
  }

  /// アプリを安全に終了する
  static Future<void> exitApp() async {
    if (_adapter.isAndroid) {
      try {
        await _adapter.exitApp();
        return;
      } catch (e, st) {
        debugPrint('AgeSignalsService: native exitApp failed: $e\n$st');
      }
    }
    await SystemNavigator.pop();
  }
}
