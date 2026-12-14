package com.getlooka.sign

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class SignSessionTest {
    private fun msg(type: String, extra: String = "") =
        """{"source":"looka-consent","version":1,"type":"$type","requestId":"r1","externalRef":"e1"$extra}"""

    @Test
    fun signedThenContinue() {
        val s = SignSession(finishOnSigned = false)
        assertNull(s.onMessage(msg("ready")))
        assertNull(s.onMessage(msg("signed")))
        assertEquals(SignResult(SignStatus.SIGNED, "r1", "e1"), s.onMessage(msg("close")))
    }

    @Test
    fun finishOnSigned() {
        assertEquals(SignStatus.SIGNED, SignSession(true).onMessage(msg("signed"))?.status)
    }

    @Test
    fun closedWithoutSigning() {
        val s = SignSession(false)
        s.onMessage(msg("ready"))
        assertEquals(SignResult(SignStatus.CLOSED, "r1", "e1"), s.result())
    }

    @Test
    fun unavailableStatuses() {
        fun status(extra: String) = SignSession(false).run {
            onMessage(msg("unavailable", extra))
            onMessage(msg("close"))!!.status
        }
        assertEquals(SignStatus.ALREADY_SIGNED, status(""","reason":"already-signed","requestStatus":"signed""""))
        assertEquals(SignStatus.EXPIRED, status(""","reason":"consent.signature.request_closed","requestStatus":"expired""""))
        assertEquals(SignStatus.CANCELLED, status(""","reason":"consent.signature.request_closed","requestStatus":"cancelled""""))
        assertEquals(SignStatus.UNAVAILABLE, status(""","reason":"consent.quota.signatures","requestStatus":null"""))
    }

    @Test
    fun errorKeepsCode() {
        val s = SignSession(false)
        s.onMessage(msg("error", ""","code":"consent.document.not_found","status":404"""))
        assertEquals(SignResult(SignStatus.ERROR, "r1", "e1", "consent.document.not_found"), s.result())
    }

    @Test
    fun ignoresForeignMessages() {
        val s = SignSession(true)
        assertNull(s.onMessage("""{"source":"other","version":1,"type":"signed"}"""))
        assertNull(s.onMessage("""{"source":"looka-consent","version":2,"type":"signed"}"""))
        assertNull(s.onMessage("not json"))
        assertEquals(SignStatus.CLOSED, s.result().status)
    }

    @Test
    fun networkFailureAfterSigningStaysSigned() {
        val s = SignSession(false)
        s.onMessage(msg("signed"))
        assertEquals(SignStatus.SIGNED, s.failure("network").status)
    }
}
