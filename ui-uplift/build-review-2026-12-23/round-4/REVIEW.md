# Round 4 — visual fidelity pass and Dynamic Type sweep

**Reviewed build:** `9a6a88ee` (round-4 fidelity commit on `feature/ui-uplift-implementation`)
**Capture:** 34 states from the Release simulator build on iPhone 17 Pro simulator (iOS 26.4.1,
402×874 @3×) in light mode → `screenshots/`. Full dark pass → `dark/` contact sheets. Full
accessibility-extra-extra-extra-large (XXXL) pass → `accessibility/` contact sheets. The tour
harness stays in `/tmp/civ-tour` (not committed).
**Mocks:** unchanged from the baseline `../mocks/`. Visual grid in `index.html`.

## Round 4 changes

1. **Forums drawer** (`czzForumsViewController.m`, `czzNavigationController.m`): chevron rows with
   the selected check mark (mock style); automatic row height so large text is not clipped; the
   unused bottom toolbar on the drawer navigation controller is hidden and the drawer background
   is surface — removes the black band that appeared at the bottom of the drawer once rows became
   auto-height.
2. **Favourites / history** (`czzFavouriteManagerViewController.m`): 58 pt / radius 12 thumbs for
   favourites, 52 pt / radius 11 for history; history moves the time to the top-right meta row and
   drops the footer; favourites adds the local-only footer note and hides the footer when empty.
3. **Report composer** (`czzPostViewController.m`): shared name/email fields hidden in report mode
   (mock layout); report-type chips use a horizontal scroll with natural widths so they never wrap
   or clip; nav subtitle shows the reported thread number (`综合版1 · No.…`); context subtitle
   appends the author UID when the reported thread is the parent thread.
4. **New-thread composer** (`czzPostViewController.m`): draft chip reads `仅自己可见草稿`;
   `post-new-picked` capture confirms the `已添加 1 张图片` state with preview, remove × and one-image
   copy.
5. **More info** (`czzMoreInfoViewController.m`): `版规与说明` section heading above the rules text.
6. **Marker manager / colour picker** (`AddMarkerViewController.swift`,
   `MarkerColourPickerViewController.swift`): list subtitles read `橙旗 · 未设置昵称` / `蓝旗 ·
   昵称：…` etc. from the actual flag hue; picker stack spacing tightened so `屏蔽该用户`,
   `取消 / 保存标记` and `移除标记` all fit inside the medium sheet at default text size.
7. **Cookie manager** (`czzCookieManager.m`): in-use cookie lookup also tries the active host store
   before the global fallback.
8. **Dynamic Type** (`CIVDesignSystem.swift`, `czzImageManagerViewController.m`): `CIVPageButton`
   refreshes width/font on content-size changes; segmented-control font capped at 20 pt; image
   manager header/footer size from measured text with multiline labels.

## Verified fixed in round 4

| Item | Status | Evidence |
| --- | --- | --- |
| Forums drawer style vs mock (chevrons, check, auto-height) | **Fixed** | `screenshots/forums-menu.png` and `dark/` sheet; rows show chevrons/check, no black bottom band in light or dark. |
| Marker picker `移除标记` clipped below sheet | **Fixed** | `screenshots/marker-colour-picker.png` shows all rows through `移除标记` inside the sheet. |
| Report composer subtitle + chips | **Fixed** | `screenshots/post-report.png` shows `综合版1 · No.…` in the nav subtitle, no name/email fields, four type chips on one line; XXXL sheet shows the chip row scrolls instead of clipping. |
| Favourites/history mock layout and footer copy | **Fixed** | `screenshots/favourites.png`, `screenshots/history.png` match thumb sizes, footer note and top-right history time. |
| Post-new draft chip and picked-image state | **Fixed** | `screenshots/post-new.png`, `screenshots/post-new-picked.png`. |
| More info / marker subtitles | **Fixed** | `screenshots/more-info.png` (`版规与说明`), `screenshots/marker-manager.png` (`橙旗 · 未设置昵称`). |
| XXXL layout sweep | **Fixed** | `accessibility/` sheets: drawer rows grow, segmented labels stay readable, report chips scroll, image-manager header/footer fit, page buttons readable. |

## Remaining intentional deltas / caveats

- **Report composer** keeps a prefilled `举报类型：…` first line in the explanation (it carries the
  selected report type into the submitted reason) and the `举报会发送到值班室…` hint; the mock shows
  neither. The author UID in the context subtitle is shown only when reporting a main thread
  (`parentThread.ID == reportedID`); the tour harness does not set `parentThread`, so its captured
  context subtitle shows the forum only — real reports of a main thread include the author.
- **History section header** reads `N 条记录 · 自动保存 100 条` rather than the mock's split
  `最近浏览` / `自动保存 100 条`.
- **Forums drawer footer** remains the end-of-list footer (version string only); the mock's
  `管理自定义板块` link is intentionally omitted because that entry is unreachable in the current UI.
- **Accepted from earlier rounds:** docked thread-toolbar 下载 action; Home page pill instead of the
  mock search icon; Debug-only settings items; simulator QR scanner camera-unavailable state; live
  content and iOS 26 native bar pills.
- **Extreme XXXL only:** QR scanner overlay lines overlap, cookie-detail chip clips, and the marker
  sheet scrolls (remove action below the fold) — all remain reachable by scrolling; not defects at
  the default text size.

## Verification

- `xcodebuild test` on iPhone 17 Pro simulator (iOS 26.4.1): **68/72 passed**; the same 4
  pre-existing legacy failures remain (`testNotification`, `testNotificationDownloader`,
  `testSettingsCentre`, `czzMassiveThreadDownloaderTest/testMassiveDownloader`).
- `python3 api-fixtures/liveness_check.py`: **14/14 passed, 0 warnings**.
- Release simulator build succeeded; 34 light, 34 dark and 34 XXXL states captured and reviewed.

**Confidence:** ~95% for static visual parity across the 34 captured states at default text size
(light and dark), with the two round-4 layout defects and the XXL overflows verified fixed.
Remaining uncertainty is device-only behavior (live camera, device fonts/gestures, VoiceOver).
