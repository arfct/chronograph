import SwiftUI
import WidgetKit
import AppIntents
import EventKit
struct WidgetPreviewView: View {
  var config: WidgetConfig
  var padding: CGFloat = 28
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
    ScrollView {
      Group {
        if let entry = timeline?.entries.first {
          ChronographWidgetView(entry: entry)
        } else {
          Text("Loading...")
        }
      }
      // Widget rows are drawn for widget-sized columns. On wide screens, like
      // the unfolded iPhone Duo or an iPad, keep a centered column instead of
      // stretching the rows edge to edge.
      .frame(maxWidth: 480)
      .frame(maxWidth: .infinity)
    }
    .clipped()
    .frame(maxWidth:.infinity)
    
#if !os(watchOS)
    .padding(padding)
#endif
    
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
