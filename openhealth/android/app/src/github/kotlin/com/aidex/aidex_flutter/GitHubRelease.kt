package com.aidex.aidex_flutter

import java.io.ByteArrayOutputStream
import java.io.File
import java.io.InputStream
import java.io.OutputStream
import java.net.URI
import java.net.URL
import java.security.MessageDigest
import java.util.concurrent.TimeUnit
import javax.net.ssl.HttpsURLConnection
import org.json.JSONObject

/** Blocking, anonymous requests. No user data, credentials or server-provided download URLs. */
@ConsistentCopyVisibility
internal data class GitHubRelease private constructor(
    val version: String,
    val code: Long,
    val size: Long,
    private val digest: String,
) {
    fun download(target: File, onProgress: (Int) -> Unit) {
        // Reconstruct the workflow's exact asset path. GitHub escapes the '+' in the filename.
        val url = "https://github.com/$REPO/releases/download/v$version/openglucose-$version%2B$code.apk"
        onProgress(0)
        get(URL(url), allowAssetRedirect = true) { input ->
            target.outputStream().use { output -> copyVerified(input, output, onProgress) }
        }
        onProgress(100)
    }

    internal fun copyVerified(input: InputStream, output: OutputStream, onProgress: (Int) -> Unit) {
        val sha = MessageDigest.getInstance("SHA-256")
        val bytes = input.readBounded(size, seconds = 600) { buffer, count, total ->
            // Give the caller a cancellation point even on a slow connection.
            onProgress(minOf(99, (100 * total / size).toInt()))
            sha.update(buffer, 0, count)
            output.write(buffer, 0, count)
        }
        check(bytes == size && sha.digest().toHexString() == digest)
    }

    internal data class Asset(val name: String, val state: String, val size: Long, val digest: String)

    companion object {
        private const val REPO = "shroominic/OpenGlucose"
        private const val NUMBER = "(?:0|[1-9][0-9]{0,8})"
        private val versionPattern = Regex("""$NUMBER\.$NUMBER\.$NUMBER""")

        fun latest(installedVersion: String, installedCode: Long): GitHubRelease? {
            val url = URL("https://api.github.com/repos/$REPO/releases/latest")
            val release = get(url, allowAssetRedirect = false) { input ->
                val json = ByteArrayOutputStream()
                input.readBounded(1024 * 1024, seconds = 30) { bytes, count, _ ->
                    json.write(bytes, 0, count)
                }
                JSONObject(json.toString("UTF-8"))
            }
            val assets = release.getJSONArray("assets")
            val apks = (0 until assets.length()).mapNotNull { index ->
                val asset = assets.getJSONObject(index)
                val name = asset.get("name") as String
                if (!name.endsWith(".apk")) return@mapNotNull null
                val size = asset.get("size")
                require(size is Long || size is Int)
                Asset(
                    name, asset.get("state") as String, (size as Number).toLong(),
                    asset.get("digest") as String,
                )
            }
            return select(
                installedVersion, installedCode, release.get("tag_name") as String,
                release.get("draft") as Boolean, release.get("prerelease") as Boolean, apks,
            )
        }

        internal fun select(
            installedVersion: String,
            installedCode: Long,
            tag: String,
            draft: Boolean,
            prerelease: Boolean,
            apks: List<Asset>,
        ): GitHubRelease? {
            require(!draft && !prerelease && tag.startsWith("v"))
            val version = tag.drop(1)
            require(versionPattern.matches(version) && versionPattern.matches(installedVersion))
            val comparison = version.split('.').zip(installedVersion.split('.'))
                .firstOrNull { (new, old) -> new != old } ?: return null
            if (comparison.first.toInt() < comparison.second.toInt()) return null

            val apk = requireNotNull(apks.singleOrNull())
            // The companion Wear OS app reserves version codes from one billion.
            val name = Regex("""openglucose-${Regex.escape(version)}\+([1-9][0-9]{0,8})\.apk""")
            val code = requireNotNull(name.matchEntire(apk.name)).groupValues[1].toLong()
            require(apk.state == "uploaded" && apk.size in 1L..256L * 1024 * 1024)
            require(Regex("sha256:[0-9a-f]{64}").matches(apk.digest))
            if (code <= installedCode) return null
            return GitHubRelease(version, code, apk.size, apk.digest.substringAfter(':'))
        }

        internal fun assetRedirect(location: String): URL {
            val uri = URI(location)
            require(uri.scheme == "https" && uri.rawAuthority == "release-assets.githubusercontent.com")
            require(uri.rawPath.startsWith("/github-production-release-asset/") && uri.fragment == null)
            return uri.toURL()
        }

        private fun <T> get(url: URL, allowAssetRedirect: Boolean, read: (InputStream) -> T): T {
            val connection = url.openConnection() as HttpsURLConnection
            val redirect = try {
                connection.instanceFollowRedirects = false
                connection.useCaches = false
                connection.connectTimeout = 10_000
                connection.readTimeout = 15_000
                connection.setRequestProperty("User-Agent", "OpenGlucose")
                connection.setRequestProperty("Accept-Encoding", "identity")
                val status = connection.responseCode
                if (status == 200) return connection.inputStream.use(read)
                check(allowAssetRedirect && status == 302)
                assetRedirect(checkNotNull(connection.getHeaderField("Location")))
            } finally {
                connection.disconnect()
            }
            return get(redirect, allowAssetRedirect = false, read)
        }

        private inline fun InputStream.readBounded(
            limit: Long,
            seconds: Long,
            consume: (ByteArray, Int, Long) -> Unit,
        ): Long {
            val start = System.nanoTime()
            val buffer = ByteArray(64 * 1024)
            var total = 0L
            while (true) {
                val count = read(buffer)
                check(System.nanoTime() - start < TimeUnit.SECONDS.toNanos(seconds))
                if (count < 0) return total
                total += count
                check(total <= limit)
                consume(buffer, count, total)
            }
        }
    }
}
