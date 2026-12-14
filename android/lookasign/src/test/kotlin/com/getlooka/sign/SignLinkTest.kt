package com.getlooka.sign

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class SignLinkTest {
    private val link = SignLink("consent.getlooka.com")

    @Test
    fun addsSdkAndKeepsToken() {
        assertEquals(
            "https://consent.getlooka.com/sign/d1?request=abc&lang=fr&sdk=android%2F0.1.0",
            link.prepare("https://consent.getlooka.com/sign/d1?request=abc&lang=fr&sdk=ios/9", "0.1.0"),
        )
    }

    @Test
    fun refusesOtherLinks() {
        listOf(
            "http://consent.getlooka.com/sign/d1?request=a",
            "https://evil.example.com/sign/d1?request=a",
            "https://consent.getlooka.com.evil.com/sign/d1",
            "https://user@consent.getlooka.com/sign/d1",
            "https://consent.getlooka.com/documents/d1",
            "javascript:alert(1)",
            "not a url",
            "",
        ).forEach { assertNull(it, link.prepare(it, "0.1.0")) }
    }

    @Test
    fun localHttpOnlyForLocalHosts() {
        val local = SignLink("10.0.2.2:4300")
        assertEquals("http://10.0.2.2:4300", local.origin)
        assertEquals(
            "http://10.0.2.2:4300/sign/d1?request=a&sdk=android%2F1",
            local.prepare("http://10.0.2.2:4300/sign/d1?request=a", "1"),
        )
        assertEquals("https://consent.getlooka.com", link.origin)
    }

    @Test
    fun navigation() {
        assertEquals(SignLink.Navigation.LOAD, link.navigation("https://consent.getlooka.com/sign/d1?x"))
        assertEquals(SignLink.Navigation.EXTERNAL, link.navigation("https://getlooka.com/privacy"))
        assertEquals(SignLink.Navigation.BLOCK, link.navigation("intent://x#Intent;end"))
        assertEquals(SignLink.Navigation.BLOCK, link.navigation("http://getlooka.com"))
    }
}
