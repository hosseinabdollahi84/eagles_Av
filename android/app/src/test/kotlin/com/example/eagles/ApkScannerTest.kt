package com.example.eagles

import java.io.ByteArrayInputStream
import java.io.File
import java.util.zip.ZipEntry
import java.util.zip.ZipOutputStream
import kotlin.random.Random
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class ApkScannerTest {
    @get:Rule
    val folder = TemporaryFolder()

    private fun apk(vararg entries: Pair<String, ByteArray>): String {
        val file = folder.newFile()
        ZipOutputStream(file.outputStream()).use { zip ->
            for ((name, bytes) in entries) {
                zip.putNextEntry(ZipEntry(name))
                zip.write(bytes)
            }
        }
        return file.path
    }

    private fun linksIn(bytes: ByteArray) =
        LinkCollector(100).also { it.scan(ByteArrayInputStream(bytes)) }.links.toList()

    @Test
    fun `hashes the file`() {
        val file = folder.newFile().apply { writeText("abc") }
        val result = ApkScanner.fingerprint(file.path)
        assertEquals("ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad", result["sha256"])
        assertEquals(3L, result["size"])
    }

    @Test
    fun `finds links in code, resources and the manifest`() {
        val path = apk(
            "classes.dex" to "\u0000https://one.test/a\u0000".toByteArray(),
            "classes2.dex" to "\u0000https://two.test/b\u0000".toByteArray(),
            "resources.arsc" to "x https://three.test/c y".toByteArray(Charsets.UTF_16LE),
            "AndroidManifest.xml" to "https://four.test".toByteArray(Charsets.UTF_16LE),
            "assets/www/index.html" to "<a href=\"https://five.test/e\">".toByteArray(),
            "assets/photo.png" to "https://ignored.test".toByteArray(),
        )
        assertEquals(
            listOf("https://one.test/a", "https://two.test/b", "https://three.test/c", "https://four.test", "https://five.test/e"),
            ApkScanner.links(listOf(path)),
        )
    }

    @Test
    fun `reads a Flutter library once`() {
        val path = apk(
            "lib/arm64-v8a/libapp.so" to "https://api.test/v1\u0000".toByteArray(),
            "lib/x86_64/libapp.so" to "https://other-abi.test\u0000".toByteArray(),
        )
        assertEquals(listOf("https://api.test/v1"), ApkScanner.links(listOf(path)))
    }

    @Test
    fun `never cuts a link that crosses a buffer edge`() {
        val link = "https://edge.test/" + "p".repeat(300)
        for (offset in 256 * 1024 - 200..256 * 1024 + 2300 step 97) {
            for (charset in listOf(Charsets.ISO_8859_1, Charsets.UTF_16LE)) {
                val bytes = ByteArray(offset) + link.toByteArray(charset) + ByteArray(5000)
                assertEquals("offset $offset $charset", listOf(link), linksIn(bytes))
            }
        }
    }

    @Test
    fun `drops punctuation after a link`() {
        assertEquals(listOf("https://a.test/x"), linksIn("(see https://a.test/x).".toByteArray()))
        assertTrue(linksIn("https://".toByteArray()).isEmpty())
    }

    @Test
    fun `entropy runs from flat to random`() {
        assertEquals(0.0, ApkScanner.entropy(ByteArrayInputStream(ByteArray(1000))), 0.0)
        assertEquals(8.0, ApkScanner.entropy(ByteArrayInputStream(Random(1).nextBytes(200_000))), 0.01)
        assertEquals(0.0, ApkScanner.entropy(ByteArrayInputStream(ByteArray(0))), 0.0)
    }

    @Test
    fun `reports the most random code file, packers and embedded apps`() {
        val result = ApkScanner.code(
            listOf(
                apk(
                    "classes.dex" to ByteArray(100),
                    "classes2.dex" to Random(1).nextBytes(50_000),
                    "lib/arm64-v8a/libjiagu_64.so" to ByteArray(10),
                    "assets/payload.bin" to "dex\n035".toByteArray(),
                    "assets/update.apk" to "PK\u0003\u0004".toByteArray(),
                    "assets/plugin.jar" to apk("classes.dex" to ByteArray(10)).let { File(it).readBytes() },
                    "assets/library.jar" to apk("com/sample/A.class" to ByteArray(10)).let { File(it).readBytes() },
                    "assets/fonts.zip" to "PK\u0003\u0004".toByteArray(),
                    "assets/a.txt" to "hi".toByteArray(),
                ),
            ),
        )
        assertEquals(2, result["dexCount"])
        assertTrue(result["dexEntropy"] as Double > 7.9)
        assertEquals(listOf("360 Jiagu"), result["packers"])
        assertEquals(listOf("assets/payload.bin", "assets/update.apk", "assets/plugin.jar"), result["embedded"])
    }

    @Test(expected = java.util.zip.ZipException::class)
    fun `refuses a file that is no zip`() {
        val file: File = folder.newFile().apply { writeText("not an apk") }
        ApkScanner.code(listOf(file.path))
    }
}
