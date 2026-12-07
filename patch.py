# ============================================================
#  Timetable AI - Designed and developed by Mahmoud Ahmed Hassan
#  (c) 2026 Mahmoud Ahmed Hassan. All rights reserved.
# ============================================================
import os
import re
import shutil
import subprocess

# 0) صورة الهيدر + شعار التطبيق
os.makedirs('assets', exist_ok=True)
shutil.copy('header.jpg', 'assets/header.jpg')
subprocess.run(['flutter', 'pub', 'get'], check=True)
subprocess.run(['dart', 'run', 'flutter_launcher_icons'], check=True)

# 1) صلاحيات وإعدادات الإشعارات في ملف AndroidManifest
p = 'android/app/src/main/AndroidManifest.xml'
s = open(p, encoding='utf-8').read()
perms = '''<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>
    <uses-permission android:name="android.permission.SCHEDULE_EXACT_ALARM"/>
    <uses-permission android:name="android.permission.USE_EXACT_ALARM"/>
    <uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>
    <uses-permission android:name="android.permission.VIBRATE"/>
    <uses-permission android:name="android.permission.REQUEST_IGNORE_BATTERY_OPTIMIZATIONS"/>
    <uses-permission android:name="android.permission.READ_MEDIA_AUDIO"/>
    <uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32"/>
    '''
s = s.replace('<application', perms + '<application', 1)
recv = '''<receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationReceiver"/>
        <receiver android:exported="false" android:name="com.dexterous.flutterlocalnotifications.ScheduledNotificationBootReceiver">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
                <action android:name="android.intent.action.QUICKBOOT_POWERON"/>
                <action android:name="com.htc.intent.action.QUICKBOOT_POWERON"/>
            </intent-filter>
        </receiver>
    '''
s = s.replace('</application>', recv + '</application>', 1)
import re
s = re.sub(r'android:label="[^"]*"', 'android:label="جدول BUA"', s, count=1)
s = re.sub(r'(<application[^>]*>)', r'\1\n        <meta-data android:name="app.author" android:value="Mahmoud Ahmed Hassan"/>', s, count=1)
open(p, 'w', encoding='utf-8').write(s)

# 2) تفعيل desugaring اللي مكتبة الإشعارات محتاجاها
for name in ['android/app/build.gradle', 'android/app/build.gradle.kts']:
    if not os.path.exists(name):
        continue
    g = open(name, encoding='utf-8').read()
    if name.endswith('.kts'):
        g = g.replace('compileOptions {', 'compileOptions {\n        isCoreLibraryDesugaringEnabled = true', 1)
        g += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.0.4")\n}\n'
    else:
        g = g.replace('compileOptions {', 'compileOptions {\n        coreLibraryDesugaringEnabled true', 1)
        g += '\ndependencies {\n    coreLibraryDesugaring "com.android.tools:desugar_jdk_libs:2.0.4"\n}\n'
    # R8/shrink بيكسر المنبهات المجدولة في نسخة release، فبنقفله
    if name.endswith('.kts'):
        g = re.sub(r'(buildTypes\s*\{\s*(?:getByName\("release"\)|release)\s*\{)',
                   r'\1\n            isMinifyEnabled = false\n            isShrinkResources = false', g, count=1)
    else:
        g = re.sub(r'(buildTypes\s*\{\s*release\s*\{)',
                   r'\1\n            minifyEnabled false\n            shrinkResources false', g, count=1)
    open(name, 'w', encoding='utf-8').write(g)

# 3) كود أندرويد لاختيار صوت المنبه (نغمات الموبايل + أي ملف صوت/أغنية)
import glob, re
KOTLIN = r'''// Designed and developed by Mahmoud Ahmed Hassan. All rights reserved.
package __PKG__

import android.Manifest
import android.app.Activity
import android.content.ContentUris
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "bua/sound"
    private val rcFile = 7102
    private val rcPerm = 7103
    private val rcTone = 7104
    private val rcSched = 7106
    private var pendingSched: MethodChannel.Result? = null
    private var pendingTone: MethodChannel.Result? = null
    private var pendingFile: MethodChannel.Result? = null
    private var pendingList: MethodChannel.Result? = null
    private var player: MediaPlayer? = null
    private val handler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "listSounds" -> {
                        if (pendingList != null) { result.error("busy", "busy", null); return@setMethodCallHandler }
                        if (hasAudioPermission()) {
                            loadSounds(result, true)
                        } else {
                            pendingList = result
                            requestPermissions(arrayOf(audioPermission()), rcPerm)
                        }
                    }
                    "preview" -> {
                        val uri = call.argument<String>("uri")
                        if (uri == null) { result.success(null); return@setMethodCallHandler }
                        try { startPreview(uri); result.success(true) }
                        catch (e: Exception) { stopPreview(); result.error("fail", e.message, null) }
                    }
                    "stopPreview" -> { stopPreview(); result.success(null) }
                    "pickSystemTone" -> {
                        if (pendingTone != null) { result.error("busy", "busy", null); return@setMethodCallHandler }
                        pendingTone = result
                        val i = Intent(RingtoneManager.ACTION_RINGTONE_PICKER)
                        i.putExtra(RingtoneManager.EXTRA_RINGTONE_TYPE, RingtoneManager.TYPE_ALARM or RingtoneManager.TYPE_RINGTONE or RingtoneManager.TYPE_NOTIFICATION)
                        i.putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, true)
                        i.putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, false)
                        i.putExtra(RingtoneManager.EXTRA_RINGTONE_TITLE, "نغمات النظام")
                        val cur = call.argument<String>("current")
                        if (cur != null && cur.contains("/internal/")) {
                            i.putExtra(RingtoneManager.EXTRA_RINGTONE_EXISTING_URI, Uri.parse(cur))
                        }
                        startActivityForResult(i, rcTone)
                    }
                    "pickFile" -> {
                        if (pendingFile != null) { result.error("busy", "busy", null); return@setMethodCallHandler }
                        pendingFile = result
                        val i = Intent(Intent.ACTION_OPEN_DOCUMENT)
                        i.addCategory(Intent.CATEGORY_OPENABLE)
                        i.type = "audio/*"
                        i.putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("audio/*"))
                        i.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
                        startActivityForResult(i, rcFile)
                    }
                    "pickSchedule" -> {
                        if (pendingSched != null) { result.error("busy", "busy", null); return@setMethodCallHandler }
                        pendingSched = result
                        val i = Intent(Intent.ACTION_OPEN_DOCUMENT)
                        i.addCategory(Intent.CATEGORY_OPENABLE)
                        i.type = "*/*"
                        startActivityForResult(i, rcSched)
                    }
                    "openSettings" -> {
                        try {
                            val i = Intent(android.provider.Settings.ACTION_APPLICATION_DETAILS_SETTINGS)
                            i.data = Uri.parse("package:" + packageName)
                            startActivity(i)
                            result.success(true)
                        } catch (e: Exception) { result.success(false) }
                    }
                    "timezone" -> result.success(java.util.TimeZone.getDefault().id)
                    "batteryIgnored" -> {
                        val pm = getSystemService(POWER_SERVICE) as android.os.PowerManager
                        result.success(pm.isIgnoringBatteryOptimizations(packageName))
                    }
                    "requestBattery" -> {
                        try {
                            val i = Intent(android.provider.Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS)
                            i.data = Uri.parse("package:" + packageName)
                            startActivity(i)
                            result.success(true)
                        } catch (e: Exception) {
                            try {
                                startActivity(Intent(android.provider.Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
                                result.success(true)
                            } catch (e2: Exception) { result.success(false) }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun audioPermission(): String =
        if (Build.VERSION.SDK_INT >= 33) Manifest.permission.READ_MEDIA_AUDIO
        else Manifest.permission.READ_EXTERNAL_STORAGE

    private fun hasAudioPermission(): Boolean =
        checkSelfPermission(audioPermission()) == PackageManager.PERMISSION_GRANTED

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == rcPerm) {
            val r = pendingList
            pendingList = null
            if (r != null) loadSounds(r, grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED)
        }
    }

    // الملفات الصوتية اللي على الموبايل (موسيقى + نغمات نازلة) - من غير نغمات النظام
    private fun loadSounds(result: MethodChannel.Result, withMusic: Boolean) {
        Thread {
            val music = ArrayList<Map<String, String>>()
            if (withMusic) {
                try {
                    val base = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
                    val proj = arrayOf(MediaStore.Audio.Media._ID, MediaStore.Audio.Media.TITLE, MediaStore.Audio.Media.ARTIST)
                    contentResolver.query(base, proj, null, null,
                        MediaStore.Audio.Media.TITLE + " COLLATE NOCASE ASC")?.use { c ->
                        while (c.moveToNext()) {
                            val id = c.getLong(0)
                            val title = c.getString(1) ?: "بدون اسم"
                            var artist = c.getString(2) ?: ""
                            if (artist == "<unknown>") artist = ""
                            music.add(mapOf("uri" to ContentUris.withAppendedId(base, id).toString(),
                                "title" to title, "artist" to artist))
                        }
                    }
                } catch (e: Exception) {}
            }
            runOnUiThread {
                result.success(mapOf("music" to music, "musicAllowed" to withMusic))
            }
        }.start()
    }

    private fun startPreview(uri: String) {
        stopPreview()
        val mp = MediaPlayer()
        mp.setAudioAttributes(AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ALARM)
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build())
        mp.setDataSource(this, Uri.parse(uri))
        mp.setOnPreparedListener { it.start() }
        mp.setOnCompletionListener { stopPreview() }
        mp.setOnErrorListener { _, _, _ -> stopPreview(); true }
        mp.prepareAsync()
        player = mp
        handler.postDelayed({ stopPreview() }, 10000)
    }

    private fun stopPreview() {
        handler.removeCallbacksAndMessages(null)
        val p = player
        player = null
        if (p != null) {
            try { p.stop() } catch (e: Exception) {}
            try { p.release() } catch (e: Exception) {}
        }
    }

    override fun onDestroy() {
        stopPreview()
        super.onDestroy()
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == rcTone) {
            val tr = pendingTone
            pendingTone = null
            if (tr == null) return
            val picked: Uri? = if (resultCode == Activity.RESULT_OK && data != null)
                data.getParcelableExtra(RingtoneManager.EXTRA_RINGTONE_PICKED_URI) else null
            if (picked == null) { tr.success(null); return }
            val s = picked.toString()
            val isDefault = s.startsWith("content://settings/")
            var title = "نغمة النظام"
            try { title = RingtoneManager.getRingtone(this, picked).getTitle(this) } catch (e: Exception) {}
            if (isDefault) {
                tr.success(mapOf<String, String?>("uri" to null, "title" to "الافتراضي"))
            } else {
                tr.success(mapOf<String, String?>("uri" to s, "title" to title))
            }
            return
        }
        if (requestCode == rcSched) {
            val sr = pendingSched
            pendingSched = null
            if (sr == null) return
            val sSrc = data?.data
            if (resultCode != Activity.RESULT_OK || sSrc == null) { sr.success(null); return }
            Thread {
                try {
                    val sName = displayName(sSrc)
                    val sText = readScheduleText(sSrc, sName)
                    runOnUiThread { sr.success(mapOf<String, String?>("name" to sName, "text" to sText)) }
                } catch (e: Exception) {
                    runOnUiThread { sr.error("fail", e.message, null) }
                }
            }.start()
            return
        }
        if (requestCode != rcFile) return
        val r = pendingFile
        pendingFile = null
        if (r == null) return
        val src = data?.data
        if (resultCode != Activity.RESULT_OK || src == null) { r.success(null); return }
        Thread {
            try {
                val name = displayName(src)
                val out = makeReadable(src, name)
                runOnUiThread { r.success(mapOf<String, String?>("uri" to out.toString(), "title" to name)) }
            } catch (e: Exception) {
                runOnUiThread { r.error("fail", e.message, null) }
            }
        }.start()
    }

    // قراءة ملف الجدول: xlsx أو csv أو نص عادي
    private fun readScheduleText(uri: Uri, name: String): String {
        if (name.lowercase().endsWith(".xls")) throw Exception("xls")
        val bytes = contentResolver.openInputStream(uri)!!.use { it.readBytes() }
        if (bytes.size > 4 && bytes[0] == 0x50.toByte() && bytes[1] == 0x4B.toByte()) {
            return readXlsx(bytes)
        }
        var s = String(bytes, Charsets.UTF_8)
        if (s.startsWith("\uFEFF")) s = s.substring(1)
        return s
    }

    private fun readXlsx(bytes: ByteArray): String {
        val files = HashMap<String, String>()
        val zin = java.util.zip.ZipInputStream(java.io.ByteArrayInputStream(bytes))
        var e = zin.nextEntry
        while (e != null) {
            val n = e.name
            if (n == "xl/sharedStrings.xml" || (n.startsWith("xl/worksheets/sheet") && n.endsWith(".xml"))) {
                files[n] = String(zin.readBytes(), Charsets.UTF_8)
            }
            e = zin.nextEntry
        }
        val shared: List<String> = files["xl/sharedStrings.xml"]?.let { parseShared(it) } ?: ArrayList<String>()
        val key = if (files.containsKey("xl/worksheets/sheet1.xml")) "xl/worksheets/sheet1.xml"
            else files.keys.filter { it.startsWith("xl/worksheets/sheet") }.sorted().firstOrNull() ?: return ""
        return parseSheet(files[key]!!, shared)
    }

    private fun parseShared(xml: String): List<String> {
        val out = ArrayList<String>()
        val p = android.util.Xml.newPullParser()
        p.setInput(java.io.StringReader(xml))
        var cur = StringBuilder()
        var inSi = false
        var inT = false
        var ev = p.eventType
        while (ev != org.xmlpull.v1.XmlPullParser.END_DOCUMENT) {
            if (ev == org.xmlpull.v1.XmlPullParser.START_TAG) {
                if (p.name == "si") { cur = StringBuilder(); inSi = true }
                else if (p.name == "t" && inSi) inT = true
            } else if (ev == org.xmlpull.v1.XmlPullParser.TEXT) {
                if (inT) cur.append(p.text)
            } else if (ev == org.xmlpull.v1.XmlPullParser.END_TAG) {
                if (p.name == "t") inT = false
                else if (p.name == "si") { out.add(cur.toString()); inSi = false }
            }
            ev = p.next()
        }
        return out
    }

    private fun colIndex(ref: String): Int {
        var n = 0
        for (ch in ref) {
            if (ch in 'A'..'Z') n = n * 26 + (ch - 'A' + 1) else break
        }
        return if (n == 0) 0 else n - 1
    }

    // الخلايا الزمنية في إكسل أرقام كسرية (0.375 = 9:00)
    private fun numToTime(s: String): String {
        val d = s.trim().toDoubleOrNull() ?: return s
        if (d > 0.0 && d < 1.0) {
            val m = Math.round(d * 1440.0).toInt() % 1440
            return (m / 60).toString() + ":" + (m % 60).toString().padStart(2, '0')
        }
        return s
    }

    private fun parseSheet(xml: String, shared: List<String>): String {
        val p = android.util.Xml.newPullParser()
        p.setInput(java.io.StringReader(xml))
        val sb = StringBuilder()
        var row = java.util.TreeMap<Int, String>()
        var col = 0
        var type = ""
        var inV = false
        var inT = false
        var inIs = false
        var vText = StringBuilder()
        var ev = p.eventType
        while (ev != org.xmlpull.v1.XmlPullParser.END_DOCUMENT) {
            if (ev == org.xmlpull.v1.XmlPullParser.START_TAG) {
                when (p.name) {
                    "row" -> row = java.util.TreeMap<Int, String>()
                    "c" -> {
                        col = colIndex(p.getAttributeValue(null, "r") ?: "")
                        type = p.getAttributeValue(null, "t") ?: ""
                        vText = StringBuilder()
                    }
                    "v" -> inV = true
                    "is" -> inIs = true
                    "t" -> if (inIs) inT = true
                }
            } else if (ev == org.xmlpull.v1.XmlPullParser.TEXT) {
                if (inV || inT) vText.append(p.text)
            } else if (ev == org.xmlpull.v1.XmlPullParser.END_TAG) {
                when (p.name) {
                    "v" -> inV = false
                    "t" -> inT = false
                    "is" -> inIs = false
                    "c" -> {
                        var cell = vText.toString()
                        if (type == "s") cell = shared.getOrNull(cell.trim().toIntOrNull() ?: -1) ?: ""
                        else if (type == "" || type == "n") cell = numToTime(cell)
                        row[col] = cell.replace("\t", " ").replace("\n", " ").replace("\r", " ").trim()
                    }
                    "row" -> {
                        if (row.isNotEmpty()) {
                            val parts = ArrayList<String>()
                            for (k in 0..row.lastKey()) parts.add(row[k] ?: "")
                            sb.append(parts.joinToString("\t")).append("\n")
                        }
                    }
                }
            }
            ev = p.next()
        }
        return sb.toString()
    }

    private fun displayName(uri: Uri): String {
        var name = "صوت مخصص"
        try {
            contentResolver.query(uri, null, null, null, null)?.use { c ->
                val idx = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (idx >= 0 && c.moveToFirst()) name = c.getString(idx) ?: name
            }
        } catch (e: Exception) {}
        return name
    }

    // ملف من مدير الملفات: بننسخه لمجلد المنبهات عشان نظام الإشعارات يقدر يقرأه (أندرويد 10+)
    private fun makeReadable(src: Uri, name: String): Uri {
        if (Build.VERSION.SDK_INT >= 29) {
            val prefs = getSharedPreferences("bua_sound", MODE_PRIVATE)
            prefs.getString("last", null)?.let {
                try { contentResolver.delete(Uri.parse(it), null, null) } catch (e: Exception) {}
            }
            val mime = contentResolver.getType(src) ?: "audio/mpeg"
            val v = ContentValues().apply {
                put(MediaStore.Audio.Media.DISPLAY_NAME, "bua_" + System.currentTimeMillis() + "_" + name)
                put(MediaStore.Audio.Media.MIME_TYPE, mime)
                put(MediaStore.Audio.Media.RELATIVE_PATH, "Alarms/BUA")
                put(MediaStore.Audio.Media.IS_ALARM, 1)
                put(MediaStore.Audio.Media.IS_PENDING, 1)
            }
            val dst = contentResolver.insert(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, v)
                ?: throw Exception("insert failed")
            contentResolver.openInputStream(src)!!.use { i ->
                contentResolver.openOutputStream(dst)!!.use { o -> i.copyTo(o) }
            }
            val done = ContentValues()
            done.put(MediaStore.Audio.Media.IS_PENDING, 0)
            contentResolver.update(dst, done, null, null)
            prefs.edit().putString("last", dst.toString()).apply()
            return dst
        }
        try { contentResolver.takePersistableUriPermission(src, Intent.FLAG_GRANT_READ_URI_PERMISSION) } catch (e: Exception) {}
        try { grantUriPermission("com.android.systemui", src, Intent.FLAG_GRANT_READ_URI_PERMISSION) } catch (e: Exception) {}
        return src
    }
}
'''
found = glob.glob('android/app/src/main/**/MainActivity.*', recursive=True)
if found:
    f = found[0]
    src = open(f, encoding='utf-8').read()
    m = re.search(r'package\s+([\w.]+)', src)
    pkg = m.group(1) if m else 'com.example.b3_schedule'
    d = os.path.dirname(f)
    for old in found:
        os.remove(old)
    open(os.path.join(d, 'MainActivity.kt'), 'w', encoding='utf-8').write(
        KOTLIN.replace('__PKG__', pkg))
else:
    print('WARNING: MainActivity not found - sound picker will not work')
print('patched')
