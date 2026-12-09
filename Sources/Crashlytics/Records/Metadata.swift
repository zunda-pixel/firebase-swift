import Foundation

/// `metadata.clsrecord`: identity, host, application and the main executable.
public struct Metadata: Sendable, Hashable {
  /// Report identifier: 32 lowercase hex characters, unique per report.
  public var sessionId: String
  public var startedAt: Date
  public var appQualitySessionId: String?
  public var platform: Platform
  public var model: String
  public var machine: String?
  public var osBuildVersion: String
  public var osDisplayVersion: String
  public var locale: String
  public var bundleId: String
  public var buildVersion: String
  public var displayVersion: String
  /// The app's main executable. The backend drops reports without it.
  public var executable: BinaryImage

  public init(
    sessionId: String = UUID().uuidString.replacing("-", with: "").lowercased(),
    startedAt: Date = .now,
    appQualitySessionId: String? = nil,
    platform: Platform,
    model: String,
    machine: String? = nil,
    osBuildVersion: String,
    osDisplayVersion: String,
    locale: String,
    bundleId: String,
    buildVersion: String,
    displayVersion: String,
    executable: BinaryImage
  ) {
    self.sessionId = sessionId
    self.startedAt = startedAt
    self.appQualitySessionId = appQualitySessionId
    self.platform = platform
    self.model = model
    self.machine = machine
    self.osBuildVersion = osBuildVersion
    self.osDisplayVersion = osDisplayVersion
    self.locale = locale
    self.bundleId = bundleId
    self.buildVersion = buildVersion
    self.displayVersion = displayVersion
    self.executable = executable
  }

  func file(sdkVersion: String, installId: String) throws -> AppleReport.File {
    let identity = Identity(
      generator: "\(platform.sdkName)/\(sdkVersion)",
      displayVersion: sdkVersion,
      buildVersion: sdkVersion,
      startedAt: ClsRecord.seconds(startedAt),
      sessionId: sessionId,
      appQualitySessionId: appQualitySessionId,
      installId: installId
    )
    let host = Host(
      model: model,
      machine: machine ?? model,
      osBuildVersion: osBuildVersion,
      osDisplayVersion: osDisplayVersion,
      platform: platform.rawValue,
      firebasePlatform: platform.rawValue,
      locale: locale
    )
    let application = Application(
      bundleId: bundleId,
      buildVersion: buildVersion,
      displayVersion: displayVersion
    )
    let sections: [(String, any Encodable)] = [
      ("identity", identity),
      ("host", host),
      ("application", application),
      ("executable", executable.executable),
    ]
    return try ClsRecord.file("metadata.clsrecord", sections: sections)
  }

  struct Identity: Encodable {
    var generator: String
    var displayVersion: String
    var buildVersion: String
    var startedAt: UInt64
    var sessionId: String
    var appQualitySessionId: String?
    var installId: String
    var betaToken = ClsRecord.Null()
    var absoluteLogTimestamps = true

    enum CodingKeys: String, CodingKey {
      case generator
      case displayVersion = "display_version"
      case buildVersion = "build_version"
      case startedAt = "started_at"
      case sessionId = "session_id"
      case appQualitySessionId = "app_quality_session_id"
      case installId = "install_id"
      case betaToken = "beta_token"
      case absoluteLogTimestamps = "absolute_log_timestamps"
    }
  }

  struct Host: Encodable {
    var model: String
    var machine: String
    var osBuildVersion: String
    var osDisplayVersion: String
    var platform: String
    var firebasePlatform: String
    var locale: String

    enum CodingKeys: String, CodingKey {
      case model, machine, platform, locale
      case osBuildVersion = "os_build_version"
      case osDisplayVersion = "os_display_version"
      case firebasePlatform = "firebase_platform"
    }
  }

  struct Application: Encodable {
    var bundleId: String
    var customBundleId = ClsRecord.Null()
    var buildVersion: String
    var displayVersion: String
    var extensionId = ClsRecord.Null()

    enum CodingKeys: String, CodingKey {
      case bundleId = "bundle_id"
      case customBundleId = "custom_bundle_id"
      case buildVersion = "build_version"
      case displayVersion = "display_version"
      case extensionId = "extension_id"
    }
  }
}
