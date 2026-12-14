package app.dualcard

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * 서명을 서식(HTML+텍스트) 그대로 클립보드에 넣기 위한 통로.
 *
 * Flutter 의 Clipboard API 는 text/plain 만 넣는다. Gmail·아웃룩 서명 칸에
 * 표·QR 이미지가 살아남으려면 ClipData.newHtmlText 가 필요하다.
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
    }
}
