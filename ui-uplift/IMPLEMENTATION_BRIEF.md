# UI uplift implementation brief

This is the hand-off for the worker session implementing the 4.45 UI uplift in the iOS app.

## Source of truth

Read these before editing:

- `ui-uplift/README.md` — design direction, tokens, coverage, rejected/deferred items, QA notes.
- `ui-uplift/index.html` — side-by-side comparison, rationale per screen.
- `ui-uplift/mockups.js` — exact mockup markup for all 33 proposed screens/states.
- `ui-uplift/screens.js` — per-screen problem, uplift summary, change bullets, tags, existing capture path.
- `ui-uplift/styles.css` — light/dark tokens, type scale, radii, spacing, component primitives.
- `ui-uplift/existing/` — 33 Release 4.45 simulator captures for before/after reference.

## Skills to load first

Read the SKILL.md and the named references before writing UI code:

- `~/.agents/skills/impeccable/SKILL.md` plus `reference/ios.md`, `reference/operate.md`, `reference/audit.native.md`, `reference/adapt.native.md`, `reference/craft-floor.md`
- `~/.agents/skills/ui-craft/SKILL.md`
- `~/.agents/skills/antislop-ui/SKILL.md`
- `~/.agents/skills/antislop-layoutmobile/SKILL.md`
- `~/.agents/skills/frontend-design-direction/SKILL.md`
- `~/.agents/skills/accessibility/SKILL.md`
- `~/.agents/skills/make-interfaces-feel-better/SKILL.md`
- Optional style references: `ui-craft-minimal/SKILL.md`, `ui-craft-editorial/SKILL.md`

Apply the iOS reference strictly: safe areas, native controls, SF Symbols, semantic colors, 44pt minimum targets, Dynamic Type, dark mode, Reduce Motion, clear accessibility labels/traits.

## Product decisions already made

These override the 4.45 legacy UI and must be reflected in the implementation:

1. **New-thread / reply composer supports one picked image at a time.** The "add image" tile appears only when no image is picked. Once picked, replace the tile with a preview + remove control + copy saying the toolbar image button can replace it. Do not imply multi-image upload.
2. **Remove 意见反馈.** Delete the `意见反馈` row from Settings → tools and remove the Feedback screen UI/entry point; the backend is retired. Keep classes/tests only if still needed by compile; otherwise remove dead code safely.
3. **Remove 备胎岛.** Cookie detail shows only `主岛` (static context, no dead host choice); remove `备胎岛` from any picker/strings and host-selection logic where safe.
4. **Remove Notification centre.** Remove the Notification centre screen/entry point from the UI and info-badge path; the backend does not support notifications. The dormant banner controller can be removed or left unreachable if risk is high; document whichever choice. Do not remove unrelated network/cookie/launch-popup features.
5. IDs 22 (Feedback), 31 (Notification centre), the Settings 意见反馈 row and the 备胎岛 option are intentionally rejected/deferred; see `ui-uplift/README.md` → Rejected / deferred items. Do not reintroduce them.

## Design direction to implement

Warm paper + signal orange, reading-first native iOS:

- **Palette:** light canvas `#F4F2EE`, surface `#FFFFFF`, surface-2 `#FAF8F5`, ink `#17181A`, secondary `#5E636A`, tertiary `#666B73`, accent `#C93D18`, accent-soft `#FCE8E1`, accent-ink `#B23717`, success `#187A4C`, danger `#B93024`. Dark: canvas `#0F1012`, surface `#191A1D`, surface-2 `#202226`, ink `#F3F2EF`, secondary `#A8ADB5`, tertiary `#8F949C`, accent `#FF6B44`, accent-soft `#3A211A`, accent-ink `#FF9B7E`; dark accent-on ink is `#17181A`. Light accent-on is white.
- **Accent discipline:** no full-bleed orange bars. Accent only for primary action, PO badges, active/selected states, unread/signal dots, links, destructive distinction. Use semantic system colors where appropriate but keep the measured contrast pairs.
- **Typography:** SF Pro / PingFang SC; map to Dynamic Type text styles where possible (17pt body baseline, 15px-ish secondary, 12–13 meta with tabular numerals); 30/34 large title style for top-level Home; 17–19 sheet/nav titles. Avoid fixed 10px metadata.
- **Shape/spacing:** 8 fields, 10–12 images, 16 cards, 20–24 sheets, pill only for badges/chips; spacing 4/8/12/16/24/32; hairline borders for separation; shadows only on floating bars/sheets.
- **Icons:** use SF Symbols (or the app's existing icon assets only where no matching symbol exists); never mix emoji into controls.
- **Motion:** standard iOS push/sheet transitions; 150–220ms ease-out state changes; honor Reduce Motion.
- **Dark mode:** layered graphite surfaces, brighter accent, verified contrast; no quick color inversion.

## Screen implementation hints

Implement across all 33 design states, adapting per screen (read `mockups.js` + `screens.js` for exact copy/layout):

- **01 Launch notice:** turn the grey WKWebView block into a readable notice card/sheet with brand mark, readable typography, callout, labeled opt-out switch and primary 我知道了 button.
- **02 Home / thread list:** clean large-title forum header, host subtitle, page pill, white thread feed with OP tint, tabular IDs/times/reply counts, Admin/PO badges, rounded images, labeled bottom action bar (收藏/跳页/发帖 primary/设置), clear image-queue FAB with badge.
- **03 Quick-scroll overlay:** centered floating capsule with labeled 顶部 / 底部 44pt targets above action bar.
- **04 Forums drawer:** branded header, search field, 全部板块/收藏 segment, section labels, 46pt rows, accent-soft active forum with check, footer management link.
- **05 Thread detail:** reading-first feed, OP surface tint, PO pill, large rounded images, reply actions, labeled bottom toolbar (回复 primary, 收藏, 分享, page counter).
- **06 Thread replies:** tappable/inline accent-soft `>>No.` quote tokens, hairline-separated replies, consistent meta row, persistent toolbar.
- **07 Load-more footer:** full-width 46pt secondary button with chevron, loaded/total count, toolbar stays visible.
- **08 Mini thread:** bottom sheet with grabber, ID/forum/reply count, image + excerpt, 打开完整串 primary + share.
- **09 Photo browser:** black immersive stage, translucent controls, caption card with forum/poster/text.
- **10 Reply composer:** contextual reply chip, compact name/email fields, generous writing surface, labeled accessory bar + character count, keyboard handling.
- **11 Emoji picker:** bottom sheet, readable tabs (颜文字/表情/表情包), 4-column 54pt cells; remove legacy raw labels where possible.
- **12 Draft selector:** bottom sheet with draft cards/timestamps/selected state, clear-all destructive action; no tiny popover.
- **13 New thread composer:** forum chip, draft chip, compact fields, writing surface, single-image slot (no add tile once picked), accessory bar; respect product decision #1.
- **14 Report composer:** target summary card, type chips, dedicated explanation field, prefilled URL/>>No. secondary.
- **15/16 Favourites & History:** clear 收藏/历史 + 浏览/发送/回复 filters, thumbnail rows, timestamps, swipe hint, clear current history action; pushed screens have no home action bar.
- **17/18 Settings:** native inset grouped lists with calm icons, accent switches, section grouping; About section; remove 意见反馈; show live counts.
- **19/20 Text size & Theme:** bottom sheets with radio rows/previews and one 完成 button instead of wheel + OK.
- **21 Image cache manager:** summary line (count/size/local), 3-column rounded grid with gutters and selection affordances, segmented nav control, helpful empty state.
- **23/24 Marker manager & colour picker:** grouped sections, colored flag tiles, explanation callout; bottom sheet with large preview, nickname, accessible color swatches, Save/Cancel/Remove.
- **25/26 Cookie manager/detail:** privacy callout, clear active cookie row with 使用中 badge and copy, primary 扫描/导入 action; detail with copy/reveal value, static 主岛-only context (no 备胎岛), save/reset, share/delete group.
- **27 Cookie QR share:** white QR card on soft surface, readable value, instructions, security warning, 保存到相册/系统分享.
- **28 QR scanner:** camera-first dark screen, framed viewfinder with accent corners/scan line, clear instructions, 从系统图片库中选择 secondary; handle permission states natively.
- **29 Image download manager:** bottom sheet over dimmed feed, empty state with icon/explanation/action, optional progress rows.
- **30 More info / rules:** forum hero banner + readable native rule content with tappable links; no dark grey WKWebView block.
- **32 Debug settings:** debug-only warning banner, filter field, monospace key/value rows.
- **33 Custom forum manager:** empty state, explanation, labeled primary add button; keep legacy/unreachable status.
- **34/35 Dark mode:** ensure all implemented surfaces cover the dark palette above.

## Architecture and repo constraints

- Workspace: `/Users/haozhengzheng/Developer/CustomImageBoardViewer`; app is UIKit, programmatic views, no storyboards; iOS 15 deployment target; Xcode 26; mixed Objective-C/Swift; bridging header exists.
- Work on a **new branch** cut from `ui-uplift-4.45` (name suggestion: `feature/ui-uplift-implementation`). Do not touch `master`. Commit each milestone; do not push unless asked.
- Keep existing app behavior and public APIs where tests rely on them. Update tests only where the design intentionally changes layout/behavior or removes a retired feature; do not weaken unrelated assertions.
- Existing tests in `CustomImageBoardViewerTests/` cover layout, frames, toolbar wiring, UI conversion, observer lifecycle, favourites/history, etc. Run the full unit test suite.
- Build/test command pattern (adjust simulator if needed):
  `xcodebuild test -project CustomImageBoardViewer.xcodeproj -scheme CustomImageBoardViewer -configuration Debug -sdk iphonesimulator -destination 'platform=iOS Simulator,id=27B82A7B-BF0C-4EE9-9980-35B18D3E6F06' -derivedDataPath /tmp/CIVUpliftDerived CODE_SIGNING_ALLOWED=NO`
- If you boot the simulator, shut it down and quit the Simulator app when finished. Do not leave background processes.
- Do not commit build artifacts, temporary screenshots, or `/tmp` files. Keep changes focused on the uplift implementation; leave unrelated bugs alone.
- Accessibility floor: 44pt target min, labels/traits/hints on icon buttons, dynamic type/large-content handling, contrast pairs above, Reduce Motion respected, no hover-only affordances.
- Test both light and dark appearances after implementing. Capture a few simulator screenshots for evidence if helpful, but final report should clearly list what was verified.
- If a screen cannot be fully implemented without backend support or risks breaking existing tests, implement the highest-fidelity safe version, document the deviation, and leave a clear follow-up note.

## Milestone suggestion

1. Design system tokens + shared components (colors, type, buttons, segments, rows, sheets, empty states, icons, dark mode support).
2. Core reading/navigation screens (launch notice, Home, drawer, thread, mini thread, photo browser, quick scroll, load-more, more info).
3. Composer, pickers and create flows (reply/new/report, single-image composer rule, emoji, drafts, text size, theme, image downloads).
4. Settings/library/security flows (settings, image manager, markers, cookies, QR share/scanner), removing retired rows/screens.
5. Accessibility/dark-mode pass, test updates, build + full unit tests, final verification.

## Report back

When done (or when blocked), report:

- branch and commit list;
- files changed and per-screen coverage;
- retired features removed (`意见反馈` row, Feedback screen, `备胎岛`, Notification centre);
- commands run and test/build results;
- screenshots/verification evidence if captured;
- deviations, known gaps or open questions.

The reviewer will inspect the diff, run checks and send back adjustment requests for the next iteration.
