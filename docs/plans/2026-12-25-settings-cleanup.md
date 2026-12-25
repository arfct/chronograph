# Settings: one appearance, set in the app

Replaces the storage and the "Use App Defaults" toggle of
[2026-11-20-in-app-widget-defaults.md](2026-11-20-in-app-widget-defaults.md).
Covers iOS, macOS and watchOS. Android is not changed.

## The rule

1. What is set in the app applies to every widget.
2. On iOS and macOS a widget can replace an option with its own. Each option
   starts on the app's setting and is replaced on its own, so a widget with its
   own font still follows the app's background.
3. On watchOS a widget has no options of its own. `WidgetConfig.resolved` drops
   anything stored in a watch widget.

## Where each setting lives

| Setting | In the app | In the widget (iOS, macOS) |
|---|---|---|
| Font Style, Font Size | Settings | `App Default` or a value |
| Background, Accent | Settings | empty for the app's color, `none` for the system look, or a hex value |
| Compact Time, Wrap Parentheses, Obfuscation | Settings | not offered |
| Calendars, Lists, Time Zones | that widget type's options | empty for the app's selection |
| Show (Calendar), with Show Colors | Calendar options | Show empty for the app's choices; otherwise the widget's Show and View Options |
| Forecast | Weather options | `App Default` or a value |
| Address | Text options | empty for the app's address |
| Location | Weather options | Use App Location, or a zip code (empty is the current location) |
| Remove Padding, Skip Pages | not offered | per widget: they depend on where the widget sits |
| StandBy Clock | takes Font Style and Background from Settings | its own view, foreground, background and font |

Settings opens from a gear button on every tab on iOS and macOS, and is the last
page on watchOS. It was the last tab until the Text widget made a sixth, which
iPhone puts behind "More". It uses one view, `AppearanceSettings`. Each widget type's options are one view,
`WidgetSettingsForm`. The app's previews are drawn as a widget with no options
of its own.

`AppSettings` reads all of it from the App Group suite, using the keys the
released app already wrote. The iPhone and the Watch each have their own
settings; they do not sync.

## Widgets already placed

Checked on the iOS 27.2 simulator by placing a Calendar widget with `main`
(2b72164), then installing this build. WidgetKit stores every option when the
widget is placed, not only the changed ones, so:

- Font Style stays `Normal` and Show stays `All-day and Time Bars` until the
  widget is edited or placed again.
- Font Size and colors follow the app, because their stored values already
  meant that.
- A custom font is kept.

A stored `Normal` cannot be told apart from a chosen one, so it is not migrated.

By the same rule, an empty Time Zones selection now follows the zones chosen in
the app, and a Weather widget on the current location follows the app's
location. Both used to affect only the app's preview.

On the watch, the six presets become four, one per widget type. A placed
"Events - Simple" or "Weather - This Week" takes the app's settings. The
watch's built-in Show list matches the old "Events - Combined".
