import WidgetKit
import SwiftUI

import AppIntents


// MARK: Widget

struct ClockWidget: Widget {
  let kind: String = "clock"
  
  var body: some WidgetConfiguration {
    AppIntentConfiguration(kind: kind, intent: ClockConfigurationIntent.self, provider: Provider()) { entry in
      ClockWidgetView(entry: entry)
//        .containerBackground(.fill.tertiary, for: .widget)
    }
    
    .contentMarginsDisabled()
    .configurationDisplayName("StandBy Clock")
    .description("A minimal clock that shows only the hour overnight.")
    .supportedFamilies([
      .systemSmall,
    ])
    .disfavoredLocations([.lockScreen], for: [.systemSmall])
  }
}

extension ClockConfigurationIntent {
  fileprivate static var smiley: ClockConfigurationIntent {
    let intent = ClockConfigurationIntent()
    return intent
  }
  
}

// MARK: Configuration

enum ClockStyle: String, AppEnum {
  case time, timeAdaptive, hour, minute, second
  static var typeDisplayRepresentation: TypeDisplayRepresentation = "Time Style"
  static var caseDisplayRepresentations: [ClockStyle : DisplayRepresentation] = [
    .time: "Time (simple)",
    .timeAdaptive: "Time (hide minutes overnight)",
    .hour: "Hour only",
    .minute: "Minutes only",
    .second: "Seconds only"
  ]
}

struct ClockConfigurationIntent: WidgetConfigurationIntent {
  static var title: LocalizedStringResource { "StandBy Clock" }
  static var description: IntentDescription { "Choose what the clock shows and its colors." }
  
  @Parameter(title: "View", default: .timeAdaptive)
  var clockStyle: ClockStyle

  @Parameter(title: "Foreground (Hex)", default: "")
  var accentColor: String
  
  @Parameter(title: "Background (Hex)", description: "A color like #112233, or #11223380 to make it translucent. Leave empty to use the color set in the app, or enter none for the system glass background.", default: "")
  var backgroundColor: String

  @Parameter(title: "Font Style", default: .automatic)
  var fontStyle: FontStyle
}

// MARK: Timeline

struct Provider: AppIntentTimelineProvider {
  typealias Entry = ClockEntry
  typealias Intent = ClockConfigurationIntent
  
  func recommendations() -> [AppIntentRecommendation<ClockConfigurationIntent>] {
    
    let recommendations: [AppIntentRecommendation<ClockConfigurationIntent>]  = [
      AppIntentRecommendation(intent:ClockConfigurationIntent(), description: "Vermillion"),
      
    ]
    return recommendations
  }
  
  func placeholder(in context: Context) -> ClockEntry {
    ClockEntry(date: Date(), configuration: ClockConfigurationIntent())
  }
  
  func snapshot(for configuration: ClockConfigurationIntent, in context: Context) async -> ClockEntry {
    ClockEntry(date: Date(), configuration: configuration)
  }
  
  func timeline(for configuration: ClockConfigurationIntent, in context: Context) async -> Timeline<ClockEntry> {
    var timelineEntries: [ClockEntry] = []
    let calendar = Calendar.current
    let now = Date()
    
    let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: now)
    if let fullMinuteDate = calendar.date(from: components) {
      for minuteOffset in 0 ..< 60 {
        
        guard let entryDate = calendar.date(byAdding: .minute,
                                      value: minuteOffset,
                                            to: fullMinuteDate) else { continue }
    
        timelineEntries.append(ClockEntry(date: entryDate, configuration: configuration))
      }
    }
    
    return Timeline(entries: timelineEntries, policy: .atEnd)
  }
}

struct ClockEntry: TimelineEntry {
  let date: Date
  let configuration: ClockConfigurationIntent
}

/// Built per use rather than cached, so a change to the 24-Hour Time setting
/// shows on the next timeline reload.
var hourFormatter: DateFormatter {
  let formatter = DateFormatter()
  formatter.dateFormat = localizedHourPattern
  return formatter
}

let minuteFormatter: DateFormatter = {
  let formatter = DateFormatter()
  formatter.dateFormat = "mm"
  return formatter
}()

let secondFormatter: DateFormatter = {
  let formatter = DateFormatter()
  formatter.dateFormat = "ss"
  return formatter
}()

private func heightForFontSize(size: CGFloat) -> CGFloat {
  let font = UIFont.systemFont(ofSize: size)
  return font.capHeight
}


// MARK: View

private extension FontStyle {
  /// The clock's own face is rounded, so Normal is rounded here.
  var clockDesign: Font.Design {
    switch self {
    case .serif: return .serif
    case .monospace: return .monospaced
    case .condensed, .compressed: return .default
    case .automatic, .normal, .rounded: return .rounded
    }
  }

  var clockWidth: Font.Width {
    self == .condensed || self == .compressed ? .compressed : .standard
  }
}

struct ClockWidgetView : View {
  var entry: Provider.Entry
  @State private var visibleItemCount: Int = 20
  @State private var extraSpace: CGFloat = 0.0
  @Environment(\.widgetFamily) var widgetFamily
  @Environment(\.showsWidgetContainerBackground) var showsWidgetContainerBackground
  @Environment(\.widgetRenderingMode) var widgetRenderingMode
  
  var body: some View {
    let app = AppSettings.load()
    let style = entry.configuration.clockStyle
    let now = entry.date
    let hour = Calendar.current.component(.hour, from: now)

    let showHour = style == .hour || style == .time || style == .timeAdaptive
    let showMinute = style == .minute || style == .time || (style == .timeAdaptive && hour > 6)
    let showBoth = showHour && showMinute
    
    let accentColor = Color.withHex(entry.configuration.accentColor) ?? .primary
    let backgroundColor = Color.withHex(WidgetConfig.color(entry.configuration.backgroundColor, app: app.backgroundColor)) ?? .clear
    let fontStyle = entry.configuration.fontStyle == .automatic ? app.fontStyle : entry.configuration.fontStyle
    
    GeometryReader { container in
      let fontSize = container.size.width * 0.85
      let hourFontSize = showBoth ? fontSize * 0.7 : fontSize
      let minuteFontSize = showBoth ? hourFontSize * 0.5 : fontSize
      
      
       if (style == .second) {
         HStack(alignment: .center) {
           
           Text(now, style: .timer)
             .contentTransition(.numericText())
             .font(.system(size: minuteFontSize, design: fontStyle.clockDesign).monospacedDigit().weight(.thin).width(fontStyle.clockWidth))
             .foregroundStyle(accentColor)
             .frame(maxWidth:container.size.width * 2, maxHeight: heightForFontSize(size: minuteFontSize), alignment: .leading)
             .multilineTextAlignment(.trailing)
             .fixedSize()

         }
         .frame(maxWidth:container.size.width, maxHeight: .infinity, alignment: .trailing)
         .clipped()
       }
      
      HStack(alignment: .center) {
        HStack(alignment: .top, spacing:0 ) {
          
          if (showHour) {
            Text(now, formatter: hourFormatter)
              .contentTransition(.numericText())
              .font(.system(size: hourFontSize, design: fontStyle.clockDesign).weight(.thin).width(fontStyle.clockWidth))
              .foregroundStyle(accentColor)
              .frame(height: heightForFontSize(size: hourFontSize))
          }
          
          if (showMinute) {
            Text(now, formatter: style == .second ? secondFormatter : minuteFormatter)
              .contentTransition(.numericText())
              .font(.system(size: minuteFontSize, design: fontStyle.clockDesign).weight(showBoth ? .regular  : .thin).width(fontStyle.clockWidth))
              .frame(height: heightForFontSize(size: minuteFontSize))
              .foregroundStyle(showBoth ? .secondary : accentColor)
              .widgetAccentable(showBoth)
          }
        }
      }
//      .background(widgetRenderingMode == .accented ? .clear : backgroundColor)
      .frame(maxWidth: container.size.width, maxHeight: container.size.height, alignment: .center)

      
    }
    
    
    .containerBackground(widgetRenderingMode == .accented ? .clear : backgroundColor, for: .widget)
      .padding(showsWidgetContainerBackground ? 10 : 0)
//      .background(ContainerRelativeShape().inset(by:8)
//                  
//        .fill(Gradient(stops: [
//          .init(color: .white.opacity(0.2), location: 0.0),
//          .init(color: .white.opacity(0.0), location: 0.5)
//          ,
//          .init(color: .white.opacity(0.2), location: 0.5),
//          .init(color: .white.opacity(0.05), location: 1.0)
//        ])))
  }
}



// MARK: Preview

#Preview("Adaptive", as: .systemSmall) {
  ClockWidget()
} timeline: {
  ClockEntry(date: Calendar.current.date(bySettingHour: 3, minute: 24, second: 0, of: .now)!,
             configuration: ClockConfigurationIntent())
  ClockEntry(date: Calendar.current.date(bySettingHour: 14, minute: 24, second: 0, of: .now)!,
             configuration: ClockConfigurationIntent())
}
