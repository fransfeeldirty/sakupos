package com.seporsi.seporsi_mini_pos

import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.content.FileProvider
import androidx.core.content.pm.ShortcutInfoCompat
import androidx.core.content.pm.ShortcutManagerCompat
import androidx.core.graphics.drawable.IconCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.math.min

class MainActivity : FlutterActivity() {
    companion object {
        private const val UPDATER_CHANNEL = "com.seporsi.seporsi_mini_pos/updater"
    }

    private fun buildShortcutIcon(iconPath: String?): IconCompat {
        if (!iconPath.isNullOrBlank()) {
            val file = File(iconPath)
            if (file.exists()) {
                val decoded = BitmapFactory.decodeFile(file.absolutePath)
                if (decoded != null) {
                    val size = 192
                    val output = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
                    val canvas = Canvas(output)
                    canvas.drawColor(Color.WHITE)

                    val pad = 16
                    val avail = size - (pad * 2)
                    val scale = min(
                        avail.toFloat() / decoded.width.toFloat(),
                        avail.toFloat() / decoded.height.toFloat(),
                    )
                    val drawW = (decoded.width * scale).toInt().coerceAtLeast(1)
                    val drawH = (decoded.height * scale).toInt().coerceAtLeast(1)
                    val scaled = Bitmap.createScaledBitmap(decoded, drawW, drawH, true)
                    val left = (size - drawW) / 2f
                    val top = (size - drawH) / 2f
                    canvas.drawBitmap(scaled, left, top, null)
                    if (scaled != decoded) scaled.recycle()
                    decoded.recycle()
                    return IconCompat.createWithBitmap(output)
                }
            }
        }
        return IconCompat.createWithResource(this, R.mipmap.ic_launcher)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            UPDATER_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "installApk" -> {
                    val filePath = call.argument<String>("filePath")
                    if (filePath.isNullOrBlank()) {
                        result.error("INVALID_ARGS", "Path file APK tidak valid.", null)
                        return@setMethodCallHandler
                    }
                    val file = File(filePath)
                    if (!file.exists()) {
                        result.error("FILE_NOT_FOUND", "File APK tidak ditemukan.", null)
                        return@setMethodCallHandler
                    }

                    // Android 8+ requires user opt-in for installing APKs from this app
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
                        !packageManager.canRequestPackageInstalls()
                    ) {
                        val settingsIntent = Intent(
                            Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                            Uri.parse("package:$packageName"),
                        ).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(settingsIntent)
                        result.success("permission_required")
                        return@setMethodCallHandler
                    }

                    try {
                        val apkUri = FileProvider.getUriForFile(
                            this,
                            "$packageName.fileprovider",
                            file,
                        )
                        val installIntent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(apkUri, "application/vnd.android.package-archive")
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(installIntent)
                        result.success("started")
                    } catch (e: Exception) {
                        result.error("INSTALL_ERROR", e.message ?: "Gagal membuka installer APK.", null)
                    }
                }
                "pinHomeShortcut" -> {
                    if (!ShortcutManagerCompat.isRequestPinShortcutSupported(this)) {
                        result.success("unsupported")
                        return@setMethodCallHandler
                    }
                    val rawLabel = call.argument<String>("label")?.trim().orEmpty()
                    val label = if (rawLabel.isEmpty()) "SakuPOS" else rawLabel
                    val iconPath = call.argument<String>("iconPath")

                    try {
                        val icon = buildShortcutIcon(iconPath)
                        val launchIntent = Intent(this, MainActivity::class.java).apply {
                            action = Intent.ACTION_MAIN
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
                        }
                        val shortcut = ShortcutInfoCompat.Builder(
                            this,
                            "sakupos_brand_${System.currentTimeMillis()}",
                        )
                            .setShortLabel(label)
                            .setLongLabel(label)
                            .setIcon(icon)
                            .setIntent(launchIntent)
                            .build()

                        val ok = ShortcutManagerCompat.requestPinShortcut(this, shortcut, null)
                        result.success(if (ok) "requested" else "unsupported")
                    } catch (e: Exception) {
                        result.error(
                            "SHORTCUT_ERROR",
                            e.message ?: "Gagal membuat shortcut beranda.",
                            null,
                        )
                    }
                }
                else -> result.notImplemented()
            }
        }
    }
}
