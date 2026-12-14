package com.getlooka.sign

import android.annotation.SuppressLint
import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.graphics.Color
import android.net.Uri
import android.os.Bundle
import android.view.Gravity
import android.view.ViewGroup.LayoutParams.MATCH_PARENT
import android.view.ViewGroup.LayoutParams.WRAP_CONTENT
import android.webkit.RenderProcessGoneDetail
import android.webkit.WebResourceError
import android.webkit.WebResourceRequest
import android.webkit.WebSettings
import android.webkit.WebView
import android.webkit.WebViewClient
import android.widget.FrameLayout
import android.widget.ImageButton
import android.widget.LinearLayout
import androidx.activity.ComponentActivity
import androidx.activity.OnBackPressedCallback
import androidx.core.view.ViewCompat
import androidx.core.view.WindowInsetsCompat
import androidx.webkit.WebViewCompat
import androidx.webkit.WebViewFeature

/** Full-screen signing page. Started through [LookaSign.Contract]; not exported. */
public class LookaSignActivity : ComponentActivity() {

    private lateinit var link: SignLink
    private lateinit var session: SignSession
    private var webView: WebView? = null
    private var done = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        link = SignLink(intent.getStringExtra(LookaSign.EXTRA_HOST) ?: LookaSign.DEFAULT_HOST)
        session = SignSession(intent.getBooleanExtra(LookaSign.EXTRA_FINISH_ON_SIGNED, false))

        val url = intent.getStringExtra(LookaSign.EXTRA_URL)?.let { link.prepare(it, LookaSign.VERSION) }
        if (url == null) return finishWith(SignResult(SignStatus.ERROR, reason = "invalid_url"))
        if (!WebViewFeature.isFeatureSupported(WebViewFeature.WEB_MESSAGE_LISTENER)) {
            return finishWith(SignResult(SignStatus.ERROR, reason = "webview_unsupported"))
        }

        val web = createWebView()
        webView = web
        setContentView(layout(web))
        onBackPressedDispatcher.addCallback(this, object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() {
                if (web.canGoBack()) web.goBack() else finishWith(session.result())
            }
        })
        web.loadUrl(url)
    }

    @SuppressLint("SetJavaScriptEnabled", "RequiresFeature")
    private fun createWebView(): WebView = WebView(this).apply {
        settings.apply {
            javaScriptEnabled = true
            domStorageEnabled = true
            allowFileAccess = false
            allowContentAccess = false
            cacheMode = WebSettings.LOAD_NO_CACHE
            mixedContentMode = WebSettings.MIXED_CONTENT_NEVER_ALLOW
            setGeolocationEnabled(false)
            setSupportMultipleWindows(false)
            javaScriptCanOpenWindowsAutomatically = false
        }
        // Only the main frame of the LOOKA Sign origin can post messages.
        WebViewCompat.addWebMessageListener(this, "LookaSignBridge", setOf(link.origin)) { _, message, _, isMainFrame, _ ->
            val data = message.data
            if (isMainFrame && data != null) session.onMessage(data)?.let { finishWith(it) }
        }
        webViewClient = Client()
    }

    private fun layout(web: WebView): LinearLayout {
        val density = resources.displayMetrics.density
        val close = ImageButton(this).apply {
            setImageResource(android.R.drawable.ic_menu_close_clear_cancel)
            setBackgroundColor(Color.TRANSPARENT)
            contentDescription = getString(R.string.looka_sign_close)
            setOnClickListener { finishWith(session.result()) }
        }
        val bar = FrameLayout(this).apply {
            setBackgroundColor(Color.WHITE)
            addView(close, FrameLayout.LayoutParams((48 * density).toInt(), (48 * density).toInt(), Gravity.END))
        }
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.WHITE)
            addView(bar, LinearLayout.LayoutParams(MATCH_PARENT, WRAP_CONTENT))
            addView(web, LinearLayout.LayoutParams(MATCH_PARENT, 0, 1f))
        }
        ViewCompat.setOnApplyWindowInsetsListener(root) { view, insets ->
            val bars = insets.getInsets(WindowInsetsCompat.Type.systemBars() or WindowInsetsCompat.Type.ime())
            view.setPadding(bars.left, bars.top, bars.right, bars.bottom)
            WindowInsetsCompat.CONSUMED
        }
        return root
    }

    private inner class Client : WebViewClient() {
        override fun shouldOverrideUrlLoading(view: WebView, request: WebResourceRequest): Boolean {
            if (!request.isForMainFrame) return false
            return when (link.navigation(request.url.toString())) {
                SignLink.Navigation.LOAD -> false
                SignLink.Navigation.EXTERNAL -> {
                    openExternally(request.url)
                    true
                }
                SignLink.Navigation.BLOCK -> true
            }
        }

        override fun onReceivedError(view: WebView, request: WebResourceRequest, error: WebResourceError) {
            if (request.isForMainFrame) finishWith(session.failure("network"))
        }

        override fun onRenderProcessGone(view: WebView, detail: RenderProcessGoneDetail): Boolean {
            webView = null
            finishWith(session.failure("webview_crashed"))
            return true
        }
    }

    private fun openExternally(uri: Uri) {
        try {
            startActivity(Intent(Intent.ACTION_VIEW, uri).addCategory(Intent.CATEGORY_BROWSABLE))
        } catch (_: ActivityNotFoundException) {
            // No browser: stay on the page.
        }
    }

    private fun finishWith(result: SignResult) {
        if (done) return
        done = true
        setResult(
            Activity.RESULT_OK,
            Intent()
                .putExtra(LookaSign.EXTRA_STATUS, result.status.name)
                .putExtra(LookaSign.EXTRA_REQUEST_ID, result.requestId)
                .putExtra(LookaSign.EXTRA_EXTERNAL_REF, result.externalRef)
                .putExtra(LookaSign.EXTRA_REASON, result.reason),
        )
        finish()
    }

    override fun onDestroy() {
        webView?.apply {
            stopLoading()
            (parent as? android.view.ViewGroup)?.removeView(this)
            destroy()
        }
        webView = null
        super.onDestroy()
    }
}
