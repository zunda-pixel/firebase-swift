import Foundation

/// A stack frame of a custom exception.
///
/// Give either an address (symbolicated on the server with dSYMs) or a symbol with file and line.
public struct StackFrame: Sendable, Hashable {
  public var address: UInt64
  public var symbol: String?
  public var library: String?
  public var file: String?
  public var line: UInt64
  public var offset: UInt64

  public init(
    address: UInt64 = 0,
    symbol: String? = nil,
    library: String? = nil,
    file: String? = nil,
    line: UInt64 = 0,
    offset: UInt64 = 0
  ) {
    self.address = address
    self.symbol = symbol
    self.library = library
    self.file = file
    self.line = line
    self.offset = offset
  }

  var dictionary: [String: Any] {
    var value: [String: Any] = ["pc": address, "offset": offset, "line": line]
    if let symbol { value["symbol"] = ClsRecord.hex(symbol) }
    if let library { value["library"] = ClsRecord.hex(library) }
    if let file { value["file"] = ClsRecord.hex(file) }
    return value
  }
}

/// Non-fatal exception, like the SDK's `recordExceptionModel(_:)`.
public struct CustomException: Sendable, Hashable {
  public var name: String
  public var reason: String
  public var time: Date
  public var frames: [StackFrame]

  public init(name: String, reason: String, time: Date = .now, frames: [StackFrame]) {
    self.name = name
    self.reason = reason
    self.time = time
    self.frames = frames
  }

  var dictionary: [String: Any] {
    [
      "type": "custom",
      "name": ClsRecord.hex(name),
      "reason": ClsRecord.hex(reason),
      "time": ClsRecord.seconds(time),
      "frames": frames.map(\.dictionary),
    ]
  }
}

/// Non-fatal error, like the SDK's `record(error:)`.
public struct NonFatalError: Sendable, Hashable {
  public var domain: String
  public var code: Int
  public var time: Date
  /// Return addresses, innermost first.
  public var stacktrace: [UInt64]
  public var userInfo: [String: String]

  public init(
    domain: String,
    code: Int,
    time: Date = .now,
    stacktrace: [UInt64] = [],
    userInfo: [String: String] = [:]
  ) {
    self.domain = domain
    self.code = code
    self.time = time
    self.stacktrace = stacktrace
    self.userInfo = userInfo
  }

  var dictionary: [String: Any] {
    var value: [String: Any] = [
      "domain": ClsRecord.hex(domain),
      "code": code,
      "time": ClsRecord.seconds(time),
      "stacktrace": stacktrace,
    ]
    if !userInfo.isEmpty {
      value["info"] = userInfo.sorted { $0.key < $1.key }.map {
        [ClsRecord.hex($0.key), ClsRecord.hex($0.value)]
      }
    }
    return value
  }
}

/// A log line attached to the report, like the SDK's `log(_:)`.
public struct LogMessage: Sendable, Hashable {
  public var message: String
  public var time: Date

  public init(_ message: String, time: Date = .now) {
    self.message = message
    self.time = time
  }
}

/// A thread at the time of a crash.
public struct CrashThread: Sendable, Hashable {
  /// Program counters, crashing frame first.
  public var stacktrace: [UInt64]
  /// Register values by name, e.g. `pc`, `lr`, `sp`, `fp`, `x0`.
  public var registers: [String: UInt64]
  public var crashed: Bool
  public var name: String?
  public var dispatchQueueName: String?

  public init(
    stacktrace: [UInt64],
    registers: [String: UInt64] = [:],
    crashed: Bool = false,
    name: String? = nil,
    dispatchQueueName: String? = nil
  ) {
    self.stacktrace = stacktrace
    self.registers = registers
    self.crashed = crashed
    self.name = name
    self.dispatchQueueName = dispatchQueueName
  }
}

/// A crash from a signal, e.g. `SIGABRT`.
public struct SignalCrash: Sendable, Hashable {
  public var number: Int
  public var code: Int
  public var address: UInt64
  /// e.g. `"SIGABRT"`
  public var name: String
  /// e.g. `"ABORT"`
  public var codeName: String
  public var time: Date
  public var threads: [CrashThread]

  public init(
    number: Int,
    code: Int = 0,
    address: UInt64,
    name: String,
    codeName: String = "",
    time: Date = .now,
    threads: [CrashThread]
  ) {
    self.number = number
    self.code = code
    self.address = address
    self.name = name
    self.codeName = codeName
    self.time = time
    self.threads = threads
  }

  func file() throws -> Report.File {
    try ClsRecord.file(
      "signal.clsrecord",
      sections: [
        (
          "signal",
          [
            "number": number,
            "code": code,
            "address": address,
            "name": name,
            "code_name": codeName,
            "errno": 0,
            "time": ClsRecord.seconds(time),
          ] as [String: Any]
        ),
        (
          "threads",
          threads.map { thread in
            var value: [String: Any] = [
              "registers": thread.registers,
              "stacktrace": thread.stacktrace,
            ]
            if thread.crashed { value["crashed"] = true }
            return value
          }
        ),
        (
          // The backend drops crashes whose objc_selector is null.
          "runtime", ["objc_selector": "", "crash_info_entries": [String]()] as [String: Any]
        ),
        ("dispatch_queue_names", threads.map { $0.dispatchQueueName ?? "" }),
        ("thread_names", threads.map { $0.name ?? "" }),
      ]
    )
  }
}
