import WidgetKit
import AppIntents

struct CalendarWidgetIntent: WidgetConfigurationIntent, ChronographWidgetIntent {
  static var title: LocalizedStringResource = "Calendar"
  static var description = IntentDescription("Upcoming events as text")

  @Parameter(title: "Calendars", description: "Leave empty to use the calendars chosen in the app.", default: [])
  var calendars: [CalendarSelectionEntity]

  @Parameter(title: "Show", description: "Leave empty to show what is chosen in the app.", default: [])
  var features: [WidgetFeatures]

  @Parameter(title: "View Options", default: [])
  var viewOptions: [WidgetViewOptions]

  @Parameter(title: "Font Style", default: .automatic)
  var fontStyle: FontStyle

  @Parameter(title: "Font Size", default: .automatic)
  var fontSize: FontSize

  @Parameter(title: "Background Color (Hex)", description: "A color like #112233, or #11223380 to make it translucent. Leave empty to use the color set in the app, or enter none for the system glass background.", default: "")
  var backgroundColor: String

  @Parameter(title: "Accent Color (Hex)", description: "A color like #DB4437, or #DB443780 to make it translucent. Leave empty to use the color set in the app, or enter none for the system accent.", default: "")
  var accentColor: String

  @Parameter(title: "Skip Pages", description: "Pages of items to skip. Lets side-by-side widgets continue where the previous one left off.", default: 0)
  var pageOffset: Int

  static var parameterSummary: some ParameterSummary {
    Summary {
      \.$calendars
      \.$features
      \.$viewOptions
      \.$fontStyle
      \.$fontSize
      \.$backgroundColor
      \.$accentColor
      \.$pageOffset
    }
  }

  var widgetConfig: WidgetConfig {
    var config = sharedConfig(.calendar)
    config.calendars = calendars
    config.features = features
    config.viewOptions = viewOptions
    config.pageOffset = pageOffset
    return config
  }

  static var recommendedIntents: [(intent: CalendarWidgetIntent, description: String)] {
    [(CalendarWidgetIntent(), "Calendar")]
  }
}

// `fullBleed` is one of Calendar's View Options.
extension CalendarWidgetIntent {
  var fullBleed: Bool { viewOptions.contains(.fullBleed) }
}

struct RemindersWidgetIntent: WidgetConfigurationIntent, ChronographWidgetIntent {
  static var title: LocalizedStringResource = "Reminders"
  static var description = IntentDescription("Incomplete reminders as text")

  @Parameter(title: "Lists", description: "Leave empty to use the lists chosen in the app.", default: [])
  var reminderLists: [ReminderSelectionEntity]

  @Parameter(title: "Remove Padding", default: false)
  var fullBleed: Bool

  @Parameter(title: "Font Style", default: .automatic)
  var fontStyle: FontStyle

  @Parameter(title: "Font Size", default: .automatic)
  var fontSize: FontSize

  @Parameter(title: "Background Color (Hex)", description: "A color like #112233, or #11223380 to make it translucent. Leave empty to use the color set in the app, or enter none for the system glass background.", default: "")
  var backgroundColor: String

  @Parameter(title: "Accent Color (Hex)", description: "A color like #DB4437, or #DB443780 to make it translucent. Leave empty to use the color set in the app, or enter none for the system accent.", default: "")
  var accentColor: String

  @Parameter(title: "Skip Pages", description: "Pages of items to skip. Lets side-by-side widgets continue where the previous one left off.", default: 0)
  var pageOffset: Int

  static var parameterSummary: some ParameterSummary {
    Summary {
      \.$reminderLists
      \.$fontStyle
      \.$fontSize
      \.$backgroundColor
      \.$accentColor
      \.$fullBleed
      \.$pageOffset
    }
  }

  var widgetConfig: WidgetConfig {
    var config = sharedConfig(.reminders)
    config.reminderLists = reminderLists
    config.pageOffset = pageOffset
    return config
  }

  static var recommendedIntents: [(intent: RemindersWidgetIntent, description: String)] {
    [(RemindersWidgetIntent(), "Reminders")]
  }
}

struct TimezonesWidgetIntent: WidgetConfigurationIntent, ChronographWidgetIntent {
  static var title: LocalizedStringResource = "Time Zones"
  static var description = IntentDescription("Times across time zones")

  @Parameter(title: "Time Zones", description: "Leave empty to use the time zones chosen in the app.", default: [])
  var timezones: [TimeZoneSelectionEntity]

  @Parameter(title: "Remove Padding", default: false)
  var fullBleed: Bool

  @Parameter(title: "Font Style", default: .automatic)
  var fontStyle: FontStyle

  @Parameter(title: "Font Size", default: .automatic)
  var fontSize: FontSize

  @Parameter(title: "Background Color (Hex)", description: "A color like #112233, or #11223380 to make it translucent. Leave empty to use the color set in the app, or enter none for the system glass background.", default: "")
  var backgroundColor: String

  @Parameter(title: "Accent Color (Hex)", description: "A color like #DB4437, or #DB443780 to make it translucent. Leave empty to use the color set in the app, or enter none for the system accent.", default: "")
  var accentColor: String

  static var parameterSummary: some ParameterSummary {
    Summary {
      \.$timezones
      \.$fontStyle
      \.$fontSize
      \.$backgroundColor
      \.$accentColor
      \.$fullBleed
    }
  }

  var widgetConfig: WidgetConfig {
    var config = sharedConfig(.timezones)
    config.timezones = timezones
    return config
  }

  static var recommendedIntents: [(intent: TimezonesWidgetIntent, description: String)] {
    [(TimezonesWidgetIntent(), "Time Zones")]
  }
}

struct WeatherWidgetIntent: WidgetConfigurationIntent, ChronographWidgetIntent {
  static var title: LocalizedStringResource = "Weather"
  static var description = IntentDescription("Forecast as text")

  @Parameter(title: "Forecast", default: .automatic)
  var weatherStyle: WeatherStyle

  /// Named for what it meant before the app had a location of its own; the
  /// name is the stored key. Off with no zip code is the current location.
  @Parameter(title: "Use App Location", description: "Use the location set in the app. Turn off to enter a zip code for this widget; an empty zip code is the current location.", default: true)
  var useCurrentLocation: Bool

  @Parameter(title: "Zip Code", description: "Zip or postal code to show weather for.", default: "")
  var zipCode: String

  @Parameter(title: "Remove Padding", default: false)
  var fullBleed: Bool

  @Parameter(title: "Font Style", default: .automatic)
  var fontStyle: FontStyle

  @Parameter(title: "Font Size", default: .automatic)
  var fontSize: FontSize

  @Parameter(title: "Background Color (Hex)", description: "A color like #112233, or #11223380 to make it translucent. Leave empty to use the color set in the app, or enter none for the system glass background.", default: "")
  var backgroundColor: String

  @Parameter(title: "Accent Color (Hex)", description: "A color like #DB4437, or #DB443780 to make it translucent. Leave empty to use the color set in the app, or enter none for the system accent.", default: "")
  var accentColor: String

  static var parameterSummary: some ParameterSummary {
    When(\.$useCurrentLocation, .equalTo, true) {
      Summary {
        \.$weatherStyle
        \.$useCurrentLocation
        \.$fontStyle
        \.$fontSize
        \.$backgroundColor
        \.$accentColor
        \.$fullBleed
      }
    } otherwise: {
      Summary {
        \.$weatherStyle
        \.$useCurrentLocation
        \.$zipCode
        \.$fontStyle
        \.$fontSize
        \.$backgroundColor
        \.$accentColor
        \.$fullBleed
      }
    }
  }

  var widgetConfig: WidgetConfig {
    var config = sharedConfig(.weather)
    config.weatherStyle = weatherStyle
    config.useAppLocation = useCurrentLocation
    config.weatherLocation = useCurrentLocation ? "" : zipCode.trimmingCharacters(in: .whitespaces)
    return config
  }

  static var recommendedIntents: [(intent: WeatherWidgetIntent, description: String)] {
    [(WeatherWidgetIntent(), "Weather")]
  }
}

struct TextWidgetIntent: WidgetConfigurationIntent, ChronographWidgetIntent {
  static var title: LocalizedStringResource = "Text"
  static var description = IntentDescription("Text from a web address")

  @Parameter(title: "Address", description: "An https address that returns text or JSON. Leave empty to use the address set in the app.", default: "")
  var address: String

  @Parameter(title: "Remove Padding", default: false)
  var fullBleed: Bool

  @Parameter(title: "Font Style", default: .automatic)
  var fontStyle: FontStyle

  @Parameter(title: "Font Size", default: .automatic)
  var fontSize: FontSize

  @Parameter(title: "Background Color (Hex)", description: "A color like #112233, or #11223380 to make it translucent. Leave empty to use the color set in the app, or enter none for the system glass background.", default: "")
  var backgroundColor: String

  @Parameter(title: "Accent Color (Hex)", description: "A color like #DB4437, or #DB443780 to make it translucent. Leave empty to use the color set in the app, or enter none for the system accent.", default: "")
  var accentColor: String

  @Parameter(title: "Skip Pages", description: "Pages of items to skip. Lets side-by-side widgets continue where the previous one left off.", default: 0)
  var pageOffset: Int

  static var parameterSummary: some ParameterSummary {
    Summary {
      \.$address
      \.$fontStyle
      \.$fontSize
      \.$backgroundColor
      \.$accentColor
      \.$fullBleed
      \.$pageOffset
    }
  }

  var widgetConfig: WidgetConfig {
    var config = sharedConfig(.text)
    config.textAddress = address
    config.pageOffset = pageOffset
    return config
  }

  static var recommendedIntents: [(intent: TextWidgetIntent, description: String)] {
    [(TextWidgetIntent(), "Text")]
  }
}
