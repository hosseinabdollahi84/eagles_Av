package com.example.eagles

import java.io.File
import java.io.InputStream
import java.security.MessageDigest
import java.util.zip.ZipEntry
import java.util.zip.ZipFile
import java.util.zip.ZipInputStream
import kotlin.math.log2

/** Reads an APK as a plain zip. Has no Android dependencies, so it runs in JVM tests. */
object ApkScanner {
    private const val BUFFER = 64 * 1024
    private const val MAX_LINKS = 3000

    /** Native libraries that only ship with commercial or malware packers. */
    private val packerLibraries = mapOf(
        "libjiagu" to "360 Jiagu",
        "libdexhelper" to "SecNeo",
        "libsecexe" to "Bangcle",
        "libsecmain" to "Bangcle",
        "libshella" to "Tencent Legu",
        "libshellx" to "Tencent Legu",
        "liblegudb" to "Tencent Legu",
        "libbaiduprotect" to "Baidu Protect",
        "libexecmain" to "Ijiami",
        "libijiami" to "Ijiami",
        "libnqshield" to "NQ Shield",
        "libkonyjsvm" to "Kony",
        "libchaosvmp" to "Nagapt",
        "libapkprotect" to "APKProtect",
        "libdexprotector" to "DexProtector",
    )

    private val textAssets = listOf(".js", ".json", ".html", ".htm", ".txt", ".xml", ".bundle", ".properties", ".cfg")
    private val dexName = Regex("""classes\d*\.dex""")

    fun fingerprint(path: String): Map<String, Any> {
        val file = File(path)
        val digest = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { input ->
            val buffer = ByteArray(BUFFER)
            while (true) {
                val read = input.read(buffer)
                if (read < 0) break
                digest.update(buffer, 0, read)
            }
        }
        return mapOf(
            "sha256" to digest.digest().joinToString("") { (it.toInt() and 0xFF).toString(16).padStart(2, '0') },
            "size" to file.length(),
        )
    }

    fun links(paths: List<String>): List<String> {
        val collector = LinkCollector(MAX_LINKS)
        for (path in paths) {
            ZipFile(path).use { zip ->
                var flutterLibrarySeen = false
                for (entry in zip.entries()) {
                    if (collector.isFull) return collector.links.toList()
                    if (entry.isDirectory) continue
                    val name = entry.name.lowercase()
                    val isFlutterLibrary = name.startsWith("lib/") && name.endsWith("/libapp.so")
                    // Every ABI carries the same strings, one copy is enough.
                    if (isFlutterLibrary && flutterLibrarySeen) continue
                    if (isFlutterLibrary) flutterLibrarySeen = true
                    if (isFlutterLibrary || carriesStrings(name)) {
                        // One damaged entry must not hide the rest of the package.
                        runCatching { zip.getInputStream(entry).use(collector::scan) }
                    }
                }
            }
        }
        return collector.links.toList()
    }

    fun code(paths: List<String>): Map<String, Any> {
        var dexCount = 0
        var highestEntropy = 0.0
        val packers = sortedSetOf<String>()
        val embedded = mutableListOf<String>()

        for (path in paths) {
            ZipFile(path).use { zip ->
                for (entry in zip.entries()) {
                    if (entry.isDirectory) continue
                    val name = entry.name
                    if (dexName.matches(name)) {
                        dexCount++
                        runCatching { zip.getInputStream(entry).use(::entropy) }
                            .onSuccess { highestEntropy = maxOf(highestEntropy, it) }
                        continue
                    }
                    if (name.startsWith("lib/") && name.endsWith(".so")) {
                        val library = name.substringAfterLast('/').lowercase()
                        packerLibraries.entries.firstOrNull { library.startsWith(it.key) }?.let { packers.add(it.value) }
                        continue
                    }
                    if (embedded.size < 20 && isEmbeddedCode(zip, entry)) embedded.add(name)
                }
            }
        }

        return mapOf(
            "dexCount" to dexCount,
            "dexEntropy" to highestEntropy,
            "packers" to packers.toList(),
            "embedded" to embedded,
        )
    }

    /** Shannon entropy in bits per byte, from 0 to 8. */
    fun entropy(input: InputStream): Double {
        val counts = LongArray(256)
        var total = 0L
        val buffer = ByteArray(BUFFER)
        while (true) {
            val read = input.read(buffer)
            if (read < 0) break
            for (i in 0 until read) counts[buffer[i].toInt() and 0xFF]++
            total += read
        }
        if (total == 0L) return 0.0
        return counts.filter { it > 0 }.sumOf { count ->
            val p = count.toDouble() / total
            -p * log2(p)
        }
    }

    private fun carriesStrings(name: String): Boolean = when {
        dexName.matches(name) -> true
        name == "resources.arsc" || name == "androidmanifest.xml" -> true
        name.startsWith("res/") -> name.endsWith(".xml") || name.startsWith("res/raw")
        name.startsWith("assets/") -> textAssets.any(name::endsWith)
        else -> false
    }

    private fun isEmbeddedCode(zip: ZipFile, entry: ZipEntry): Boolean {
        val name = entry.name.lowercase()
        val head = ByteArray(4)
        val read = runCatching { zip.getInputStream(entry).use { it.readFully(head, 0, head.size) } }.getOrDefault(0)
        if (read < head.size) return false
        val isDex = head[0] == 'd'.code.toByte() && head[1] == 'e'.code.toByte() &&
            head[2] == 'x'.code.toByte() && head[3] == '\n'.code.toByte()
        val isZip = head[0] == 'P'.code.toByte() && head[1] == 'K'.code.toByte()
        return isDex || (isZip && (name.endsWith(".apk") || ((name.endsWith(".jar") || name.endsWith(".dex")) && holdsDex(zip, entry))))
    }

    /** Android can only run a .jar with a dex file in it. The rest are plain libraries. */
    private fun holdsDex(zip: ZipFile, entry: ZipEntry): Boolean = runCatching {
        ZipInputStream(zip.getInputStream(entry)).use { jar ->
            generateSequence { jar.nextEntry }.any { dexName.matches(it.name) }
        }
    }.getOrDefault(true)
}

/**
 * Finds http and https links in raw bytes. Binary XML and resource tables may store
 * strings as UTF-16, so both encodings are checked.
 */
class LinkCollector(private val limit: Int) {
    val links = LinkedHashSet<String>()
    val isFull get() = links.size >= limit

    fun scan(input: InputStream) {
        val buffer = ByteArray(CHUNK + OVERLAP)
        var carried = 0
        while (!isFull) {
            val end = carried + input.readFully(buffer, carried, buffer.size - carried)
            val isLast = end < buffer.size
            // Matches that start in the overlap are left for the next round, so none is cut in half.
            val stop = if (isLast) end else end - OVERLAP
            collect(buffer, end, stop, step = 1)
            collect(buffer, end, stop, step = 2)
            if (isLast) return
            System.arraycopy(buffer, stop, buffer, 0, OVERLAP)
            carried = OVERLAP
        }
    }

    private fun collect(bytes: ByteArray, end: Int, stop: Int, step: Int) {
        var i = 0
        while (i < stop && !isFull) {
            if (bytes[i] != H || !startsWithScheme(bytes, i, end, step)) {
                i++
                continue
            }
            val text = StringBuilder()
            var at = i
            while (text.length < MAX_LENGTH) {
                val c = charAt(bytes, at, end, step) ?: break
                if (!isLinkChar(c)) break
                text.append(c)
                at += step
            }
            val link = text.trimEnd('.', ',', ';', ':', '!', '?', '\'', '"', ')', ']', '}').toString()
            if (link.length > link.indexOf("//") + 3) links.add(link)
            i = at
        }
    }

    private fun startsWithScheme(bytes: ByteArray, start: Int, end: Int, step: Int): Boolean =
        matches(bytes, start, end, step, "http://") || matches(bytes, start, end, step, "https://")

    private fun matches(bytes: ByteArray, start: Int, end: Int, step: Int, text: String): Boolean =
        text.indices.all { charAt(bytes, start + it * step, end, step) == text[it] }

    private fun charAt(bytes: ByteArray, at: Int, end: Int, step: Int): Char? {
        if (at + step > end) return null
        if (step == 2 && bytes[at + 1] != ZERO) return null
        return (bytes[at].toInt() and 0xFF).toChar()
    }

    private fun isLinkChar(c: Char) =
        c in 'a'..'z' || c in 'A'..'Z' || c in '0'..'9' || c in "._~:/?#[]@!$&'()*+,;=%-"

    private companion object {
        const val CHUNK = 256 * 1024
        const val MAX_LENGTH = 1024
        const val OVERLAP = MAX_LENGTH * 2 + 16
        const val H = 'h'.code.toByte()
        const val ZERO: Byte = 0
    }
}

/** Reads until [length] bytes are in or the stream ends. Returns the number of bytes read. */
internal fun InputStream.readFully(buffer: ByteArray, offset: Int, length: Int): Int {
    var total = 0
    while (total < length) {
        val read = read(buffer, offset + total, length - total)
        if (read < 0) break
        total += read
    }
    return total
}
