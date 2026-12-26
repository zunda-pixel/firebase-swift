import Foundation

/// What a report describes: one fatal crash or non-fatal event, plus optional context.
public struct ReportContent: Sendable, Hashable {
  public enum Event: Sendable, Hashable {
    case customException(CustomException)
    case error(NonFatalError)
    case signal(SignalCrash)
  }

  public var metadata: Metadata
  public var event: Event
  /// Images other than the executable. The executable is added when it's missing.
  public var binaryImages: [BinaryImage]
  public var logs: [LogMessage]
  /// Custom keys, like the SDK's `setCustomValue(_:forKey:)`.
  public var customKeys: [String: String]
  /// Like the SDK's `setUserID(_:)`.
  public var userId: String?

  public init(
    metadata: Metadata,
    event: Event,
    binaryImages: [BinaryImage] = [],
    logs: [LogMessage] = [],
    customKeys: [String: String] = [:],
    userId: String? = nil
  ) {
    self.metadata = metadata
    self.event = event
    self.binaryImages = binaryImages
    self.logs = logs
    self.customKeys = customKeys
    self.userId = userId
  }

  /// The backend drops reports without `binary_images.clsrecord`, so the executable is always listed.
  private var loadedImages: [BinaryImage] {
    let executable = metadata.executable
    let isListed = binaryImages.contains { $0.normalizedUUID == executable.normalizedUUID }
    return isListed ? binaryImages : [executable] + binaryImages
  }

  /// The `.clsrecord` files for this report, sorted by name like the official SDK.
  ///
  /// - Parameter installId: Crashlytics install ID, written to `metadata.clsrecord`.
  public func files(sdkVersion: String, installId: String) throws -> [AppleReport.File] {
    var files = [try metadata.file(sdkVersion: sdkVersion, installId: installId)]
    files.append(try BinaryImage.file(loadedImages))
    switch event {
    case .customException(let exception):
      files.append(
        try ClsRecord.file(
          "custom_exception_a.clsrecord", sections: [("exception", exception.record)]))
    case .error(let error):
      files.append(
        try ClsRecord.file("errors_a.clsrecord", sections: [("error", error.record)]))
    case .signal(let crash):
      files.append(try crash.file())
    }
    if !logs.isEmpty {
      files.append(
        try ClsRecord.file(
          "log_a.clsrecord",
          sections: logs.map { ("log", $0.record) }
        )
      )
    }
    if !customKeys.isEmpty {
      files.append(try Self.keyValueFile("user_incremental_kv.clsrecord", customKeys))
    }
    if let userId {
      files.append(
        try Self.keyValueFile(
          "internal_incremental_kv.clsrecord", ["com.crashlytics.user-id": userId])
      )
    }
    return files.sorted {
      $0.filename.localizedCaseInsensitiveCompare($1.filename) == .orderedAscending
    }
  }

  private static func keyValueFile(_ filename: String, _ values: [String: String]) throws
    -> AppleReport.File
  {
    try ClsRecord.file(
      filename,
      sections: values.sorted { $0.key < $1.key }.map {
        ("kv", ["key": ClsRecord.hex($0.key), "value": ClsRecord.hex($0.value)])
      }
    )
  }
}

extension AppleClient {
  /// Builds a report for this app from its content.
  ///
  /// - Parameters:
  ///   - installationUUID: Crashlytics install ID: an uppercase UUID string generated once per
  ///     install and stored.
  ///   - firebaseInstallationId: FID from Firebase Installations.
  ///   - firebaseAuthenticationToken: Auth token from Firebase Installations.
  public func makeReport(
    _ content: ReportContent,
    installationUUID: String,
    firebaseInstallationId: String? = nil,
    firebaseAuthenticationToken: String? = nil
  ) throws -> AppleReport {
    return AppleReport(
      sdkVersion: sdkVersion,
      gmpAppId: googleAppId,
      platform: content.metadata.platform,
      installationUUID: installationUUID,
      buildVersion: content.metadata.buildVersion,
      displayVersion: content.metadata.displayVersion,
      files: try content.files(sdkVersion: sdkVersion, installId: installationUUID),
      firebaseInstallationId: firebaseInstallationId,
      appQualitySessionId: content.metadata.appQualitySessionId,
      firebaseAuthenticationToken: firebaseAuthenticationToken
    )
  }
}
