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
  Done when:
  - H1. With no counter, Home shows the empty state and a "New counter" button.
  - H2. After saving a counter, its card shows the title and mode on the left,
    the number and "Days" on the right.
  - H3. Tapping "Countdown" in the switcher leaves only countdown cards, and
    "All" brings every card back.
  - H4. Choosing "A to Z" in the sort menu puts the cards in alphabetical order.
  - H5. After closing and reopening the app, the same filter and sort are still
    selected.
  - H6. Swiping a card right moves it to the top with a small pin.
  - H7. Swiping left and choosing Delete asks for confirmation, then the card
    is gone.
  - H8. Swiping left and choosing Archive asks nothing, and the card drops
    below a line and an "Archived" mention, dimmed.
  - H9. Swiping an archived card right puts it back among the active ones.
  - H10. A countdown whose date has passed shows a sun on a dimmed card.
  - H11. A countdown at 0, on its day and after, shows a sun in place of the
    number and "Days", never 0.
- **New / Edit sheet**: title, mode (Countdown / Count up), date wheel
  (Target date or Start date).
  Count up only: "Count today as day 1" toggle, and a milestone selector
  "Every X days", off by default.
  Done when:
  - E1. "New counter" opens a sheet with a title, a mode and a date wheel.
  - E2. The date is labelled "Target date" in Countdown and "Start date" in
    Count up.
  - E3. Count up shows the "Count today as day 1" toggle and the "Every X days"
    selector, off by default, and Countdown shows neither.
  - E4. A count up starting today shows 1 with the toggle on, 0 with it off.
  - E5. Changing the title through Edit shows the new title on Detail and on
    Home.
  - E6. Delete in the edit sheet removes the counter from Home.
- **Detail**: large number in a ring, date line, progress line. A vertical
  three dots menu in the top bar holds Share and Edit, then Archive, then
  Delete (Leave for a guest, who gets none of Share, Guests and Edit), each with an
  icon and a separator between the three groups.
  - Countdown: ring fills from creation to target, "Until <date>",
    "Started <date> · N% of the way".
  - Count up with milestone: ring fills toward the next multiple of X,
    "Since <date>", "N days to your X-day milestone".
  - Count up without milestone: static ring with a dot, "No milestone set".

  Done when:
  - D1. Tapping a card opens Detail with a large number in a ring, a date line
    and a progress line.
  - D2. A countdown reads "Until <date>" and "Started <date> · N% of the way".
  - D3. A count up with a milestone reads "Since <date>" and "N days to your
    X-day milestone".
  - D4. A count up without a milestone shows a static ring with a dot and "No
    milestone set".
  - D5. The three dots menu lists Share and Edit, then Archive, then Delete,
    each with an icon and a separator between the three groups.
  - D6. A countdown at 0 shows a sun in the ring, no number and no "Days".
- Delete a counter from the edit sheet.
- **Notes**: a checklist under the ring on Detail, never on Home nor the
  widget, reached by scrolling. One line is always present, ready to type
  into, placeholder "Your checklist". Tap the plus to add another, tap a line
  to type in it directly, tap its box to tick it, long press a line for
  Delete. No mode choice, no free text, no reordering, no sub lists. A private counter
  never syncs, a shared one does, see Sharing.
  Done when:
  - C1. Under the ring, one line is present with the placeholder "Your
    checklist".
  - C2. Tapping the plus adds another line, ready to type into.
  - C3. Tapping a line's box ticks it.
  - C4. A long press on a line offers Delete, which removes it.
  - C5. After closing and reopening the app, the lines and their ticks are
    still there.
  - C6. The checklist shows on neither the Home card nor the widget.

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

Done when:
- S1. Without an iCloud account, Share asks to sign in.
- S2. With an iCloud account, Share opens the iOS share sheet with a message
  naming the counter, the iCloud link and the App Store link. (device)
- S3. A guest who opens the link sees the counter on Home with a "Shared" tag.
  (device)
- S4. A line ticked by a guest shows ticked for the owner. (device)
- S5. A guest's menu offers Leave and none of Share, Guests or Edit. (device)
- S6. The owner's menu shows "Guests · n / 5", which opens Apple's guest list.
  (device)
- S7. With 5 guests, Share says the counter is full. (device)
- S8. Deleting a shared counter shows a dialog saying it is deleted for
  everyone. (device)

## Widgets

- Home screen, `systemSmall` (2x2 icons): ring, number and title.
- Lock screen, `accessoryCircular`: ring and number.

Done when:
- W1. The small home screen widget shows the ring, the number and the title.
- W2. Editing the widget lets you pick a counter, archived ones included.
- W3. With no counter picked, the widget shows an active counter, never an
  archived one.
- W4. The lock screen circular widget shows the ring and the number.
- W5. The day after, the widget number has changed without opening the app.
  (device)
- W6. A countdown at 0 shows a sun in the ring on both widgets, never 0.

## Notifications

- Local notification at 9am on the day a countdown reaches 0.
- Local notification at 9am on each count up milestone.
- The notification title is the counter's title.
- Celebration: opening the app on one of those days plays a full screen
  moment once, the counter's title, confetti and a haptic, tap to close.
- Permission asked on the first counter save.

Done when:
- N1. Saving the first counter asks for notification permission.
- N2. On the day a countdown reaches 0, a 9am notification arrives with the
  counter's title. (device)
- N3. On a count up milestone day, a 9am notification arrives with the
  counter's title. (device)
- N4. Opening the app on such a day plays a full screen moment with the title
  and confetti, and a tap closes it.
- N5. Reopening the app the same day does not play it again.

## Tokens

Background `#0B0E17`, surface `#131722`, border `#1F2537`, muted `#8A93A6`,
ring `#B08CFF`, accent gradient `#4F52E6` to `#7B45E8` at 135 degrees.
Numeral SF Pro Ultralight / Thin. Label SF Pro Regular 17 / 15 / 13.
Caption uppercase 11, +16% tracking. Card 128 tall, 24 radius, 1px border,
20 padding. Spacing on an 8 pt grid.

## Open

- Team ID and final bundle identifier, set before device testing.

## Risk

App Store review time is not in our hands. Submit as early as possible.

## Moved from HANDOFF, 9 Dec 2026

Detail as it stood when HANDOFF.md was shortened, kept word for word. The
current state and the next moves live in HANDOFF.md.

- **1.1 build 5 is live** (id6816046229), released 7 Oct 15:56 UTC, and the **EU is open**: the iTunes lookup returned 1 result at version 1.1 for FR, DE, ES, IT, NL, BE, GB and US at 23:39 CEST. Read from the public lookup only, App Store Connect was not signed in on Chrome that day. The DSA trader banner had kept the EU out, fixed by declaring "not a trader" at account level on 6 Oct.
- 1.1 content: Home filter and sort, swipe pin and delete, celebration, notification titles, wrapping checklist lines, SPEC.md "Screens" holds the product. Verified on the simulator in both languages, not on a device. The shipped 1.1 IPA holds the new strings (checked 8 Oct). Clement saw none of it: the live store screenshots still show the 1.0 Home, the description omits it, and his iPhone is probably on 1.0. All three fix themselves with 1.2 and an App Store update.
- **1.5 build 9 is Waiting for Review**, submitted 18 Nov 18:33 CEST by the session through the API key, version state read back from App Store Connect (`WAITING_FOR_REVIEW`), release automatic on approval. 1.4 (a sun instead of 0 on its day, card, Detail and widgets) is live, iTunes lookup 18 Nov. 1.5: emoji explosion (240 emojis, 3 waves) on the day J celebration, custom order for Home counters (sort menu and long press Move, kept on this phone) and for checklist lines (long press and drag), widget background without the stroke that turned it square while edited. None of it was seen running: the simulator was down (CoreSimulator older than Xcode), only a clean build and an altool validation. The widget fix is a guess at the cause, check it on the iPhone, along with the burst smoothness, the Home move mode and dragging a note without disturbing typing.
- **1.3 build 7 is live** since 9 Oct (iTunes lookup), submitted 8 Oct 18:04 CEST by Clement's terminal (`listing`, `attach`, `submit`), read back from App Store Connect, release automatic on approval. 1.2 was removed from review at his go, its changes ship inside 1.3. Sharing was never tested on two devices, TestFlight build 7 is the chance. Production CloudKit schema and the privacy page are live. Archive and the three dots menu are in. See SHARING.md.
- Checked against the spec 9 Oct: SPEC.md carries 45 "Done when" lines, the `check-app` skill ran all of them on the iPhone 17 simulator on the code at `7239bed`, 34 pass, 1 fail (W2), 10 need a device (S2 to S8, W5, N2, N3). Verdicts and the five step statuses are in `flow.json`, read by the dashboard [[Projects/app-flow/README|app-flow]]. H10 now reads a sun, H11, D6 and W6 were added 17 Oct and never checked.
- Notes live inside `Counter` in the same App Group JSON. `CounterStore.updateNotes` saves without reloading widgets or notifications, a reload per tick would spend WidgetKit's daily budget. Checklist only, no mode choice, Clement's call 27 Sep, simpler and reached in place rather than through a separate screen.
- App icon: a plain "D" in the ring gradient on the app's dark, light weight, drawn with CoreGraphics, no design file.
- App Store name "Days: Countdown & Count up", colon like SpotA, "Days" alone collides with an existing countdown app.
- Two languages, English source and French, one catalog in `Shared/` compiled into app and widget, simpler than one per target.
- French name "Days: Compteur de jours", "Days: Compte à rebours" is taken by another account, so that term moved to the French subtitle. Modes read "Compte à rebours" and "Compte croissant", milestones "palier".
- Home screen widget is `systemSmall` only, plus lock screen `accessoryCircular`, the designs include it.
- iOS 17 minimum, needed for App Intents widget configuration.
- Day 0 or 1 is a per counter toggle, count up only, the user decides at creation.
- Milestones are "every X days" from a menu, count up only, a repeating goal fits streaks better than fixed presets.
- No counter icons, keeps the card as plain as the design intent.
- Notifications at 9am, a countdown at 0 and each milestone, a quiet hour rather than midnight. Five milestones ahead per counter, rescheduled on every save and every foreground, iOS caps pending requests at 64.
- A countdown at 0, on its day and after, shows a sun, never 0, Clement's call 17 Oct. Past its date it reads "Passed on <date>", its card dimmed to 80% on Home, Edit sets a new date, Delete removes it. Clement's call 25 Sep.
- The widget falls back to the first counter when none is chosen or the chosen one is deleted, never an empty widget while counters exist.
- Home is a native `List`, only it gives swipe actions. Right swipe pins, left swipe deletes behind a confirmation, the context menu delete asks too. Pinning saves without reloading widgets or notifications, like notes.
- Filter (All, Countdown, Count up) and sort persist in `@AppStorage`. Sort is nearest date, farthest date, recently added (default), A to Z, pinned counters stay on top whatever the sort. "Nearest" is the gap in days between today and the counter's date, so a countdown ahead and a count up behind compare on one scale.
- The celebration plays once per moment, on the day, when the app comes to the foreground with no sheet open: a countdown reaching 0, a count up milestone. A `UserDefaults` ledger keyed by counter, moment and date remembers it, editing the date re-arms it. Full screen title, confetti, success haptic, tap or 5 seconds to close, no confetti under Reduce Motion.
- A notification's title is the counter's title, the body says what happened, so the Notification Center reads at a glance. Clement's call 6 Oct.
- The DSA trader status is account level by default, each app can override it, and it can change later (Business, Agreements, Digital Services Act). It must move to trader before any app earns money, Apple counts revenue, in-app purchases and ads as trader signals. Spot A or another app monetizing is the trigger.
