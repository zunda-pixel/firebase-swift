// swift-tools-version: 6.0

import PackageDescription

let package = Package(
  name: "firebase-swift",
  platforms: [
    .macOS(.v15),
    .iOS(.v18),
  ],
  products: [
    .library(
      name: "Analytics",
      targets: ["Analytics"]
    ),
    .library(
      name: "Auth",
      targets: ["Auth"]
    ),
    .library(
      name: "Crashlytics",
      targets: ["Crashlytics"]
    ),
    .library(
      name: "CrashlyticsWeb",
      targets: ["CrashlyticsWeb"]
    ),
    .library(
      name: "Installations",
      targets: ["Installations"]
    ),
    .library(
      name: "RemoteConfig",
      targets: ["RemoteConfig"]
    ),
    .library(
      name: "Storage",
      targets: ["Storage"]
    ),
  ],
  dependencies: [
    .package(url: "https://github.com/apple/swift-http-types", from: "1.3.0"),
    .package(url: "https://github.com/zunda-pixel/http-client", from: "0.3.0"),
    .package(url: "https://github.com/OpenSwiftUIProject/ProtobufKit", from: "0.1.2"),
    .package(url: "https://github.com/zunda-pixel/swift-currency", from: "0.0.1"),
  ],
  targets: [
    .target(
      name: "Analytics",
      dependencies: [
        .product(name: "Currency", package: "swift-currency"),
        .product(name: "ProtobufKit", package: "ProtobufKit"),
        .product(name: "HTTPClient", package: "http-client"),
        .product(name: "HTTPTypes", package: "swift-http-types"),
      ],
      exclude: [
        "README.md"
      ]
    ),
    .testTarget(
      name: "AnalyticsTests",
      dependencies: [
        .target(name: "Analytics"),
        .product(name: "HTTPTypesFoundation", package: "swift-http-types"),
      ]
    ),
    .target(
      name: "Auth",
      dependencies: [
        .product(name: "HTTPClient", package: "http-client"),
        .product(name: "HTTPTypes", package: "swift-http-types"),
      ]
    ),
    .testTarget(
      name: "AuthTests",
      dependencies: [
        .target(name: "Auth")
      ]
    ),
    .target(
      name: "Crashlytics",
      dependencies: [
        .product(name: "ProtobufKit", package: "ProtobufKit"),
        .product(name: "HTTPClient", package: "http-client"),
        .product(name: "HTTPTypes", package: "swift-http-types"),
      ]
    ),
    .testTarget(
      name: "CrashlyticsTests",
      dependencies: [
        .target(name: "Crashlytics")
      ]
    ),
    .target(
      name: "CrashlyticsWeb",
      dependencies: [
        .product(name: "HTTPClient", package: "http-client"),
        .product(name: "HTTPTypes", package: "swift-http-types"),
      ]
    ),
    .testTarget(
      name: "CrashlyticsWebTests",
      dependencies: [
        .target(name: "CrashlyticsWeb")
      ]
    ),
    .target(
      name: "Installations",
      dependencies: [
        .product(name: "HTTPClient", package: "http-client"),
        .product(name: "HTTPTypes", package: "swift-http-types"),
      ]
    ),
    .testTarget(
      name: "InstallationsTests",
      dependencies: [
        .target(name: "Installations")
      ]
    ),
    .target(
      name: "RemoteConfig",
      dependencies: [
        .product(name: "HTTPClient", package: "http-client"),
        .product(name: "HTTPTypes", package: "swift-http-types"),
      ],
      exclude: [
        "README.md"
      ]
    ),
    .testTarget(
      name: "RemoteConfigTests",
      dependencies: [
        .target(name: "RemoteConfig")
      ]
    ),
    .target(
      name: "Storage",
      dependencies: [
        .product(name: "HTTPClient", package: "http-client"),
        .product(name: "HTTPTypes", package: "swift-http-types"),
      ]
    ),
    .testTarget(
      name: "StorageTests",
      dependencies: [
        .target(name: "Storage")
      ],
      resources: [
        .process("Resources")
      ]
    ),
  ]
)
