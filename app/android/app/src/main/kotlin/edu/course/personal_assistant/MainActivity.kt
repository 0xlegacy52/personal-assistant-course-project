package edu.course.personal_assistant

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.GeneralSecurityException
import java.util.concurrent.Executors
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.PBEKeySpec

class MainActivity : FlutterActivity() {
    private val passwordWorker = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "edu.course.personal_assistant/password"
        ).setMethodCallHandler { call, result ->
            if (call.method != "derive") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val password = call.argument<String>("password")
            val salt = call.argument<ByteArray>("salt")
            if (password == null || password.length > 128 || salt == null || salt.size != 16) {
                result.error("invalid_input", "Invalid password derivation input.", null)
                return@setMethodCallHandler
            }
            passwordWorker.execute {
                val chars = password.toCharArray()
                val spec = PBEKeySpec(chars, salt, 600_000, 256)
                try {
                    val bytes = SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256")
                        .generateSecret(spec).encoded
                    runOnUiThread { result.success(bytes) }
                } catch (_: GeneralSecurityException) {
                    runOnUiThread { result.error("derive_failed", "Could not derive credential.", null) }
                } finally {
                    spec.clearPassword()
                    chars.fill('\u0000')
                }
            }
        }
    }

    override fun onDestroy() {
        passwordWorker.shutdown()
        super.onDestroy()
    }
}
