package com.aidex.aidex_flutter

import java.io.ByteArrayOutputStream
import java.util.concurrent.CancellationException
import org.junit.Assert.*
import org.junit.Test

class GitHubReleaseTest {
    // An offline three-byte payload ("abc"), not an installable package.
    private val apk = GitHubRelease.Asset(
        "openglucose-0.10.1+40.apk", "uploaded", 3,
        "sha256:ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad",
    )

    private fun select(
        installed: String = "0.9.9",
        code: Long = 39,
        tag: String = "v0.10.1",
        draft: Boolean = false,
        prerelease: Boolean = false,
        assets: List<GitHubRelease.Asset> = listOf(apk),
    ) = GitHubRelease.select(installed, code, tag, draft, prerelease, assets)

    @Test fun requiresBothANewerNumericVersionAndAHigherBuild() {
        val update = requireNotNull(select())
        assertEquals("0.10.1", update.version)
        assertEquals(40L, update.code)
        assertEquals(3L, update.size)
        assertEquals(update, select(installed = "0.10.0"))
        assertNull(select(installed = "0.10.1"))
        assertNull(select(installed = "0.10.2"))
        assertNull(select(installed = "0.11.0"))
        assertNull(select(installed = "1.0.0"))
        assertNull(select(code = 40))
        assertNull(select(code = 41))
    }

    @Test fun requiresTheInstalledSignerAndExactReleaseIdentity() {
        val update = requireNotNull(select())
        fun identity(
            name: String = "com.openglucose.app", version: String = "0.10.1",
            code: Long = 40, signers: List<String> = listOf("test"),
        ) = ApkIdentity(name, version, code, signers)
        val current = identity(version = "0.9.9", code = 39)
        assertTrue(current.accepts(identity(), update))
        assertFalse(current.accepts(identity(name = "other"), update))
        assertFalse(current.accepts(identity(version = "0.10.2"), update))
        assertFalse(current.accepts(identity(code = 41), update))
        assertFalse(identity().accepts(identity(), update))
        for (invalid in listOf(emptyList(), listOf("other"), listOf("test", "other"))) {
            assertFalse(current.accepts(identity(signers = invalid), update))
        }
    }

    @Test fun rejectsUnpublishedOrMalformedVersions() {
        assertThrows(IllegalArgumentException::class.java) { select(draft = true) }
        assertThrows(IllegalArgumentException::class.java) { select(prerelease = true) }
        for (tag in listOf(
            "0.10.1", "v0.010.1", "v0.10.1-beta.1", "v0.10.1+40", "v0.10",
            "v0.10.1/other", "v0.10.1\n", "v99999999999999999.1.1",
        )) {
            assertThrows(IllegalArgumentException::class.java) { select(tag = tag) }
        }
    }

    @Test fun requiresExactlyOneCompleteMatchingApkWithASizeAndSha256() {
        assertThrows(IllegalArgumentException::class.java) { select(assets = emptyList()) }
        assertThrows(IllegalArgumentException::class.java) { select(assets = listOf(apk, apk)) }
        for (invalid in listOf(
            apk.copy(name = "openglucose-0.10.2+40.apk"),
            apk.copy(name = "openglucose-0.10.1+040.apk"),
            apk.copy(name = "openglucose-0.10.1+40-debug.apk"),
            apk.copy(name = "openglucose-0.10.1+1040000000.apk"),
            apk.copy(state = "starter"), apk.copy(size = 0), apk.copy(size = 268435457),
            apk.copy(digest = ""), apk.copy(digest = apk.digest.dropLast(1)),
            apk.copy(digest = apk.digest.replace("sha256:", "md5:")),
        )) {
            assertThrows(IllegalArgumentException::class.java) { select(assets = listOf(invalid)) }
        }
    }

    @Test fun permitsOnlyTheHttpsReleaseAssetHost() {
        val host = "release-assets.githubusercontent.com"
        val path = "/github-production-release-asset/1/asset?key=value"
        assertEquals(host, GitHubRelease.assetRedirect("https://$host$path").host)
        for (url in listOf(
            "http://$host$path", "https://$host.example.org$path", "https://$host@evil.org$path",
            "https://user@$host$path", "https://$host:1234$path", "https://$host/other",
            "https://$host$path#fragment", "//invalid.example$path",
        )) {
            assertThrows(IllegalArgumentException::class.java) { GitHubRelease.assetRedirect(url) }
        }
    }

    @Test fun detectsTruncationOverflowAndIncorrectDigestBeforeCompletion() {
        val update = requireNotNull(select())
        val output = ByteArrayOutputStream()
        val progress = mutableListOf<Int>()
        update.copyVerified("abc".byteInputStream(), output) { progress.add(it) }
        assertEquals("abc", output.toString("UTF-8"))
        assertEquals(listOf(99), progress)
        for (bad in listOf("", "ab", "abcd", "abd")) {
            output.reset()
            assertThrows(IllegalStateException::class.java) {
                update.copyVerified(bad.byteInputStream(), output) { assertTrue(it < 100) }
            }
            assertTrue(output.size() <= update.size)
        }
    }

    @Test fun cancellationStopsTheWrite() {
        val output = ByteArrayOutputStream()
        assertThrows(CancellationException::class.java) {
            requireNotNull(select()).copyVerified("abc".byteInputStream(), output) {
                throw CancellationException()
            }
        }
        assertEquals(0, output.size())
    }
}
