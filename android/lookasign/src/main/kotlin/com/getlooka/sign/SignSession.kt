package com.getlooka.sign

import org.json.JSONObject

/** A bridge v1 message from the signing page. */
internal data class BridgeEvent(
    val type: String,
    val requestId: String?,
    val externalRef: String?,
    val reason: String?,
    val requestStatus: String?,
) {
    companion object {
        /** Null for anything that is not a v1 message of the signing page. */
        fun parse(json: String): BridgeEvent? = try {
            val o = JSONObject(json)
            if (o.optString("source") != "looka-consent" || o.optInt("version") != 1) null
            else BridgeEvent(
                type = o.optString("type"),
                requestId = o.text("requestId"),
                externalRef = o.text("externalRef"),
                reason = o.text("reason") ?: o.text("code"),
                requestStatus = o.text("requestStatus"),
            )
        } catch (_: Exception) {
            null
        }

        private fun JSONObject.text(key: String): String? = if (isNull(key)) null else optString(key).ifEmpty { null }
    }
}

/** Follows the page's messages and decides the result when the screen closes. */
internal class SignSession(private val finishOnSigned: Boolean) {

    private var signed = false
    private var requestId: String? = null
    private var externalRef: String? = null
    private var ended: SignResult? = null

    /** Returns a result when the screen must close now. */
    fun onMessage(json: String): SignResult? {
        val event = BridgeEvent.parse(json) ?: return null
        event.requestId?.let { requestId = it }
        event.externalRef?.let { externalRef = it }
        when (event.type) {
            "signed" -> {
                signed = true
                if (finishOnSigned) return result()
            }
            "unavailable" -> ended = SignResult(unavailableStatus(event), requestId, externalRef, event.reason)
            "error" -> ended = SignResult(SignStatus.ERROR, requestId, externalRef, event.reason ?: "load_failed")
            "close" -> return result()
        }
        return null
    }

    /** Close button, back button, or the activity went away. */
    fun result(): SignResult = when {
        signed -> SignResult(SignStatus.SIGNED, requestId, externalRef)
        else -> ended ?: SignResult(SignStatus.CLOSED, requestId, externalRef)
    }

    fun failure(reason: String): SignResult =
        if (signed) result() else SignResult(SignStatus.ERROR, requestId, externalRef, reason)

    private fun unavailableStatus(event: BridgeEvent): SignStatus = when {
        event.reason == "already-signed" || event.requestStatus == "signed" -> SignStatus.ALREADY_SIGNED
        event.requestStatus == "expired" -> SignStatus.EXPIRED
        event.requestStatus == "cancelled" -> SignStatus.CANCELLED
        else -> SignStatus.UNAVAILABLE
    }
}
