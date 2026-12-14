package com.getlooka.sign

/** How the signing screen ended. A hint for your UI: confirm [SIGNED] on your server. */
public enum class SignStatus {
    /** LOOKA Sign recorded the signature. */
    SIGNED,
    /** The link had already been signed. */
    ALREADY_SIGNED,
    EXPIRED,
    CANCELLED,
    /** The document cannot be signed (plan limit, invitation only, …): see [SignResult.reason]. */
    UNAVAILABLE,
    /** The person left without signing. */
    CLOSED,
    /** Invalid link, network failure or unsupported WebView: see [SignResult.reason]. */
    ERROR,
}

/** Result of [LookaSign.Contract]. `requestId` and `externalRef` are known once the page has loaded. */
public data class SignResult(
    val status: SignStatus,
    val requestId: String? = null,
    val externalRef: String? = null,
    val reason: String? = null,
)
