import Foundation

/// `metadata.clsrecord`: identity, host, application and the main executable.
public struct Metadata: Sendable, Hashable {
  /// Report identifier: 32 lowercase hex characters, unique per report.
  public var sessionId: String
  public var startedAt: Date
  public var appQualitySessionId: String?
  /// Host platform string the backend expects: `"ios"`, `"mac"` or `"tvos"`.
  public var platform: String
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
    platform: String,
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

  func file(sdkVersion: String, installId: String) throws -> Report.File {
    let sdkName =
      switch platform {
      case "mac": "Crashlytics Mac SDK"
      case "tvos": "Crashlytics tvOS SDK"
      default: "Crashlytics iOS SDK"
      }
    var identity: [String: Any] = [
      "generator": "\(sdkName)/\(sdkVersion)",
      "display_version": sdkVersion,
      "build_version": sdkVersion,
      "started_at": ClsRecord.seconds(startedAt),
      "session_id": sessionId,
      "install_id": installId,
      "beta_token": NSNull(),
      "absolute_log_timestamps": true,
    ]
    if let appQualitySessionId {
      identity["app_quality_session_id"] = appQualitySessionId
    }
    var executableValue = executable.dictionary
    executableValue.removeValue(forKey: "path")
    executableValue["encrypted"] = false
    executableValue["minimum_sdk_version"] = "0.0.0"
    executableValue["built_sdk_version"] = "0.0.0"
    let sections: [(String, Any)] = [
      ("identity", identity),
      (
        "host",
        [
          "model": model,
          "machine": machine ?? model,
          "os_build_version": osBuildVersion,
          "os_display_version": osDisplayVersion,
          "platform": platform,
          "firebase_platform": platform,
          "locale": locale,
        ]
      ),
      (
        "application",
        [
          "bundle_id": bundleId,
          "custom_bundle_id": NSNull(),
          "build_version": buildVersion,
          "display_version": displayVersion,
          "extension_id": NSNull(),
        ] as [String: Any]
      ),
      ("executable", executableValue),
    ]
    return try ClsRecord.file("metadata.clsrecord", sections: sections)
  }
}
