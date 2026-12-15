import Foundation
import CryptoKit
// Verify the exact archive against the public key embedded in the app.
guard CommandLine.arguments.count == 4,
      let key = Data(base64Encoded: CommandLine.arguments[2]),
      let signature = Data(base64Encoded: CommandLine.arguments[3]) else { fatalError("Invalid release verification arguments") }
let publicKey = try Curve25519.Signing.PublicKey(rawRepresentation: key)
let archive = try Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1]), options: .mappedIfSafe)
guard publicKey.isValidSignature(signature, for: archive) else { fatalError("Archive signature does not match embedded public key") }
print("Sparkle archive signature verified against embedded public key")
