# Text widget

Shows rows of text from a web address. The address is set in the app, in the
Text tab's options, and on iOS and macOS a widget can have its own.

## What the address returns

An `https` address that answers a GET with status 200 and at most 64 KB. A web
page (`text/html`) is refused. The first 200 rows are used, and the widget shows
as many as fit.

Text, with a row per line. A line that starts with `# ` is a heading. Blank
lines are dropped.

```
# Builds
main is green
Android 1.0.2 is waiting for upload
```

JSON, when rows need times or links. `items` holds strings and objects:

```json
{
  "items": [
    { "heading": "Deploys" },
    { "text": "Catalogue goes live", "start": "2026-12-25T18:30:00Z", "url": "https://artifact.com" },
    { "text": "Review", "start": "2026-12-25T20:00:00Z", "end": "2026-12-25T21:00:00Z" },
    "A row with only text"
  ]
}
```

- `start` and `end` are ISO 8601 with a time zone. `start` is drawn before the
  row. A row disappears once its `end` has passed.
- `url` opens when the row is tapped.
- A bare array works in place of the object.

A body that is not JSON of this shape is drawn as text.

## When it updates

The widget asks for new rows about every 15 minutes, and iOS can make it wait
longer. Requests within 30 seconds of the last one to the same address reuse its
rows. When the address can't be reached the last rows stay, with a "Last
updated" heading once they are an hour old.

## Private addresses

There is no sign-in. A source that needs one takes a token in the address. The
address is stored in the app's settings on the device, and is never logged.

## Webhooks

A widget can't receive a webhook: something with a public address has to take
the POST and keep the latest body. Anything that then serves that body from an
`https` address works with this widget today.

Chronograph has no such service. If it gets one, it would take a POST in the
format above, serve it to the widget, and send a WidgetKit push (iOS 26 and
later) so the widget updates without waiting for its next request.
