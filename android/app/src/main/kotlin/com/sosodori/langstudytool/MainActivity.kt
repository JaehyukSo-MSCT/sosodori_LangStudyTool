package com.sosodori.langstudytool

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * 안드로이드 기본 파일 고르기 창(시스템 문서 선택기)을 직접 띄운다 (F2-1·F5-3, D-018).
 *
 * 왜 라이브러리(file_picker)를 안 쓰나: file_picker는 고른 파일을 앱 안으로 통째로 복사한 뒤
 * 경로를 돌려준다. 2GB 영화면 열 때마다 수십 초 기다리고 저장 공간도 그만큼 더 쓴다.
 * 여기서는 복사하지 않고 `content://` 주소를 그대로 돌려주고, 재생 엔진(media_kit)이
 * 그 주소를 바로 연다.
 *
 * 고른 파일은 "계속 읽기 권한"(persistable permission)을 받아 둔다 — 앱을 껐다 켜도
 * 같은 주소로 다시 열 수 있어야 영상마다 저장한 자막 파일을 되살리고, 최근 목록(F2-3)에서 영상을 다시 연다.
 */
class MainActivity : FlutterActivity() {
    private val channelName = "langstudytool/files"
    private val pickRequestCode = 4101

    /** 지금 고르는 중인 요청의 답장 자리. 동시에 두 창은 열지 않는다. */
    private var pendingResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler(::onCall)
    }

    private fun onCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "pickVideo" -> openPicker(
                result,
                // AVI·MKV는 폰마다 형식 이름(MIME)이 제각각이라 video/* 만으로는 안 보이는 일이 있다.
                arrayOf(
                    "video/*",
                    "application/x-matroska",
                    "application/octet-stream",
                ),
            )
            // 자막(SMI·SRT·ASS…)은 형식 이름이 정해져 있지 않아 모든 파일을 보여 준다.
            "pickSubtitle" -> openPicker(result, null)
            "readBytes" -> readBytes(call.argument<String>("uri"), result)
            "canOpenAll" -> canOpenAll(call.argument<List<String>>("uris"), result)
            else -> result.notImplemented()
        }
    }

    private fun openPicker(result: MethodChannel.Result, mimeTypes: Array<String>?) {
        if (pendingResult != null) {
            result.error("busy", "이미 파일 고르기 창이 열려 있습니다", null)
            return
        }
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            if (mimeTypes != null) putExtra(Intent.EXTRA_MIME_TYPES, mimeTypes)
            addFlags(
                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION,
            )
        }
        pendingResult = result
        try {
            startActivityForResult(intent, pickRequestCode)
        } catch (e: Exception) {
            pendingResult = null
            result.error("no_picker", "파일 고르기 창을 열 수 없습니다", e.message)
        }
    }

    @Deprecated("FlutterActivity는 ActivityResult API를 쓰지 않아 이 방식을 쓴다")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != pickRequestCode) return
        val result = pendingResult ?: return
        pendingResult = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(null) // 사용자가 고르지 않고 닫음
            return
        }
        try {
            contentResolver.takePersistableUriPermission(
                uri,
                Intent.FLAG_GRANT_READ_URI_PERMISSION,
            )
        } catch (_: SecurityException) {
            // 계속 읽기 권한을 안 주는 저장소도 있다. 이번 재생은 되므로 그냥 넘어간다.
        }
        var name: String? = null
        var size: Long? = null
        try {
            contentResolver.query(uri, null, null, null, null)?.use { c ->
                if (c.moveToFirst()) {
                    val n = c.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                    val s = c.getColumnIndex(OpenableColumns.SIZE)
                    if (n >= 0 && !c.isNull(n)) name = c.getString(n)
                    if (s >= 0 && !c.isNull(s)) size = c.getLong(s)
                }
            }
        } catch (_: Exception) {
        }
        result.success(
            mapOf(
                "uri" to uri.toString(),
                "name" to (name ?: uri.lastPathSegment ?: "이름 없음"),
                "size" to size,
            ),
        )
    }

    /**
     * 자막 파일 내용을 읽는다. 자막은 작아서(보통 100KB 안쪽) 통째로 읽어도 된다.
     * 영상을 잘못 고른 경우를 막으려고 20MB에서 끊는다.
     */
    private fun readBytes(uriText: String?, result: MethodChannel.Result) {
        if (uriText == null) {
            result.error("bad_args", "주소가 없습니다", null)
            return
        }
        Thread {
            try {
                val maxBytes = 20 * 1024 * 1024
                val bytes = contentResolver.openInputStream(Uri.parse(uriText))?.use { input ->
                    val out = java.io.ByteArrayOutputStream()
                    val buf = ByteArray(64 * 1024)
                    while (true) {
                        val n = input.read(buf)
                        if (n < 0) break
                        out.write(buf, 0, n)
                        if (out.size() > maxBytes) throw IllegalStateException("too_big")
                    }
                    out.toByteArray()
                } ?: throw IllegalStateException("cannot_open")
                runOnUiThread { result.success(bytes) }
            } catch (e: Exception) {
                runOnUiThread { result.error("read_failed", "파일을 읽을 수 없습니다", e.message) }
            }
        }.start()
    }

    /**
     * 최근 목록 카드마다 "파일이 아직 열리는지" 확인한다 (S1: 지워졌거나 옮겨진 파일은 흐리게).
     * 실제로 열어 보고 바로 닫는다 — 이름만 조회하면 권한이 풀린 파일도 있는 것처럼 보일 수 있어서.
     * 카드가 많으면 시간이 걸릴 수 있어 화면 일(UI 스레드)과 따로 돌린다.
     */
    private fun canOpenAll(uris: List<String>?, result: MethodChannel.Result) {
        if (uris == null) {
            result.error("bad_args", "주소가 없습니다", null)
            return
        }
        Thread {
            val answers = uris.map { text ->
                try {
                    contentResolver.openFileDescriptor(Uri.parse(text), "r")?.use { true } ?: false
                } catch (_: Exception) {
                    false
                }
            }
            runOnUiThread { result.success(answers) }
        }.start()
    }
}
