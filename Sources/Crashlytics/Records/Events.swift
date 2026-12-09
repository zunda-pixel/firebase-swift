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

  struct Record: Encodable {
    var pc: UInt64
    var offset: UInt64
    var line: UInt64
    var symbol: String?
    var library: String?
    var file: String?
  }

  var record: Record {
    Record(
      pc: address,
      offset: offset,
      line: line,
      symbol: symbol.map(ClsRecord.hex),
      library: library.map(ClsRecord.hex),
      file: file.map(ClsRecord.hex)
    )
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

  struct Record: Encodable {
    var type = "custom"
    var name: String
    var reason: String
    var time: UInt64
    var frames: [StackFrame.Record]
  }

  var record: Record {
    Record(
      name: ClsRecord.hex(name),
      reason: ClsRecord.hex(reason),
      time: ClsRecord.seconds(time),
      frames: frames.map(\.record)
    )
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

  struct Record: Encodable {
    var domain: String
    var code: Int
    var time: UInt64
    var stacktrace: [UInt64]
    var info: [[String]]?
  }

  var record: Record {
    Record(
      domain: ClsRecord.hex(domain),
      code: code,
      time: ClsRecord.seconds(time),
      stacktrace: stacktrace,
      info: userInfo.isEmpty
        ? nil
        : userInfo.sorted { $0.key < $1.key }.map {
          [ClsRecord.hex($0.key), ClsRecord.hex($0.value)]
        }
    )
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

  struct Record: Encodable {
    var msg: String
    /// Milliseconds.
    var time: UInt64
  }

  var record: Record {
    Record(msg: ClsRecord.hex(message), time: ClsRecord.millis(time))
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

  func file() throws -> AppleReport.File {
    try ClsRecord.file(
      "signal.clsrecord",
      sections: [
        (
          "signal",
          Signal(
            number: number,
            code: code,
            address: address,
            name: name,
            codeName: codeName,
            time: ClsRecord.seconds(time)
          )
        ),
        (
          "threads",
          threads.map {
            Thread(
              registers: $0.registers,
              stacktrace: $0.stacktrace,
              crashed: $0.crashed ? true : nil
            )
          }
        ),
        // The backend drops crashes whose objc_selector is null.
        ("runtime", Runtime()),
        ("dispatch_queue_names", threads.map { $0.dispatchQueueName ?? "" }),
        ("thread_names", threads.map { $0.name ?? "" }),
      ]
    )
  }

  struct Signal: Encodable {
    var number: Int
    var code: Int
    var address: UInt64
    var name: String
    var codeName: String
    var errno = 0
    var time: UInt64

    enum CodingKeys: String, CodingKey {
      case number, code, address, name, errno, time
      case codeName = "code_name"
    }
  }

  struct Thread: Encodable {
    var registers: [String: UInt64]
    var stacktrace: [UInt64]
    var crashed: Bool?
  }

  struct Runtime: Encodable {
    var objcSelector = ""
    var crashInfoEntries: [String] = []

    enum CodingKeys: String, CodingKey {
      case objcSelector = "objc_selector"
      case crashInfoEntries = "crash_info_entries"
    }
  }
}
