import SwiftUI
import WidgetKit
import AppIntents
import EventKit

/// A widget as the system draws it: its color fills the box to the rounded
/// edge, its text is inset by the widget margins, and only whole rows show.
/// The caller sets the size.
struct WidgetPreviewView: View {
#if os(watchOS)
  static let cornerRadius: CGFloat = 12
  static let margins: EdgeInsets? = nil
#else
  static let cornerRadius: CGFloat = 24
  /// The system's default widget content margins.
  static let margins: EdgeInsets? = EdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16)
#endif

  var config: WidgetConfig
  let kind: String = "calendar"
  var eventStore = EKEventStore()
  func reloadTimeline()  {
    generation += 1
    let current = generation
    Task {
      let result = await TimelineEngine().timeline(config: config)
      // A slow reload can finish after a newer one started with changed
      // settings; drop its result rather than show stale rows.
      if current == generation {
        timeline = result
      }
    }
  }
  @State private var timeline: Timeline<CalendarTimelineEntry>?
  @State private var generation = 0

  var body: some View {
    Group {
      if let entry = timeline?.entries.first {
        ChronographWidgetView(entry: entry, previewMargins: Self.margins)
      } else {
        ProgressView()
          .frame(maxWidth: .infinity, maxHeight: .infinity)
      }
    }
#if !os(watchOS)
    // Stands in for the system background of a widget with no color.
    .background(.fill.quaternary)
#endif
    .clipShape(RoundedRectangle(cornerRadius: Self.cornerRadius, style: .continuous))

    .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged, object: eventStore)) {
      (output) in
      
      if output.userInfo?["EKEventStoreCalendarDataChangedUserInfoKey"] as? Int == 1  &&  config.content != .reminders {
        reloadTimeline()
      }
      if output.userInfo?["EKEventStoreRemindersDataChangedUserInfoKey"] as? Int == 1 && config.content != .calendar {
        reloadTimeline()
      }
      
      WidgetCenter.shared.reloadAllTimelines()
    }
    .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)) { _ in
      reloadTimeline()
    }
    .task(id: config.content) {
      reloadTimeline()
    }
    
  }
}

#Preview("Calendar") {
  var testConfig: WidgetConfig {
    var c = WidgetConfig(content: .calendar)
    c.calendars = []
    c.fontStyle = .normal
    c.fontSize = .tiny
    c.accentColor = "#FF5500"
    c.features = [.allDayEvents, .timeBars, .weather]
    c.viewOptions = [.showColors]
    return c
  }

  WidgetPreviewView(config: testConfig)
    .frame(minWidth:240, maxHeight: 555)
    .padding()

}

#Preview("Reminders", traits: .fixedLayout(width: 160, height: 160)) {
  VStack {
    WidgetPreviewView(config: WidgetConfig(content: .calendar))
      .frame(minWidth:160, maxHeight: 160)
      .background(.regularMaterial)
      .padding()
    WidgetPreviewView(config: WidgetConfig(content: .reminders))
      .frame(minWidth:160, maxHeight: 160)
      .background(.regularMaterial)
      .padding()
    WidgetPreviewView(config: WidgetConfig(content: .timezones))
      .frame(minWidth:160, maxHeight: 160)
      .background(.regularMaterial)
      .padding()
    WidgetPreviewView(config: WidgetConfig(content: .weather))
      .frame(minWidth:160, maxHeight: 160)
      .background(.regularMaterial)
      .padding()
  }.background(.tertiary)
}
