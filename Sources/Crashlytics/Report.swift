import Foundation
import ProtobufKit

/// `google_crashlytics.Report`
public struct Report: Sendable, Hashable {
  public enum Platform: UInt, Sendable, Hashable {
    case unknown = 0
    case iOS = 1
    case tvOS = 2
    case macOS = 5
  }

  /// A file packed into the report, for example `metadata.clsrecord`.
  public struct File: Sendable, Hashable {
    public var filename: String
    public var contents: Data

    public init(filename: String, contents: Data) {
      self.filename = filename
      self.contents = contents
    }
  }

  public var sdkVersion: String
  public var gmpAppId: String
  public var platform: Platform
  /// Crashlytics install ID: an uppercase UUID string stored per install.
  public var installationUUID: String
  public var buildVersion: String
  public var displayVersion: String
  public var files: [File]
  public var firebaseInstallationId: String?
  public var appQualitySessionId: String?
  public var firebaseAuthenticationToken: String?

  public init(
    sdkVersion: String,
    gmpAppId: String,
    platform: Platform,
    installationUUID: String,
    buildVersion: String,
    displayVersion: String,
    files: [File],
    firebaseInstallationId: String? = nil,
    appQualitySessionId: String? = nil,
    firebaseAuthenticationToken: String? = nil
  ) {
    self.sdkVersion = sdkVersion
    self.gmpAppId = gmpAppId
    self.platform = platform
    self.installationUUID = installationUUID
    self.buildVersion = buildVersion
    self.displayVersion = displayVersion
    self.files = files
    self.firebaseInstallationId = firebaseInstallationId
    self.appQualitySessionId = appQualitySessionId
    self.firebaseAuthenticationToken = firebaseAuthenticationToken
  }
}

extension Report: ProtobufEncodableMessage {
  public func encode(to encoder: inout ProtobufEncoder) throws {
    try encoder.stringField(1, sdkVersion)
    try encoder.stringField(3, gmpAppId)
    encoder.uintField(4, platform.rawValue)
    try encoder.stringField(5, installationUUID)
    try encoder.stringField(6, buildVersion)
    try encoder.stringField(7, displayVersion)
    try encoder.messageField(10) { encoder in
      for file in files {
        try encoder.messageField(1) { encoder in
          try encoder.stringField(1, file.filename)
          encoder.dataField(2, file.contents)
        }
      }
    }
    try encoder.stringField(16, firebaseInstallationId ?? "")
    try encoder.stringField(17, appQualitySessionId ?? "")
    try encoder.stringField(19, firebaseAuthenticationToken ?? "")
  }
}
