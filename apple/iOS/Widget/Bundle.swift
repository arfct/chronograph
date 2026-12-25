import WidgetKit
import SwiftUI

@main
struct widgetBundle: WidgetBundle {
  var body: some Widget {
    ChronographWidget()
    RemindersWidget()
    TimezonesWidget()
    WeatherWidget()
    TextWidget()
#if os(iOS)
    ClockWidget()
#endif
  }
}
