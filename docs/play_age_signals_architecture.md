# Google Play Age Signals API & AdMob TFAT 対応アーキテクチャおよび継続メンテナンスガイド

本書は、Android 版 DartHack における **Google Play Age Signals API (`com.google.android.play:age-signals:0.0.6`)** および **Google Mobile Ads SDK (`google_mobile_ads: 9.2.0`) の動的年齢制限（TFAT: Tag for Age Treatment）** 対応の法的背景、設計判断、実装アーキテクチャ、テスト構成、および**将来の SDK アップデートや新たな方式への切り替え時のメンテナンス手順**をまとめた設計ドキュメントです。

---

## 1. 背景と対象法令

### 1.1 対象となる主な法令
- **米国カリフォルニア州法 AB 1043（Digital Age Assurance Act）**: 2027年1月1日施行。OS・アプリストア経由で年齢区分シグナル（`0-12`, `13-15`, `16-17`, `18+`）を受け取り、年齢に応じた対応を行うことを求める枠組み。
- **米国他州法（テキサス州 SB 2420 等）**: 必須年齢確認および保護者承認に関するシグナル共有が稼働している地域。
- **ブラジル Digital ECA（法律第 15,211/2025 号）**: 2026年3月発効。未成年保護およびアプリストア経由の年齢シグナルへの対応を求める法令。

### 1.2 DartHack のアプリ特性と対応の 2 本柱
- **対象プラットフォーム**: **Android（Google Play 配信版）のみ**。Windows 版（Steam 等）および非 Android 環境は対象外であり、ネイティブ呼び出しを行わず即座に通常起動します。
- **アプリ特性**: DartHack はオフライン・シングルプレイのローグライクゲームであり、ユーザーアカウント・SNS・チャット・アプリ内課金・成人向けコンテンツを持ちません。一方、任意機能として AdMob 広告（リワード広告・終了時バナー広告）を搭載しているため、法令対応は次の 2 本柱で構成します：
  1. **起動ブロック**: 必須共有地域（`MANDATORY_SHARING`）で年齢確認未完了（`VERIFICATION_REQUIRED`）または保護者承認の却下・保留（`significantChangeStatus` が `DECLINED` / `PENDING`）のユーザーをブロックする。
  2. **AdMob 動的年齢制限（TFAT）**: 起動許可ユーザーについて、アプリ内で年齢区分を抽象化された制限フラグ（`AdAgeTreatment`: `child` / `teen` / `unspecified`）へ変換し、AdMob SDK 初期化前に `RequestConfiguration.ageRestrictedTreatment`（TFAT）および `maxAdContentRating` を設定する。

---

## 2. 設計判断（Architecture Decisions）と厳守事項

| # | 観点 | 採用した設計 | 理由・制約 |
|---|---|---|---|
| **1** | **生データの非転送・抽象フラグのみ適用** | Play Age Signals の生データ（`ageLower` / `ageUpper` や `installId` 等）は広告ネットワークや外部へ一切送信せず、アプリ内ロジックで抽象フラグ `AdAgeTreatment` へ変換し、AdMob 公式の TFAT / レーティング上限のみ設定する | Play Age Signals 利用規約上、取得した年齢シグナル情報そのものを広告・分析・サードパーティへ転送・共有することは禁止されているため。 |
| **2** | **データ最小化（永続保存しない）** | `installId` 等の識別子は Dart 側へ渡さず、`AppPrefs` 等への**永続保存も行わない** | Play ポリシーのデータ最小化要件に準拠。判定は起動セッション内のメモリ上のみで完結させます。 |
| **3** | **初期化順序保証と安全側フェイルセーフ** | `_checkAgeSignals()` 内で `await RewardedAdManager.applyAgeTreatment(...)` の完了を待ってから `_ageGateChecked = true` とし、その後に `unawaited(RewardedAdManager.initializeAndPreload())` を開始。`updateRequestConfiguration` が失敗した場合は AdMob 初期化を中断する | リワード広告・終了時バナー広告のいずれよりも前に TFAT 設定を確実に完了させ、設定失敗時の無制限広告誤配信を防ぐため。 |
| **4** | **対象地域外（日本等）の体感遅延ゼロ** | タイトル画面（`StartScreen`）を即座に表示し、`_initAssets()` と並列でチェックを実行。`v0.0.6` の `getApplicableAgeFeatures()` で `MANDATORY_SHARING` が無ければ即完了 | 大半を占める日本ユーザーに起動遅延や誤プロンプトを発生させないため。チェック完了までは `_canStartGame` でゲーム開始操作のみガードします。 |
| **5** | **未共有時の安全側フォールバック & オフライン耐性** | 必須共有地域で `NOT_SHARED` / `UNSPECIFIED` / 境界値 `null` の場合は安全側で `child`（`G`）を適用。対象地域外・オフライン・タイムアウト（3秒）・API エラー時はフェイルオープン（`allow` / `unspecified`） | 必須共有地域での未共有ユーザーを成人扱いしない安全策と、オフラインゲームとしての利便性・日本ユーザーの通常体験を両立するため。 |
| **6** | **Beta SDK (`0.0.x`) 変更の局所化** | ネイティブ SDK 依存を `AgeSignalsBridge.kt` 1 ファイルに隔離し、Dart 側とはシンプルな Map 契約（MethodChannel）で接続 | `0.0.3` → `0.0.4` で `userStatus` が廃止されたように、今後も破壊的変更が起こり得るため、将来の修正範囲を最小化します。 |

---

## 3. アーキテクチャと処理フロー

### 3.1 起動時チェック・TFAT 適用フロー

```mermaid
flowchart TD
    A["アプリ起動 (main → MyHomePage.initState)"] --> B["タイトル画面を即座に表示<br/>(_initAssets と並列で _checkAgeSignals を開始)"]
    B --> C{"Android か?"}
    C -- No --> D["decision: (allow, unspecified)"]
    C -- Yes --> E["AgeSignalsBridge: getApplicableAgeFeatures()"]
    E -- "対象地域外 / エラー / 3秒タイムアウト" --> D
    E -- "MANDATORY_SHARING あり" --> F["requestAgeSignalsAccess(activity)"]
    F -- "VERIFICATION_REQUIRED" --> BLK["AgeGateBlockedScreen<br/>(AdMob 初期化しない)"]
    F -- "NOT_SHARED / UNSPECIFIED" --> CHILD["decision: (allow, child)"]
    F -- "SHARED" --> G["checkAgeSignals()"]
    G -- "DECLINED / PENDING" --> BLK
    G -- "ageUpper <= 12 または 境界値 null" --> CHILD
    G -- "13 <= ageUpper < 18" --> TEEN["decision: (allow, teen)"]
    G -- "18歳以上 (ageLower >= 18)" --> D
    CHILD --> APPLY_C["await applyAgeTreatment(child)<br/>TFAT=CHILD, Rating=G"]
    TEEN --> APPLY_T["await applyAgeTreatment(teen)<br/>TFAT=TEEN, Rating=T"]
    D --> APPLY_U["await applyAgeTreatment(unspecified)<br/>(デフォルト維持)"]
    APPLY_C -- "成功" --> INIT["unawaited(initializeAndPreload())<br/>+ ゲーム開始ボタン有効化"]
    APPLY_T -- "成功" --> INIT
    APPLY_U -- "成功" --> INIT
    APPLY_C -- "失敗" --> SKIP["AdMob 初期化を中断（誤配信防止）<br/>+ ゲーム開始ボタン有効化"]
    APPLY_T -- "失敗" --> SKIP
```

### 3.2 年齢区分と AdMob `RequestConfiguration` マッピング表

| 判定条件 | `AdAgeTreatment` | `ageRestrictedTreatment` (TFAT) | `maxAdContentRating` |
|---|---|---|---|
| 対象地域外 / 非 Android / エラー・タイムアウト | `unspecified` | 変更なし（デフォルト） | 変更なし（コンソール設定） |
| 18歳以上（`ageLower >= 18`） | `unspecified` | 変更なし（デフォルト） | 変更なし（コンソール設定） |
| 13〜17歳（`13 <= ageUpper < 18`） | `teen` | `AgeRestrictedTreatment.teen` | `MaxAdContentRating.t` |
| 13歳未満（`ageUpper <= 12`） | `child` | `AgeRestrictedTreatment.child` | `MaxAdContentRating.g` |
| 必須共有地域で `NOT_SHARED` / `UNSPECIFIED` / 境界値 `null` | `child`（安全側） | `AgeRestrictedTreatment.child` | `MaxAdContentRating.g` |
| ブロック対象（`VERIFICATION_REQUIRED` / `DECLINED` / `PENDING`） | — | **AdMob 初期化を行わない** | — |

### 3.3 MethodChannel 契約 (`jp.satokiyo.darthack/age_signals`)

| メソッド名 | 引数 | 戻り値 | 用途 |
|---|---|---|---|
| `checkAgeSignals` | なし | `Map<String, Object?>` | 年齢シグナル取得（下記スキーマ） |
| `openPlayStore` | なし | `bool` | `market://details?id=<pkg>`（失敗時は Web URL）を起動 |
| `exitApp` | なし | `null` | `activity.finishAndRemoveTask()` で終了（`MainActivity.onDestroy()` の既存プロセス終了へ接続） |

**`checkAgeSignals` の返却 Map スキーマ:**
- `applicable` (`bool`): `MANDATORY_SHARING` が適用される地域か。対象外・エラー時は `false`。
- `accessStatus` (`String?`): `'SHARED'` / `'NOT_SHARED'` / `'VERIFICATION_REQUIRED'` / `'UNSPECIFIED'`
- `ageLower` (`int?`): 年齢範囲の下限（含む）。`0-12` は `0`、`18+` は `18`、取得不可は `null`。
- `ageUpper` (`int?`): 年齢範囲の上限（含む）。`0-12` は `12`、`18+` や取得不可は `null`。
- `significantChangeStatus` (`String?`): `'APPROVED'` / `'PENDING'` / `'DECLINED'` / `null`
- `errorMessage` (`String?`): ネイティブ側で例外が発生した場合の診断メッセージ（存在時は Dart 側でフェイルオープン）。

### 3.4 ブロック画面の言語・操作仕様
- **言語自動判定 (`_resolveBlockedScreenLocale`)**: `AppPrefs` の `selected_language` が明示保存されていればその言語を使用します。未保存（米国・ブラジルからの新規インストール直後など）の場合は `WidgetsBinding.instance.platformDispatcher.locale.languageCode` を参照し、`'ja'` なら日本語、それ以外は英語で表示します。
- **戻り防止**: `PopScope(canPop: false)` により戻るキー押下時も `onExitApp` を呼び、タイトル画面へのバイパスを防ぎます。
- **物理キーボード対応**: `Tab` / `↑` / `↓` でボタン間フォーカス移動、`Enter` / `Space` で決定、`Esc` で即終了します。

---

## 4. 関連ファイル一覧

| レイヤー | ファイルパス（リポジトリルートからの相対パス） | 責務 |
|---|---|---|
| Android ビルド | [sys/flutter/android/app/build.gradle.kts](../sys/flutter/android/app/build.gradle.kts) | `com.google.android.play:age-signals:0.0.6` 依存宣言 |
| Android Manifest | [sys/flutter/android/app/src/main/AndroidManifest.xml](../sys/flutter/android/app/src/main/AndroidManifest.xml) | Android 11+ `<queries>`（`com.android.vending`, `market://`） |
| ProGuard / R8 | [sys/flutter/android/app/proguard-rules.pro](../sys/flutter/android/app/proguard-rules.pro) | `com.google.android.play.agesignals.**` の難読化保護 |
| Android ブリッジ | [sys/flutter/android/app/src/main/kotlin/jp/satokiyo/darthack/AgeSignalsBridge.kt](../sys/flutter/android/app/src/main/kotlin/jp/satokiyo/darthack/AgeSignalsBridge.kt) | Play Age Signals SDK 呼び出し・Play ストア起動・終了処理 |
| Activity 登録 | [sys/flutter/android/app/src/main/kotlin/jp/satokiyo/darthack/MainActivity.kt](../sys/flutter/android/app/src/main/kotlin/jp/satokiyo/darthack/MainActivity.kt) | `AgeSignalsBridge` の MethodChannel 登録 |
| Dart 判定モデル | [sys/flutter/lib/models/age_signals_decision.dart](../sys/flutter/lib/models/age_signals_decision.dart) | `AgeGateAction`, `AdAgeTreatment`, `AgeSignalsDecision`, `evaluateAgeSignals()` |
| Dart サービス | [sys/flutter/lib/services/age_signals_service.dart](../sys/flutter/lib/services/age_signals_service.dart) | MethodChannel 呼び出し、3秒タイムアウト、フェイルオープン、DI アダプタ |
| AdMob 連携 | [sys/flutter/lib/utils/rewarded_ad_manager.dart](../sys/flutter/lib/utils/rewarded_ad_manager.dart) | `applyAgeTreatment()`（TFAT / レーティング適用）および AdMob 初期化・プリロード |
| ブロック画面 UI | [sys/flutter/lib/screens/age_gate_blocked_screen.dart](../sys/flutter/lib/screens/age_gate_blocked_screen.dart) | 日英対応ブロック画面・物理キーボード操作 |
| 多言語リソース | [sys/flutter/lib/l10n/app_ja.arb](../sys/flutter/lib/l10n/app_ja.arb) / [app_en.arb](../sys/flutter/lib/l10n/app_en.arb) | `ageGate*` ローカライズキー定義 |
| 起動統合 | [sys/flutter/lib/main.dart](../sys/flutter/lib/main.dart) | 並列起動チェック・TFAT 先行適用・`_canStartGame` ガード・ブロック画面切り替え |
| 単体テスト（判定） | [sys/flutter/test/utils/age_signals_decision_test.dart](../sys/flutter/test/utils/age_signals_decision_test.dart) | 年齢レンジ別判定・安全側フォールバック・タイムアウト・例外検証 |
| 単体テスト（AdMob） | [sys/flutter/test/utils/rewarded_ad_manager_test.dart](../sys/flutter/test/utils/rewarded_ad_manager_test.dart) | TFAT 先行適用順序・設定値・設定失敗時中断の検証 |
| Widget テスト | [sys/flutter/test/widgets/age_gate_blocked_screen_test.dart](../sys/flutter/test/widgets/age_gate_blocked_screen_test.dart) | 日英表示・ボタン動作・物理キーボード操作検証 |

---

## 5. 継続メンテナンス・アップデートガイド

### 5.1 Play Age Signals SDK バージョンアップ手順（例: `0.0.6` → `0.1.0` / `1.0.0`）

1. **公式リリースノートの確認**:
   - `AgeSignalsManagerFactory` / `getApplicableAgeFeatures()` / `requestAgeSignalsAccess()` / `checkAgeSignals()` / `SignificantChangeStatus` / `ageLower` / `ageUpper` の仕様変更を確認します。
   - （参考）過去の主な変更履歴：
     - `0.0.4`: 旧 `userStatus` 廃止、`requestAgeSignalsAccess()` + `checkAgeSignals()` の 2 段階化、`ageRangeSource` / `significantChangeStatus` へ分割。
     - `0.0.6`: `getApplicableAgeFeatures()`（`MANDATORY_SHARING`）および `DEVICE_NOT_SUPPORTED` (`-11`) 追加。
2. **Gradle 依存更新**: `sys/flutter/android/app/build.gradle.kts` のバージョンを更新します。
3. **Kotlin ブリッジ更新**: `AgeSignalsBridge.kt` のみを新 SDK シグネチャへ追従させます（Map 契約が維持される限り Dart 側の変更は不要）。
4. **ProGuard ルール確認**: パッケージ名が変更された場合は `proguard-rules.pro` を更新します。

### 5.2 Google Mobile Ads SDK (`google_mobile_ads`) 更新時の確認事項
- `google_mobile_ads` v9.2.0 時点で `tagForChildDirectedTreatment` / `tagForUnderAgeOfConsent` は非推奨となり、`RequestConfiguration.ageRestrictedTreatment`（`AgeRestrictedTreatment.child` / `teen` / `unspecified`）へ統合されています。
- メジャーアップデート時は `RequestConfiguration` のプロパティ名・`MaxAdContentRating` 定数・メディエーションアダプタの TFAT 転送対応を確認してください。
- 欧州（EEA / UK / スイス）の GDPR 同意対応は本仕組みの対象外であり、別途 AdMob コンソールの「プライバシーとメッセージ（UMP）」側で管理します。

### 5.3 別方式・他ストア API へ切り替える場合
- `AgeSignalsService` は `AgeSignalsPlatformAdapter` でネイティブ層と分離されており、`RewardedAdManager` は抽象化された `AdAgeTreatment` のみを受け取ります。
- 新方式のネイティブ実装を別ブリッジ（または別アダプタ）として実装し、`AgeSignalsRawResult` へマッピングすれば、判定ロジック・AdMob TFAT 連携・ブロック画面 UI・既存テストをそのまま流用できます。

### 5.4 更新時の必須検証チェックリスト

```powershell
# 1. l10n 再生成（文言変更時）
cd sys\flutter
flutter gen-l10n

# 2. Dart 静的解析（エラー・警告ゼロ）
dart analyze lib/models/age_signals_decision.dart lib/services/age_signals_service.dart lib/utils/rewarded_ad_manager.dart lib/screens/age_gate_blocked_screen.dart lib/main.dart test/utils/age_signals_decision_test.dart test/utils/rewarded_ad_manager_test.dart test/widgets/age_gate_blocked_screen_test.dart

# 3. 単体・Widget テスト（全件パス）
flutter test test/utils/age_signals_decision_test.dart test/utils/rewarded_ad_manager_test.dart test/widgets/age_gate_blocked_screen_test.dart

# 4. Android Kotlin コンパイル（実 AAR に対する型・シグネチャ検証）
cd android
.\gradlew.bat :app:compileDebugKotlin
```

- **実機確認**: 日本端末（対象地域外）でプロンプトが表示されず、タイトル画面から即座にゲーム開始・広告表示できること。
- **コンソール確認**: Google Play Console のターゲット層設定および AdMob コンソールの子ども向け配信設定と矛盾がないこと。
