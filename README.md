# firebase-swift

Firebase client for Swift.

[![](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Fzunda-pixel%2Ffirebase-swift%2Fbadge%3Ftype%3Dswift-versions)](https://swiftpackageindex.com/zunda-pixel/firebase-swift)
[![](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Fzunda-pixel%2Ffirebase-swift%2Fbadge%3Ftype%3Dplatforms)](https://swiftpackageindex.com/zunda-pixel/firebase-swift)

### [Authentication](https://firebase.google.com/docs/auth)

- Create Anonymous User
- Create User
- Delete Account
- Link Email for Anonymous User
- Refresh Token
- Send Email Verification
- Send Email to Reset Password
- Send SignUp Link
- Update Password
- Update Profile
- Verify Password

```swift
let client = AuthClient(
  apiKey: apiKey,
  httpClient: .urlSession(.shared)
)

let user = try await client.createUser(
  email: "test@gmail.com",
  password: "password"
)

print(user)
```

### [Remote Config](https://firebase.google.com/docs/remote-config)

- Fetch Remote Config
- Realtime Remote Config

```swift
let client = RemoteConfigClient(
  apiKey: apiKey,
  projectId: projectId,
  projectName: projectName,
  appId: appId,
  appInstanceId: UUID().uuidString,
  httpClient: .urlSession(.shared)
)

let config = try await client.fetch()
print(config)
```

### [Cloud Storage](https://firebase.google.com/docs/storage)

- Get Item
- Get Items
- Upload Item
- Delete Item
- Update Item

```swift
let client = StorageClient(
  httpClient: .urlSession(.shared)
)

let item = try await client.upload(
  bucket: bucket,
  path: itemPath,
  data: data,
  contentType: contentType
)

print(item)
```

### [Installations](https://firebase.google.com/docs/projects/manage-installations)

- Create Installation (FID)
- Generate Auth Token
- Delete Installation

```swift
let client = InstallationsClient(
  apiKey: apiKey,
  projectId: projectId,
  appId: appId,
  bundleId: bundleId,
  httpClient: .urlSession(.shared)
)

// Once per install: store fid and refreshToken.
let installation = try await client.createInstallation()

// Before the auth token expires (7 days).
let authToken = try await client.generateAuthToken(
  fid: installation.fid,
  refreshToken: installation.refreshToken
)
```

### [Crashlytics](https://firebase.google.com/docs/crashlytics)

> [!IMPORTANT]
> Crashlytics only builds and uploads reports. Capturing crashes, stack traces and binary images is up to you.

- Non-fatal exceptions and errors
- Signal crashes
- Logs, custom keys and user ID

```swift
let client = CrashlyticsAppleClient(
  googleAppId: googleAppId,
  httpClient: .urlSession(.shared)
)

let report = try client.makeReport(
  ReportContent(
    metadata: Metadata(
      platform: .iOS,
      model: "iPhone17,3",
      osBuildVersion: "22D63",
      osDisplayVersion: "18.3",
      locale: "ja_JP",
      bundleId: bundleId,
      buildVersion: "1",
      displayVersion: "1.0",
      // Required: the app's main executable.
      executable: BinaryImage(
        path: executablePath,
        uuid: executableUUID,
        base: executableBase,
        size: executableSize,
        architecture: "arm64"
      )
    ),
    event: .customException(
      CustomException(
        name: "MyError",
        reason: "Something failed",
        frames: [StackFrame(symbol: "doWork()", file: "Work.swift", line: 42)]
      )
    ),
    logs: [LogMessage("Started work")],
    customKeys: ["screen": "home"]
  ),
  // Generate once per install and store.
  installationUUID: installationUUID,
  // From Installations.
  firebaseInstallationId: installation.fid,
  firebaseAuthenticationToken: authToken.token
)

try await client.upload(
  report,
  clientInfo: AppleClientInfo(
    osMajorVersion: "18",
    osFullVersion: "18.3",
    applicationBuild: "1",
    country: "JP",
    model: "iPhone17,3",
    languageCode: "ja",
    applicationBundleId: bundleId
  )
)
```

#### Android

Android apps use a different report format. Build an `AndroidReport` and send it with `AndroidClient`.

```swift
let client = CrashlyticsAndroidClient(
  // mobilesdk_app_id in google-services.json
  googleAppId: googleAppId,
  httpClient: .urlSession(.shared)
)

typealias Execution = AndroidReport.Event.Application.Execution
let frames = [
  Execution.Frame(symbol: "com.example.MainActivity.onCreate", file: "MainActivity.kt", offset: 42)
]

let report = client.makeReport(
  session: AndroidReport.Session(
    identifier: sessionId,
    startedAt: startedAt,
    endedAt: endedAt,
    crashed: true,
    app: AndroidReport.Application(
      identifier: packageName,
      version: "1",
      displayVersion: "1.0",
      installationUuid: installationUuid
    ),
    os: AndroidReport.OperatingSystem(version: "15", buildVersion: "REL"),
    device: AndroidReport.Device(
      arch: AndroidReport.Device.arm64,
      model: "Pixel 9",
      cores: 8,
      ram: ram,
      diskSpace: diskSpace,
      manufacturer: "Google",
      modelClass: "tokay"
    ),
    events: [
      AndroidReport.Event(
        // Or `.error` for a non-fatal exception.
        type: AndroidReport.Event.crash,
        timestamp: crashedAt,
        app: AndroidReport.Event.Application(
          execution: Execution(
            threads: [Execution.Thread(name: "main", importance: 4, frames: frames)],
            exception: Execution.Exception(
              type: "java.lang.IllegalStateException",
              reason: "Something failed",
              frames: frames
            ),
            binaries: [Execution.BinaryImage(name: packageName, uuid: mappingFileId)]
          ),
          customAttributes: [AndroidReport.CustomAttribute(key: "screen", value: "home")]
        ),
        device: AndroidReport.Event.Device(),
        log: AndroidReport.Event.Log([(Date(), "Started work")], since: appStartedAt)
      )
    ]
  ),
  // Generate once per install and store: a UUID, lowercase without dashes.
  installationUuid: installationUuid,
  buildVersion: "1",
  displayVersion: "1.0",
  // From Installations.
  firebaseInstallationId: installation.fid,
  firebaseAuthenticationToken: authToken.token
)

try await client.upload(
  report,
  clientInfo: AndroidClientInfo(sdkVersion: 35, model: "Pixel 9", manufacturer: "Google")
)
```

#### Web

Web apps send errors and logs the way `@firebase/crashlytics` (Firebase Web Telemetry) does: OpenTelemetry log records, exported as OTLP/JSON to the Firebase Telemetry API instead of the report upload endpoint above. Use the config of a web app in your Firebase project. Crashlytics for web needs the Blaze plan.

```swift
let client = CrashlyticsWebClient(
  apiKey: apiKey,
  projectId: projectId,
  appId: appId,  // e.g. "1:1234:web:abcd"
  httpClient: .urlSession(.shared)
)

// Keep one session per app session. The backend drops records without one.
let session = WebSession(
  appVersion: "1.0",
  // From Installations.
  installationId: installation.fid
)

_ = try await client.export(
  [
    .log("Opened settings"),
    .error(
      type: "TypeError",
      message: "x is undefined",
      stackTrace: "TypeError: x is undefined\n    at load (https://example.com/app.js:10:5)",
      attributes: ["screen": "settings"]
    ),
  ],
  session: session
)
```

### [Analytics](https://firebase.google.com/docs/analytics)

> [!IMPORTANT]
> Analytics is under development.

- Recommended events (Application, Shopping, Promotion, Lead, Advertising, Game, Virtual Currency)
- Custom events

```swift
let analytics = Analytics(
  httpClient: .urlSession(.shared),
  userAgent: userAgent,
  clientInformation: ClientInformation(
    os: "ios",
    osVersion: "18.3",
    deviceModel: "iPhone17,3",
    locale: "ja-jp",
    timeZoneOffsetMinutes: 540,
    installMethod: "manual_install",
    bundleId: bundleId,
    appVersion: "1.0",
    googleAppId: googleAppId,
    appInstanceId: appInstanceId
  ),
  session: session,
  // Higher than every index sent before, across launches.
  nextBundleIndex: { store.nextBundleIndex() }
)

// Once per app instance, before other events.
try await analytics.firstOpen()

try await analytics.login(method: "Google")
try await analytics.log(eventName: "custom_event", parameters: ["id": "item-id"])
```

See [Sources/Analytics/README.md](Sources/Analytics/README.md) for every event.
