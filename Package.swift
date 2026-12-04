// swift-tools-version: 6.4

import PackageDescription

// libssh2 for SwiftSFTP, compiled from the RuiNelson/libssh2 fork in Vendor/libssh2 with its OpenSSL backend, and zlib
// from Vendor/zlib where the system has none (Windows).
//
// SwiftSFTP compiles these same targets from this package's directory instead of depending on the package, so that its
// own OpenSSLCrypto target serves both. Keep the target settings below and in SwiftSFTP's Package.swift in step.

// Every platform with a POSIX socket and libc API. Windows is the one that is not: it uses Winsock and has no system
// zlib.
let posixPlatforms: [Platform] = [
    .macOS,
    .iOS,
    .tvOS,
    .watchOS,
    .visionOS,
    .macCatalyst,
    .driverKit,
    .linux,
    .android,
    .openbsd,
    .wasi,
]
let windowsPlatforms: [Platform] = [.windows]

// Opt-in trait for the methods libssh2 no longer builds by default (see the deprecation notices in its RELEASE-NOTES):
// SHA-1 key exchange, ssh-rsa and ssh-dss host keys, SHA-1, MD5 and RIPEMD-160 MACs, MD5-encrypted PEM keys, and the
// 3DES, Blowfish, RC4 and CAST ciphers. Only for clients that must reach servers too old for anything else.
let legacyAlgorithmsTrait = "LegacyAlgorithms"

let legacyAlgorithmDefines = [
    "LIBSSH2_RSA_SHA1_ENABLE",
    "LIBSSH2_KEX_SHA1_ENABLE",
    "LIBSSH2_DSA_ENABLE",
    "LIBSSH2_HMAC_SHA1_ENABLE",
    "LIBSSH2_MD5_ENABLE",
    "LIBSSH2_MD5_PEM_ENABLE",
    "LIBSSH2_3DES_ENABLE",
    "LIBSSH2_HMAC_RIPEMD_ENABLE",
    "LIBSSH2_BLOWFISH_ENABLE",
    "LIBSSH2_RC4_ENABLE",
    "LIBSSH2_CAST_ENABLE",
]

let libssh2CSettings: [CSetting] = [
    .define("LIBSSH2_OPENSSL"),
    // The fork's openssl.h then includes <SwiftSFTP_OpenSSL/...>, never another SDK's openssl/ headers.
    .define("LIBSSH2_SWIFTSFTP_OPENSSL"),
    .define("HAVE_INTTYPES_H"),
    .define("HAVE_SELECT"),
    .define("HAVE_SNPRINTF"),
    // Without POSIX headers or fcntl(): Windows has none of them, and libssh2 falls back to Winsock and its own
    // gettimeofday().
    .define("HAVE_GETTIMEOFDAY", .when(platforms: posixPlatforms)),
    .define("HAVE_O_NONBLOCK", .when(platforms: posixPlatforms)),
    .define("HAVE_SYS_SOCKET_H", .when(platforms: posixPlatforms)),
    .define("HAVE_SYS_TIME_H", .when(platforms: posixPlatforms)),
    .define("HAVE_SYS_UIO_H", .when(platforms: posixPlatforms)),
    .define("HAVE_UNISTD_H", .when(platforms: posixPlatforms)),
    // SSH compression: the system's zlib everywhere but Windows, which uses the vendored one.
    .define("LIBSSH2_HAVE_ZLIB"),
    .define("_CRT_SECURE_NO_WARNINGS", .when(platforms: windowsPlatforms)),
    .define("_WINSOCK_DEPRECATED_NO_WARNINGS", .when(platforms: windowsPlatforms)),
] + legacyAlgorithmDefines.map { .define($0, .when(traits: [legacyAlgorithmsTrait])) }

// zlib has no include directory of its own, so these sources and headers are one-line forwarders into the unmodified
// Vendor/zlib.
let zlibTarget = Target.target(
    name: "SwiftSFTPZlib",
    path: "Sources/SwiftSFTPZlib",
    publicHeadersPath: "include",
    cSettings: [
        .define("_CRT_SECURE_NO_WARNINGS", .when(platforms: windowsPlatforms)),
        .define("_CRT_NONSTDC_NO_DEPRECATE", .when(platforms: windowsPlatforms)),
    ]
)

let libssh2Target = Target.target(
    name: "libssh2",
    dependencies: [
        .product(name: "OpenSSLCrypto", package: "SwiftSFTP-OpenSSL"),
        .target(name: "SwiftSFTPZlib", condition: .when(platforms: windowsPlatforms)),
    ],
    path: "Vendor/libssh2",
    exclude: [
        // bcrypt_pbkdf.c includes blowfish.c.
        "src/blowfish.c",
        // The fork's own build files and notes.
        "src/CMakeLists.txt",
        "src/HACKING-CRYPTO.md",
        "src/Makefile.am",
        "src/Makefile.inc",
        "src/libssh2.rc",
        "src/libssh2_config_cmake.h.in",
    ],
    sources: ["src"],
    publicHeadersPath: "include",
    cSettings: libssh2CSettings,
    linkerSettings: [
        .linkedLibrary("z", .when(platforms: posixPlatforms)),
        .linkedLibrary("ws2_32", .when(platforms: windowsPlatforms)),
    ]
)

let package = Package(
    name: "SwiftSFTP-libssh2",
    platforms: [
        .macOS(.v12),
        .iOS(.v15),
        .visionOS(.v1),
        .watchOS(.v9),
        .tvOS(.v15),
        .macCatalyst(.v15),
        .custom("android", versionString: "28"),
    ],
    products: [
        .library(name: "libssh2", targets: ["libssh2"]),
    ],
    traits: [
        .trait(
            name: legacyAlgorithmsTrait,
            description: "Builds libssh2 with the SHA-1, DSA, MD5, 3DES and other legacy methods it disables by default."
        ),
        .default(enabledTraits: []),
    ],
    dependencies: [
        // The revision SwiftSFTP pins in its Vendor/SwiftSFTP-OpenSSL submodule.
        .package(
            url: "https://github.com/RuiNelson/SwiftSFTP-OpenSSL.git",
            revision: "fa07b0e3f5dc1023ba660128492d4e1658b93a94"
        ),
    ],
    targets: [
        zlibTarget,
        libssh2Target,
        .testTarget(name: "libssh2Tests", dependencies: ["libssh2"]),
    ],
    swiftLanguageModes: [.v6]
)
