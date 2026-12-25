import SwiftUI
import EventKit

extension DisplayedContent {
  /// The widget types in the order the app shows them.
  static let pages: [DisplayedContent] = [.calendar, .reminders, .timezones, .weather, .text]

  var displayName: String {
    switch self {
    case .calendar: return "Calendar"
    case .reminders: return "Reminders"
    case .timezones: return "Time Zones"
    case .weather: return "Weather"
    case .text: return "Text"
    }
  }

  var systemImage: String {
    switch self {
    // The same symbols as the iOS app's tabs.
    case .calendar: return "31.square"
    case .reminders: return "checkmark.circle"
    case .timezones: return "globe.americas"
    case .weather: return "cloud.sun"
    case .text: return "text.alignleft"
    }
  }
}

/// What one widget type shows. Font, size, colors and text options are shared
/// by every type and live in `AppearanceSettings`.
struct WidgetSettingsForm: View {
  let kind: DisplayedContent

  @AppStorage(Keys.enabledCalendars, store: AppSettings.suite)
  private var calendarIDs: [String] = []
  /// `WidgetFeatures` raw values.
  @AppStorage(Keys.calendarFeatures, store: AppSettings.suite)
  private var calendarFeatures: [String] = AppSettings.builtInCalendarFeatures.map(\.rawValue)
  @AppStorage(Keys.calendarShowColors, store: AppSettings.suite)
  private var calendarShowsColors = false
  @AppStorage(Keys.enabledReminders, store: AppSettings.suite)
  private var reminderListIDs: [String] = []
  @AppStorage(Keys.favoriteTimezones, store: AppSettings.suite)
  private var timezoneIDs: [String] = []
  @AppStorage(Keys.weatherStyle, store: AppSettings.suite)
  private var weatherStyle: WeatherStyle = .current
  @AppStorage(Keys.weatherUseCurrentLocation, store: AppSettings.suite)
  private var useCurrentLocation = true
  @AppStorage(Keys.weatherZipCode, store: AppSettings.suite)
  private var zipCode = ""
  @State private var zipCodeDraft = ""
  @AppStorage(Keys.textAddress, store: AppSettings.suite)
  private var textAddress = ""
  @State private var addressDraft = ""
  @State private var zoneSearch = ""

  var body: some View {
    Form {
#if os(watchOS)
      Section {
        WidgetPreviewView(config: WidgetConfig(content: kind))
          // About the height of the rectangular widget on a watch face.
          .frame(height: 84)
          .listRowInsets(EdgeInsets())
      }
#endif

      switch kind {
      case .calendar: calendarSections
      case .reminders: CalendarSelectionSections(entityType: .reminder, selection: $reminderListIDs)
      case .timezones: TimeZoneSelectionSections(selection: $timezoneIDs, searchText: zoneSearch)
      case .weather: weatherSections
      case .text: textSections
      }

      Section {
      } footer: {
#if os(watchOS)
        Text("Used by every \(kind.displayName) widget on this watch. Font, size and colors are on the Settings page.")
#else
        Text("Used by \(kind.displayName) widgets that don't have their own choices. Font, size and colors are in Settings.")
#endif
      }
    }
    .navigationTitle(kind.displayName)
    .timeZoneSearch(kind == .timezones, text: $zoneSearch)
  }

  // MARK: Calendar

  @ViewBuilder private var calendarSections: some View {
    Section("Show") {
      Toggle("All-day", isOn: feature(.allDayEvents))
      Toggle("Multi-day", isOn: feature(.multiDayEvents))
      Toggle("Weather", isOn: feature(.weather))
#if !os(watchOS)
      // Never drawn at watch width.
      Toggle("Time Bars", isOn: feature(.timeBars))
#endif
      Toggle("Free Time", isOn: feature(.freeTime))
      Toggle("Show Colors", isOn: $calendarShowsColors)
    }
    CalendarSelectionSections(entityType: .event, selection: $calendarIDs)
  }

  private func feature(_ member: WidgetFeatures) -> Binding<Bool> {
    Binding(
      get: { calendarFeatures.contains(member.rawValue) },
      set: { isOn in
        calendarFeatures.removeAll { $0 == member.rawValue }
        if isOn { calendarFeatures.append(member.rawValue) }
      })
  }

  // MARK: Weather

  @ViewBuilder private var weatherSections: some View {
    Section {
      Picker("Forecast", selection: $weatherStyle) {
        ForEach([WeatherStyle.current, .hourly, .daily], id: \.self) { style in
          Text(WeatherStyle.caseDisplayRepresentations[style]?.title ?? "\(style.rawValue)").tag(style)
        }
      }
      .navigationLinkPickerOnWatch()
    }
    Section("Location") {
      Toggle("Use Current Location", isOn: $useCurrentLocation)
      if !useCurrentLocation {
        // Draft and commit on submit, so each keystroke does not start a
        // geocode and forecast fetch.
        TextField("Zip Code", text: $zipCodeDraft)
          .onAppear { zipCodeDraft = zipCode }
          .onSubmit { commitZipCode() }
          .onDisappear { commitZipCode() }
#if os(iOS)
          .keyboardType(.numbersAndPunctuation)
          .textInputAutocapitalization(.characters)
          .autocorrectionDisabled()
          .submitLabel(.done)
#endif
      }
    }
  }

  // MARK: Text

  @ViewBuilder private var textSections: some View {
    Section {
      // Commit on submit, so each keystroke does not start a request.
      TextField("Address", text: $addressDraft, prompt: Text(verbatim: "https://"))
        .onAppear { addressDraft = textAddress }
        .onSubmit { commitAddress() }
        .onDisappear { commitAddress() }
        .autocorrectionDisabled()
#if os(iOS)
        .keyboardType(.URL)
        .textInputAutocapitalization(.never)
        .submitLabel(.done)
#endif
    } header: {
      Text("Source")
    } footer: {
      if !addressDraft.isEmpty && TextSource.url(from: addressDraft) == nil {
        Text("The address has to start with https.")
      } else {
        Text("Returns text, with a row per line, or JSON. A line that starts with # is a heading. Checked about every 15 minutes.")
      }
    }
  }

  private func commitAddress() {
    let address = addressDraft.trimmingCharacters(in: .whitespacesAndNewlines)
    if address != textAddress { textAddress = address }
  }

  private func commitZipCode() {
    zipCode = zipCodeDraft.trimmingCharacters(in: .whitespaces)
  }
}

// MARK: Calendars and reminder lists

/// Calendars or reminder lists grouped by account, in a selection where empty
/// means all.
private struct CalendarSelectionSections: View {
  let entityType: EKEntityType
  @Binding var selection: [String]
  @State private var calendars: [EKCalendar] = []
  @State private var loaded = false

  private var sources: [(title: String, calendars: [EKCalendar])] {
    Dictionary(grouping: calendars, by: { $0.source.title })
      .sorted { $0.key < $1.key }
      .map { (title: $0.key, calendars: $0.value.sorted { $0.title < $1.title }) }
  }

  var body: some View {
    Group {
      if calendars.isEmpty {
        Section(entityType == .event ? "Calendars" : "Lists") {
          if loaded {
            Text(entityType == .event ? "No calendars. Check calendar access." : "No lists. Check reminders access.")
              .foregroundStyle(.secondary)
          } else {
            ProgressView()
          }
        }
      }
      ForEach(sources, id: \.title) { source in
        Section(source.title) {
          ForEach(source.calendars, id: \.calendarIdentifier) { calendar in
            SelectionRow(isSelected: selection.isEmpty || selection.contains(calendar.calendarIdentifier)) {
              selection = toggledSelection(selection,
                                           id: calendar.calendarIdentifier,
                                           allIds: calendars.map(\.calendarIdentifier))
            } label: {
              Circle()
                .fill(Color(cgColor: calendar.cgColor))
                .frame(width: 12, height: 12)
              Text(calendar.title)
            }
          }
        }
      }
    }
    .task {
      calendars = EKEventStore().calendars(for: entityType)
      loaded = true
    }
  }
}

/// A row that toggles, with a checkmark when it is on.
private struct SelectionRow<Label: View>: View {
  let isSelected: Bool
  let action: () -> Void
  @ViewBuilder let label: Label

  var body: some View {
    Button(action: action) {
      HStack {
        label
        Spacer()
        if isSelected {
          Image(systemName: "checkmark").foregroundStyle(.tint)
        }
      }
      .contentShape(Rectangle())
    }
#if !os(watchOS)
    .buttonStyle(.plain)
#endif
    .accessibilityAddTraits(isSelected ? .isSelected : [])
  }
}

/// Toggles `id` in a selection where empty means "all". Tapping a row while
/// everything is implicitly selected deselects only that row, a selection that
/// grows back to everything collapses to empty again, and the last selected
/// row stays selected because empty would mean "all" rather than "none".
func toggledSelection(_ selection: [String], id: String, allIds: [String]) -> [String] {
  var selected = selection.isEmpty ? allIds : selection
  if selected.contains(id) {
    selected.removeAll { $0 == id }
    if selected.isEmpty { return selection }
  } else {
    selected.append(id)
  }
  return Set(selected) == Set(allIds) ? [] : selected
}

// MARK: Time zones

/// Chosen zones first, then every known zone by region. A flat list of some
/// 400 zones is too long to scroll, so regions push their cities; iOS and
/// macOS can also search.
private struct TimeZoneSelectionSections: View {
  @Binding var selection: [String]
  let searchText: String

  static let regions: [String: [String]] = Dictionary(
    grouping: TimeZone.knownTimeZoneIdentifiers,
    by: { $0.contains("/") ? $0.components(separatedBy: "/")[0] : "Other" })

  static func cityName(_ identifier: String) -> String {
    let name = identifier.components(separatedBy: "/").dropFirst()
      .joined(separator: "/").replacingOccurrences(of: "_", with: " ")
    return name.isEmpty ? identifier : name
  }

  private var matches: [String] {
    TimeZone.knownTimeZoneIdentifiers.filter {
      $0.replacingOccurrences(of: "_", with: " ").localizedCaseInsensitiveContains(searchText)
    }
  }

  var body: some View {
    Group {
      if searchText.isEmpty {
        Section(selection.isEmpty ? "Built-in" : "Selected") {
          if selection.isEmpty {
            Text(WidgetConfig.builtInTimezones.map(\.title).joined(separator: ", "))
              .foregroundStyle(.secondary)
          } else {
            TimeZoneRows(identifiers: selection, selection: $selection)
            Button("Use Built-in", role: .destructive) { selection = [] }
          }
        }
        Section("Regions") {
          ForEach(Self.regions.keys.sorted(), id: \.self) { region in
            NavigationLink(region) {
              Form {
                TimeZoneRows(identifiers: Self.regions[region] ?? [], selection: $selection)
              }
              .navigationTitle(region)
            }
          }
        }
      } else {
        Section {
          TimeZoneRows(identifiers: matches, selection: $selection)
        }
      }
    }
  }
}

private extension View {
  /// On the form rather than its sections: `searchable` inside a form turns
  /// the sections it wraps into one row.
  @ViewBuilder func timeZoneSearch(_ isOn: Bool, text: Binding<String>) -> some View {
#if os(watchOS)
    self
#else
    if isOn { searchable(text: text) } else { self }
#endif
  }
}

private struct TimeZoneRows: View {
  let identifiers: [String]
  @Binding var selection: [String]

  var body: some View {
    ForEach(identifiers, id: \.self) { identifier in
      SelectionRow(isSelected: selection.contains(identifier)) {
        if selection.contains(identifier) {
          selection.removeAll { $0 == identifier }
        } else {
          selection.append(identifier)
        }
      } label: {
        Text(TimeZoneSelectionSections.cityName(identifier))
      }
    }
  }
}
