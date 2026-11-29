package jp.satokiyo.darthack

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.util.Log
import com.google.android.play.agesignals.AgeSignalsAccessRequest
import com.google.android.play.agesignals.AgeSignalsManagerFactory
import com.google.android.play.agesignals.AgeSignalsRequest
import com.google.android.play.agesignals.ApplicableAgeFeaturesRequest
import com.google.android.play.agesignals.model.AgeSignalsStatus
import com.google.android.play.agesignals.model.ApplicableAgeFeature
import com.google.android.play.agesignals.model.SignificantChangeStatus
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Google Play Age Signals API (v0.0.6) と Flutter 側を橋渡しするブリッジ。
 *
 * 将来の Beta SDK (0.0.x) 仕様変更の影響を局所化するため、
 * ネイティブ API の呼び出し・モデル変換はこのクラス 1 ファイルに集約する。
 */
class AgeSignalsBridge(private val activity: Activity) : MethodChannel.MethodCallHandler {
    companion object {
        const val CHANNEL_NAME = "jp.satokiyo.darthack/age_signals"
        private const val TAG = "AgeSignalsBridge"
    }

    private var channel: MethodChannel? = null

    fun register(flutterEngine: FlutterEngine) {
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL_NAME)
        channel?.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "checkAgeSignals" -> handleCheckAgeSignals(result)
            "openPlayStore" -> result.success(handleOpenPlayStore())
            "exitApp" -> {
                result.success(null)
                activity.finishAndRemoveTask()
            }
            else -> result.notImplemented()
        }
    }

    private fun handleCheckAgeSignals(result: MethodChannel.Result) {
        val responded = AtomicBoolean(false)
        fun replyOnce(payload: Map<String, Any?>) {
            if (responded.compareAndSet(false, true)) {
                activity.runOnUiThread {
                    result.success(payload)
                }
            }
        }

        try {
            val manager = AgeSignalsManagerFactory.create(activity.applicationContext)

            // Step 1: 必須共有地域（米国対象州・ブラジル等）か事前判定する
            val featuresRequest = ApplicableAgeFeaturesRequest.builder().build()
            manager.getApplicableAgeFeatures(featuresRequest)
                .addOnSuccessListener { featuresResult ->
                    val features = featuresResult.features()
                    if (!features.contains(ApplicableAgeFeature.MANDATORY_SHARING)) {
                        replyOnce(mapOf("applicable" to false))
                        return@addOnSuccessListener
                    }

                    // Step 2: 必須共有地域のみアクセスリクエストを実行
                    val accessRequest = AgeSignalsAccessRequest.builder()
                        .setActivity(activity)
                        .build()
                    manager.requestAgeSignalsAccess(accessRequest)
                        .addOnSuccessListener { accessResult ->
                            when (accessResult.ageSignalsStatus()) {
                                AgeSignalsStatus.SHARED -> {
                                    // Step 3: 共有済みの場合のみ詳細シグナルを取得
                                    val ageRequest = AgeSignalsRequest.builder().build()
                                    manager.checkAgeSignals(ageRequest)
                                        .addOnSuccessListener { ageResult ->
                                            val significantStatus = mapSignificantChangeStatus(
                                                ageResult.significantChangeStatus()
                                            )
                                            replyOnce(
                                                mapOf(
                                                    "applicable" to true,
                                                    "accessStatus" to "SHARED",
                                                    "ageLower" to ageResult.ageLower(),
                                                    "ageUpper" to ageResult.ageUpper(),
                                                    "significantChangeStatus" to significantStatus,
                                                )
                                            )
                                        }
                                        .addOnFailureListener { e ->
                                            Log.w(TAG, "checkAgeSignals failed: ${e.message}", e)
                                            replyOnce(
                                                mapOf(
                                                    "applicable" to false,
                                                    "errorMessage" to (e.message ?: "checkAgeSignals failed"),
                                                )
                                            )
                                        }
                                }
                                AgeSignalsStatus.VERIFICATION_REQUIRED -> {
                                    replyOnce(
                                        mapOf(
                                            "applicable" to true,
                                            "accessStatus" to "VERIFICATION_REQUIRED",
                                        )
                                    )
                                }
                                AgeSignalsStatus.NOT_SHARED -> {
                                    replyOnce(
                                        mapOf(
                                            "applicable" to true,
                                            "accessStatus" to "NOT_SHARED",
                                        )
                                    )
                                }
                                else -> {
                                    replyOnce(
                                        mapOf(
                                            "applicable" to true,
                                            "accessStatus" to "UNSPECIFIED",
                                        )
                                    )
                                }
                            }
                        }
                        .addOnFailureListener { e ->
                            Log.w(TAG, "requestAgeSignalsAccess failed: ${e.message}", e)
                            replyOnce(
                                mapOf(
                                    "applicable" to false,
                                    "errorMessage" to (e.message ?: "requestAgeSignalsAccess failed"),
                                )
                            )
                        }
                }
                .addOnFailureListener { e ->
                    Log.w(TAG, "getApplicableAgeFeatures failed: ${e.message}", e)
                    replyOnce(
                        mapOf(
                            "applicable" to false,
                            "errorMessage" to (e.message ?: "getApplicableAgeFeatures failed"),
                        )
                    )
                }
        } catch (e: Throwable) {
            Log.w(TAG, "Unexpected error in handleCheckAgeSignals: ${e.message}", e)
            replyOnce(
                mapOf(
                    "applicable" to false,
                    "errorMessage" to (e.message ?: "unexpected error"),
                )
            )
        }
    }

    private fun mapSignificantChangeStatus(status: Int?): String? {
        return when (status) {
            SignificantChangeStatus.APPROVED -> "APPROVED"
            SignificantChangeStatus.PENDING -> "PENDING"
            SignificantChangeStatus.DECLINED -> "DECLINED"
            else -> null
        }
    }

    private fun handleOpenPlayStore(): Boolean {
        val packageName = activity.packageName
        val marketIntent = Intent(
            Intent.ACTION_VIEW,
            Uri.parse("market://details?id=$packageName")
        ).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        return try {
            activity.startActivity(marketIntent)
            true
        } catch (_: ActivityNotFoundException) {
            val webIntent = Intent(
                Intent.ACTION_VIEW,
                Uri.parse("https://play.google.com/store/apps/details?id=$packageName")
            ).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            try {
                activity.startActivity(webIntent)
                true
            } catch (e: Throwable) {
                Log.w(TAG, "Failed to open Play Store: ${e.message}", e)
                false
            }
        } catch (e: Throwable) {
            Log.w(TAG, "Failed to open Play Store: ${e.message}", e)
            false
        }
    }
}
