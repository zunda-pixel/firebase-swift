import Foundation

/// A Crashlytics report in the Android format: `CrashlyticsReport` in the official Android SDK.
///
/// It's sent as JSON, the shape `CrashlyticsReportJsonTransform` produces. Only the fields of a
/// JVM crash or non-fatal exception are covered; NDK and ANR payloads are not.
public struct AndroidReport: Encodable, Sendable, Hashable {
  public var sdkVersion: String
  /// `mobilesdk_app_id` in google-services.json
  public var gmpAppId: String
  /// Always `4` (Android) in the official SDK.
  public var platform: Int
  /// Crashlytics install ID: a random UUID, lowercase without dashes, stored per install.
  public var installationUuid: String
  public var firebaseInstallationId: String?
  public var firebaseAuthenticationToken: String?
  public var appQualitySessionId: String?
  /// `versionCode`
  public var buildVersion: String
  /// `versionName`
  public var displayVersion: String
  public var session: Session

  /// - Parameter session: Its `generator` defaults to `"Crashlytics Android SDK/<sdkVersion>"`.
  public init(
    sdkVersion: String,
    gmpAppId: String,
    platform: Int = 4,
    installationUuid: String,
    firebaseInstallationId: String? = nil,
    firebaseAuthenticationToken: String? = nil,
    appQualitySessionId: String? = nil,
    buildVersion: String,
    displayVersion: String,
    session: Session
  ) {
    self.sdkVersion = sdkVersion
    self.gmpAppId = gmpAppId
    self.platform = platform
    self.installationUuid = installationUuid
    self.firebaseInstallationId = firebaseInstallationId
    self.firebaseAuthenticationToken = firebaseAuthenticationToken
    self.appQualitySessionId = appQualitySessionId
    self.buildVersion = buildVersion
    self.displayVersion = displayVersion
    self.session = session
    if self.session.generator == nil {
      self.session.generator = "Crashlytics Android SDK/\(sdkVersion)"
    }
  }

  /// The report as the JSON the official SDK sends.
  public func jsonData() throws -> Data {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
    return try encoder.encode(self)
  }
}

extension AndroidReport {
  /// `CrashlyticsReport.Session`: one run of the app and the events in it.
  public struct Session: Encodable, Sendable, Hashable {
    public var generator: String?
    /// Session ID: 32 uppercase hex characters in the official SDK.
    public var identifier: String
    public var appQualitySessionId: String?
    /// Seconds since 1970.
    public var startedAt: Int64
    /// Seconds since 1970.
    public var endedAt: Int64?
    /// Whether the session ended with a fatal crash.
    public var crashed: Bool
    public var app: Application
    public var user: User?
    public var os: OperatingSystem
    public var device: Device
    public var events: [Event]
    /// Always `3` (Android SDK) in the official SDK.
    public var generatorType: Int

    public init(
      generator: String? = nil,
      identifier: String,
      appQualitySessionId: String? = nil,
      startedAt: Int64,
      endedAt: Int64? = nil,
      crashed: Bool,
      app: Application,
      user: User? = nil,
      os: OperatingSystem,
      device: Device,
      events: [Event],
      generatorType: Int = 3
    ) {
      self.generator = generator
      self.identifier = identifier
      self.appQualitySessionId = appQualitySessionId
      self.startedAt = startedAt
      self.endedAt = endedAt
      self.crashed = crashed
      self.app = app
      self.user = user
      self.os = os
      self.device = device
      self.events = events
      self.generatorType = generatorType
    }

    private enum CodingKeys: String, CodingKey {
      case generator, identifier, appQualitySessionId, startedAt, endedAt, crashed, app, user, os,
        device, events, generatorType
    }

    public func encode(to encoder: any Encoder) throws {
      var container = encoder.container(keyedBy: CodingKeys.self)
      try container.encodeIfPresent(generator, forKey: .generator)
      // The SDK encodes the identifier as its UTF-8 bytes, which JSON carries as base64.
      try container.encode(Data(identifier.utf8), forKey: .identifier)
      try container.encodeIfPresent(appQualitySessionId, forKey: .appQualitySessionId)
      try container.encode(startedAt, forKey: .startedAt)
      try container.encodeIfPresent(endedAt, forKey: .endedAt)
      try container.encode(crashed, forKey: .crashed)
      try container.encode(app, forKey: .app)
      try container.encodeIfPresent(user, forKey: .user)
      try container.encode(os, forKey: .os)
      try container.encode(device, forKey: .device)
      try container.encode(events, forKey: .events)
      try container.encode(generatorType, forKey: .generatorType)
    }
  }

  /// `CrashlyticsReport.Session.Application`
  public struct Application: Encodable, Sendable, Hashable {
    /// Package name, e.g. `"com.example.app"`.
    public var identifier: String
    /// `versionCode`
    public var version: String
    /// `versionName`
    public var displayVersion: String?
    public var installationUuid: String?
    /// e.g. `"Flutter"`
    public var developmentPlatform: String?
    public var developmentPlatformVersion: String?

    public init(
      identifier: String,
      version: String,
      displayVersion: String? = nil,
      installationUuid: String? = nil,
      developmentPlatform: String? = nil,
      developmentPlatformVersion: String? = nil
    ) {
      self.identifier = identifier
      self.version = version
      self.displayVersion = displayVersion
      self.installationUuid = installationUuid
      self.developmentPlatform = developmentPlatform
      self.developmentPlatformVersion = developmentPlatformVersion
    }
  }

  /// `CrashlyticsReport.Session.User`
  public struct User: Encodable, Sendable, Hashable {
    public var identifier: String

    public init(identifier: String) {
      self.identifier = identifier
    }
  }

  /// `CrashlyticsReport.Session.OperatingSystem`
  public struct OperatingSystem: Encodable, Sendable, Hashable {
    /// Always `3` (Android) in the official SDK.
    public var platform: Int
    /// `Build.VERSION.RELEASE`, e.g. `"15"`
    public var version: String
    /// `Build.VERSION.CODENAME`, e.g. `"REL"`
    public var buildVersion: String
    public var jailbroken: Bool

    public init(platform: Int = 3, version: String, buildVersion: String, jailbroken: Bool = false)
    {
      self.platform = platform
      self.version = version
      self.buildVersion = buildVersion
      self.jailbroken = jailbroken
    }
  }

  /// `CrashlyticsReport.Session.Device`
  public struct Device: Encodable, Sendable, Hashable {
    /// `CrashlyticsReport.Architecture`, e.g. ``arm64``.
    public var arch: Int
    /// `Build.MODEL`
    public var model: String
    public var cores: Int
    /// Total RAM in bytes.
    public var ram: Int64
    /// Total disk space in bytes.
    public var diskSpace: Int64
    public var simulator: Bool
    /// Device state bit flags; `0` for none.
    public var state: Int
    /// `Build.MANUFACTURER`
    public var manufacturer: String
    /// `Build.PRODUCT`
    public var modelClass: String

    public static let armV6 = 5
    public static let armV7 = 6
    public static let arm64 = 9
    public static let x86With32Bit = 0
    public static let x86With64Bit = 1
    public static let unknownArchitecture = 7

    public init(
      arch: Int,
      model: String,
      cores: Int,
      ram: Int64,
      diskSpace: Int64,
      simulator: Bool = false,
      state: Int = 0,
      manufacturer: String,
      modelClass: String
    ) {
      self.arch = arch
      self.model = model
      self.cores = cores
      self.ram = ram
      self.diskSpace = diskSpace
      self.simulator = simulator
      self.state = state
      self.manufacturer = manufacturer
      self.modelClass = modelClass
    }
  }

  /// `CrashlyticsReport.CustomAttribute`
  public struct CustomAttribute: Encodable, Sendable, Hashable {
    public var key: String
    public var value: String

    public init(key: String, value: String) {
      self.key = key
      self.value = value
    }
  }
}

extension AndroidReport {
  /// `CrashlyticsReport.Session.Event`: a crash or a non-fatal exception.
  public struct Event: Encodable, Sendable, Hashable {
    /// ``crash`` for a fatal crash, ``error`` for a non-fatal one.
    public var type: String
    /// Seconds since 1970.
    public var timestamp: Int64
    public var app: Application
    public var device: Device
    public var log: Log?

    public static let crash = "crash"
    public static let error = "error"

    public init(
      type: String,
      timestamp: Int64,
      app: Application,
      device: Device,
      log: Log? = nil
    ) {
      self.type = type
      self.timestamp = timestamp
      self.app = app
      self.device = device
      self.log = log
    }
  }
}

extension AndroidReport.Event {
  /// `CrashlyticsReport.Session.Event.Application`
  public struct Application: Encodable, Sendable, Hashable {
    public var execution: Execution
    /// Custom keys, sorted by key in the official SDK.
    public var customAttributes: [AndroidReport.CustomAttribute]?
    /// Internal keys such as `com.crashlytics.version-control-info`.
    public var internalKeys: [AndroidReport.CustomAttribute]?
    public var background: Bool?
    /// `Configuration.orientation`: `1` portrait, `2` landscape.
    public var uiOrientation: Int

    public init(
      execution: Execution,
      customAttributes: [AndroidReport.CustomAttribute]? = nil,
      internalKeys: [AndroidReport.CustomAttribute]? = nil,
      background: Bool? = nil,
      uiOrientation: Int = 1
    ) {
      self.execution = execution
      self.customAttributes = customAttributes
      self.internalKeys = internalKeys
      self.background = background
      self.uiOrientation = uiOrientation
    }
  }

  /// `CrashlyticsReport.Session.Event.Device`
  public struct Device: Encodable, Sendable, Hashable {
    /// From `0` to `1`.
    public var batteryLevel: Double?
    /// `1` discharging, `2` charging, `3` full.
    public var batteryVelocity: Int
    public var proximityOn: Bool
    public var orientation: Int
    /// Used RAM in bytes.
    public var ramUsed: Int64
    /// Used disk space in bytes.
    public var diskUsed: Int64

    public init(
      batteryLevel: Double? = nil,
      batteryVelocity: Int = 0,
      proximityOn: Bool = false,
      orientation: Int = 1,
      ramUsed: Int64 = 0,
      diskUsed: Int64 = 0
    ) {
      self.batteryLevel = batteryLevel
      self.batteryVelocity = batteryVelocity
      self.proximityOn = proximityOn
      self.orientation = orientation
      self.ramUsed = ramUsed
      self.diskUsed = diskUsed
    }
  }

  /// `CrashlyticsReport.Session.Event.Log`
  public struct Log: Encodable, Sendable, Hashable {
    /// Log lines, each `"<milliseconds since the SDK started> <message>\n"` in the official SDK.
    public var content: String

    public init(content: String) {
      self.content = content
    }

    /// Formats messages the way the official SDK's log file does.
    ///
    /// - Parameters:
    ///   - messages: Each message and when it was logged.
    ///   - start: When the app (the SDK) started. Each line's time is the milliseconds since then,
    ///     like `CrashlyticsCore.log`.
    public init(_ messages: [(time: Date, message: String)], since start: Date) {
      self.content = messages.map {
        let elapsed = Int64(($0.time.timeIntervalSince(start) * 1000).rounded(.down))
        let message = $0.message
          .replacingOccurrences(of: "\r", with: " ")
          .replacingOccurrences(of: "\n", with: " ")
        return "\(elapsed) \(message)\n"
      }.joined()
    }
  }
}

extension AndroidReport.Event.Application {
  /// `CrashlyticsReport.Session.Event.Application.Execution`
  public struct Execution: Encodable, Sendable, Hashable {
    /// The thread that threw first, then any others.
    public var threads: [Thread]
    public var exception: Exception
    public var signal: Signal
    public var binaries: [BinaryImage]

    public init(
      threads: [Thread],
      exception: Exception,
      signal: Signal = Signal(),
      binaries: [BinaryImage]
    ) {
      self.threads = threads
      self.exception = exception
      self.signal = signal
      self.binaries = binaries
    }
  }
}

extension AndroidReport.Event.Application.Execution {
  /// `Execution.Thread`
  public struct Thread: Encodable, Sendable, Hashable {
    public var name: String
    /// `4` for the thread that threw, `0` for the others.
    public var importance: Int
    public var frames: [Frame]

    public init(name: String, importance: Int = 0, frames: [Frame]) {
      self.name = name
      self.importance = importance
      self.frames = frames
    }
  }

  /// `Execution.Thread.Frame`: one `StackTraceElement`.
  public struct Frame: Encodable, Sendable, Hashable {
    /// `0` unless the method is native.
    public var pc: Int64
    /// `"<class name>.<method name>"`
    public var symbol: String
    public var file: String?
    /// Line number, `0` if unknown.
    public var offset: Int64
    public var importance: Int

    public init(
      pc: Int64 = 0,
      symbol: String,
      file: String? = nil,
      offset: Int64 = 0,
      importance: Int = 0
    ) {
      self.pc = pc
      self.symbol = symbol
      self.file = file
      self.offset = offset
      self.importance = importance
    }
  }

  /// `Execution.Exception`: a `Throwable`.
  public struct Exception: Encodable, Sendable, Hashable {
    /// Class name, e.g. `"java.lang.IllegalStateException"`.
    public var type: String
    /// `getLocalizedMessage()`
    public var reason: String?
    public var frames: [Frame]
    public var causedBy: Box?
    /// How many causes were left out of the chain.
    public var overflowCount: Int

    /// Holds the cause, since a struct can't contain itself.
    public final class Box: Encodable, Sendable, Hashable {
      public let exception: Exception

      public init(_ exception: Exception) {
        self.exception = exception
      }

      public func encode(to encoder: any Encoder) throws {
        try exception.encode(to: encoder)
      }

      public static func == (lhs: Box, rhs: Box) -> Bool {
        lhs.exception == rhs.exception
      }

      public func hash(into hasher: inout Hasher) {
        hasher.combine(exception)
      }
    }

    public init(
      type: String,
      reason: String? = nil,
      frames: [Frame],
      causedBy: Exception? = nil,
      overflowCount: Int = 0
    ) {
      self.type = type
      self.reason = reason
      self.frames = frames
      self.causedBy = causedBy.map(Box.init)
      self.overflowCount = overflowCount
    }
  }

  /// `Execution.Signal`: `"0"` for JVM exceptions.
  public struct Signal: Encodable, Sendable, Hashable {
    public var name: String
    public var code: String
    public var address: Int64

    public init(name: String = "0", code: String = "0", address: Int64 = 0) {
      self.name = name
      self.code = code
      self.address = address
    }
  }

  /// `Execution.BinaryImage`. The official SDK sends one: the app's package with its build ID.
  public struct BinaryImage: Encodable, Sendable, Hashable {
    public var baseAddress: Int64
    public var size: Int64
    /// Package name.
    public var name: String
    /// `com.google.firebase.crashlytics.mapping_file_id` or the build ID.
    public var uuid: String?

    public init(baseAddress: Int64 = 0, size: Int64 = 0, name: String, uuid: String? = nil) {
      self.baseAddress = baseAddress
      self.size = size
      self.name = name
      self.uuid = uuid
    }

    private enum CodingKeys: String, CodingKey {
      case baseAddress, size, name, uuid
    }

    public func encode(to encoder: any Encoder) throws {
      var container = encoder.container(keyedBy: CodingKeys.self)
      try container.encode(baseAddress, forKey: .baseAddress)
      try container.encode(size, forKey: .size)
      try container.encode(name, forKey: .name)
      // Like the session identifier, the SDK sends the UUID's UTF-8 bytes.
      try container.encodeIfPresent(uuid.map { Data($0.utf8) }, forKey: .uuid)
    }
  }
}
