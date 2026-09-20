import Flutter
import Foundation
import Security

/// The keyring (`constellation/secrets`), on iOS.
///
/// The twin of `Secrets.kt`. Android holds a key in its keystore and encrypts
/// the value into shared preferences by hand; iOS has the Keychain, which *is*
/// that arrangement, so this file is the shorter of the two by a long way.
///
/// ## What `encrypted` is answering
///
/// Not "is there a Keychain" — there always is. It answers **"is the thing you
/// are about to type protected by this device, or merely on its disk?"**, and
/// the screen that asks shows the reader which it is. The browser extension
/// answers *no* and says so in words, because an extension has no keystore and
/// implying one would be a lie about somebody's secret (ADR-0070).
///
/// ## The two attributes that matter
///
/// - `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` — the value is unreadable
///   while the phone is locked, and **it does not travel in an iCloud or
///   encrypted-iTunes backup**. Without `ThisDeviceOnly` an API key typed on
///   one phone silently reappears on the next one restored from that backup,
///   which is not a thing anybody asked for. The core never holds a key (I-52)
///   and neither should a backup.
/// - `kSecAttrSynchronizable: false` — the same refusal for iCloud Keychain.
///
/// ## Failure is deletion, not retry
///
/// A Keychain read can genuinely fail forever: a restored backup carries the
/// item's metadata and not a usable value, a reset device has a new key. When
/// a read fails the item is removed, exactly as the Android side does, so the
/// screen asks for the key again instead of retrying something that can never
/// work.
final class Secrets {

  /// Everything this app stores lands under one service, so a reader can find
  /// it in Settings and delete it without knowing anything about us.
  private static let service = "com.constellation.constellation.secrets"

  func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let arguments = call.arguments as? [String: Any]
    let name = arguments?["name"] as? String

    if call.method == "encrypted" {
      // Always, on a device with a Secure Enclave or without one: the Keychain
      // is encrypted at rest either way, and is the honest answer here.
      result(true)
      return
    }

    guard let name, !name.isEmpty else {
      result(FlutterError(code: "no-name", message: "a secret needs a name", details: nil))
      return
    }

    switch call.method {
    case "put":
      guard let value = arguments?["value"] as? String, !value.isEmpty else {
        result(FlutterError(code: "no-value", message: "a secret needs a value", details: nil))
        return
      }
      write(name, value)
      result(true)

    case "get":
      result(read(name))

    case "forget":
      remove(name)
      result(true)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - the three Keychain calls

  private func query(_ name: String) -> [String: Any] {
    [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: Secrets.service,
      kSecAttrAccount as String: name,
      // Never in an iCloud Keychain. See the header.
      kSecAttrSynchronizable as String: false,
    ]
  }

  private func write(_ name: String, _ value: String) {
    // Delete first rather than SecItemUpdate: two calls, no branch, and the
    // accessibility attribute is re-applied every time rather than inherited
    // from whatever the item was created with.
    SecItemDelete(query(name) as CFDictionary)

    var item = query(name)
    item[kSecValueData as String] = Data(value.utf8)
    item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
    SecItemAdd(item as CFDictionary, nil)
  }

  private func read(_ name: String) -> String? {
    var item = query(name)
    item[kSecReturnData as String] = true
    item[kSecMatchLimit as String] = kSecMatchLimitOne

    var found: CFTypeRef?
    let status = SecItemCopyMatching(item as CFDictionary, &found)

    if status == errSecItemNotFound { return nil }

    guard status == errSecSuccess,
          let data = found as? Data,
          let text = String(data: data, encoding: .utf8)
    else {
      // Unreadable rather than absent: a restored backup, or a device that was
      // reset. Forget it so the screen asks again instead of retrying forever.
      remove(name)
      return nil
    }
    return text
  }

  private func remove(_ name: String) {
    SecItemDelete(query(name) as CFDictionary)
  }
}
