package dev.zernanvash.juanderquest

import android.content.Intent
import android.net.Uri
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.juanderquest.app/installer"
    private var trailNotifications: TrailNotificationBridge? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        ArSensorBridge(applicationContext, messenger)
        ArCoreBridge(this, messenger)
        TrailVlogCompilerBridge(applicationContext, messenger)
        trailNotifications = TrailNotificationBridge(this, messenger).also { it.handleIntent(intent) }
        flutterEngine.platformViewsController.registry
            .registerViewFactory("jdq/arcore_view", ArCoreViewFactory(this, messenger))

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            if (call.method == "installApk") {
                // Plan 133 WP-3: the Play build never installs APKs itself.
                if (!BuildConfig.ALLOW_SIDELOAD_UPDATER) {
                    result.error("UNSUPPORTED_DISTRIBUTION", "Updates come from Google Play.", null)
                    return@setMethodCallHandler
                }
                val filePath = call.argument<String>("filePath")
                if (filePath != null) {
                    try {
                        val file = File(filePath)
                        if (!file.exists()) {
                            result.error("FILE_NOT_FOUND", "APK file does not exist at $filePath", null)
                            return@setMethodCallHandler
                        }

                        val uri: Uri = FileProvider.getUriForFile(
                            context,
                            "${context.packageName}.fileprovider",
                            file
                        )

                        val intent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(uri, "application/vnd.android.package-archive")
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }

                        context.startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        result.error("INSTALL_ERROR", e.message, null)
                    }
                } else {
                    result.error("INVALID_ARGUMENT", "filePath is null", null)
                }
            } else {
                result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        trailNotifications?.handleIntent(intent)
    }
}
