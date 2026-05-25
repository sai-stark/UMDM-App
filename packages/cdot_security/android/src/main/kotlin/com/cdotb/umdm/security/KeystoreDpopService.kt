package com.cdotb.umdm.security

import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.security.keystore.StrongBoxUnavailableException
import android.util.Base64
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.math.BigInteger
import java.security.KeyPairGenerator
import java.security.KeyStore
import java.security.Signature
import java.security.interfaces.ECPublicKey
import java.security.spec.ECGenParameterSpec
import java.util.concurrent.Executors

private const val KEYSTORE_PROVIDER = "AndroidKeyStore"
private const val EC_CURVE = "secp256r1"
private const val SIGNATURE_ALGO = "SHA256withECDSA"
private const val P256_COORD_BYTES = 32

class KeystoreDpopService(
    private val context: Context,
) : MethodChannel.MethodCallHandler {

    private val executor = Executors.newSingleThreadExecutor { r ->
        Thread(r, "cdot-keystore").apply { isDaemon = true }
    }
    private val main = Handler(Looper.getMainLooper())

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "strongBoxAvailable" -> dispatch(result) { strongBoxAvailable() }
            "generateKeypair" -> dispatch(result) {
                generateKeypair(
                    alias = call.arg("alias"),
                    requireStrongBox = call.argument<Boolean>("requireStrongBox") ?: true,
                )
            }
            "getPublicJwk" -> dispatch(result) { getPublicJwk(call.arg("alias")) }
            "signProof" -> dispatch(result) {
                signProof(
                    alias = call.arg("alias"),
                    headerJson = call.arg("headerJson"),
                    payloadJson = call.arg("payloadJson"),
                )
            }
            "keyExists" -> dispatch(result) { keyExists(call.arg("alias")) }
            "deleteKey" -> dispatch(result) {
                deleteKey(call.arg("alias"))
                null
            }
            else -> result.notImplemented()
        }
    }

    private fun dispatch(result: MethodChannel.Result, block: () -> Any?) {
        executor.execute {
            val outcome = runCatching { block() }
            main.post {
                outcome.fold(
                    onSuccess = { result.success(it) },
                    onFailure = { e ->
                        result.error(e::class.java.simpleName, e.message, null)
                    },
                )
            }
        }
    }

    private fun strongBoxAvailable(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.P) return false
        return context.packageManager.hasSystemFeature(
            PackageManager.FEATURE_STRONGBOX_KEYSTORE,
        )
    }

    private fun generateKeypair(alias: String, requireStrongBox: Boolean): Map<String, Any> {
        check(!keyExists(alias)) { "Key '$alias' already exists" }
        val gen = KeyPairGenerator.getInstance(KeyProperties.KEY_ALGORITHM_EC, KEYSTORE_PROVIDER)
        val canRequestStrongBox = requireStrongBox && Build.VERSION.SDK_INT >= Build.VERSION_CODES.P
        try {
            gen.initialize(specFor(alias, strongBox = canRequestStrongBox))
            gen.generateKeyPair()
            return mapOf("strongBoxBacked" to canRequestStrongBox)
        } catch (_: StrongBoxUnavailableException) {
            gen.initialize(specFor(alias, strongBox = false))
            gen.generateKeyPair()
            return mapOf("strongBoxBacked" to false)
        }
    }

    private fun specFor(alias: String, strongBox: Boolean): KeyGenParameterSpec =
        KeyGenParameterSpec.Builder(
            alias,
            KeyProperties.PURPOSE_SIGN or KeyProperties.PURPOSE_VERIFY,
        )
            .setAlgorithmParameterSpec(ECGenParameterSpec(EC_CURVE))
            .setDigests(KeyProperties.DIGEST_SHA256)
            .apply { if (strongBox) setIsStrongBoxBacked(true) }
            .build()

    private fun getPublicJwk(alias: String): Map<String, String> {
        val cert = keystore().getCertificate(alias)
            ?: throw IllegalArgumentException("No key for alias '$alias'")
        val pub = cert.publicKey as ECPublicKey
        val point = pub.w
        return mapOf(
            "kty" to "EC",
            "crv" to "P-256",
            "x" to base64Url(toUnsignedFixed(point.affineX, P256_COORD_BYTES)),
            "y" to base64Url(toUnsignedFixed(point.affineY, P256_COORD_BYTES)),
        )
    }

    private fun signProof(alias: String, headerJson: String, payloadJson: String): String {
        val entry = keystore().getEntry(alias, null) as? KeyStore.PrivateKeyEntry
            ?: throw IllegalArgumentException("No private key for alias '$alias'")
        val signingInput = base64Url(headerJson.toByteArray(Charsets.UTF_8)) +
            "." + base64Url(payloadJson.toByteArray(Charsets.UTF_8))
        val signer = Signature.getInstance(SIGNATURE_ALGO).apply {
            initSign(entry.privateKey)
            update(signingInput.toByteArray(Charsets.US_ASCII))
        }
        val joseSig = derToJose(signer.sign(), P256_COORD_BYTES)
        return signingInput + "." + base64Url(joseSig)
    }

    private fun keyExists(alias: String): Boolean = keystore().containsAlias(alias)

    private fun deleteKey(alias: String) {
        keystore().deleteEntry(alias)
    }

    private fun keystore(): KeyStore =
        KeyStore.getInstance(KEYSTORE_PROVIDER).apply { load(null) }

    private fun base64Url(bytes: ByteArray): String =
        Base64.encodeToString(bytes, Base64.URL_SAFE or Base64.NO_PADDING or Base64.NO_WRAP)

    // BigInteger.toByteArray() is signed two's-complement; JWK requires unsigned, fixed-width.
    private fun toUnsignedFixed(n: BigInteger, width: Int): ByteArray {
        val raw = n.toByteArray()
        return when {
            raw.size == width -> raw
            raw.size == width + 1 && raw[0] == 0.toByte() -> raw.copyOfRange(1, raw.size)
            raw.size < width -> ByteArray(width - raw.size) + raw
            else -> throw IllegalStateException("Coordinate exceeds $width bytes (got ${raw.size})")
        }
    }

    // AndroidKeyStore signs ECDSA in DER; JOSE/RFC 7515 requires raw R||S concatenation.
    private fun derToJose(der: ByteArray, partSize: Int): ByteArray {
        var idx = 0
        require(der[idx++] == 0x30.toByte()) { "Invalid DER signature: missing SEQUENCE" }
        // Skip SEQUENCE length (short or long form)
        if ((der[idx].toInt() and 0x80) == 0) {
            idx++
        } else {
            val n = der[idx++].toInt() and 0x7f
            idx += n
        }
        require(der[idx++] == 0x02.toByte()) { "Invalid DER signature: missing INTEGER R" }
        val rLen = der[idx++].toInt() and 0xff
        val r = trimLeadingZero(der.copyOfRange(idx, idx + rLen))
        idx += rLen
        require(der[idx++] == 0x02.toByte()) { "Invalid DER signature: missing INTEGER S" }
        val sLen = der[idx++].toInt() and 0xff
        val s = trimLeadingZero(der.copyOfRange(idx, idx + sLen))

        check(r.size <= partSize && s.size <= partSize) {
            "DER signature components exceed expected size"
        }
        val out = ByteArray(partSize * 2)
        System.arraycopy(r, 0, out, partSize - r.size, r.size)
        System.arraycopy(s, 0, out, partSize * 2 - s.size, s.size)
        return out
    }

    private fun trimLeadingZero(b: ByteArray): ByteArray =
        if (b.size > 1 && b[0] == 0.toByte()) b.copyOfRange(1, b.size) else b

    private inline fun <reified T> MethodCall.arg(name: String): T =
        argument<T>(name) ?: throw IllegalArgumentException("Missing argument: $name")
}
