import CryptoKit
import Foundation
import Security

/// A random key that signs times waiting for the leaderboard. It stays in this iPhone's Keychain and
/// can't be read from a backup, so a time edited in a backup no longer matches its signature.
enum DeviceKey {
    /// Nil only while the Keychain can't be read, such as before the phone's first unlock. It is read
    /// again on every use, so nothing is ever signed or replaced with the wrong key.
    static func load() -> SymmetricKey? {
        let item: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: "abcdash.scores",
            kSecAttrAccount: "signing-key",
            // Also part of the search, so a key planted through a backup isn't accepted.
            kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        var found: CFTypeRef?
        let status = SecItemCopyMatching(item.merging([kSecReturnData: true]) { $1 } as CFDictionary, &found)
        if status == errSecSuccess { return (found as? Data).map { SymmetricKey(data: $0) } }
        guard status == errSecItemNotFound else { return nil }

        let key = SymmetricKey(size: .bits256)
        let new = item.merging([kSecValueData: key.withUnsafeBytes { Data($0) }]) { $1 }
        return SecItemAdd(new as CFDictionary, nil) == errSecSuccess ? key : nil
    }
}
