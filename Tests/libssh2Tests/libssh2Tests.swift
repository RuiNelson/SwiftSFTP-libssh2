import libssh2
import Testing

@Suite(.serialized)
struct LibSSH2Tests {
    init() {
        #expect(libssh2_init(0) == 0)
    }

    @Test func `builds with the OpenSSL backend`() {
        #expect(libssh2_crypto_engine() == libssh2_openssl)
    }

    @Test func `reports the libssh2 version`() throws {
        let version = try #require(libssh2_version(0))
        #expect(String(cString: version) == LIBSSH2_VERSION)
    }

    @Test func `builds with ML-KEM and ML-DSA`() throws {
        let options = try String(cString: #require(libssh2_build_options()))
        #expect(options.contains("ML-KEM:on"))
        #expect(options.contains("ML-DSA:on"))
    }

    @Test func `offers the ML-DSA-44/Ed25519 host key method`() throws {
        let session = try #require(libssh2_session_init_ex(nil, nil, nil, nil))
        defer { libssh2_session_free(session) }
        #expect(libssh2_session_method_pref(session, LIBSSH2_METHOD_HOSTKEY, "ssh-mldsa44-ed25519") == 0)
    }

    @Test func `new session has no server-sig-algs`() throws {
        #expect(libssh2_session_server_sign_algorithms(nil) == nil)
        let session = try #require(libssh2_session_init_ex(nil, nil, nil, nil))
        defer { libssh2_session_free(session) }
        #expect(libssh2_session_server_sign_algorithms(session) == nil)
    }

    @Test func `derives OpenSSH bcrypt_pbkdf keys`() {
        let first = bcryptPBKDF(rounds: 16)
        #expect(first.result == 0)
        #expect(first.key != [UInt8](repeating: 0, count: 48))
        #expect(bcryptPBKDF(rounds: 16) == first)

        // Zero rounds is out of range.
        #expect(bcryptPBKDF(rounds: 0).result == -1)
    }

    private func bcryptPBKDF(rounds: UInt32) -> (result: Int32, key: [UInt8]) {
        let passphrase = "password"
        let salt: [UInt8] = Array(0 ..< 16)
        var key = [UInt8](repeating: 0, count: 48)
        let result = libssh2_swiftsftp_bcrypt_pbkdf(
            passphrase,
            passphrase.utf8.count,
            salt,
            salt.count,
            &key,
            key.count,
            rounds
        )
        return (result, key)
    }
}
