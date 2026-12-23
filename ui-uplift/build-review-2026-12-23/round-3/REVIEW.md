# Round 3 — final verification of the refix

**Reviewed build:** `35b296c5` (refix commits `20e78dad`, `517b7450`, `35b296c5` on
`feature/ui-uplift-implementation`)
**Capture:** 33 screens re-shot with the refreshed `/tmp/civ-tour` harness on iPhone 17 Pro simulator
(iOS 26.4.1, 402×874 @3×, light + dark) → `screenshots/`. Visual grid in `index.html`.
**Mocks:** unchanged from the baseline `../mocks/`.

## Verdict: all round-2 refix items verified fixed — review loop closed

| Refix item | Status | Evidence |
| --- | --- | --- |
| **1. Dark bar tint leak** after Photo browser / QR scanner | **Fixed** | `PhotoBrowserViewController.swift` and `QRCodeScannerViewController.swift` capture the incoming bar tint in `viewDidLoad` and restore it (fallback `CIVPalette.ink()`) in `viewWillDisappear`. `home-dark.png` now shows ink/white top-bar icons and an accent page pill after visiting photo browser and QR scanner. |
| **2. Composer context card hidden with keyboard** | **Fixed** | `post-reply.png` shows the full `回复 No.… · UID` context card under the nav bar with fields, prefilled `>>No.…`, hint, accessory bar and keyboard visible. `post-report.png` shows the full `举报 No.…` context card. The writing surface compacts and empty image slots collapse in reply/report modes; the auto-scroll to the hint was removed. |
| **3. Report composer labels + chip style** | **Fixed** | `补充说明` label is present above the explanation text view; the selected `违规内容` chip now uses accent-soft background + accent-ink text (mock `.m-chip.on`), while unselected chips stay surface + hairline border. |
| **4. Cookie manager polish** | **Fixed** | `cookie-manager.png` shows `1 个` beside 当前使用, the `使用中` cookie row with value/domain/expiry, the `保鲜区 · 已归档 1 个旧饼干` archive row and the single `扫描 / 导入饼干` primary. `settings-tools.png` shows `饼干管理器 1 个`. |

No regressions were found in the other captured screens (Home, quick-scroll, forums drawer, thread
detail/replies/load-more/dark, mini thread, emoji picker, drafts, new-thread composer, photo browser,
favourites/history, settings, text size, theme, image manager, marker manager/colour picker, cookie
detail/QR share, QR scanner, image downloads, More info, custom forum manager, launch notice).

## Remaining intentional deltas (accepted)

- **Thread toolbar** now shows a labeled `下载` item between 分享 and the page counter on long threads
  (mock shows four items); floating FABs no longer overlap replies or the load-more footer.
- **New-thread composer** is captured in the empty `添加图片` state (mock illustrates the picked-image
  preview). The product rule is one image: once picked, the tile is replaced by the preview + remove +
  `仅支持 1 张` cue; both states exist.
- **Report composer** keeps the shared optional 名字/电邮 fields and pre-fills a `举报类型：…` line in
  the explanation; mock 14 shows a shorter form.
- **Home top bar** uses the nav-bar page pill instead of the mock's static search icon; iOS 26 glass
  bar pills are native.
- **Forums drawer** uses per-forum glyphs rather than chevrons; footer omits the unreachable
  `管理自定义板块` link.
- **Debug build**: DEBUG nav item on Settings and full config-property dump in Debug settings;
  URL values use palette accent links.
- **Simulator QR scanner** shows the camera-unavailable state; live camera is used on device.
- **Live content** (threads, replies, rules, notice payload, seeded demo state) differs from the
  static mock samples.

## Final verification

- **Unit tests:** `xcodebuild test` at `35b296c5` → **68/72 passed**. Only the 4 pre-existing
  failures remain: `testNotification`, `testNotificationDownloader`, `testSettingsCentre`,
  `czzMassiveThreadDownloaderTest/testMassiveDownloader`. `czzThreadTest/testThreadContent` passes
  via the fixture-backed test.
- **API liveness check:** `python3 api-fixtures/liveness_check.py` → **14/14 passed** (baseline
  captured 2026-12-23T10:58:00Z; fixtures committed in `ab3c1e17`).
- **Screens:** 33/33 captured in light (31) + dark (2) at `35b296c5`; simulator shut down after the
  capture.

The worker/fix loop is closed: baseline review (`8a96b17e`) → worker round 1 (`5037e2dc`…`ade03ce3`)
→ round-2 review + refix (`20e78dad`, `517b7450`, `35b296c5`) → round-3 verification (this folder).
