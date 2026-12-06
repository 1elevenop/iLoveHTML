package com.html2apk.runtime

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** Which sign-in pages the generated app sends to the browser (android_template's LoginLinks.kt). */
class LoginLinksTest {
    private fun opens(url: String, vararg rules: String): Boolean {
        val scheme = url.substringBefore("://")
        val rest = url.substringAfter("://")
        val host = rest.substringBefore('/').substringBefore('?')
        val path = rest.substring(host.length).substringBefore('?')
        return LoginLinks.opensInBrowser(scheme, host, path, LoginLinks.parseRules(rules.toList()))
    }

    @Test
    fun providerSignInAlwaysOpensInTheBrowser() {
        assertTrue(opens("https://accounts.google.com/o/oauth2/v2/auth"))
        assertTrue(opens("https://appleid.apple.com/auth/authorize"))
        assertTrue(opens("https://login.microsoftonline.com/common/oauth2/v2.0/authorize"))
        assertTrue(opens("https://www.facebook.com/v19.0/dialog/oauth"))
        assertTrue(opens("https://m.facebook.com/dialog/oauth"))
        assertFalse(opens("https://www.facebook.com/somepage"))
        assertFalse(opens("https://example.com/"))
    }

    @Test
    fun hostRulesCoverTheWholeSite() {
        assertTrue(opens("https://login.example.com/", "login.example.com"))
        assertTrue(opens("https://login.example.com/a/b", "Login.Example.com"))
        assertFalse(opens("https://other.example.com/", "login.example.com"))
    }

    @Test
    fun urlRulesCoverThatPageAndThePagesUnderIt() {
        val rule = "https://example.com/login"
        assertTrue(opens("https://example.com/login", rule))
        assertTrue(opens("https://www.example.com/login/sso", rule))
        assertTrue(opens("https://example.com/login?next=/", rule))
        assertFalse(opens("https://example.com/loginhelp", rule))
        assertFalse(opens("https://example.com/", rule))
        assertFalse(opens("http://example.com/login", rule))
    }

    @Test
    fun invalidEntriesAreIgnored() {
        assertNull(LoginLinks.parseRule("http://example.com/login"))
        assertNull(LoginLinks.parseRule("javascript:alert(1)"))
        assertNull(LoginLinks.parseRule("not a host"))
        assertNull(LoginLinks.parseRule(""))
        assertEquals(LoginLinks.Rule("example.com", "/login"), LoginLinks.parseRule("https://example.com/login#x"))
        assertEquals(LoginLinks.MAX_RULES, LoginLinks.parseRules(List(30) { "h$it.example.com" }).size)
    }
}
