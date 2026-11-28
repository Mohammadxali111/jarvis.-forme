package com.jarvis.jarvis_omega

import android.content.pm.ApplicationInfo
import android.content.pm.PackageManager
import android.content.ComponentName
import android.content.Intent
import android.content.ServiceConnection
import android.app.role.RoleManager
import android.os.Build
import android.os.IBinder
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import rikka.shizuku.Shizuku
import java.util.concurrent.Executors

class MainActivity : FlutterActivity() {
    private val executor = Executors.newSingleThreadExecutor()
    private val requestCode = 4161
    private val assistantRequestCode = 4162
    private val homeRequestCode = 4163
    private val channelName = "com.jarvis/device"
    private var deviceChannel: MethodChannel? = null
    private val preferences by lazy { getSharedPreferences("jarvis_package_actions", MODE_PRIVATE) }
    private val shellLock = java.lang.Object()
    @Volatile private var shellService: IJarvisCommandService? = null
    private val shellArgs by lazy {
        Shizuku.UserServiceArgs(ComponentName(this, ShizukuCommandService::class.java))
            .daemon(false)
            .processNameSuffix("jarvis-shell")
            .debuggable(false)
            .version(1)
    }
    private val shellConnection = object : ServiceConnection {
        override fun onServiceConnected(name: ComponentName, service: IBinder?) {
            synchronized(shellLock) {
                shellService = service?.let { IJarvisCommandService.Stub.asInterface(it) }
                shellLock.notifyAll()
            }
        }

        override fun onServiceDisconnected(name: ComponentName) {
            synchronized(shellLock) {
                shellService = null
                shellLock.notifyAll()
            }
        }
    }
    override fun getInitialRoute(): String {
        return if (intent?.categories?.contains(Intent.CATEGORY_HOME) == true) "/home" else super.getInitialRoute() ?: "/"
    }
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
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        deviceChannel = channel
        channel.setMethodCallHandler { call, result ->
                when (call.method) {
                    "shizukuStatus" -> result.success(isShizukuReady())
                    "requestShizuku" -> requestShizuku(result)
                    "assistantRoleEnabled" -> result.success(isRoleHeld(RoleManager.ROLE_ASSISTANT))
                    "homeRoleEnabled" -> result.success(isRoleHeld(RoleManager.ROLE_HOME))
                    "requestAssistantRole" -> requestRole(RoleManager.ROLE_ASSISTANT, assistantRequestCode, result)
                    "requestHomeRole" -> requestRole(RoleManager.ROLE_HOME, homeRequestCode, result)
                    "consumeHomeLaunch" -> result.success(consumeHomeLaunch())
                    "listLaunchableApps" -> result.success(listLaunchableApps())
                    "launchPackage" -> {
                        val pkg = call.argument<String>("packageName")
                        if (pkg == null) result.error("INVALID_PACKAGE", "اسم الحزمة مفقود", null)
                        else try { result.success(launchPackage(pkg)) } catch (e: Exception) { result.error("LAUNCH_FAILED", e.message ?: "تعذر فتح التطبيق", null) }
                    }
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

    private fun isRoleHeld(role: String): Boolean {
        return try {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
                false
            } else {
                val manager = getSystemService(RoleManager::class.java)
                manager != null && manager.isRoleAvailable(role) && manager.isRoleHeld(role)
            }
        } catch (_: Exception) { false }
    }

    private fun requestRole(role: String, requestCode: Int, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            result.error("ROLE_UNSUPPORTED", "يتطلب هذا الخيار Android 10 أو أحدث", null)
            return
        }
        try {
            val manager = getSystemService(RoleManager::class.java)
            if (manager == null || !manager.isRoleAvailable(role)) {
                result.error("ROLE_UNAVAILABLE", "هذا الدور غير متاح على إصدار Android الحالي", null)
            } else if (manager.isRoleHeld(role)) {
                result.success(true)
            } else {
                startActivityForResult(manager.createRequestRoleIntent(role), requestCode)
                result.success(true)
            }
        } catch (e: Exception) {
            result.error("ROLE_REQUEST_FAILED", e.message ?: "تعذر طلب دور Android", null)
        }
    }

    private fun consumeHomeLaunch(): Boolean {
        val current = intent
        val isHome = current?.categories?.contains(Intent.CATEGORY_HOME) == true
        if (isHome) current?.removeCategory(Intent.CATEGORY_HOME)
        return isHome
    }

    private fun listLaunchableApps(): List<Map<String, String>> {
        val query = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        return packageManager.queryIntentActivities(query, 0)
            .mapNotNull { resolve ->
                val info = resolve.activityInfo ?: return@mapNotNull null
                if (info.packageName == packageName) return@mapNotNull null
                mapOf(
                    "packageName" to info.packageName,
                    "label" to resolve.loadLabel(packageManager).toString()
                )
            }
            .distinctBy { it["packageName"] }
            .sortedBy { it["label"]?.lowercase() }
    }

    private fun launchPackage(pkg: String): Boolean {
        require(pkg.matches(Regex("^[A-Za-z0-9_]+(?:\\.[A-Za-z0-9_]+)+$"))) { "اسم الحزمة غير صالح" }
        val launchIntent = packageManager.getLaunchIntentForPackage(pkg) ?: return false
        launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        startActivity(launchIntent)
        return true
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.categories?.contains(Intent.CATEGORY_HOME) == true) {
            deviceChannel?.invokeMethod("homeLaunched", null)
        }
    }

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
        val output = getShellService().runCommand(command)
        val result = output.split('\n', limit = 2)
        val exitCode = result.firstOrNull()?.toIntOrNull() ?: -1
        if (exitCode != 0) throw IllegalStateException(result.getOrElse(1) { "فشل أمر Package Manager" })
        val updated = knownRemoved.toMutableSet()
        if (restore) updated.remove(pkg) else updated.add(pkg)
        preferences.edit().putStringSet("removed", updated).apply()
        return true
    }

    private fun getShellService(): IJarvisCommandService {
        shellService?.let { if (it.asBinder().isBinderAlive) return it }
        synchronized(shellLock) {
            shellService?.let { if (it.asBinder().isBinderAlive) return it }
            Shizuku.bindUserService(shellArgs, shellConnection)
            var remaining = 15_000L
            val started = System.currentTimeMillis()
            while (shellService == null && remaining > 0) {
                shellLock.wait(remaining)
                remaining = 15_000L - (System.currentTimeMillis() - started)
            }
            return shellService ?: throw IllegalStateException("انتهت مهلة تشغيل خدمة Shizuku")
        }
    }

    override fun onDestroy() {
        try { Shizuku.unbindUserService(shellArgs, shellConnection, true) } catch (_: Exception) { }
        executor.shutdownNow()
        super.onDestroy()
    }
}
