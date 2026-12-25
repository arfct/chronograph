import SwiftUI

@main
struct ChronographWatchApp: App {
  init() {
#if DEBUG
    AppSettingsSelfCheck.runIfRequested()
#endif
  }

  var body: some Scene {
    WindowGroup {
      ContentView()
    }
  }
}
