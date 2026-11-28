package com.jarvis.jarvis_omega

import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import rikka.shizuku.Shizuku
import java.io.BufferedReader
import java.io.InputStreamReader
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val executor = Executors.newSingleThreadExecutor()
    private val requestCode = 4161
    private val channelName = "com.jarvis/device"
    private val preferences by lazy { getSharedPreferences("jarvis_package_actions", MODE_PRIVATE) }
    private val protectedPrefixes = listOf(
        "com.android.systemui", "com.android.phone", "com.android.server.telecom",
        "com.android.settings", "com.android.permissioncontroller", "com.google.android.permissioncontroller",
        "com.google.android.gms", "com.google.android.gsf", "com.android.providers.",
        "com.android.packageinstaller", "com.google.android.packageinstaller",
        "com.sec.android.app.launcher", "com.samsung.android.app.telephonyui",
        "com.samsung.android.dialer", "com.samsung.android.incallui"
    )

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "shizukuStatus" -> result.success(isShizukuReady())
                    "requestShizuku" -> requestShizuku(result)
                    "listPackages" -> runAsync(result) { listPackages() }
                    "uninstallPackage" -> {
                        val pkg = call.argument<String>("packageName")
                        if (pkg == null) result.error("INVALID_PACKAGE", "اسم الحزمة مفقود", null)
                        else runAsync(result) { changePackage(pkg, restore = false) }
                    }
                    "restorePackage" -> {
                        val pkg = call.argument<String>("packageName")
                        if (pkg == null) result.error("INVALID_PACKAGE", "اسم الحزمة مفقود", null)
                        else runAsync(result) { changePackage(pkg, restore = true) }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun runAsync(result: MethodChannel.Result, action: () -> Any?) {
        executor.execute {
            try {
                val value = action()
                runOnUiThread { result.success(value) }
            } catch (e: Exception) {
                runOnUiThread { result.error("DEVICE_ACTION_FAILED", e.message ?: "تعذر تنفيذ الإجراء", null) }
            }
        }
    }

    private fun isShizukuReady(): Boolean = try {
        Shizuku.pingBinder() && Shizuku.checkSelfPermission() == PackageManager.PERMISSION_GRANTED
    } catch (_: Exception) { false }

    private fun requestShizuku(result: MethodChannel.Result) {
        try {
            if (!Shizuku.pingBinder()) {
                result.error("SHIZUKU_NOT_RUNNING", "شغّل خدمة Shizuku أولًا", null)
                return
            }
            if (Shizuku.checkSelfPermission() == PackageManager.PERMISSION_GRANTED) {
                result.success(true)
            } else {
                Shizuku.requestPermission(requestCode)
                result.success(true)
            }
        } catch (e: Exception) {
            result.error("SHIZUKU_REQUEST_FAILED", e.message ?: "تعذر طلب إذن Shizuku", null)
        }
    }

    private fun listPackages(): List<Map<String, Any>> {
        val removed = preferences.getStringSet("removed", emptySet()).orEmpty()
        val installed = packageManager.getInstalledApplications(PackageManager.GET_META_DATA)
            .filter { it.packageName != packageName }
            .associateBy { it.packageName }
        val rows = installed.values.map { app ->
            val pkg = app.packageName
            mapOf(
                "packageName" to pkg,
                "label" to app.loadLabel(packageManager).toString(),
                "system" to ((app.flags and ApplicationInfo.FLAG_SYSTEM) != 0),
                "removed" to false,
                "protected" to isProtected(pkg)
            )
        }.toMutableList()
        removed.filter { it !in installed && it != packageName }.forEach { pkg ->
            rows.add(mapOf(
                "packageName" to pkg,
                "label" to pkg,
                "system" to true,
                "removed" to true,
                "protected" to isProtected(pkg)
            ))
        }
        return rows.sortedBy { (it["label"] as String).lowercase() }
    }

    private fun isProtected(pkg: String): Boolean = protectedPrefixes.any { pkg == it || pkg.startsWith(it) }

    private fun changePackage(pkg: String, restore: Boolean): Boolean {
        require(pkg.matches(Regex("^[A-Za-z0-9_]+(?:\\.[A-Za-z0-9_]+)+$"))) { "اسم الحزمة غير صالح" }
        if (!restore && isProtected(pkg)) throw SecurityException("هذه الحزمة أساسية ومحميّة")
        if (!isShizukuReady()) throw IllegalStateException("شغّل Shizuku وامنح JARVIS الإذن")
        val knownRemoved = preferences.getStringSet("removed", emptySet()).orEmpty()
        if (restore && pkg !in knownRemoved) throw IllegalArgumentException("لا توجد إزالة مسجلة لهذه الحزمة بواسطة JARVIS")
        val command = if (restore) "cmd package install-existing --user 0 $pkg" else "pm uninstall --user 0 $pkg"
        val process = Shizuku.newProcess(arrayOf("sh", "-c", command), null, null)
        val output = BufferedReader(InputStreamReader(process.inputStream)).readText()
        val error = BufferedReader(InputStreamReader(process.errorStream)).readText()
        val exitCode = process.waitFor()
        if (exitCode != 0) throw IllegalStateException((error.ifBlank { output }).trim().ifBlank { "فشل أمر Package Manager" })
        val updated = knownRemoved.toMutableSet()
        if (restore) updated.remove(pkg) else updated.add(pkg)
        preferences.edit().putStringSet("removed", updated).apply()
        return true
    }

    override fun onDestroy() {
        executor.shutdownNow()
        super.onDestroy()
    }
}
