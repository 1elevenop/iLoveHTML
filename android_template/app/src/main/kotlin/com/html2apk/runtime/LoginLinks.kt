package com.html2apk.runtime

/**
 * Sign-in pages that open in the phone's browser instead of the app. No
 * Android types, so android_engine's JVM tests can run them.
 *
 * A rule is a host ("login.example.com", any page on it) or an https URL
 * prefix ("https://example.com/login", that page and the pages under it).
 */
object LoginLinks {
    const val MAX_RULES = 20

    /** Providers that refuse to sign in inside an app's WebView. */
    private val PROVIDER_HOSTS = setOf(
        "accounts.google.com",
        "appleid.apple.com",
        "login.microsoftonline.com",
        "login.live.com",
    )
    private val FACEBOOK_HOSTS = setOf("facebook.com", "www.facebook.com", "m.facebook.com")

    data class Rule(val host: String, val pathPrefix: String)

    /** Parses one configured entry; null when it is neither a host nor an https URL. */
    fun parseRule(entry: String): Rule? {
        val text = entry.trim().lowercase()
        if (text.isEmpty() || text.length > 500) return null
        if (!text.contains("://")) return if (HOST.matches(text)) Rule(text, "/") else null
        if (!text.startsWith("https://")) return null
        val rest = text.removePrefix("https://").substringBefore('#').substringBefore('?')
        val host = rest.substringBefore('/')
        if (!HOST.matches(host)) return null
        val path = rest.substring(host.length).ifEmpty { "/" }
        return Rule(host, path)
    }

    fun parseRules(entries: List<String>): List<Rule> = entries.mapNotNull(::parseRule).take(MAX_RULES)

    /** Whether an https page at [host]/[path] should open in the browser. */
    fun opensInBrowser(scheme: String?, host: String?, path: String?, rules: List<Rule>): Boolean {
        if (scheme != "https" || host == null) return false
        val h = host.lowercase()
        val p = path.orEmpty().ifEmpty { "/" }
        if (h in PROVIDER_HOSTS) return true
        if (h in FACEBOOK_HOSTS && Regex("^(/v[0-9.]+)?/dialog/oauth").containsMatchIn(p)) return true
        return rules.any { sameSite(h, it.host) && pathMatches(p.lowercase(), it.pathPrefix) }
    }

    private fun sameSite(a: String, b: String) = a == b || a == "www.$b" || b == "www.$a"

    private fun pathMatches(path: String, prefix: String): Boolean {
        if (prefix == "/") return true
        if (!path.startsWith(prefix)) return false
        return prefix.endsWith('/') || path.length == prefix.length || path[prefix.length] == '/'
    }

    private val HOST = Regex("^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$")
}
