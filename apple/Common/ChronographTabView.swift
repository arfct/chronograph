import SwiftUI
import EventKit
import WidgetKit

struct ChronographTabView: View {
  let eventStore = EKEventStore()
  // Held for the life of the view: a location prompt is dropped if the
  // manager that asked for it is deallocated.
  private let locationManager = LocationManager()
  @Environment(\.scenePhase) private var scenePhase
  @State var remindersAccessGranted: Bool = false
  @State var eventsAccessGranted: Bool = false
  @State var reloadDate: Date = Date()
  @AppStorage(Keys.selectedTab) private var selectedTab: String = Values.calendarTab

  @AppStorage(Keys.weatherUseCurrentLocation, store: UserDefaults(suiteName: Keys.suiteName))
  private var weatherUseCurrentLocation = true
  @AppStorage(Keys.weatherZipCode, store: UserDefaults(suiteName: Keys.suiteName))
  private var weatherZipCode = ""

  @State var calendarSettingsVisible: Bool = false
  @State var reminderSettingsVisible: Bool = false
  @State var timezoneSettingsVisible: Bool = false
  @State var weatherSettingsVisible: Bool = false
  @State var textSettingsVisible: Bool = false
  @State private var appSettingsVisible = false
  
  private func checkRemindersAccess(interactive: Bool = false) async {
    do {
      remindersAccessGranted = try await eventStore.requestFullAccessToReminders()
      if remindersAccessGranted {
        //        reminders = await fetchReminders()
      } else if interactive {
        openAppSettings()
      }
    } catch {
      remindersAccessGranted = false
    }
  }
  
  private func checkEventsAccess(interactive: Bool = false) async {
    do {
      eventsAccessGranted = try await eventStore.requestFullAccessToEvents()
      if eventsAccessGranted {
        //        events = await fetchEvents(calendarIDs: [])
      } else if interactive {
        openAppSettings()
      }
    } catch {
      eventsAccessGranted = false
    }
  }
  
  private var enableCalendarButton: some View {
    Button {
      Task {
        await checkEventsAccess(interactive: true)
      }
    } label: {
      Label("Enable Calendar", systemImage: "calendar")
        .font(.title2)
    }
    .buttonBorderShape(.capsule)
    .buttonStyle(.borderedProminent)
    .frame(maxWidth: .infinity)
  }
  
  private var enableRemindersButton: some View {
    Button {
      Task {
        await checkRemindersAccess(interactive: true)
      }
    } label: {
      Label("Enable Reminders", systemImage: "checkmark.circle")
        .font(.title2)
    }
    .buttonBorderShape(.capsule)
    .buttonStyle(.borderedProminent)
    .frame(maxWidth: .infinity)
  }
  
  private var enableLocationButton: some View {
    Button {
      requestLocation()
    } label: {
      Label("Enable Location", systemImage: "map")
        .font(.title2)
    }
    .buttonBorderShape(.capsule)
    .buttonStyle(.borderedProminent)
    .frame(maxWidth: .infinity)
  }

  /// A permission button in place of a preview, with Settings still in reach.
  private func accessTab(@ViewBuilder _ content: () -> some View) -> some View {
    NavigationStack {
      content()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .toolbar { settingsButton }
    }
  }

  /// On every tab rather than a tab of its own: iPhone shows five tabs, one
  /// per widget type, and puts the rest behind "More".
  private var settingsButton: some ToolbarContent {
    ToolbarItem(placement: .navigation) {
      Button("Settings", systemImage: "gearshape") { appSettingsVisible = true }
    }
  }

  private func requestLocation() {
    // Prompts (or opens Settings when already denied). The system alert
    // takes the scene inactive, so the body re-reads the real status once
    // the user has answered. macOS shows the prompt without changing the
    // scene phase, so the delegate callback triggers the re-read there.
    locationManager.onAuthorizationChange = { reloadDate = Date() }
    locationManager.checkAuthorization()
  }

#if DEBUG && !os(watchOS)
  /// Seeds through EventKit and nudges WidgetKit so the home-screen widget
  /// re-renders without waiting for its normal refresh.
  private func seedSampleEvents() {
    Task {
      do {
        let count = try await SampleCalendar.seed()
        widgetLog.debug("Seeded \(count) sample events")
        WidgetCenter.shared.reloadAllTimelines()
      } catch {
        widgetLog.error("Seeding sample events failed: \(error.localizedDescription, privacy: .public)")
      }
    }
  }
#endif

  /// A widget as one with no options of its own draws it, with a button for
  /// what that widget type shows.
  /// `sampleData` adds the DEBUG-only seeding menu; see SampleCalendar.
  private func previewTab(_ kind: DisplayedContent,
                          settingsVisible: Binding<Bool>,
                          sampleData: Bool = false) -> some View {
    NavigationStack {
      WidgetPreviewView(config: WidgetConfig(content: kind))
        // Rows are drawn for widget-sized columns. On wide screens, like the
        // unfolded iPhone Duo or an iPad, keep a centered column.
        .frame(maxWidth: 480)
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .toolbar {
          settingsButton
          ToolbarItemGroup(placement: .primaryAction) {
            #if DEBUG && !os(watchOS)
            // Widget layout can only be judged against real rows, and there
            // is no supported way to put them in a simulator from outside.
            // See SampleCalendar.
            if sampleData {
              Menu {
                Button("Seed sample events") { seedSampleEvents() }
                Button("Clear sample events", role: .destructive) {
                  SampleCalendar.clear()
                  WidgetCenter.shared.reloadAllTimelines()
                }
              } label: {
                Label("Sample data", systemImage: "calendar.badge.plus")
              }
            }
            #endif
            Button(action: {
              settingsVisible.wrappedValue.toggle()
            }) {
              Label("\(kind.displayName) Options", systemImage: "slider.horizontal.3")
            }
          }
        }
        .sheet(isPresented: settingsVisible) {
          WidgetSettingsForm(kind: kind).settingsSheetChrome()
        }
    }
  }
  
  /// What applies to every widget type, with a preview because the changes are
  /// visual. Calendar draws the accent; without access to it, Time Zones needs
  /// no permission.
  private func settingsForm(needsCalendar: Bool, needsReminders: Bool, needsLocation: Bool) -> some View {
    Form {
      Section {
        VStack(alignment: .leading, spacing: 10) {
          Image("Wordmark")
          Text("Simple text-based widgets. Each tab shows a widget and what it includes. Add widgets from the home screen.")
            .foregroundStyle(.secondary)
        }
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 8, leading: 4, bottom: 8, trailing: 4))
      }

      if needsCalendar || needsReminders || needsLocation {
        Section("Access") {
          if needsCalendar {
            Button("Enable Calendar", systemImage: "calendar") {
              Task { await checkEventsAccess(interactive: true) }
            }
          }
          if needsReminders {
            Button("Enable Reminders", systemImage: "checkmark.circle") {
              Task { await checkRemindersAccess(interactive: true) }
            }
          }
          if needsLocation {
            Button("Enable Location", systemImage: "map") { requestLocation() }
          }
        }
      }

      Section("Preview") {
        WidgetPreviewView(config: WidgetConfig(content: needsCalendar ? .timezones : .calendar))
          // About the height of a medium widget.
          .frame(height: 170)
          .listRowInsets(EdgeInsets())
          .listRowBackground(Color.clear)
      }

      AppearanceSettings()
    }
    .navigationTitle("Settings")
  }

  var body: some View {
    let eventsAccessible = eventsAccessGranted || EKEventStore.authorizationStatus(for: .event) == .fullAccess
    let remindersAccessible = remindersAccessGranted || EKEventStore.authorizationStatus(for: .reminder) == .fullAccess
    let _ = scenePhase
    let _ = reloadDate
    let locationAccessible = locationManager.isAuthorized
    
    TabView(selection:$selectedTab) {
      
      Tab(value:Values.calendarTab) {
        if (eventsAccessGranted || EKEventStore.authorizationStatus(for: .event) == .fullAccess) {
          previewTab(.calendar, settingsVisible: $calendarSettingsVisible, sampleData: true)
        } else {
          accessTab { enableCalendarButton }
        }
      } label: {
        Image(systemName: "31.square")
          .environment(\.symbolVariants, selectedTab == Values.calendarTab ? .fill : .none)
      }
      
      Tab(value: Values.reminderTab) {
        if (remindersAccessGranted || EKEventStore.authorizationStatus(for: .reminder) == .fullAccess) {
          previewTab(.reminders, settingsVisible: $reminderSettingsVisible)
        } else {
          accessTab { enableRemindersButton }
        }
      } label: {
        Image(systemName: "checkmark.circle")
          .environment(\.symbolVariants, selectedTab == Values.reminderTab ? .fill : .none)
      }
      
      Tab(value:Values.timezoneTab) {
        previewTab(.timezones, settingsVisible: $timezoneSettingsVisible)
      } label: {
        Image(systemName: "globe.americas")
          .environment(\.symbolVariants, selectedTab == Values.timezoneTab ? .fill : .none)
      }
      
      Tab(value:Values.weatherTab) {
        let hasFixedLocation = !weatherUseCurrentLocation && !weatherZipCode.isEmpty
        if locationAccessible || hasFixedLocation {
          previewTab(.weather, settingsVisible: $weatherSettingsVisible)
        } else {
          accessTab {
            VStack(spacing: 16) {
              enableLocationButton
              Button("Use a Zip Code Instead") {
                // Open straight to the zip field rather than a toggle the user
                // has to find first.
                weatherUseCurrentLocation = false
                weatherSettingsVisible = true
              }
            }
          }
          .sheet(isPresented: $weatherSettingsVisible) {
            WidgetSettingsForm(kind: .weather).settingsSheetChrome()
          }
        }
      } label: {
        Image(systemName: "cloud.sun")
          .environment(\.symbolVariants, selectedTab == Values.weatherTab ? .fill : .none)
      }

      Tab(value: Values.textTab) {
        previewTab(.text, settingsVisible: $textSettingsVisible)
      } label: {
        Image(systemName: DisplayedContent.text.systemImage)
      }
    }
    .sheet(isPresented: $appSettingsVisible) {
      settingsForm(needsCalendar: !eventsAccessible,
                   needsReminders: !remindersAccessible,
                   needsLocation: !locationAccessible)
        .settingsSheetChrome(detents: [.large])
    }
    .onAppear {
      if selectedTab == Values.settingsTab {
        selectedTab = Values.calendarTab
        appSettingsVisible = true
      }
    }
    .reloadsWidgetsOnSettingsChange()
#if DEBUG && !os(watchOS)
    // `-seedSampleEvents YES` seeds on launch, for headless simulator checks
    // where the toolbar menu cannot be tapped.
    .task {
      AppSettingsSelfCheck.runIfRequested()
      if UserDefaults.standard.bool(forKey: "seedSampleEvents") {
        seedSampleEvents()
      }
      // `-openSettings YES` opens the selected tab's settings sheet, for the
      // same headless checks.
      if UserDefaults.standard.bool(forKey: "openSettings") {
        switch selectedTab {
        case Values.calendarTab: calendarSettingsVisible = true
        case Values.reminderTab: reminderSettingsVisible = true
        case Values.timezoneTab: timezoneSettingsVisible = true
        case Values.weatherTab: weatherSettingsVisible = true
        case Values.textTab: textSettingsVisible = true
        default: break
        }
      }
    }
#endif
    
//    .tabViewStyle(.page)
//    .indexViewStyle(.page)
//    .onAppear {
//      UIPageControl.appearance().currentPageIndicatorTintColor = UIColor.black
//      UIPageControl.appearance().pageIndicatorTintColor = UIColor.black
//    }
 
  }
  
}


extension View {
  /// Done button and detents shared by every settings sheet. The
  /// settings views stay chrome-free so they can be hosted anywhere.
  func settingsSheetChrome(detents: Set<PresentationDetent> = [.medium, .large]) -> some View {
    modifier(SettingsSheetChrome(detents: detents))
  }
}

private struct SettingsSheetChrome: ViewModifier {
  let detents: Set<PresentationDetent>
  @Environment(\.dismiss) private var dismiss

  func body(content: Content) -> some View {
    NavigationStack {
      content
        .formStyle(.grouped)
#if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
#endif
        .toolbar {
          ToolbarItem(placement: .confirmationAction) {
            Button("Done") { dismiss() }
          }
        }
    }
    // Medium keeps the preview visible behind the sheet on phones and the
    // folded iPhone Duo; regular-width screens present a form sheet instead.
    .presentationDetents(detents)
#if os(macOS)
    .frame(minWidth: 380, minHeight: 460)
#endif
  }
}

#Preview {
  ChronographTabView()
}
