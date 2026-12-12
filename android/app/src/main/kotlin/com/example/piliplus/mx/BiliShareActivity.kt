package com.example.piliplus.mx

import android.app.Activity
import android.app.AlertDialog
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.widget.Toast
import com.example.piliplus.MainActivity
import com.ryanheise.audioservice.AudioServicePlugin
import io.flutter.plugin.common.MethodChannel

class BiliShareActivity : Activity() {
    private val handler = Handler(Looper.getMainLooper())
    private var dialog: AlertDialog? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val link = if (intent.action == Intent.ACTION_SEND &&
            intent.type?.startsWith("text/plain", ignoreCase = true) == true
        ) {
            findLink(intent.getCharSequenceExtra(Intent.EXTRA_TEXT)?.toString().orEmpty())
        } else {
            null
        }
        if (link == null) {
            finishWithMessage("分享内容中没有可识别的 B 站链接")
            return
        }
        val actions = arrayOf("立即播放", "后台静默缓存", "加入稍后再看")
        dialog = AlertDialog.Builder(this)
            .setTitle("用 PiliPlus 打开")
            .setItems(actions) { _, which ->
                when (which) {
                    0 -> {
                        startActivity(Intent(Intent.ACTION_VIEW, link, this, MainActivity::class.java))
                        finish()
                    }
                    1 -> enqueue("cache", link)
                    2 -> enqueue("later", link)
                }
            }
            .setNegativeButton("取消") { _, _ -> finish() }
            .setOnCancelListener { finish() }
            .show()
    }

    private fun enqueue(action: String, link: Uri) {
        dialog = AlertDialog.Builder(this)
            .setMessage("正在提交")
            .setCancelable(false)
            .show()
        val engine = AudioServicePlugin.getFlutterEngine(applicationContext)
        if (!engine.plugins.has(DownloadProgressChannel::class.java)) {
            engine.plugins.add(DownloadProgressChannel())
        }
        val channel = ShareHostChannel.install(engine)
        val deadline = SystemClock.uptimeMillis() + 6_000L
        fun submit() {
            if (isFinishing || isDestroyed) return
            channel.invokeMethod(action, link.toString(), object : MethodChannel.Result {
                override fun success(result: Any?) = complete(result as? String ?: "任务已提交")
                override fun error(code: String, message: String?, details: Any?) =
                    complete(message ?: "任务提交失败")
                override fun notImplemented() {
                    if (isFinishing || isDestroyed) return
                    if (SystemClock.uptimeMillis() + 200L <= deadline) {
                        handler.postDelayed({ submit() }, 200L)
                    } else {
                        complete("应用尚未完成初始化，请重试")
                    }
                }

                private fun complete(message: String) {
                    if (isFinishing || isDestroyed) return
                    dialog?.dismiss()
                    dialog = null
                    finishWithMessage(message)
                }
            })
        }
        submit()
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        dialog?.dismiss()
        dialog = null
        super.onDestroy()
    }

    private fun finishWithMessage(message: String) {
        Toast.makeText(this, message, Toast.LENGTH_SHORT).show()
        finish()
    }

    private fun findLink(text: String): Uri? {
        for (match in urlPattern.findAll(text)) {
            val uri = Uri.parse(match.value.trimEnd(')', ']', '.', ',', '。', '，', '！', '）'))
            if (uri.userInfo != null) continue
            val host = uri.host?.lowercase() ?: continue
            if (uri.scheme.equals("bilibili", ignoreCase = true)) {
                if (host == "video" || host == "pgc" || host == "bangumi") {
                    return uri.buildUpon().scheme("bilibili").build()
                }
            } else if (
                host == "bilibili.com" || host.endsWith(".bilibili.com") || host == "b23.tv"
            ) {
                return uri
            }
        }
        val bvid = bvPattern.find(text)?.value ?: return null
        return Uri.parse("https://www.bilibili.com/video/$bvid")
    }

    companion object {
        private val urlPattern = Regex("""(?:https?://|bilibili://)[^\s<>"，。！「」]+""", RegexOption.IGNORE_CASE)
        private val bvPattern = Regex("""\bBV[0-9a-zA-Z]{10}\b""", RegexOption.IGNORE_CASE)
    }
}
