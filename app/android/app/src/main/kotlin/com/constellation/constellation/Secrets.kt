package com.constellation.constellation

import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

/**
 * Somewhere to put the reader's provider key (ADR-0070).
 *
 * ## Why this is not a file, and not the op log
 *
 * **Never the op log.** The log is exported, merged and carried onto other
 * devices; a secret in it would be a secret in every backup, which is the same
 * reason the phone link keeps its keys out (ADR-0069).
 *
 * So: a key generated inside the **Android keystore**, which means the bytes of
 * that key never enter this process at all — encryption happens in the system,
 * and what lands in `SharedPreferences` is ciphertext plus its nonce. A backup,
 * an `adb` pull of the app's files, or another app that somehow read them gets
 * nothing usable, because the key that opens them cannot leave the device.
 *
 * ## No dependency, on purpose
 *
 * `androidx.security:security-crypto` does this and is deprecated. The app has
 * exactly two Dart dependencies and this adds none: it is the platform's own
 * keystore, sixty lines of it, which is the same argument [Speech] makes
 * against a speech package.
 *
 * ## Below Android 6 there is no keystore to use
 *
 * `AES` in the keystore arrives with API 23. Under that the value is stored as
 * it is, and [handle] says so in its answer — `encrypted: false` — so the
 * screen can tell the reader the truth rather than implying a safety that is
 * not there. It never pretends.
 */
class Secrets(private val context: Context) {

    companion object {
        private const val KEYSTORE = "AndroidKeyStore"

        /** The key that encrypts the values. Never leaves the keystore. */
        private const val ALIAS = "constellation.secrets"

        /** Where the ciphertext sits. Ordinary preferences; the safety is above. */
        private const val STORE = "constellation.secrets"

        /** 96 bits, which is what GCM wants. */
        private const val NONCE = 12

        private const val TAG_BITS = 128
    }

    /**
     * Whether the keystore can protect this.
     *
     * **Always, since ADR-0075.** It needed Android 6.0 and minSdk is 33, so
     * the `plain:` fallback this used to guard is gone with it — there is no
     * longer a phone this ships to where a key would sit unencrypted.
     * The channel still *answers* the question, because the desktop and the
     * test bench have no keystore at all and the screen must not imply one.
     */
    private val available = true

    fun handle(call: MethodCall, result: MethodChannel.Result) {
        val name = call.argument<String>("name")
        if (name.isNullOrBlank() && call.method != "encrypted") {
            result.error("no-name", "a secret needs a name", null)
            return
        }

        try {
            when (call.method) {
                // Whether what this stores is actually protected, so the screen
                // can say which it is.
                "encrypted" -> result.success(available)

                "put" -> {
                    val value = call.argument<String>("value")
                    if (value.isNullOrEmpty()) {
                        result.error("no-value", "a secret needs a value", null)
                    } else {
                        write(name!!, value)
                        result.success(true)
                    }
                }

                "get" -> result.success(read(name!!))

                "forget" -> {
                    preferences().edit().remove(name!!).apply()
                    result.success(true)
                }

                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            // A keystore can genuinely fail - a restored backup carries the
            // ciphertext and not the key, and a phone that was factory reset
            // has a new keystore. Forget the value rather than leaving a screen
            // retrying something that can never work.
            preferences().edit().remove(name ?: "").apply()
            result.error("keystore", "the key could not be read back: ${e.message}", null)
        }
    }

    private fun preferences() =
        context.getSharedPreferences(STORE, Context.MODE_PRIVATE)

    private fun write(name: String, value: String) {
        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, key())
        val sealed = cipher.doFinal(value.toByteArray(Charsets.UTF_8))
        val stored = Base64.encodeToString(cipher.iv + sealed, Base64.NO_WRAP)
        preferences().edit().putString(name, "gcm:$stored").apply()
    }

    private fun read(name: String): String? {
        val stored = preferences().getString(name, null) ?: return null
        // **No `plain:` branch, and there never was a value with one.** The
        // fallback it read needed Android below 6.0, and this app has never
        // shipped below 8.0 — so a plaintext secret written by us cannot exist
        // on any phone. Deleted rather than kept "just in case", because a read
        // path for unencrypted secrets is the kind of thing that gets used
        // again by accident (ADR-0075).
        if (!stored.startsWith("gcm:")) return null

        val bytes = Base64.decode(stored.removePrefix("gcm:"), Base64.NO_WRAP)
        if (bytes.size <= NONCE) return null

        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(
            Cipher.DECRYPT_MODE,
            key(),
            GCMParameterSpec(TAG_BITS, bytes, 0, NONCE),
        )
        val opened = cipher.doFinal(bytes, NONCE, bytes.size - NONCE)
        return String(opened, Charsets.UTF_8)
    }

    /** The keystore's own key, made once and never exported. */
    private fun key(): SecretKey {
        val keystore = KeyStore.getInstance(KEYSTORE).apply { load(null) }
        (keystore.getEntry(ALIAS, null) as? KeyStore.SecretKeyEntry)?.let {
            return it.secretKey
        }

        val generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, KEYSTORE)
        generator.init(
            KeyGenParameterSpec.Builder(
                ALIAS,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                // Deliberately not requiring the screen lock: a reader with no
                // lock set would otherwise be unable to store a key at all, and
                // the alternative they would reach for is a note in their notes
                // app. The protection here is against another app and a backup,
                // which this gives, rather than against somebody holding the
                // unlocked phone, which nothing on this screen can give.
                .setUserAuthenticationRequired(false)
                .build(),
        )
        return generator.generateKey()
    }
}
