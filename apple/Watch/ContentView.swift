import SwiftUI
import WidgetKit
import AppIntents
import EventKit

struct ContentView: View {
  private let eventStore = EKEventStore()
  /// Held for the life of the view: a location prompt is dropped if its
  /// manager is released before the user answers.
  @State private var locationManager = LocationManager()
  /// Bumped after a permission prompt so the body re-reads the status.
  @State private var accessRefresh = 0
  /// The widget kinds pushed onto the stack; DEBUG launch arguments can
  /// start on one.
  @State private var path: [DisplayedContent] = WatchLaunchOptions.initialPath
  /// The visible page: a widget kind's raw value, or `settingsTab`. Kept
  /// across launches; a widget tap replaces it.
  @AppStorage(Keys.watchSelectedPage) private var selectedTab: String = DisplayedContent.calendar.rawValue

  private static let settingsTab = "settings"

  private var needsCalendar: Bool { EKEventStore.authorizationStatus(for: .event) != .fullAccess }
  private var needsReminders: Bool { EKEventStore.authorizationStatus(for: .reminder) != .fullAccess }
  private var needsLocation: Bool { !locationManager.isAuthorized }

  var body: some View {
    let _ = accessRefresh

    // One page per widget kind, as the iOS app has one tab per widget, then
    // the app-wide settings. Vertical pages follow the Digital Crown.
    NavigationStack(path: $path) {
      TabView(selection: $selectedTab) {
        ForEach(DisplayedContent.pages, id: \.self) { kind in
          widgetPage(kind)
            .tag(kind.rawValue)
        }
        settingsPage
          .tag(Self.settingsTab)
      }
      .tabViewStyle(.verticalPage)
      .onOpenURL { url in
        guard let kind = WatchPageLink.kind(from: url) else { return }
        path = []
        selectedTab = kind.rawValue
      }
      .reloadsWidgetsOnSettingsChange()
      .navigationDestination(for: DisplayedContent.self) { kind in
        WidgetSettingsForm(kind: kind)
      }
    }
  }

  // MARK: Widget pages

  /// The widget as the watch face draws it, with its options one tap away.
  private func widgetPage(_ kind: DisplayedContent) -> some View {
    Group {
      if lacksAccess(kind) {
        VStack(spacing: 8) {
          Image(systemName: kind.systemImage)
            .font(.title2)
            .foregroundStyle(.secondary)
          if kind == .calendar { calendarAccessButton } else { remindersAccessButton }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
      } else {
        WidgetPreviewView(config: WidgetConfig(content: kind))
          .scrollDisabled(true)
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
      }
    }
    .navigationTitle(kind.displayName)
    .toolbar {
      // The page indicator is dots only, so the page's icon sits in the bar,
      // in the filled variant the iOS app uses for the selected tab.
      ToolbarItem(placement: .topBarLeading) {
        Image(systemName: kind.systemImage)
          .symbolVariant(.fill)
          .foregroundStyle(.secondary)
          .accessibilityHidden(true)
      }
      ToolbarItem(placement: .topBarTrailing) {
        NavigationLink(value: kind) {
          Image(systemName: "slider.horizontal.3")
            .accessibilityLabel("\(kind.displayName) Options")
        }
      }
    }
  }

  /// Calendar and Reminders pages show their permission button in place of
  /// an empty preview.
  private func lacksAccess(_ kind: DisplayedContent) -> Bool {
    (kind == .calendar && needsCalendar) || (kind == .reminders && needsReminders)
  }

  private var calendarAccessButton: some View {
    Button {
      Task {
        _ = try? await eventStore.requestFullAccessToEvents()
        accessRefresh += 1
      }
    } label: {
      Label("Enable Calendar Access", systemImage: "lock")
    }
  }

  private var remindersAccessButton: some View {
    Button {
      Task {
        _ = try? await eventStore.requestFullAccessToReminders()
        accessRefresh += 1
      }
    } label: {
      Label("Enable Reminders Access", systemImage: "lock")
    }
  }

  // MARK: Settings page

  private var settingsPage: some View {
    List {
      Section {
        Image("Wordmark")
          .resizable()
          .aspectRatio(contentMode: .fit)
          .padding(.trailing, 50)
          .listRowBackground(Color.clear)
          .listRowInsets(EdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8))
      } footer: {
        Text("Each page shows a widget. Tap its options button to change what it includes.")
      }

      AppearanceSettings()

      if needsCalendar || needsReminders || needsLocation {
        Section {
          if needsCalendar { calendarAccessButton }
          if needsReminders { remindersAccessButton }
          if needsLocation {
            Button {
              locationManager.onAuthorizationChange = { accessRefresh += 1 }
              locationManager.checkAuthorization()
            } label: {
              Label("Enable Location", systemImage: "location")
            }
          }
        } header: {
          Text("Access")
        } footer: {
          if needsLocation {
            Text("Location is for local weather in the widget")
          }
        }
      }
    }
    .navigationTitle("Settings")
    .toolbar {
      ToolbarItem(placement: .topBarLeading) {
        Image(systemName: "gearshape.fill")
          .foregroundStyle(.secondary)
          .accessibilityHidden(true)
      }
    }
  }
}

/// DEBUG-only launch arguments, since `simctl` cannot tap:
///
///     -watchSelectedPage calendar|reminders|timezones|weather|settings
///     -openWidgetSettings calendar|reminders|timezones|weather
///     -checkAppSettings YES     run the resolver self-check and log it
///
/// Launch arguments land in UserDefaults' argument domain, so any key in
/// `Keys` can be set the same way, such as `-defaultFontStyle serif`.
enum WatchLaunchOptions {
#if DEBUG
  static var initialPath: [DisplayedContent] {
    UserDefaults.standard.string(forKey: "openWidgetSettings")
      .flatMap(DisplayedContent.init(rawValue:)).map { [$0] } ?? []
  }
#else
  static let initialPath: [DisplayedContent] = []
#endif
}

#Preview {
  ContentView()
}
