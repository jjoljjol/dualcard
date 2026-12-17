package app.dualcard

import android.content.ClipData
import android.content.ClipboardManager
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * 앱에서 기기 기능을 쓰는 통로 두 가지.
 *
 * 1) `app.dualcard/clipboard` — 서명을 서식(HTML+텍스트) 그대로 클립보드에 넣는다.
 *    Flutter 의 Clipboard API 는 text/plain 만 넣는다. Gmail·아웃룩 서명 칸에
 *    표·QR 이미지가 살아남으려면 ClipData.newHtmlText 가 필요하다.
 *
 * 2) `app.dualcard/files` — 만든 명함 PNG·PDF를 다운로드 폴더에 저장하고 공유 시트로 넘긴다.
 *    파일은 MediaStore Downloads 로 넣는다. 받은 `content://` 주소를 그대로 공유하므로
 *    FileProvider 를 따로 두지 않는다. 안드로이드 10(API 29) 미만은 지원하지 않는다.
 */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.dualcard/clipboard")
            .setMethodCallHandler { call, result ->
                if (call.method != "copyHtml") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val html = call.argument<String>("html")
                val text = call.argument<String>("text") ?: ""
                if (html.isNullOrEmpty()) {
                    result.error("empty_html", "html is empty", null)
                    return@setMethodCallHandler
                }
                try {
                    val clip = ClipData.newHtmlText("내명함만들기 서명", text, html)
                    val manager = getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                    manager.setPrimaryClip(clip)
                    result.success("ok")
                } catch (error: Exception) {
                    result.error("clipboard_failed", error.message, null)
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.dualcard/files")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "save" -> {
                        val name = call.argument<String>("name")
                        val bytes = call.argument<ByteArray>("bytes")
                        val mimeType = call.argument<String>("mimeType")
                            ?: "application/octet-stream"
                        if (name.isNullOrBlank() || bytes == null) {
                            result.error("bad_args", "name 또는 bytes 가 없습니다.", null)
                            return@setMethodCallHandler
                        }
                        try {
                            result.success(saveToDownloads(name, bytes, mimeType))
                        } catch (error: Exception) {
                            result.error(
                                "save_failed",
                                error.message ?: "파일을 저장하지 못했습니다.",
                                null
                            )
                        }
                    }

                    "share" -> {
                        val uris = call.argument<List<String>>("uris") ?: emptyList()
                        val mimeType = call.argument<String>("mimeType") ?: "*/*"
                        val subject = call.argument<String>("subject") ?: ""
                        if (uris.isEmpty()) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        result.success(shareFiles(uris, mimeType, subject))
                    }

                    else -> result.notImplemented()
                }
            }
    }

    /** 다운로드 폴더(사진/다운로드)에 넣고 content:// 주소를 돌려준다. */
    private fun saveToDownloads(name: String, bytes: ByteArray, mimeType: String): String {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            throw UnsupportedOperationException(
                "안드로이드 10 이상에서만 다운로드 폴더에 저장할 수 있습니다. 공유로 보내 주세요."
            )
        }
        val values = ContentValues().apply {
            put(MediaStore.Downloads.DISPLAY_NAME, name)
            put(MediaStore.Downloads.MIME_TYPE, mimeType)
            put(MediaStore.Downloads.IS_PENDING, 1)
        }
        val uri = contentResolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
            ?: throw IllegalStateException("다운로드 폴더에 자리를 만들지 못했습니다.")
        try {
            val stream = contentResolver.openOutputStream(uri)
                ?: throw IllegalStateException("파일을 열지 못했습니다.")
            stream.use { it.write(bytes) }
            val done = ContentValues().apply {
                put(MediaStore.Downloads.IS_PENDING, 0)
            }
            contentResolver.update(uri, done, null, null)
            return uri.toString()
        } catch (error: Exception) {
            contentResolver.delete(uri, null, null)
            throw error
        }
    }

    /** 저장한 파일 주소들을 공유 시트로 넘긴다. 시트를 열었으면 true. */
    private fun shareFiles(uris: List<String>, mimeType: String, subject: String): Boolean {
        return try {
            val parsed = uris.map { Uri.parse(it) }
            val intent = if (parsed.size == 1) {
                Intent(Intent.ACTION_SEND).apply {
                    putExtra(Intent.EXTRA_STREAM, parsed[0])
                }
            } else {
                Intent(Intent.ACTION_SEND_MULTIPLE).apply {
                    putParcelableArrayListExtra(
                        Intent.EXTRA_STREAM,
                        ArrayList<Uri>(parsed)
                    )
                }
            }
            intent.type = mimeType
            intent.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            if (subject.isNotBlank()) intent.putExtra(Intent.EXTRA_SUBJECT, subject)
            val chooser = Intent.createChooser(intent, "명함 파일 보내기").apply {
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(chooser)
            true
        } catch (error: Exception) {
            false
        }
    }
}
