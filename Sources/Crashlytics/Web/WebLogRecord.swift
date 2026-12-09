import Foundation

extension Web {
  /// An OpenTelemetry attribute value.
  public enum AttributeValue: Sendable, Hashable {
    case string(String)
    case bool(Bool)
    case int(Int)
    case double(Double)
  }

  /// OpenTelemetry `SeverityNumber`.
  public enum Severity: Int, Sendable, Hashable {
    case trace = 1
    case debug = 5
    case info = 9
    case warn = 13
    case error = 17
    case fatal = 21
  }

  /// An OpenTelemetry log record, as `@firebase/crashlytics` emits it.
  public struct LogRecord: Sendable, Hashable {
    /// Name of the logger that emitted the record (the instrumentation scope).
    public var loggerName: String
    public var time: Date
    public var severity: Severity
    public var body: String
    public var attributes: [String: AttributeValue]

    public init(
      loggerName: String,
      time: Date = .now,
      severity: Severity,
      body: String,
      attributes: [String: AttributeValue] = [:]
    ) {
      self.loggerName = loggerName
      self.time = time
      self.severity = severity
      self.body = body
      self.attributes = attributes
    }
  }
}

extension Web.AttributeValue: ExpressibleByStringLiteral, ExpressibleByBooleanLiteral,
  ExpressibleByIntegerLiteral, ExpressibleByFloatLiteral
{
  public init(stringLiteral value: String) { self = .string(value) }
  public init(booleanLiteral value: Bool) { self = .bool(value) }
  public init(integerLiteral value: Int) { self = .int(value) }
  public init(floatLiteral value: Double) { self = .double(value) }
}

extension Web.LogRecord {
  /// The logger `recordError()` uses. Crashlytics shows records of this logger as issues.
  public static var errorLoggerName: String { "error-logger" }

  /// An error with a type, a message and a stack trace, like `recordError()` with an `Error`.
  ///
  /// - Parameters:
  ///   - type: Groups errors into issues, e.g. `"TypeError"`.
  ///   - stackTrace: Shown on the issue. In the JavaScript SDK this is `Error.stack`, starting
  ///     with `"<type>: <message>"` followed by one `"    at ..."` line per frame.
  ///   - attributes: Custom attributes shown on the event.
  public static func error(
    type: String,
    message: String,
    stackTrace: String? = nil,
    attributes: [String: Web.AttributeValue] = [:],
    time: Date = .now
  ) -> Self {
    var allAttributes: [String: Web.AttributeValue] = [
      "exception.type": .string(type),
      "exception.stacktrace": .string(stackTrace ?? "No stack trace available"),
      "exception.message": .string(message),
    ]
    allAttributes.merge(attributes) { _, custom in custom }
    return Self(
      loggerName: errorLoggerName,
      time: time,
      severity: .error,
      body: message,
      attributes: allAttributes
    )
  }

  /// An error that is only a message, like `recordError()` with a string.
  public static func error(
    _ message: String,
    attributes: [String: Web.AttributeValue] = [:],
    time: Date = .now
  ) -> Self {
    Self(
      loggerName: errorLoggerName,
      time: time,
      severity: .error,
      body: message,
      attributes: attributes
    )
  }

  /// A Swift error: its type name as the type, and its description as the message.
  public static func error(
    _ error: some Error,
    stackTrace: String? = nil,
    attributes: [String: Web.AttributeValue] = [:],
    time: Date = .now
  ) -> Self {
    .error(
      type: String(describing: Swift.type(of: error)),
      message: String(describing: error),
      stackTrace: stackTrace,
      attributes: attributes,
      time: time
    )
  }

  /// A log message, like `log()`.
  public static func log(
    _ message: String,
    attributes: [String: Web.AttributeValue] = [:],
    time: Date = .now
  ) -> Self {
    Self(
      loggerName: "custom-logger",
      time: time,
      severity: .info,
      body: message,
      attributes: attributes
    )
  }

  /// The record the official SDK emits when it starts a session.
  public static func sessionCreated(time: Date = .now) -> Self {
    Self(loggerName: "session-logger", time: time, severity: .debug, body: "Session created")
  }
}
