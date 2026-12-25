import Foundation

/// Plain, intent-free description of what a widget instance displays.
/// Every widget intent resolves to one of these; the timeline engine and
/// all views consume only this type.
///
/// The default of each field means "as set in the app", so
/// `WidgetConfig(content:)` is a widget with no options of its own.
/// `resolved(with:)` in AppSettings.swift fills those in.
struct WidgetConfig {
  var content: DisplayedContent = .calendar
  var features: [WidgetFeatures] = []
  var calendars: [CalendarSelectionEntity] = []
  var reminderLists: [ReminderSelectionEntity] = []
  var timezones: [TimeZoneSelectionEntity] = []
  var weatherStyle: WeatherStyle = .automatic
  var useAppLocation: Bool = true
  /// Empty string means current location; otherwise a zip/postal code.
  var weatherLocation: String = ""
  /// The https address the Text widget reads.
  var textAddress: String = ""
  var viewOptions: [WidgetViewOptions] = []
  var fontStyle: FontStyle = .automatic
  var fontSize: FontSize = .automatic
  var backgroundColor: String = ""
  var accentColor: String = ""
  var pageOffset: Int = 0
}

extension WidgetConfig {
  /// Shown when no time zones are chosen in the widget or the app.
  static let builtInTimezones = [
    TimeZoneSelectionEntity(id: "America/Los_Angeles", title: "Los Angeles", subtitle: nil, color: nil),
    TimeZoneSelectionEntity(id: "America/New_York", title: "New York City", subtitle: nil, color: nil),
    TimeZoneSelectionEntity(id: "Europe/London", title: "London", subtitle: nil, color: nil),
    TimeZoneSelectionEntity(id: "Asia/Tokyo", title: "Tokyo", subtitle: nil, color: nil),
  ]
}
