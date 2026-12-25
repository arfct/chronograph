import Foundation
import SwiftUI
import WidgetKit

/// Everything set in the app, read from the App Group suite that the app and
/// its widget extension share on one device. iPhone and Watch each have their
/// own.
///
/// There are two levels. The app's settings are the first; on iOS and macOS a
/// widget can replace any of them with its own option. On watchOS a widget has
/// no options of its own. See docs/plans/2026-12-25-settings-cleanup.md.
struct AppSettings: Equatable {
  // Appearance and text, shared by every widget type.
  var fontStyle: FontStyle = .normal
  var fontSize: FontSize = .medium
  /// Hex strings; empty is the system look.
  var backgroundColor = ""
  var accentColor = ""
  var compactTime = true
  var wrapParentheses = false
  var obfuscation: ObfuscationStyle = .none

  // Content, one group per widget type. An empty selection means all
  // calendars, all lists, or the built-in cities.
  var calendarIDs: [String] = []
  var calendarFeatures: [WidgetFeatures] = Self.builtInCalendarFeatures
  var calendarShowsColors = false
  var reminderListIDs: [String] = []
  var timezoneIDs: [String] = []
  var weatherStyle: WeatherStyle = .current
  var weatherUsesCurrentLocation = true
  var weatherZipCode = ""
  var textAddress = ""

#if os(watchOS)
  /// What the watch's first Calendar preset showed before the app set this.
  static let builtInCalendarFeatures: [WidgetFeatures] = [.allDayEvents, .multiDayEvents, .weather, .timeBars]
#else
  static let builtInCalendarFeatures: [WidgetFeatures] = [.allDayEvents, .timeBars]
#endif

  static var suite: UserDefaults? { UserDefaults(suiteName: Keys.suiteName) }

  /// A value that is missing or unknown keeps its built-in default.
  static func load(from store: UserDefaults? = suite) -> AppSettings {
    var settings = AppSettings()
    guard let store else { return settings }

    func value<T: RawRepresentable>(_ key: String) -> T? where T.RawValue == String {
      store.string(forKey: key).flatMap(T.init(rawValue:))
    }
    func flag(_ key: String) -> Bool? {
      store.object(forKey: key) == nil ? nil : store.bool(forKey: key)
    }

    if let style: FontStyle = value(Keys.defaultFontStyle), style != .automatic { settings.fontStyle = style }
    if let size: FontSize = value(Keys.defaultFontSize), size != .automatic { settings.fontSize = size }
    settings.backgroundColor = store.string(forKey: Keys.defaultBackgroundColor) ?? ""
    settings.accentColor = store.string(forKey: Keys.defaultAccentColor) ?? ""
    settings.compactTime = flag(Keys.compactTime) ?? settings.compactTime
    settings.wrapParentheses = flag(Keys.tokenizeParens) ?? settings.wrapParentheses
    settings.obfuscation = .resolve(rawValue: store.string(forKey: Keys.obfuscation) ?? "",
                                    legacyBrailleMode: store.bool(forKey: Keys.brailleMode))

    settings.calendarIDs = value(Keys.enabledCalendars) ?? []
    if let features: [String] = value(Keys.calendarFeatures) {
      settings.calendarFeatures = features.compactMap(WidgetFeatures.init(rawValue:))
    }
    settings.calendarShowsColors = store.bool(forKey: Keys.calendarShowColors)
    settings.reminderListIDs = value(Keys.enabledReminders) ?? []
    settings.timezoneIDs = value(Keys.favoriteTimezones) ?? []
    if let style: WeatherStyle = value(Keys.weatherStyle), style != .automatic { settings.weatherStyle = style }
    settings.weatherUsesCurrentLocation = flag(Keys.weatherUseCurrentLocation) ?? true
    settings.weatherZipCode = store.string(forKey: Keys.weatherZipCode) ?? ""
    settings.textAddress = store.string(forKey: Keys.textAddress) ?? ""
    return settings
  }
}

/// Lets `@AppStorage` hold a list, as a JSON string.
extension Array: @retroactive RawRepresentable where Element: Codable {
  public init?(rawValue: String) {
    guard let data = rawValue.data(using: .utf8),
          let result = try? JSONDecoder().decode([Element].self, from: data)
    else {
      return nil
    }
    self = result
  }

  public var rawValue: String {
    guard let data = try? JSONEncoder().encode(self),
          let result = String(data: data, encoding: .utf8)
    else {
      return "[]"
    }
    return result
  }
}

// MARK: Resolver

extension WidgetConfig {
#if os(watchOS)
  static let widgetsHaveOwnOptions = false
#else
  static let widgetsHaveOwnOptions = true
#endif

  /// This config with every "App Default" replaced by the app's setting. With
  /// `ownOptions` false the widget's own options are dropped first.
  func resolved(with app: AppSettings = .load(),
                ownOptions: Bool = widgetsHaveOwnOptions) -> WidgetConfig {
    var config = ownOptions ? self : WidgetConfig(content: content)

    if config.fontStyle == .automatic { config.fontStyle = app.fontStyle }
    if config.fontSize == .automatic { config.fontSize = app.fontSize }
    config.backgroundColor = Self.color(config.backgroundColor, app: app.backgroundColor)
    config.accentColor = Self.color(config.accentColor, app: app.accentColor)

    switch content {
    case .calendar:
      if config.calendars.isEmpty {
        config.calendars = app.calendarIDs.map {
          CalendarSelectionEntity(id: $0, title: "", subtitle: nil, color: nil)
        }
      }
      // Show Colors belongs to Show in the app, so the two are followed
      // together.
      if config.features.isEmpty {
        config.features = app.calendarFeatures
        if app.calendarShowsColors && !config.viewOptions.contains(.showColors) {
          config.viewOptions.append(.showColors)
        }
      }
    case .reminders:
      if config.reminderLists.isEmpty {
        config.reminderLists = app.reminderListIDs.map { ReminderSelectionEntity(id: $0, title: "") }
      }
    case .timezones:
      if config.timezones.isEmpty {
        let zones = app.timezoneIDs.compactMap { TimeZone(identifier: $0) }
        config.timezones = zones.isEmpty
          ? Self.builtInTimezones
          : zones.map { TimeZoneSelectionEntity.with(timeZone: $0) }
      }
    case .weather:
      config.features = [.weather]
      if config.weatherStyle == .automatic { config.weatherStyle = app.weatherStyle }
      if config.useAppLocation {
        config.weatherLocation = app.weatherUsesCurrentLocation
          ? "" : app.weatherZipCode.trimmingCharacters(in: .whitespaces)
      }
    case .text:
      let own = config.textAddress.trimmingCharacters(in: .whitespacesAndNewlines)
      config.textAddress = own.isEmpty ? app.textAddress : own
    }
    return config
  }

  /// Empty follows the app; "none" is the system look whatever the app has.
  static func color(_ own: String, app: String) -> String {
    let own = own.trimmingCharacters(in: .whitespaces)
    if own.isEmpty { return app }
    return own.lowercased() == "none" ? "" : own
  }
}

// MARK: Widget reloads

extension View {
  /// Rebuilds the placed widgets when something set in the app changes. Goes
  /// on the app's root view, so no settings control has to remember to.
  func reloadsWidgetsOnSettingsChange() -> some View {
    modifier(WidgetReloader())
  }
}

private struct WidgetReloader: ViewModifier {
  @State private var last = AppSettings.load()

  func body(content: Content) -> some View {
    // The suite also holds the weather cache, so the notification alone is
    // not a settings change. Debounced for dragging in the color picker.
    content.onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
      .debounce(for: .seconds(0.5), scheduler: RunLoop.main)) { _ in
        let current = AppSettings.load()
        guard current != last else { return }
        last = current
        WidgetCenter.shared.reloadAllTimelines()
      }
  }
}

// MARK: Color presets

/// A named color for pickers where typing a hex value is impractical.
struct WidgetColorPreset: Identifiable, Hashable {
  let name: String
  let hex: String
  var id: String { hex }

  static let backgrounds: [WidgetColorPreset] = [
    .init(name: "System", hex: ""),
    .init(name: "Black", hex: "#000000"),
    .init(name: "Graphite", hex: "#1C1C1E"),
    .init(name: "Navy", hex: "#112233"),
    .init(name: "Forest", hex: "#12261C"),
    .init(name: "Plum", hex: "#2A1830"),
    .init(name: "Paper", hex: "#F4F1EA"),
    .init(name: "White", hex: "#FFFFFF"),
  ]

  static let accents: [WidgetColorPreset] = [
    .init(name: "Default", hex: ""),
    .init(name: "Red", hex: "#DB4437"),
    .init(name: "Orange", hex: "#FF9500"),
    .init(name: "Yellow", hex: "#FFCC00"),
    .init(name: "Green", hex: "#34C759"),
    .init(name: "Teal", hex: "#30B0C7"),
    .init(name: "Blue", hex: "#0A84FF"),
    .init(name: "Purple", hex: "#BF5AF2"),
    .init(name: "Pink", hex: "#FF2D55"),
  ]

  /// `presets`, plus a "Custom" entry when `current` is not one of them, so a
  /// value set elsewhere is shown and kept rather than replaced.
  static func options(_ presets: [WidgetColorPreset], including current: String) -> [WidgetColorPreset] {
    presets.contains { $0.hex == current }
      ? presets
      : presets + [WidgetColorPreset(name: "Custom", hex: current)]
  }
}

// MARK: Self-check

#if DEBUG
/// The project has no test target, so the resolver's rules are checked here.
/// Run it with the `-checkAppSettings YES` launch argument.
enum AppSettingsSelfCheck {
  static func runIfRequested() {
    guard UserDefaults.standard.bool(forKey: "checkAppSettings") else { return }
    let results = run()
    for result in results {
      widgetLog.notice("app-settings check \(result.passed ? "PASS" : "FAIL", privacy: .public): \(result.name, privacy: .public)")
    }
    let failed = results.filter { !$0.passed }.count
    widgetLog.notice("app-settings check total: \(results.count - failed, privacy: .public) passed, \(failed, privacy: .public) failed")
  }

  static func run() -> [(name: String, passed: Bool)] {
    var results: [(name: String, passed: Bool)] = []
    func check(_ name: String, _ passed: Bool) { results.append((name, passed)) }

    // Storage, through a suite of its own.
    let suiteName = "app-settings-check"
    guard let store = UserDefaults(suiteName: suiteName) else { return [("suite opens", false)] }
    store.removePersistentDomain(forName: suiteName)
    defer { store.removePersistentDomain(forName: suiteName) }
    check("nothing stored: built-in settings", AppSettings.load(from: store) == AppSettings())
    store.set("enormous", forKey: Keys.defaultFontSize)
    store.set("not json", forKey: Keys.calendarFeatures)
    check("invalid values: built-in settings", AppSettings.load(from: store) == AppSettings())

    store.set("serif", forKey: Keys.defaultFontStyle)
    store.set("large", forKey: Keys.defaultFontSize)
    store.set("#112233", forKey: Keys.defaultBackgroundColor)
    store.set("#FF9500", forKey: Keys.defaultAccentColor)
    store.set(["cal-1"].rawValue, forKey: Keys.enabledCalendars)
    store.set(["freeTime", "unknown"].rawValue, forKey: Keys.calendarFeatures)
    store.set(true, forKey: Keys.calendarShowColors)
    store.set(["list-1"].rawValue, forKey: Keys.enabledReminders)
    store.set(["Europe/Paris", "not/a-zone"].rawValue, forKey: Keys.favoriteTimezones)
    store.set("daily", forKey: Keys.weatherStyle)
    store.set(false, forKey: Keys.weatherUseCurrentLocation)
    store.set(" 94110 ", forKey: Keys.weatherZipCode)
    store.set("example.com/app.txt", forKey: Keys.textAddress)
    let app = AppSettings.load(from: store)
    check("unknown Show members are skipped", app.calendarFeatures == [.freeTime])

    // A new widget follows the app.
    let fresh: [(String, WidgetConfig)] = [
      ("calendar", CalendarWidgetIntent().widgetConfig), ("reminders", RemindersWidgetIntent().widgetConfig),
      ("timezones", TimezonesWidgetIntent().widgetConfig), ("weather", WeatherWidgetIntent().widgetConfig),
      ("text", TextWidgetIntent().widgetConfig),
    ]
    for (name, config) in fresh {
      let resolved = config.resolved(with: app, ownOptions: true)
      check("new \(name) widget takes the app's appearance",
            resolved.fontStyle == .serif && resolved.fontSize == .large
            && resolved.backgroundColor == "#112233" && resolved.accentColor == "#FF9500")
    }
    let calendar = fresh[0].1.resolved(with: app, ownOptions: true)
    check("new calendar widget takes the app's content",
          calendar.calendars.map(\.id) == ["cal-1"] && calendar.features == [.freeTime]
          && calendar.viewOptions == [.showColors])
    check("new reminders widget takes the app's lists",
          fresh[1].1.resolved(with: app, ownOptions: true).reminderLists.map(\.id) == ["list-1"])
    check("new time zones widget takes the app's zones, skipping unknown ids",
          fresh[2].1.resolved(with: app, ownOptions: true).timezones.map(\.id) == ["Europe/Paris"])
    let weather = fresh[3].1.resolved(with: app, ownOptions: true)
    check("new weather widget takes the app's forecast and trimmed zip code",
          weather.weatherStyle == .daily && weather.weatherLocation == "94110")

    check("new text widget takes the app's address",
          fresh[4].1.resolved(with: app, ownOptions: true).textAddress == "example.com/app.txt")
    var ownText = WidgetConfig(content: .text)
    ownText.textAddress = "example.com/own.txt"
    check("own text address wins",
          ownText.resolved(with: app, ownOptions: true).textAddress == "example.com/own.txt")

    // Text source.
    check("addresses are https, with the scheme filled in",
          TextSource.url(from: " example.com/a ")?.absoluteString == "https://example.com/a"
          && TextSource.url(from: "http://example.com") == nil && TextSource.url(from: "") == nil)
    check("text: a row per line, # is a heading, blank lines are dropped",
          TextSource.parse(Data("# Build\n\n main is green \r\n[ ] ship".utf8))
          == [.init(text: "Build", heading: true), .init(text: "main is green"), .init(text: "[ ] ship")])
    let json = #"{"items":[{"heading":"Today"},"plain",{"text":"Deploy","start":"2026-12-25T18:30:00Z","url":"https://example.com"},{}]}"#
    check("json: headings, strings, times and links",
          TextSource.parse(Data(json.utf8)) == [
            .init(text: "Today", heading: true), .init(text: "plain"),
            .init(text: "Deploy", start: Date(timeIntervalSince1970: 1_798_223_400), url: URL(string: "https://example.com")),
          ])

    // A widget's own options win, one at a time.
    var own = WidgetConfig(content: .calendar)
    own.fontStyle = .normal
    own.backgroundColor = "none"
    own.features = [.allDayEvents]
    own.pageOffset = 2
    let mixed = own.resolved(with: app, ownOptions: true)
    check("own font style wins, size still follows the app", mixed.fontStyle == .normal && mixed.fontSize == .large)
    check("\"none\" is the system background, accent still follows the app",
          mixed.backgroundColor.isEmpty && mixed.accentColor == "#FF9500")
    check("own Show wins and leaves Show Colors to the widget",
          mixed.features == [.allDayEvents] && mixed.viewOptions.isEmpty)
    check("Skip Pages is kept", mixed.pageOffset == 2)
    var ownPlace = WidgetConfig(content: .weather)
    ownPlace.useAppLocation = false
    ownPlace.weatherLocation = "10001"
    ownPlace.weatherStyle = .hourly
    let place = ownPlace.resolved(with: app, ownOptions: true)
    check("own zip code and forecast win", place.weatherLocation == "10001" && place.weatherStyle == .hourly)

    // The watch: nothing of the widget's own is used.
    let watch = own.resolved(with: app, ownOptions: false)
    check("watch: own options are ignored",
          watch.fontStyle == .serif && watch.backgroundColor == "#112233"
          && watch.features == [.freeTime] && watch.pageOffset == 0)
    let watchPlace = ownPlace.resolved(with: app, ownOptions: false)
    check("watch: own forecast and zip code are ignored",
          watchPlace.weatherStyle == .daily && watchPlace.weatherLocation == "94110")
    return results
  }
}
#endif
