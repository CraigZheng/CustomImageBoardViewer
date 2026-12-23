# Round 2 — review of the worker's fix pass

**Reviewed build:** `ade03ce3` (worker commits `5037e2dc` … `ade03ce3`), branch
`feature/ui-uplift-implementation`
**Capture:** 33 screens re-shot with the refreshed `/tmp/civ-tour` harness on iPhone 17 Pro simulator
(iOS 26.4.1, 402×874 @3×, light + dark) — see `screenshots/`. Mocks are unchanged from the baseline
render in `../mocks/`.
**Companion checks:** API liveness check passed 14/14; unit tests 68/72 (only the 4 known
pre-existing failures remain: `testNotification`, `testNotificationDownloader`, `testSettingsCentre`,
`czzMassiveThreadDownloaderTest/testMassiveDownloader`). `czzThreadTest/testThreadContent` is now
green via the saved API fixture.

## Fix verification

| Finding | Status | Evidence |
| --- | --- | --- |
| **F1** Nav appearance / tint | **Mostly fixed, one dark-mode regression** | Light: Home bar icons are ink, composer 发送 is accent, nav titles use the styled appearance (`01`–`35`). Fresh dark launch is also correct (ink/white icons). **But** in `home-dark.png` the top bar icons are accent orange because `PhotoBrowserViewController.viewWillDisappear` and `QRCodeScannerViewController.viewWillDisappear` set `navigationController?.navigationBar.tintColor = CIVPalette.accent()`, leaving the shared root nav tint on accent after those screens. |
| **F2** `CIVTextField` placeholder clipping | **Fixed** | Debug settings search shows 筛选配置项; composer name/email fields show 名字（选填）/ 电邮（选填）; drawer search shows 搜索板块. |
| **F3** Thread page counter clipped | **Fixed** | Thread toolbar shows `1 / 3` fully in `thread-detail`, `thread-replies`, `thread-load-more`, `thread-dark`. |
| **F4** Thread nav title | **Fixed** | Title is `综合版1` with `No.… · N 条回复` subtitle in all thread shots. |
| **F5** Quick-scroll overlap | **Fixed** | `home-quick-scroll.png` shows the 顶部/底部 capsule clear above the tab bar. |
| **F6** Cookie manager | **Fixed** | Captured populated state: `userhash 使用中`, value, domain, expiry, single primary 扫描/导入饼干; `settings-tools` shows `饼干管理器 1 个`. (Live API still deletes synthetic cookies via `Set-Cookie`; harness re-seeds just before cookie captures.) |
| **F7** Thread FAB overlap | **Fixed** | No floating image/download FABs over replies or the load-more footer; download action is docked in the toolbar logic. |
| **F8** Composer polish | **Partial — refix needed** | Titles/subtitles now match (`发布新串`, `回复 #…`, `举报` + `综合版1`), 发送 is accent, hint is readable. **Remaining:** (a) in `post-reply` and `post-report` with the keyboard up, the reply/report context card is scrolled out of view / clipped to a sliver at the top; (b) `post-report` has no `补充说明` label above the explanation field; (c) the selected report-type chip is solid accent with white text, mock `.m-chip.on` is accent-soft background + accent-ink text. |
| **F9** Debug settings | **Fixed** | Placeholder visible; URL values use palette accent ink links (not system blue). Full property dump accepted as debug-only. |

## Remaining items to send back (round 2 refix)

1. **Dark bar tint leak from PhotoBrowser / QR scanner** (F1 regression).
   - `CustomImageBoardViewer/PhotoBrowserViewController.swift` `viewWillDisappear` sets
     `navigationController?.navigationBar.tintColor = CIVPalette.accent()`.
   - `CustomImageBoardViewer/QRCodeScannerViewController.swift` `viewWillDisappear` does the same.
   - Hint: capture the previous navigation bar tint/appearance flags (or restore `CIVPalette.ink()` /
     call `applyAppearance` on the root nav, e.g. via the existing
     `UINavigationController(Util) applyAppearance` helper) so neutral bar items stay ink after
     leaving these dark-chrome screens. Verify Home in dark mode after visiting Photo browser + QR
     scanner.
2. **Composer context card pushed out by the keyboard reveal scroll** (F8a).
   - `CustomImageBoardViewer/czzPostViewController.m` `keyboardWillShow:` raises `contentBottomConstraint`
     to `-120` and then `scrollRectToVisible:` on `composerHintLabel` in the animation completion.
     With the text view at its minimum height, scrolling the hint into view pushes the context card
     up under the nav bar (reply: clipped to a sliver; report: invisible).
   - Hint: keep the context card visible like the mock — either reduce the writing surface height
     while the keyboard is shown so the hint fits without scrolling, or clamp the content offset so
     the context card's top stays visible (or only scroll when the active caret/hint actually needs
     it, and never past the context card). Verify `post-reply` + `post-report` with keyboard.
3. **Report composer labels and chip style** (F8b/c).
   - `czzPostViewController.m` builds `reportTypeLabel` ("举报类型") and the chip stack but never
     adds a "补充说明" label before the text view; add it in report mode only (hidden otherwise).
   - Selected report chip uses `setPrimaryAppearance(true)` (solid accent + accent-on text); the mock
     `.m-chip.on` is accent-soft background + accent-ink text (no border). Add a soft-selected chip
     appearance or reuse an existing soft/accent-ink style.
4. **Minor polish (optional, if quick):**
   - Cookie manager: mock also shows a `1 个` count beside 当前使用 and a 保鲜区/归档 row; both were
     absent in the captured populated state (`CookieManagerViewController`).
   - Favourites footer note and History time placement remain baseline minor deltas; not blocking.

## No regressions found elsewhere

Launch notice, Home, Forums drawer, Thread detail/replies/load-more, Mini thread, Photo browser,
Emoji picker, Draft selector, Favourites, History, Settings, Text size, Theme, Image manager, Marker
manager/colour picker, Cookie detail/QR share, QR scanner, Image downloads, More info, Custom forum
manager, and both dark captures otherwise render as expected.
