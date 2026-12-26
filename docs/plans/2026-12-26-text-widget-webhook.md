# Text widget: hosted webhook and push

Not scheduled. On 2026-12-26 Nicholas chose to stay with polling. The Text
widget reads an `https` address about every 15 minutes, as described in
[text-widget.md](../text-widget.md). This plan is for adding a hosted address
that accepts a POST and updates the widget by push. Nothing in it is built.

## What it adds

The app creates a pair of addresses with no account:

- **Post address:** a script or service POSTs text or JSON to it, in the format
  the widget already reads.
- **Read address:** the widget GETs the latest body from it.

Each holds its own random 128-bit secret, so the read address does not reveal
the post address. Anyone with the post address can replace the text. The app
can replace both addresses or delete them.

Addresses people host themselves keep working as they do now.

## Service

One Cloudflare Worker, with one SQLite Durable Object per address pair. The
object holds the latest body, the counters and the push tokens. Only the latest
body is kept.

| Request | Does |
|---|---|
| `POST /new` | Creates a pair and returns both addresses and a management secret |
| `POST /p/<secret>` | Replaces the body |
| `GET /r/<secret>` | Returns the body |
| `PUT /devices` | Adds or replaces a device's push token, with the management secret |
| `DELETE /` | Deletes the pair and everything stored, with the management secret |

A pair is deleted after 30 days without a post or a read. Secrets, bodies and
push tokens are never logged. Because the secrets are in the path, request URLs
must be kept out of Workers Logs too.

## Limits

These are starting values.

| Limit | Value | Enforced by |
|---|---|---|
| Body | 64 KB, the widget's own limit | Worker |
| Posts per address | 1 per 10 seconds, 200 per day | Durable Object, strict |
| Pushes per address | 1 per minute, 40 per day | Durable Object, strict |
| New pairs per IP address | 10 per minute | Workers rate limit, approximate and per Cloudflare location |

The IP address is used as the rate limit key and is not stored by the service.
People who share an IP address share that limit.

A refused request is still a billed Worker request. Cloudflare's Workers
spending limit caps that cost, but reaching it can stop every Worker on the
account. An email alert does not stop anything.

## Push

`WidgetPushHandler` needs iOS, macOS or watchOS 26. The app supports iOS 18,
macOS 15 and watchOS 11, so older systems keep polling.

1. The Text widget registers a push handler. No other widget type does, because
   a push reloads every push-enabled widget on the device.
2. The handler sends its token to the service, with sandbox or production.
3. After a post, the service sends a push at once if the limits allow it.
   Otherwise it sets an alarm and sends one push when they do.
4. The push carries no text. The widget then reads the latest body.

Apple budgets these pushes and delivers them opportunistically, so an immediate
update is not guaranteed. Polling stays as the fallback.

`TextSource.load` reuses rows that are less than 30 seconds old. A push that
arrives in that time would show the old rows, so a reload for a hosted address
has to skip the reuse.

`minder/relay/src/apns.ts` has the APNs token signing, host choice, sending and
dead-token handling. It needs the `widgets` push type, its topic
(`<bundle ID>.push-type.widgets`) and a `content-changed` payload.

## Cost

Calculated from Cloudflare's prices on 2026-12-26, in USD per month. Each widget
has its own address and gets 20 posts a day, and each post causes one push and
one extra read.

| Widgets | Checks every 15 minutes | Checks hourly |
|---|---|---|
| 1,000 | $0.60 | $0.15 |
| 10,000 | $15.24 | $5.61 |

- The $5 Workers Paid plan is extra. It is charged once for the account, and
  other Workers use the same included amounts.
- Durable Object running time stays in the included amount while requests
  average under about 76 ms at 10,000 widgets checking every 15 minutes. Above
  that, add $12.50.
- APNs has no charge.

Hourly checks are only for devices that receive pushes.

Sources: [Workers](https://developers.cloudflare.com/workers/platform/pricing/),
[Durable Objects](https://developers.cloudflare.com/durable-objects/platform/pricing/),
[rate limits](https://developers.cloudflare.com/workers/runtime-apis/bindings/rate-limit/),
[widget push](https://developer.apple.com/documentation/widgetkit/updating-widgets-with-widgetkit-push-notifications).

## Order of work

1. The Worker with post, read, limits, expiry and deletion. It is useful without
   push, because the widget can poll the read address.
2. In the app's Text options: create, copy, replace and delete the addresses.
3. Push, on a real device and with WidgetKit developer mode off.
4. Hourly checks for devices that receive pushes, once step 3 shows that pushes
   arrive.

## Needed first

- An APNs key for Chronograph's team, stored as Worker secrets, and the Push
  Notifications capability on the widget extensions. Only step 3 needs these.
- A privacy policy change and new App Store privacy answers. The policy says
  Chronograph has no server and stores nothing on one. This service would store
  the posted text and push tokens.
- A domain for the addresses. People paste them into other services, so it
  can't change later.
