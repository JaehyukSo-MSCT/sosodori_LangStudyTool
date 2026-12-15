package com.sosodori.langstudytool

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.provider.DocumentsContract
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
    private val folderRequestCode = 4102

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
            "pickFolder" -> pickFolder(call.argument<String>("near"), result)
            "listSubtitleFiles" -> listSubtitleFiles(call.argument<List<String>>("trees"), result)
            "releaseFolder" -> releaseFolder(call.argument<String>("uri"), result)
            "appVersion" -> appVersion(result)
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
        if (requestCode == folderRequestCode) {
            onFolderPicked(resultCode, data)
            return
        }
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

    /**
     * 폴더 한 번 허락 (F5-2, D-020). 안드로이드 기본 "폴더 고르기" 창을 띄우고, 고른 폴더를
     * 계속 읽을 수 있게 권한을 받아 둔다. 그 뒤로는 그 폴더 안에서 같은 이름 자막을 스스로 찾는다.
     *
     * 안드로이드 11부터는 저장소 맨 위 폴더와 Download 폴더 **자체**는 고를 수 없다 (안드로이드 규칙).
     * Movies나 Download 안의 하위 폴더는 된다.
     *
     * [near]: 지금 영상 주소. 폴더 탐색으로 고른 영상이면 그 영상이 든 폴더에서 창을 연다.
     */
    private fun pickFolder(near: String?, result: MethodChannel.Result) {
        if (pendingResult != null) {
            result.error("busy", "이미 파일 고르기 창이 열려 있습니다", null)
            return
        }
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE).apply {
            addFlags(
                Intent.FLAG_GRANT_READ_URI_PERMISSION or
                    Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION,
            )
            parentFolderOf(near)?.let { putExtra(DocumentsContract.EXTRA_INITIAL_URI, it) }
        }
        pendingResult = result
        try {
            startActivityForResult(intent, folderRequestCode)
        } catch (e: Exception) {
            pendingResult = null
            result.error("no_picker", "폴더 고르기 창을 열 수 없습니다", e.message)
        }
    }

    /**
     * 영상이 든 폴더의 주소. 폴더를 직접 탐색해 고른 영상(`…externalstorage…/document/primary:Movies/a.mp4`)만 알 수 있다.
     * "동영상" 모아 보기에서 고른 영상(`…media…/document/video:123`)은 폴더를 알 수 없어 null.
     */
    private fun parentFolderOf(videoUri: String?): Uri? {
        if (videoUri == null) return null
        return try {
            val uri = Uri.parse(videoUri)
            if (uri.authority != "com.android.externalstorage.documents") return null
            val docId = DocumentsContract.getDocumentId(uri)
            val slash = docId.lastIndexOf('/')
            if (slash < 0) return null
            DocumentsContract.buildDocumentUri(uri.authority, docId.substring(0, slash))
        } catch (_: Exception) {
            null
        }
    }

    private fun onFolderPicked(resultCode: Int, data: Intent?) {
        val result = pendingResult ?: return
        pendingResult = null
        val tree = data?.data
        if (resultCode != Activity.RESULT_OK || tree == null) {
            result.success(null)
            return
        }
        try {
            contentResolver.takePersistableUriPermission(tree, Intent.FLAG_GRANT_READ_URI_PERMISSION)
        } catch (_: SecurityException) {
        }
        var name: String? = null
        try {
            val doc = DocumentsContract.buildDocumentUriUsingTree(
                tree,
                DocumentsContract.getTreeDocumentId(tree),
            )
            contentResolver.query(
                doc,
                arrayOf(DocumentsContract.Document.COLUMN_DISPLAY_NAME),
                null,
                null,
                null,
            )?.use { c -> if (c.moveToFirst()) name = c.getString(0) }
        } catch (_: Exception) {
        }
        result.success(mapOf("uri" to tree.toString(), "name" to (name ?: "폴더")))
    }

    /**
     * 허락받은 폴더들 안의 자막 파일(이름·주소)을 모은다. 하위 폴더도 4단계까지 본다 —
     * `Movies/드라마/시즌1/1화.mkv` 같은 정리 방식이 흔해서.
     * 폴더가 아주 크면 오래 걸리므로 파일·폴더 5000개를 보면 멈춘다. 화면 일과 따로 돌린다.
     * 권한이 풀린 폴더는 건너뛴다. 어떤 자막을 고를지는 Dart 쪽(same_name_subtitle.dart)이 정한다.
     */
    private fun listSubtitleFiles(trees: List<String>?, result: MethodChannel.Result) {
        if (trees == null) {
            result.error("bad_args", "폴더가 없습니다", null)
            return
        }
        val extensions = setOf("smi", "srt", "ass", "ssa", "vtt", "sub", "txt")
        Thread {
            val found = mutableListOf<Map<String, String>>()
            var visited = 0
            for (treeText in trees) {
                try {
                    val tree = Uri.parse(treeText)
                    // (폴더 문서 id, 깊이)
                    val queue = ArrayDeque<Pair<String, Int>>()
                    queue.add(DocumentsContract.getTreeDocumentId(tree) to 0)
                    while (queue.isNotEmpty() && visited < 5000) {
                        val (dirId, depth) = queue.removeFirst()
                        val children = DocumentsContract.buildChildDocumentsUriUsingTree(tree, dirId)
                        contentResolver.query(
                            children,
                            arrayOf(
                                DocumentsContract.Document.COLUMN_DOCUMENT_ID,
                                DocumentsContract.Document.COLUMN_DISPLAY_NAME,
                                DocumentsContract.Document.COLUMN_MIME_TYPE,
                            ),
                            null,
                            null,
                            null,
                        )?.use { c ->
                            while (c.moveToNext() && visited < 5000) {
                                visited++
                                val id = c.getString(0) ?: continue
                                val name = c.getString(1) ?: continue
                                val mime = c.getString(2)
                                if (mime == DocumentsContract.Document.MIME_TYPE_DIR) {
                                    if (depth < 4) queue.add(id to depth + 1)
                                } else if (name.substringAfterLast('.', "").lowercase() in extensions) {
                                    val uri = DocumentsContract.buildDocumentUriUsingTree(tree, id)
                                    found.add(mapOf("uri" to uri.toString(), "name" to name))
                                }
                            }
                        }
                    }
                } catch (_: Exception) {
                    // 권한이 풀렸거나 폴더가 사라짐 — 다음 폴더로
                }
            }
            runOnUiThread { result.success(found) }
        }.start()
    }

    /** 설정 화면에서 폴더를 빼면 계속 읽기 권한도 돌려준다 — 안드로이드가 앱마다 권한 수를 제한해서. */
    private fun releaseFolder(uriText: String?, result: MethodChannel.Result) {
        try {
            if (uriText != null) {
                contentResolver.releasePersistableUriPermission(
                    Uri.parse(uriText),
                    Intent.FLAG_GRANT_READ_URI_PERMISSION,
                )
            }
        } catch (_: Exception) {
            // 이미 풀린 권한 — 목록에서만 빼면 된다
        }
        result.success(null)
    }

    /** 앱 버전 `1.0.0 (1)` (설정 화면 "앱 정보"). pubspec.yaml의 version이 빌드 때 여기로 들어간다. */
    private fun appVersion(result: MethodChannel.Result) {
        try {
            val info = packageManager.getPackageInfo(packageName, 0)
            val code = if (android.os.Build.VERSION.SDK_INT >= 28) info.longVersionCode else {
                @Suppress("DEPRECATION")
                info.versionCode.toLong()
            }
            result.success("${info.versionName} ($code)")
        } catch (e: Exception) {
            result.success("?")
        }
    }
}
