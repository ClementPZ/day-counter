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
  "Days" on the right. Empty state with a "New counter" button.
- **New / Edit sheet**: title, mode (Countdown / Count up), date wheel
  (Target date or Start date), "Show title on widget" toggle.
  Count up only: "Count today as day 1" toggle, and a milestone selector
  "Every X days", off by default.
- **Detail**: large number in a ring, date line, progress line.
  - Countdown: ring fills from creation to target, "Until <date>",
    "Started <date> · N% of the way".
  - Count up with milestone: ring fills toward the next multiple of X,
    "Since <date>", "N days to your X-day milestone".
  - Count up without milestone: static ring with a dot, "No milestone set".
- Delete a counter from the edit sheet.
- **Notes**: reached from Detail only, never from Home nor the widget. One list
  of lines per counter, one mode for the whole list, Checklist (a box per line,
  tick state kept) or Free text (same lines, no box). The mode is picked on
  first use and switchable after, ticks survive a switch. Add a line from the
  bottom field, return adds it and keeps the keyboard up, swipe to delete, tap
  to tick in Checklist. No reordering, no sub lists, no editing a line, no sync.

## Widgets

- Home screen, `systemSmall` (2x2 icons): ring and number, title optional
  per counter.
- Lock screen, `accessoryCircular`: ring and number.

## Notifications

- Local notification at 9am on the day a countdown reaches 0.
- Local notification at 9am on each count up milestone.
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
