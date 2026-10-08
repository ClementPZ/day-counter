# SPEC, Days

App Store name: "Days: Countdown & Count up". In app wordmark: "DAYS".
Designs: `design/png/` (renders) and `design/html/` (source of truth for values).

## Goal

A very clean iOS day counter. One counter is a title, a date and a mode,
countdown or count up. The number updates by itself every day, in the app and
in widgets.

Examples: "Days before the holidays" (countdown), "Days without smoking"
(count up).

## Settled

- Native Swift / SwiftUI, iOS only, iOS 17 minimum, WidgetKit for widgets.
- Paid Apple Developer account available.
- Hackathon mode: build everything in one pass, submit as early as possible.
- Store a date, never the number. Compute at display time from
  `Calendar.startOfDay`.
- App and widget share data through an App Group, Codable JSON in
  `UserDefaults(suiteName:)`.
- Widget timeline holds one entry per midnight over the next days, so the
  number stays right even if a system reload is late.
- Widget counter choice through App Intents.
- Dark only, no counter icons.

## Screens

- **Home**: list of counter cards, title and mode on the left, number and
  "Days" on the right. Empty state with a "New counter" button. A switcher
  above the list filters All (default), Countdown, Count up, a menu in the top
  bar sorts by nearest date, farthest date, recently added (default) or A to Z,
  both are remembered. Swipe right pins a card to the top, shown by a small
  pin, swipe left deletes after a confirmation, or archives with no
  confirmation. An archived counter drops below a light line and a small
  "Archived" mention, dimmed, and swipe right unarchives it. It is kept on
  this phone like the pin, silent (no notification, no celebration), skipped
  as the widget's default counter, and still pickable in the widget settings.
- **New / Edit sheet**: title, mode (Countdown / Count up), date wheel
  (Target date or Start date).
  Count up only: "Count today as day 1" toggle, and a milestone selector
  "Every X days", off by default.
- **Detail**: large number in a ring, date line, progress line. A vertical
  three dots menu in the top bar holds Share and Edit, then Archive, then
  Delete (Leave for a guest, who gets none of Share, Guests and Edit), each with an
  icon and a separator between the three groups.
  - Countdown: ring fills from creation to target, "Until <date>",
    "Started <date> · N% of the way".
  - Count up with milestone: ring fills toward the next multiple of X,
    "Since <date>", "N days to your X-day milestone".
  - Count up without milestone: static ring with a dot, "No milestone set".
- Delete a counter from the edit sheet.
- **Notes**: a checklist under the ring on Detail, never on Home nor the
  widget, reached by scrolling. One line is always present, ready to type
  into, placeholder "Your checklist". Tap the plus to add another, tap a line
  to type in it directly, tap its box to tick it, long press a line for
  Delete. No mode choice, no free text, no reordering, no sub lists. A private counter
  never syncs, a shared one does, see Sharing.

## Sharing

- "Share" in the three dots menu of the detail screen opens the standard iOS
  share sheet with a message naming the counter, the iCloud link that joins it
  and the App Store link. Up to 5 guests. "Guests · n / 5", for an owner
  only, opens Apple's guest list: see who joined, remove someone, stop
  sharing. At 5 the link is switched off, Share then says the counter is full,
  and when a guest leaves Share opens the link again.
- Guests see the counter in their Home with a "Shared" tag, and tick, add, edit
  and delete checklist lines. They cannot edit the counter, share it or pin it
  for the owner. A guest leaves from the detail screen or by swiping left.
- The owner removes a guest or stops sharing from the sharing sheet. Deleting a
  shared counter deletes it for everyone, the dialog says so.
- Widgets and notifications work the same for a shared counter.
- Without an iCloud account the row asks to sign in, nothing else changes.
- Mechanism, limits and gates in [SHARING.md](SHARING.md).

## Widgets

- Home screen, `systemSmall` (2x2 icons): ring, number and title.
- Lock screen, `accessoryCircular`: ring and number.

## Notifications

- Local notification at 9am on the day a countdown reaches 0.
- Local notification at 9am on each count up milestone.
- The notification title is the counter's title.
- Celebration: opening the app on one of those days plays a full screen
  moment once, the counter's title, confetti and a haptic, tap to close.
- Permission asked on the first counter save.

## Tokens

Background `#0B0E17`, surface `#131722`, border `#1F2537`, muted `#8A93A6`,
ring `#B08CFF`, accent gradient `#4F52E6` to `#7B45E8` at 135 degrees.
Numeral SF Pro Ultralight / Thin. Label SF Pro Regular 17 / 15 / 13.
Caption uppercase 11, +16% tracking. Card 128 tall, 24 radius, 1px border,
20 padding. Spacing on an 8 pt grid.

## Open

- Team ID and final bundle identifier, set before device testing.
- Countdown after day 0: what the card and widget show once the date passed.

## Risk

App Store review time is not in our hands. Submit as early as possible.
