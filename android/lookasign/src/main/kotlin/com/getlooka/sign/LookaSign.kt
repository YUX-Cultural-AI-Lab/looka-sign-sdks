package com.getlooka.sign

import android.app.Activity
import android.content.Context
import android.content.Intent
import androidx.activity.result.contract.ActivityResultContract

/**
 * Opens a LOOKA Sign signing link in a full-screen screen and returns a [SignResult].
 *
 * ```
 * val sign = registerForActivityResult(LookaSign.Contract()) { result -> … }
 * sign.launch(SignRequest(signUrl))
 * ```
 * The `signUrl` comes from your server (it holds the API key). Confirm a signature on your server before acting on it.
 */
public object LookaSign {
    public const val VERSION: String = BuildConfig.SDK_VERSION
    public const val DEFAULT_HOST: String = "consent.getlooka.com"

    /** True when [signUrl] is a LOOKA Sign link that the SDK will open. */
    @JvmStatic
    @JvmOverloads
    public fun isSignLink(signUrl: String, host: String = DEFAULT_HOST): Boolean =
        SignLink(host).prepare(signUrl, VERSION) != null

    @JvmStatic
    public fun intent(context: Context, request: SignRequest): Intent =
        Intent(context, LookaSignActivity::class.java)
            .putExtra(EXTRA_URL, request.signUrl)
            .putExtra(EXTRA_HOST, request.host)
            .putExtra(EXTRA_FINISH_ON_SIGNED, request.finishOnSigned)

    public class Contract : ActivityResultContract<SignRequest, SignResult>() {
        override fun createIntent(context: Context, input: SignRequest): Intent = intent(context, input)

        override fun parseResult(resultCode: Int, intent: Intent?): SignResult = resultFrom(resultCode, intent)
    }

    /** For apps that use `startActivityForResult` directly. */
    @JvmStatic
    public fun resultFrom(resultCode: Int, intent: Intent?): SignResult {
        if (resultCode != Activity.RESULT_OK || intent == null) return SignResult(SignStatus.CLOSED)
        val status = intent.getStringExtra(EXTRA_STATUS)?.let { runCatching { SignStatus.valueOf(it) }.getOrNull() }
            ?: SignStatus.CLOSED
        return SignResult(
            status,
            intent.getStringExtra(EXTRA_REQUEST_ID),
            intent.getStringExtra(EXTRA_EXTERNAL_REF),
            intent.getStringExtra(EXTRA_REASON),
        )
    }

    internal const val EXTRA_URL = "com.getlooka.sign.URL"
    internal const val EXTRA_HOST = "com.getlooka.sign.HOST"
    internal const val EXTRA_FINISH_ON_SIGNED = "com.getlooka.sign.FINISH_ON_SIGNED"
    internal const val EXTRA_STATUS = "com.getlooka.sign.STATUS"
    internal const val EXTRA_REQUEST_ID = "com.getlooka.sign.REQUEST_ID"
    internal const val EXTRA_EXTERNAL_REF = "com.getlooka.sign.EXTERNAL_REF"
    internal const val EXTRA_REASON = "com.getlooka.sign.REASON"
}

/**
 * @param signUrl the personal link returned by `POST /signature-requests` (`signUrl`).
 * @param host LOOKA Sign host; change it only to test against another server.
 * @param finishOnSigned close as soon as the signature is recorded, without the confirmation screen.
 */
public data class SignRequest @JvmOverloads constructor(
    val signUrl: String,
    val host: String = LookaSign.DEFAULT_HOST,
    val finishOnSigned: Boolean = false,
) {
    /** The link is personal: keep it out of logs. */
    override fun toString(): String = "SignRequest(host=$host, finishOnSigned=$finishOnSigned)"
}
