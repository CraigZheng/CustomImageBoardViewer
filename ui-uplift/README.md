# X岛 4.45 — UI uplift study

This folder contains a screen-by-screen UI audit and redesign proposal for **X岛 / CustomImageBoardViewer 4.45**:

- **Existing captures:** `existing/` — 33 real simulator screenshots from the Release 4.45 build.
- **Comparison page:** `index.html` — puts every existing screen next to a high-fidelity HTML mockup, with design notes, filtering, dark-mode preview, and zoom.
- **Mockup sources:** `mockups.js`, `screens.js`, `styles.css`, `app.js` — plain HTML/CSS/JS, no build step or network dependency.
- **Cropped post images:** `assets/` — images cropped from the 4.45 captures so mockups use real content rather than invented illustrations.

Open `index.html` directly in a browser. It works from `file://` and has no external requests.

Deep links:

- `index.html?view=home` — show a single comparison card.
- `index.html?theme=dark` — preview all uplift mockups in the dark palette.
- Any card is also addressable as `#screen-<key>`, e.g. `#screen-thread-detail`.

## Branch and milestones

Work is on branch `ui-uplift-4.45`, based on `fcb5496de` (`Updated to 4.45.`). The app source is unchanged.

| Milestone | Commit | Contents |
| --- | --- | --- |
| 1 | `f0ac0025` — Capture 4.45 app screens for UI uplift | 35 original simulator screenshots (two later removed: 22 Feedback, 31 Notification centre) |
| 2 | `170b6a6b` — Build side-by-side UI uplift mockups and comparison page | `index.html`, `styles.css`, `mockups.js`, `screens.js`, `app.js`, `assets/` |
| 3 | `56a53bb6` — Document UI uplift coverage, rationale and QA record | README, coverage notes, QA record and next steps |
| 4 | Latest commit on `ui-uplift-4.45` — Apply product feedback | Single-image composer rule, removed Feedback and Notification centre, removed 备胎岛, added deferred-item notes |

## Screenshot capture: method and environment

- **State:** commit `fcb5496de` (`Updated to 4.45.`), `MARKETING_VERSION = 4.45`, `CURRENT_PROJECT_VERSION = 4.45.1`; built in **Release** so DEBUG-only UI is not included in the normal runs.
- **Device:** iPhone 17 Pro simulator, iOS 26.4.1, 402 × 874 pt (1206 × 2622 px).
- **Capture method:** a temporary screenshot-tour harness in a `/tmp` copy of the repository drove the real view controllers inside the app host, signalling a host watcher for each ready screen. The watcher captured the display with `xcrun simctl io booted screenshot` and acknowledged before the next screen. The harness and `/tmp` copy were not committed.
- **Content:** live forum list and thread data from `nmbxd1.com`, live thumbnail/full images through the `image.nmb.best` CDN, and the live launch notice from `nmb.ovear.info`.
- **Seeded local states:** to evaluate screens that are otherwise empty in a fresh simulator, the isolated app container was seeded through the app's own managers for one cookie, four markers, two drafts, and one favourited thread. The original pass also seeded three notifications for a Notification centre capture, which has since been removed from the proposal. These are called out on the relevant HTML cards.
- **Simulator cleanup:** the simulator was shut down and the Simulator app was quit immediately after the screenshot passes completed.
- **Coverage:** 33 captured states = 29 reachable screens/states in Release 4.45 + 2 dark-appearance references + 1 DEBUG-only screen + 1 legacy screen that is unreachable in 4.45.

### Two screens are not reachable in Release 4.45

- **Debug settings (`32-debug-settings`)** lives behind a `DEBUG` navigation item; it is not present in a Release 4.45 build. It was captured directly for completeness and is labelled accordingly.
- **Custom forum manager (`33-add-custom-forum`)** is no longer reachable: `czzForumsViewController` returns 0 rows for its custom-forum section after the forum/custom segmented control was removed. The screenshot was captured directly and labelled as legacy.
- The **notification banner controller** is present in source but dormant in 4.45; it is not shown as a screen.

### Rejected / deferred items

The following rows and screens are intentionally absent from the uplift. They remain documented here so they can be restored if the underlying capability returns.

| Item | Where | Why rejected now | Future condition |
| --- | --- | --- | --- |
| Extra image picker tile / multi-image tray | 13 New thread composer | Release 4.45 stores only one picked image (`pickedImageData` / `pickedImageFormat`); a second add tile would imply unsupported multi-image upload | If multi-image upload ships, restore a slot-based tray with add, reorder, per-image remove and a clear image-count cap |
| 意见反馈 row | 18 Settings — tools & about | The feedback backend is retired, so the row would lead to a dead form | Restore the row if a feedback service returns |
| 22 Feedback screen | 22 Feedback | Same backend removal; the screen and `existing/22-feedback.png` were removed from the proposal | Restore with type chips (建议 / 问题 / 其他), dedicated text area, optional contact field and privacy note; ID 22 is reserved |
| 备胎岛 host option | 26 Cookie detail | The secondary host is no longer available; offering it would allow failed saves | Restore the 主岛 / 备胎岛 segmented picker if a second host returns, with host-specific domain explanation and save confirmation |
| 31 Notification centre | 31 Notification centre | Notification backend is not supported; the 4.45 screen depended on legacy notification data and the banner controller is dormant | Restore with unread dots, 全部 / 未读 filter, timestamps and swipe management if a notification API returns; ID 31 is reserved |

## Screen inventory

All paths are relative to `ui-uplift/`. Every item has an existing capture, a mockup returned by `mockups.js`, and a card in the comparison page.

| # | Screen | Key | Existing capture | Status |
| --- | --- | --- | --- | --- |
| 01 | Launch notice / 启动公告 | `launch-notice` | `existing/01-launch-notice.png` | Reachable — modal overlay |
| 02 | Home / thread list | `home` | `existing/02-home.png` | Reachable — live data |
| 03 | Quick-scroll controls | `home-quick-scroll` | `existing/03-home-quick-scroll.png` | Reachable — overlay state |
| 04 | Forum side menu | `forums-menu` | `existing/04-forums-menu.png` | Reachable — drawer |
| 05 | Thread detail | `thread-detail` | `existing/05-thread-detail.png` | Reachable — live data |
| 06 | Thread replies | `thread-replies` | `existing/06-thread-replies.png` | Reachable — reading |
| 07 | Thread load-more footer | `thread-load-more` | `existing/07-thread-load-more.png` | Reachable — pagination state |
| 08 | Mini thread preview | `mini-thread` | `existing/08-mini-thread.png` | Reachable — modal |
| 09 | Photo browser | `photo-browser` | `existing/09-photo-browser.png` | Reachable — image viewer |
| 10 | Reply composer | `post-reply` | `existing/10-post-reply.png` | Reachable — keyboard state |
| 11 | Emoji picker | `emoji-picker` | `existing/11-emoji-picker.png` | Reachable — sheet |
| 12 | Draft selector | `draft-selector` | `existing/12-draft-selector.png` | Reachable — seeded drafts |
| 13 | New thread composer | `post-new` | `existing/13-post-new.png` | Reachable — keyboard state |
| 14 | Report composer | `post-report` | `existing/14-post-report.png` | Reachable — keyboard state |
| 15 | Favourites | `favourites` | `existing/15-favourites.png` | Reachable — library |
| 16 | History | `history` | `existing/16-history.png` | Reachable — library |
| 17 | Settings — reading & display | `settings-top` | `existing/17-settings-top.png` | Reachable — grouped list |
| 18 | Settings — tools & about | `settings-tools` | `existing/18-settings-tools.png` | Reachable — grouped list |
| 19 | Text size selector | `text-size` | `existing/19-text-size.png` | Reachable — sheet |
| 20 | Theme selector | `theme-selector` | `existing/20-theme-selector.png` | Reachable — sheet |
| 21 | Image cache manager | `image-manager` | `existing/21-image-manager.png` | Reachable — grid |
| 23 | Marker manager | `marker-manager` | `existing/23-marker-manager.png` | Reachable — seeded markers |
| 24 | Marker colour picker | `marker-colour-picker` | `existing/24-marker-colour-picker.png` | Reachable — sheet |
| 25 | Cookie manager | `cookie-manager` | `existing/25-cookie-manager.png` | Reachable — seeded cookie |
| 26 | Cookie detail | `cookie-detail` | `existing/26-cookie-detail.png` | Reachable — form |
| 27 | Cookie QR share | `cookie-qr-share` | `existing/27-cookie-qr-share.png` | Reachable — share |
| 28 | QR scanner | `qr-scanner` | `existing/28-qr-scanner.png` | Reachable — simulator camera |
| 29 | Image download manager | `image-downloads` | `existing/29-image-downloads.png` | Reachable — empty state |
| 30 | More info / forum rules | `more-info` | `existing/30-more-info.png` | Reachable — live forum data |
| 32 | Debug settings | `debug-settings` | `existing/32-debug-settings.png` | DEBUG only — not in Release 4.45 |
| 33 | Custom forum manager | `add-custom-forum` | `existing/33-add-custom-forum.png` | Unreachable in 4.45 |
| 34 | Home — dark appearance | `home-dark` | `existing/34-home-dark.png` | Appearance state |
| 35 | Thread — dark appearance | `thread-dark` | `existing/35-thread-dark.png` | Appearance state |

IDs **22** and **31** are intentionally omitted; they stay stable so earlier review discussion and the future-candidate notes remain traceable.

## Skills searched and applied

Searched the local skill library (`~/.agents/skills`) for UI, mobile, accessibility, design-direction and interaction guidance. The guidance that shaped this work:

| Skill | What it contributed |
| --- | --- |
| `impeccable` (`reference/ios.md`, `operate.md`, `audit.native.md`, `adapt.native.md`, `craft-floor.md`) | Native iOS conformance: safe areas, Dynamic Type, semantic colors, system controls, dark mode, 44pt touch targets, and verify-from-rendered-output discipline. |
| `ui-craft` | Anti-slop hierarchy rules: one accent, varied radii, real icons, restrained surfaces, no decorative gradients or glass everywhere; review/polish structure. |
| `antislop-layoutmobile` | Mobile reflow, stable control dimensions, tap targets, overflow and the "mobile is a different layout, not a squeezed desktop" rule. |
| `antislop-ui` | UI anti-pattern catalogue: excessive glass/glow, uniform pills, soft-shadow everything, generic gradients, default dark themes. |
| `frontend-design-direction` | Direction before layout (purpose, audience, tone, constraints) and the content-state contract: loading, empty, error, partial, success, permission; rendered finish gate. |
| `accessibility` | WCAG 2.2 AA contrast (4.5:1 / 3:1 large), target size, semantic names/roles, focus order, screen-reader hints, Dynamic Type. |
| `make-interfaces-feel-better` | Concentric radius, optical alignment, hairline borders vs explicit elevation, text wrapping, tabular numerals, interaction states. |
| `design-taste-frontend` | Presentation quality for the comparison page: real captures, equal edges, intentional type hierarchy, no decorative noise, browser-grounded verification. |

Style references also consulted: `ui-craft-minimal` and `ui-craft-editorial`. The result combines restrained minimal chrome with editorial reading rhythm for long threads.

## Design direction

**Direction name:** warm paper + signal orange, reading-first native iOS.

- Keep the community's orange as a **signal**, not chrome: PO badges, primary action, active state, unread dot, links. No full-bleed orange navigation bar.
- Make thread content the hero: 16–17px body, 1.55 line-height, tinted OP surface, hairlines between replies, large rounded images, tabular IDs/times/reply counts.
- Use native structure: navigation stacks for hierarchy, inset grouped lists for settings, standard switches/segmenteds/sheets, 44pt minimum controls.
- Label actions: the 4.45 toolbars hide post/bookmark/jump/settings behind unlabeled circles; the uplift keeps icons and adds labels.
- Design the content states: empty downloads, empty cache, empty custom forums, empty/partial lists and permission-sensitive scanning each get a real layout and next action.
- Make dark mode a first-class palette: layered graphite surfaces, brighter accent, measured contrast. The comparison page's **Dark** mockup switch previews every uplift in dark appearance.

### Token highlights

| Token | Light | Dark |
| --- | --- | --- |
| Canvas | `#F4F2EE` | `#0F1012` |
| Surface | `#FFFFFF` | `#191A1D` |
| Primary ink | `#17181A` | `#F3F2EF` |
| Secondary ink | `#5E636A` | `#A8ADB5` |
| Tertiary ink | `#666B73` | `#8F949C` |
| Signal accent | `#C93D18` | `#FF6B44` |
| Accent soft | `#FCE8E1` | `#3A211A` |
| Success / danger | `#187A4C` / `#B93024` | `#58C993` / `#FF7468` |

- **Typography:** SF Pro / PingFang SC system stack; large title 30/34 740, sheet title 19/24 700, body 16/25 400, meta 12–13 550 with tabular numerals. The native implementation should map these to Dynamic Type text styles rather than fixed points.
- **Shape:** 8pt fields, 12pt images, 16pt cards, 20–24pt sheets, pill only for status/count badges. Hairline borders separate surfaces; shadows are reserved for floating bars and sheets.
- **Spacing:** 4 / 8 / 12 / 16 / 24 / 32; touch targets 44pt minimum.
- **Contrast evidence:** white on `#C93D18` = **5.04:1**; dark ink `#17181A` on `#FF6B44` = **6.29:1**; secondary ink `#5E636A` on white = **6.05:1**; tertiary ink `#666B73` on surface = **5.36:1**; dark tertiary `#8F949C` on surface `#191A1D` = **5.70:1**. (Computed with the WCAG relative-luminance formula.)

## Audit findings behind the uplift

1. **Orange chrome competes with content.** Navigation bars flood the screen in orange (`#E94E24` with white text is ~3.76:1, below 4.5:1 for normal-size text), the forum title truncates, and orange floating controls collide visually with the toolbar.
2. **Primary actions are unlabeled.** Home and thread toolbars use icon-only circles; the floating image button is an unexplained orange X, and the quick-scroll control is two unlabeled chevrons on the right edge.
3. **Reading hierarchy is flat.** Thread ID, user ID, timestamp, PO marker, reply count, and body copy compete at similar weights; the PO marker relies on small red text rather than a recognizable badge.
4. **Legacy patterns feel bolted on.** The font-size and theme selectors use wheels with OK buttons; drafts use a tiny popover; forum rules and the launch notice use grey WKWebView blocks with raw HTML contrast issues; cookie buttons stack three contradictory fill colors.
5. **States are missing or unhelpful.** Empty image cache is a blank white page; empty downloads is a grey box floating over the feed; the QR scanner is a white page with no viewfinder; empty custom forums has an unlabeled plus icon.
6. **Dark mode is partial.** Dark home and thread keep a bright orange bar and near-black surfaces without enough separation; tabular metadata loses contrast.
7. **Accessibility and adaptivity debt.** Fixed point sizes, small 10px metadata, unlabeled icon buttons, icons that can fall below 44pt, no visible Dynamic Type strategy, and stretched phone layouts on iPad are open risks.

## Recommended next steps

1. Introduce the token layer in code (color, type, spacing, radius) and replace raw hex/point sizes with semantic tokens and Dynamic Type styles.
2. Replace custom PNG glyphs with SF Symbols or the existing icon set at consistent weights; keep labels or accessibility labels on every action.
3. Rework Home and Thread around one feed component with OP tint, PO badge, tabular metadata, rounded image cards and a labeled bottom action bar.
4. Convert Settings, text size and theme selection to inset grouped lists and bottom sheets; keep switches and segmenteds native.
5. Adopt bottom sheets for drafts, emoji, image downloads, marker colour and launch notice; remove dark grey WKWebView blocks in favour of native styled content.
6. Build empty/loading/error states for cache, downloads, custom forums and permissions; include a clear recovery action in each.
7. Verify on device: VoiceOver order and labels, Dynamic Type XXL, Reduce Motion, keyboard and camera permission states, iPad Split View / multitasking, and both light/dark appearances.

## QA record

Validated on 2026-12-23 while building the comparison page:

- `node --check` passed for `mockups.js`, `screens.js`, `app.js`; all 33 screen render functions returned substantial HTML.
- Headless Chrome rendered all 33 single-view cards (`?view=<key>`) for visual QA; layout issues found and fixed: overlapping debug-settings values, marker swatch overflow, a duplicate character counter in the reply composer, dark scanner navigation contrast, phone overflow at narrow widths, and lightbox top clipping.
- Chrome DevTools Protocol check at a true 390 × 844 mobile viewport: `innerWidth = 390`, `scrollWidth = 390`, `body.scrollWidth = 390`; both device frames sit inside the card (312px wide within the 366px card). No horizontal overflow.
- Interaction checks via CDP: filter `compose` shows 5 cards; `all` restores 33; light/dark preview toggle updates `body.dark-preview`; zoom opens the lightbox with both devices and closes cleanly; no console errors or runtime exceptions.
- Post-feedback revision checks via CDP: 33 cards with IDs 22 and 31 omitted; filter counts are Reading 9 / Posting 5 / Settings & tools 14 / Info 1 / Appearance 2 / Debug & legacy 2; 4 deferred items render; all images load; 390px mobile has no horizontal overflow; no console errors.
- Desktop check at 1440 × 1080: all existing screenshots loaded (`img.complete && naturalWidth > 0`), mockups rendered, no horizontal overflow.
- Existing capture verification: simulator was shut down and closed after both capture passes (first full tour and supplemental pass for CDN timing / keyboard tip / populated image manager).

## Known limitations

- This is a design proposal and comparison artifact. **No app source files were modified**, and none of the mockups were implemented in the app.
- The mockups are HTML/CSS approximations of iOS components (including a drawn keyboard and SF-Symbol-like inline icons). A native build should use UIKit/SwiftUI controls and SF Symbols.
- Existing screenshots use live data that changes over time, including current thread content and images. The launch notice was the live notice at capture time. Local state for cookie, markers, drafts and favourites was seeded and is labelled on the cards.
- iPad layouts, landscape, Dynamic Type runtime scaling and VoiceOver traversal were not captured; recommendations for those are included but not verified in the app.
- The mockup dark preview switches the palette of the HTML mockups only; existing screenshots remain as captured.

## File map

```text
ui-uplift/
├── index.html          comparison page (open directly in a browser)
├── styles.css          page theme + 402×874 mockup primitives
├── mockups.js          33 HTML mockup renderers and shared components
├── screens.js          33 screen records: titles, tags, problems, uplifts, changes
├── app.js              filtering, theme preview, deep links, lightbox
├── existing/           33 simulator screenshots from Release 4.45
├── assets/             images cropped from the 4.45 captures for mockups
└── README.md           this document
```
