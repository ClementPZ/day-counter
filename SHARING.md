# Sharing a counter (1.3)

Invite up to 5 guests to a counter through iCloud. Guests see the counter and
work on its checklist (tick, add, edit, delete lines). Only the owner edits the
counter itself, shares it or deletes it. Ships on the next build, 1.3 build 7.

## Decisions

- Only shared counters touch iCloud. The others never leave the phone, and a
  user who never shares makes zero CloudKit calls.
- Apple CloudKit with `CKSyncEngine` (iOS 17), no third party package. One
  engine on the private database (owner), one on the shared database (guest).
- One record zone per shared counter, named `counter-<uuid>`, shared as a whole
  zone. Deleting the zone removes the counter, its lines and its share, and for
  a guest it means leaving.
- One record per checklist line, so two people ticking different lines never
  overwrite each other. The counter is one record.
- Invite by link, `publicPermission` read and write. The link goes out through
  the standard iOS share sheet (`UIActivityViewController`) in a message with
  the App Store link. Apple's `UICloudSharingController` stays only for the
  guest list, remove someone and stop sharing.
- Guests are limited to the checklist by the app, not by CloudKit: CloudKit
  grants write on the whole share, never per field.
- `pinned`, role and guest count stay local, a guest pinning never pins for
  the owner.
- The app keeps the App Group JSON as the one thing the widget and the UI read.
  Sync writes into it.

## Steps

1. Entitlements: iCloud container `iCloud.com.clementpz.days`, push, share
   support in `project.yml`. Check the signed build holds them.
2. Model: role, guest count, owner name on the counter, order on a line.
3. Sync layer: engines, record mapping, conflicts, accepting a share.
4. Store hooks: every change to a shared counter queues a send.
5. UI: invite row with "n / 5", Shared tag, guest leave, offline and signed out states.
6. Strings in English and French, SPEC, privacy page, review notes.
7. Gates before submit, below.

## Problems and fixes

| Problem | Fix |
| --- | --- |
| A missing iCloud permission crashes the app at launch | The container is only touched when a counter is shared. Check the entitlements of the archived build with `codesign -d --entitlements` before upload |
| The checklist creates an empty first line when opened, two people would each create one | An empty line never leaves the phone, a line syncs once it has text |
| Two people edit the same line | Last write wins, on a conflict the app reapplies its own text on the server's copy and resends |
| A remote edit lands while someone types in that line | The line being typed in ignores incoming text, the typed text wins on the next send |
| Line order differs between phones | Each line carries an order number, ties break on its id |
| A counter is deleted while a guest has it open | The detail screen already closes when the counter disappears |
| The owner deletes, a guest leaves | Owner: delete the zone. Guest: delete the shared zone, which removes them. Both treat any remote zone deletion as "remove locally" |
| More than 5 guests (links leak, joins overlap) | At 5 the link is switched off, any guest beyond the first 5 seen is removed by the owner's phone. It can overshoot until the owner's phone syncs |
| No iCloud account, offline | The app works as before. The invite row says to sign in. Changes queue and send later |
| The link opens while the app is closed | Handled in both the scene connect and the accept callbacks |
| Production schema is empty, so sharing fails for every App Store user | Run a debug build once on a real iPhone, share a counter, then deploy the schema to Production in the CloudKit Console. Clement does this |
| Sharing cannot be proven on the simulator | Gate: two real iPhones, two Apple IDs, on a TestFlight build 7, before it is attached to 1.3 |
| App Store review cannot test sharing | Review note says iCloud is needed, the app works fully without it |
| Privacy answers and policy | App Privacy stays "no data collected", data lives in iCloud, not with us. Add one sentence to the privacy page |

## Status, 8 Oct 2026

- Done: model, sync layer (`App/CloudSync.swift`), store hooks, invite row, Shared
  tag, guest leave, link inbox, French strings, store text, review notes,
  version 1.3 build 7, privacy page edit (portfoliomai2026, not deployed).
- Verified: zero warnings build, signed Release archive and App Store export hold
  the container (Production) and push, invite row and signed out message on the
  simulator, old data still loads, store merge and record mapping on a scratch
  harness.
- Not verified, needs real devices: the whole CloudKit exchange, the sharing
  sheet, accepting a link (cold and warm), the guest limit, leaving, owner delete.
- At 5 guests the link is switched off. Share then says the counter is full,
  and once a guest leaves Share switches the link back on.
- If a step of the exchange fails on devices, `App/CloudSync.swift` logs under the
  `com.clementpz.days` subsystem, category `cloud`.

## Gates before submit

1. Build clean, zero warnings. Entitlements verified on the archive.
2. Existing counters, widget and notifications unchanged on a device updated from 1.2.
3. Two Apple IDs: invite, join, tick on both sides, add a line on each, leave, owner removes, owner deletes.
4. Offline: change a line in airplane mode, reconnect, it arrives.
5. CloudKit schema deployed to Production.
6. Privacy page and review notes updated. Clement gives the go to push and submit.
