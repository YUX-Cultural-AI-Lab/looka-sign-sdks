package com.getlooka.sign

import java.net.URI
import java.net.URLEncoder

/** Checks signing links and navigations against the LOOKA Sign host (bridge v1 security rules). */
internal class SignLink(host: String) {

    private val host = host.lowercase().trim()

    /** Origin allowed to post messages, e.g. `https://consent.getlooka.com`. */
    val origin: String = "${if (isLocal(this.host)) "http" else "https"}://${this.host}"

    /** The URL to load, with `sdk=android/<version>`; null when the link is not a LOOKA Sign link. */
    fun prepare(signUrl: String, sdkVersion: String): String? {
        val uri = parse(signUrl) ?: return null
        if (!isSignHost(uri) || !uri.rawPath.orEmpty().startsWith("/sign/")) return null
        val kept = uri.rawQuery.orEmpty().split('&').filter { it.isNotEmpty() && !it.startsWith("sdk=") }
        val query = (kept + "sdk=${URLEncoder.encode("android/$sdkVersion", "UTF-8")}").joinToString("&")
        return "${uri.scheme}://${uri.rawAuthority}${uri.rawPath}?$query"
    }

    /** What to do with a main-frame navigation. */
    fun navigation(url: String): Navigation {
        val uri = parse(url) ?: return Navigation.BLOCK
        return when {
            isSignHost(uri) -> Navigation.LOAD
            uri.scheme.equals("https", ignoreCase = true) -> Navigation.EXTERNAL
            else -> Navigation.BLOCK
        }
    }

    private fun isSignHost(uri: URI): Boolean {
        val scheme = uri.scheme?.lowercase()
        val authority = uri.rawAuthority?.lowercase() ?: return false
        if (uri.rawUserInfo != null) return false
        return authority == host && (scheme == "https" || (scheme == "http" && isLocal(host)))
    }

    private fun parse(url: String): URI? = try {
        URI(url.trim()).takeIf { it.isAbsolute && it.rawAuthority != null }
    } catch (_: Exception) {
        null
    }

    enum class Navigation { LOAD, EXTERNAL, BLOCK }

    companion object {
        /** Plain http only for a development server on the machine or the emulator host. */
        fun isLocal(host: String): Boolean =
            host.substringBefore(':').let { it == "localhost" || it == "127.0.0.1" || it == "10.0.2.2" }
    }
}
