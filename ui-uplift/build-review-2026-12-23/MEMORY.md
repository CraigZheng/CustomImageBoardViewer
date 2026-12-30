# Working memory — UI uplift build review & fix loop

**Goal:** review the redesigned build against the `ui-uplift` mock, fix the findings through a worker
session, re-capture and verify each round, and record what happened here. Commit on every step.

## Step log

### Step 0 — baseline review (committed)

- Captured 33 screens from Debug build `d451a7cd` on iPhone 17 Pro simulator (iOS 26.4.1, 402×874
  @3× = 1206×2622 px), light + dark, driven by a temporary in-app tour harness in `/tmp/civ-tour`
  (not committed). Seeded markers (4), drafts (2), favourites/history (3 each), cached images (5);
  live forum/thread data from `nmbxd1.com`; cookie seed attempted.
- Rendered the 33 matching mockups from `ui-uplift/mockups.js` + `styles.css` + the `index.html`
  SVG sprite with headless Chrome at the same 402×874 @3× size.
- Wrote `REPORT.md` + `index.html` (visual side-by-side) + `screenshots/` + `mocks/`.
- Result: 24 screens align (13 clean, 11 minor copy/layout deltas), 7 have defects, 2 states not
  verified as mocked.
- Open findings for the worker:
  - **F1** `UINavigationController+Util.m:16` `NSClassFromString(@"CIVStyle")` fails → nav styling
    never applies (system-blue bar buttons everywhere). Fix lookup + neutral bar items ink, primary
    actions accent.
  - **F2** `CIVTextField` (`CIVDesignSystem.swift`) insets `super` text/placeholder rect by 10 pt
    top/bottom → placeholders clip to a sliver (debug search, composer fields, drawer search).
  - **F3** Thread toolbar `CIVPageButton` clipped at right edge (`1 / 7` unreadable).
  - **F4** Thread nav title falls back to `串详情` (thread manager created with `andForum:nil`).
  - **F5** Quick-scroll capsule overlaps bottom tab bar (`czzOnScreenCommandViewController`).
  - **F6** Cookie manager empty state has duplicate 扫描/导入饼干 primary + seeded cookie not
    visible (`0 个` in settings) — verify persistence/import path.
  - **F7** Thread image-queue FAB + one-tap download FAB overlap replies and load-more footer.
  - **F8** Composer polish: blue 发送 (F1), title copy vs mock (`新内容` / `回复:…`, missing nav
    subtitles), hint hidden under keyboard accessory bar, picked-image slot state not captured.
  - **F9** Debug settings: placeholder clip (F2), URL values system-blue, dumps all props.

## Re-capture playbook (for rounds after fixes)

- Harness sources live in `/tmp/civ-tour` (copy of repo with `CIVScreenshotTour.swift`,
  `CustomImageBoardViewer-Bridging-Header.h` additions, `czzAppDelegate.m` `CIV_TOUR` hook,
  `CIVScreenshotTour.swift` registered in `project.pbxproj`, and `popup_notification_link` blanked
  in `default_configuration.json`). Host watcher: `/tmp/civ-tour-host.sh` (writes `/tmp/civ-shots`).
- To re-capture after worker commits: export `git archive HEAD` to `/tmp/civ-tour-new`, copy the new
  sources over `/tmp/civ-tour` while keeping the harness files, rebuild `/tmp/CIVTourDerived`, run
  `/tmp/civ-tour-host.sh`, refresh `/tmp/civ-mocks` (headless Chrome, `/tmp/civ-mock-render.html`)
  and regenerate contact sheets (`/tmp/civ-pairs.html`, `/tmp/civ-sheets/s*.png`).
- Unit-test baseline: 67/72 pass. The 5 failures (`testNotification`, `testNotificationDownloader`,
  `testSettingsCentre`, `czzMassiveThreadDownloaderTest/testMassiveDownloader`,
  `czzThreadTest/testThreadContent`) are pre-existing on `ui-uplift-4.45` (live-network/stale
  fixture).

## Next step

Start a worker session to fix F1–F9 on `feature/ui-uplift-implementation`, then re-capture, review,
and iterate.

### Step 1 — worker session round 1 (committed as `5037e2dc` … `ade03ce3`)

- Worker thread `01a2a23e-b4cc-7fc3-8451-ef96477279c1` fixed F1–F9 in 9 commits:
  `5037e2dc` (CIVStyle resolution + ink bar tint), `3de017d2` (CIVTextField clipping),
  `59adee7b` (thread forum title + page pill), `c5d482e8` (quick-scroll above toolbar),
  `428d502f` (single cookie CTA + host-safe cookie storage), `5aad09a3` (download docked in thread
  toolbar, composer chrome, tests), `a40a76e4` (debug link colors), `26cd0c3d` (build-order/decl),
  `ade03ce3` (iOS 26 floating bar anchor + reveal composer hint).
- Re-captured all 33 screens with the refreshed `/tmp/civ-tour` harness. Harness tweak: live
  `nmbxd1.com` answers synthetic `userhash` cookies with `Set-Cookie: userhash=deleted; Max-Age=0`,
  so the tour re-seeds the cookie right before Settings (tools) and the cookie-manager capture.

### Step 2 — API fixtures & liveness check (committed as `ab3c1e17`)

- Requested by user: save live API responses for development and a liveness check, and memorise it.
- `api-fixtures/`: 14 responses captured 2026-12-23 10:58 UTC (nmbxd1 getForumList, showf 4 pages
  1–2, pinned thread 52752005 page 1 + quote ref, sample thread 69979737 pages 1–3 + quote ref,
  timeline, getCdnPath; legacy my-realm forums; two notice hosts), manifest with URL/status/bytes/
  sha256/critical/semantic, `liveness_check.py` (structure + semantic check, `--refresh`, `--only`,
  `--list`, system CA fallback), `README.md`.
- Liveness run: 14/14 pass.
- `CustomImageBoardViewer/Threads.json` and `ThreadContent.json` refreshed from fixtures;
  `czzThreadTest.testThreadContent` updated to the current thread-object + `Replies` shape. Tests:
  68/72 pass; only 4 pre-existing failures remain (`testNotification`, `testNotificationDownloader`,
  `testSettingsCentre`, `czzMassiveThreadDownloaderTest/testMassiveDownloader`).
- Memorised in repo `AGENTS.md` (API fixture/liveness workflow + review-loop pointer) and
  `api-fixtures/README.md`.

### Step 3 — round 2 review (committed with `round-2/`)

- Re-captured 33 screens at `ade03ce3` → `round-2/screenshots/`; review in `round-2/REVIEW.md`.
- Verified fixed: F2, F3, F4, F5, F6 (populated cookie row + settings count 1 个), F7, F9; F1 fixed in
  light and fresh-dark launch.
- Remaining refix items sent back to the worker (with file-level hints):
  1. **Dark bar tint leak:** `PhotoBrowserViewController.viewWillDisappear` and
     `QRCodeScannerViewController.viewWillDisappear` set shared nav `tintColor = accent`; after
     those screens neutral bar items turn orange in dark (`home-dark`). Restore previous tint /
     `CIVPalette.ink()` / re-apply `applyAppearance` instead.
  2. **Composer context card hidden with keyboard:** `czzPostViewController.m` `keyboardWillShow:`
     raises bottom constraint to -120 then `scrollRectToVisible:` on the hint; this scrolls the
     reply/report context card under the nav bar (`post-reply` clipped to sliver, `post-report`
     gone). Keep context card visible / avoid scrolling past it (or reduce writer min-height).
  3. **Report composer chrome:** add `补充说明` label above the report explanation field; selected
     report-type chip should use accent-soft bg + accent-ink text (mock `.m-chip.on`), not solid
     accent.
  4. Optional: cookie manager count `1 个` + 保鲜区 archive row.

### Re-capture notes for next round

- `/tmp/civ-tour` was kept in sync with HEAD by the worker; always verify with
  `diff -rq CustomImageBoardViewer /tmp/civ-tour/CustomImageBoardViewer` (expected diffs:
  `CIVScreenshotTour.swift`, bridging header, `czzAppDelegate.m` hook, `default_configuration.json`
  popup URLs blanked; sync any other stray differences from repo before building).
- Round-2 harness keeps the fresh-cookie re-seed helper `reseedCurrentCookie()` before settings +
  cookie-manager captures.

### Step 4 — worker round-2 refix (committed `20e78dad`, `517b7450`, `35b296c5`)

- Worker session fixed all 4 refix items in 3 commits:
  - `20e78dad` Restore navigation tint after photo browser and QR scanner (save tint in viewDidLoad,
    restore in viewWillDisappear with ink fallback).
  - `517b7450` Keep composer context visible and align report chips and labels (writing surface
    compacts on keyboard, empty image slots collapse in reply/report, hint auto-scroll removed;
    report-only 补充说明 label; soft-accent selected chip via CIVButton style).
  - `35b296c5` Show cookie counts and the archive row in the cookie manager.
- Re-captured 33 screens at `35b296c5` → `round-3/screenshots/`; visual grid `round-3/index.html`;
  review `round-3/REVIEW.md`.
- Verified: dark Home bar icons ink/white after Photo browser + QR scanner; reply/report context
  cards fully visible with keyboard; report has 补充说明 + accent-soft selected chip; cookie manager
  shows `1 个` + `保鲜区 · 已归档 1 个旧饼干`. No regressions found in the other screens.
- Remaining diffs are intentional/documented (thread toolbar docked 下载 action; new-thread composer
  captured in empty 添加图片 state; report keeps shared name/email fields + prefilled 举报类型 line;
  DEBUG-only settings items; simulator camera-unavailable scanner state; live content).

### Final verification (2026-12-23, HEAD `35b296c5` + this commit)

- `xcodebuild test` (iPhone 17 Pro simulator, iOS 26.4.1): **68/72 passed**; only the 4 known
  pre-existing failures remain (`testNotification`, `testNotificationDownloader`,
  `testSettingsCentre`, `czzMassiveThreadDownloaderTest/testMassiveDownloader`).
- `python3 api-fixtures/liveness_check.py`: **14/14 passed** (fixtures in `ab3c1e17`).
- Review loop closed; worker session `01a2a23e-b4cc-7fc3-8451-ef96477279c1` is idle and needs no
  further messages.

### Step 5 — 4.46.2 TestFlight build & upload (2026-12-24)

- Version bump commit `1489f698`: `MARKETING_VERSION = 4.46.2` and
  `CURRENT_PROJECT_VERSION = 4.46.2` (Debug + Release), `AC-emoticon/Info.plist` 4.46.2,
  Forums drawer footer now reads the bundle short version (`X岛 4.46.2 · 本机保存`), Settings
  fallbacks updated, custom-forum callout and debug-only callout made version-neutral.
- Archive: `/tmp/CIVRelease/CustomImageBoardViewer-4.46.2.xcarchive` (Release, generic iOS, arm64,
  automatic development-signed; **ARCHIVE SUCCEEDED**). The sticker extension target is not
  embedded in the app in this project config (unchanged).
- Export: automatic App Store export failed (`Cloud signing permission error`; Xcode picked the
  `iOS Team Store Provisioning Profile` whose distribution cert is not in this keychain). Switched
  to manual signing with the already-installed profile **`X岛匿名版 4.46 App Store`** (UUID
  `c6899837-4bea-4a41-bf27-2b342f83420a`, includes `Apple Distribution: Haozheng Zheng
  (9EBE9MWW9X)` SHA-1 `589EEE…`). `-exportArchive` → **EXPORT SUCCEEDED**:
  `/tmp/CIVRelease/export/CustomImageBoardViewer.ipa` (4,062,143 bytes; CFBundleShortVersionString
  4.46.2, CFBundleVersion 4.46.2, bundle id `com.craig.ac-channel-browser`).
- `xcrun altool --validate-app`: **VERIFY SUCCEEDED** (1 warning: app built with iOS 26.5 SDK;
  from April 2027 uploads require Xcode 27 / iOS 27 SDK — code 90725).
- `xcrun altool --upload-app`: **UPLOAD SUCCEEDED**, delivery UUID
  `8be44324-2a15-4fc9-95a0-bc71d5f25f08` (API key `9Y482YML4Y`, issuer
  `69a6de76-d5dd-47e3-e053-5b8c7c11a4d1`).
- `xcrun altool --build-status --delivery-id 8be44324-2a15-4fc9-95a0-bc71d5f25f08`:
  `VERSION: 4.46.2`, `IMPORT-STATUS: VALID`, `PROCESSINGSTATE: VALID`,
  `BUILD-AUDIENCE-TYPE: APP_STORE_ELIGIBLE`, min iOS 15.0, non-exempt encryption false.
- TestFlight build 4.46.2 (4.46.2) is processed and App Store Connect eligible; no git push.

### Step 6 — round 4 visual fidelity + Dynamic Type pass (2026-12-24)

- Round-4 source commit `9a6a88ee` ("Refine visual fidelity and Dynamic Type layout against the
  mock") changed 10 files:
  - `czzForumsViewController.m` / `czzNavigationController.m`: chevron drawer rows with selected
    check, automatic row height, hidden unused drawer toolbar (`toolbarHidden = YES`) and surface
    background — fixed the black band at the bottom of the drawer.
  - `czzFavouriteManagerViewController.m`: favourites 58 pt thumb / radius 12, history 52 pt /
    radius 11, history time top-right, favourites local-only footer note, footer hidden when empty.
  - `czzPostViewController.m`: report mode hides name/email fields, report-type chips scroll
    horizontally, nav subtitle shows reported thread number (`blacklistEntity.threadID`), context
    subtitle appends author UID when reporting the parent thread; draft chip `仅自己可见草稿`.
  - `czzMoreInfoViewController.m`: `版规与说明` section heading.
  - `AddMarkerViewController.swift`: flag-colour subtitle names (`橙旗 · 未设置昵称`, etc.).
  - `MarkerColourPickerViewController.swift`: tightened stack spacing so `屏蔽该用户` / actions /
    `移除标记` all fit inside the medium sheet (fixed clipped remove action).
  - `czzCookieManager.m`: active-host cookie store lookup before the global fallback.
  - `CIVDesignSystem.swift`: `CIVPageButton` refreshes font/width on Dynamic Type changes;
    segmented-control font capped at 20 pt; `czzImageManagerViewController.m` measures dynamic
    header/footer heights and multiline labels.
- Capture/build: temporary `/tmp/civ-tour` harness synced and built for Release simulator; 34
  states captured in light (warm `/tmp/civ-shots-r4-light4`), dark (`/tmp/civ-shots-r4-dark4`) and
  XXXL accessibility (`/tmp/civ-shots-r4-xxl4`). Evidence saved under `round-4/`:
  `screenshots/` (34 light PNGs), `dark/` and `accessibility/` contact sheets, `REVIEW.md`,
  `index.html`.
- Findings fixed during round 4 after inspecting first captures: forums drawer black band from the
  empty toolbar, clipped `移除标记` in the marker picker, XXL rows/segmented labels/report chips/
  image-manager header/footer overflow, report subtitle missing thread number.
- Verification: `xcodebuild test` on iPhone 17 Pro simulator (iOS 26.4.1) → **68/72 passed** (same
  4 pre-existing failures: `testNotification`, `testNotificationDownloader`, `testSettingsCentre`,
  `czzMassiveThreadDownloaderTest/testMassiveDownloader`); `python3 api-fixtures/liveness_check.py`
  → **14/14 passed, 0 warnings**; simulator shut down.
- Confidence: ~95% on static visual parity across the 34 captured states at default text size
  (light + dark). Remaining caveats: report composer keeps `举报类型：…` prefilled line + 值班室
  hint, history header reads `N 条记录 · 自动保存 100 条`, unreachable drawer footer link omitted,
  and device-only behavior (live camera / VoiceOver) not exercised. Extreme XXXL still scrolls for
  marker sheet and overlaps QR scanner overlay text.

### Step 7 — 4.46.3 TestFlight build & upload (2026-12-24)

- Version bump commit `1170dee5`: `MARKETING_VERSION = 4.46.3`, `CURRENT_PROJECT_VERSION = 4.46.3`
  (Debug + Release), `AC-emoticon/Info.plist` 4.46.3, Settings version fallbacks 4.46.3.
- Archive `/tmp/CIVRelease-463/CustomImageBoardViewer-4.46.3.xcarchive` (Release, generic iOS,
  automatic development signing, `-allowProvisioningUpdates` with API key) → **ARCHIVE SUCCEEDED**;
  archive Info.plist version/build 4.46.3.
- Export with manual signing / profile `X岛匿名版 4.46 App Store` (`c6899837-4bea-4a41-bf27-
  2b342f83420a`) → **EXPORT SUCCEEDED**: `/tmp/CIVRelease-463/export/CustomImageBoardViewer.ipa`
  (4,069,960 bytes; CFBundleShortVersionString 4.46.3, CFBundleVersion 4.46.3, bundle id
  `com.craig.ac-channel-browser`, signed `Apple Distribution: Haozheng Zheng (9EBE9MWW9X)`).
- `altool --validate-app` → **VERIFY SUCCEEDED** (1 warning: SDK 90725, iOS 26.5 SDK; from April
  2027 requires Xcode 27).
- `altool --upload-app` → **UPLOAD SUCCEEDED**, delivery UUID
  `87d28d3c-257d-4b94-83d8-dfd8bb9882fe` (transferred 4,069,960 bytes in 0.127 s; warning 90725).
- `altool --build-status --delivery-id 87d28d3c-257d-4b94-83d8-dfd8bb9882fe`:
  `VERSION: 4.46.3`, `IMPORT-STATUS: VALID`, `PROCESSINGSTATE: VALID`,
  `BUILD-AUDIENCE-TYPE: APP_STORE_ELIGIBLE`, `MINOSVERSION: 15.0`,
  `USES-NON-EXEMPT-ENCRYPTION: false`, IS-ON-APP-STORE-CONNECT: true. Only processing warning is
  SDK 90725.
- TestFlight build 4.46.3 (build 4.46.3) is processed and App Store Connect eligible. Branch includes
  `9a6a88ee`, `7e391f5b`, `1170dee5` ahead of origin (not pushed in this turn).

### Step 8 — post-upload fixes: PO badge alignment + Home page pill decision (2026-12-24)

- Pushed the four 4.46.3 commits to `origin/feature/ui-uplift-implementation` (`bc6fd380..24b6ee02`).
- User reported the **PO badge drifting horizontally** between thread cells (OP vs replies). Root
  cause: `czzThreadViewCellHeaderView` used a two-view `metaRow` stack (`idStack`, `dateLabel`) with
  no flexible spacer, so a self-sizing pass could stretch the id stack instead of the date label.
  Fixed in `d26099e2` by inserting a low-priority spacer view and pinning `idStack` / `dateLabel`
  hugging at required, plus a `VerifyFrames` regression test
  (`testPOHeaderAlignmentIsConsistentAcrossCells`) that passes for three PO cells.
- User decided the **Home top-right page pill is display-only** (rather than another entry point).
  Fixed in `a50e5186`: `CIVPageButton -setShowsChevron:` removes the chevron and sets the static-text
  accessibility trait; `czzHomeViewController.m` disables interaction on the pill. The bottom
  `跳页` tab is now the only jump action on Home; Thread detail keeps its interactive `1 / N` pill.
- Verified with a Release simulator tour (`/tmp/civ-shots-po`): PO badges sit next to the post ID in
  OP and replies (dates right-aligned); Home shows `第 1 页` without chevron. Evidence copied to
  `ui-uplift/home-navigation-redesign/verification/`.
- New design mock: `ui-uplift/home-navigation-redesign/index.html` (before/after, state matrix,
  visual + accessibility spec; opened in Safari for review).
- Feature review report: `ui-uplift/FEATURE-REVIEW-2026-12-24.md` — capability map from the existing
  code, Tier A/B/C opportunity matrix, recommended sequence and risks.

### Step 9 — 4.46 (build 4.46.4) TestFlight upload, fresh App Store screenshots, review submission

- Version decision: App Store was live at 4.45 (confirmed via App Store Connect `--list-apps`), so
  marketing version `4.46` and build `4.46.4` were used (4.6 would be a downgrade below 4.45).
  Bump commit `12a57e88` set Debug/Release `MARKETING_VERSION = 4.46`,
  `CURRENT_PROJECT_VERSION = 4.46.4`, `AC-emoticon/Info.plist` 4.46 / 4.46.4, Settings fallbacks.
- Archive/export: `/tmp/CIVRelease-464/CustomImageBoardViewer-4.46.4.xcarchive` →
  `/tmp/CIVRelease-464/export/CustomImageBoardViewer.ipa` (4,070,694 bytes; info 4.46 / 4.46.4;
  bundle `com.craig.ac-channel-browser`, manual profile `X岛匿名版 4.46 App Store`).
  `altool --validate-app` → VERIFY SUCCEEDED (only SDK 90725 warning).
- Upload: **UPLOAD SUCCEEDED**, delivery/build ID `3a776a0d-166d-4444-ab55-e485ba99f78e`;
  build status VERSION 4.46.4, IMPORT-STATUS VALID, PROCESSINGSTATE VALID, APP_STORE_ELIGIBLE.
- Fresh App Store screenshots (captured on simulator with the temporary tour harness):
  - iPhone 17 Pro: 1206×2622 (6 screens: home, thread-detail, post-new-picked, forums-menu,
    favourites, settings-top) → new `APP_IPHONE_61` set.
  - iPhone 17 Pro Max: 1320×2868 (same 6) → new `APP_IPHONE_67` set.
  - iPad Pro 13-inch (M5): 2064×2752 (same 6) → `APP_IPAD_PRO_3GEN_129` (old 3 screenshots deleted
    first).
  - Removed inherited legacy sets on 4.46: APP_IPHONE_55, APP_IPHONE_65, APP_IPAD_PRO_129, all 4
    IMESSAGE_APP sets, APP_WATCH_SERIES_3. Final sets: APP_IPHONE_67, APP_IPAD_PRO_3GEN_129,
    APP_IPHONE_61; all 18 images COMPLETE in App Store Connect.
  - Simulator hygiene: after each capture pass ran `xcrun simctl shutdown all`; verified no booted
    devices before finishing (standing rule to avoid mediaanalysisd CPU spin).
- App Store version 4.46 created (`ffadb3f3-9cdf-4d3c-9fd7-fe3458224444`), localization
  `e6811b23-03d7-404d-8b71-79a43cc34cff` (zh-Hans; inherited description/keywords/support URL/review
  detail; new release notes written), build 4.46.4 attached.
- Review submission `87dbbbaa-2cd5-41d1-a017-bfa488705863` created, version 4.46 item added, and
  submitted: state **WAITING_FOR_REVIEW**, submittedDate 2026-12-24T04:29:30.334Z; appStoreVersion
  state WAITING_FOR_REVIEW.

### Step 10 — restore image download manager in thread detail; TestFlight 4.46 (4.46.5)

- User asked to bring the image download manager icon back to Thread detail without covering content.
  Implementation (commit `ee0676a6`):
  - `czzThreadViewController.m`: added an icon-only `photo.stack` toolbar item (accessibility
    “图片下载管理器”) between 分享 and 下载. The system bar item is sanitized to a compact 36 pt
    custom-view button (`civ_sanitizeBarButtonLayout`) and tinted `secondaryInk` so it matches the
    other toolbar items; it has no floating FAB and never overlaps replies.
  - `imageManagerAction:` resets the unviewed count and presents
    `czzShortImageManagerCollectionViewController` as the sheet (same “图片下载” sheet the old FAB
    opened; includes 全部暂停 / 打开图片管理器).
  - Toolbar order: 回复 / 收藏 / 分享 / [image queue icon] / [下载 when 3+ pages left] / page pill.
  - Tests: `VerifyThreadNavigationBar` updated to 9 items (five actions + four spacers),
    `VerifyBarButtons` updated for the display-only Home page pill, and a new
    `VerifyFrames.testThreadToolbarIncludesImageDownloadManager` assertion; targeted tests
    (VerifyBarButtons, VerifyDownloadButton, VerifyFrames, VerifyThreadNavigationBar) → **8/8 pass**.
- Visual verification on simulator tour (`/tmp/civ-shots-threadimg3`): icon renders grey beside
  分享; page pill (`1 / 40`) keeps right margin and is not clipped; no floating overlay. After every
  simulator run executed `xcrun simctl shutdown all` and verified no booted devices.
- Version: user requested 4.6 (4.6.5) but confirmed using **4.46 (4.46.5)** directly. Bump commit
  `eded55d3` (project + `AC-emoticon/Info.plist` + Settings fallback).
- Archive/export `/tmp/CIVRelease-465/...` → IPA 4.46 / 4.46.5 (4,071,143 bytes); validate succeeded
  (SDK 90725 warning only); `altool --upload-app` → **UPLOAD SUCCEEDED**, delivery
  `a2b2edec-5ad2-4c7c-badd-32c5ae7f925d`; build status `VERSION: 4.46.5`, IMPORT-STATUS VALID,
  PROCESSINGSTATE VALID, APP_STORE_ELIGIBLE.
- **TestFlight only:** did not create or submit a review submission for 4.46.5. The existing App Store
  version 4.46 submission remains WAITING_FOR_REVIEW with build 4.46.4.

### Step 11 — review Thread detail FAB fix, visual pass, 4.47 (4.47.3) TestFlight + App Store submission

- Uncommitted changes reviewed: `czzThreadViewController.m` had the trailing/bottom constraints
  reversed (`safeArea == postContainer - inset`, pushing both 60pt containers offscreen) with a
  20pt trailing inset; reordered to `container == safeArea - 8` (Home parity, FAB maxX 12pt inside
  the safe area). `VerifyFrames` asserts the container maxX and the unclipped 52pt FAB; added a
  non-vacuous `foundFAB` assertion. Commit `e30f99bf`.
- Verification: `VerifyFrames` targeted → 4/4 pass; full `xcodebuild test` (iPhone 17 Pro
  simulator, iOS 26.4.1) → same 4 pre-existing failures (`testNotification`,
  `testNotificationDownloader`, `testSettingsCentre`,
  `czzMassiveThreadDownloaderTest/testMassiveDownloader`).
- Visual pass: synced `/tmp/civ-tour` with HEAD, rebuilt the Debug simulator app and ran the
  34-screen tour to `/tmp/civ-shots-r5`; downscaled (max 1200px) before viewing. Thread detail
  (light/dark/replies/load-more) FAB is fully visible and unclipped; Home/quick-scroll/drawer/
  composers/settings/library/cookie/image manager all match the mock. No remaining visual defects
  found. Ran `xcrun simctl shutdown all` after every simulator run and confirmed none booted.
- Version bump commit `4074dd05`: `CURRENT_PROJECT_VERSION = 4.47.3` (Debug + Release),
  `AC-emoticon/Info.plist` 4.47.3, Settings fallback 4.47.3; `MARKETING_VERSION` stays 4.47.
- Archive/export: `/tmp/CIVRelease-473/CustomImageBoardViewer-4.47.3.xcarchive` →
  `/tmp/CIVRelease-473/export/CustomImageBoardViewer.ipa` (4,071,164 bytes; 4.47 / 4.47.3; manual
  profile `X岛匿名版 4.46 App Store`). `altool --validate-app` → VERIFY SUCCEEDED (SDK 90725 only).
- Upload: **UPLOAD SUCCEEDED**, delivery/build `ff78f441-29d9-46f6-9860-fd2b8692725d`; build status
  VERSION 4.47.3, IMPORT-STATUS VALID, PROCESSINGSTATE VALID, APP_STORE_ELIGIBLE.
- App Store version 4.47 created (`97629c64-3b47-4438-80aa-e4f0d4611ab3`; 4.46 was READY_FOR_SALE at
  start). App Store Connect auto-carried the zh-Hans metadata and the 4.46 screenshots to
  localization `b4a00903-2c63-457e-9d83-0f4b61893b84` (APP_IPHONE_61, APP_IPHONE_67,
  APP_IPAD_PRO_3GEN_129; 6 COMPLETE screenshots each, checksums matched the 4.46 uploads). PATCHed
  zh-Hans `whatsNew` to `修复了一些小问题，提升使用体验。`; attached build 4.47.3.
- Review submission `beaa09d1-688d-4e11-b7af-7dadcdde766b` created, version 4.47 item added, and
  submitted: state **WAITING_FOR_REVIEW**, submittedDate 2026-12-24T14:37:02.565Z; appStoreVersion
  state WAITING_FOR_REVIEW.

### Step 12 — 4.48 (build 4.48.0) TestFlight upload and App Store review submission (2026-12-30)

- Built from `8722c976` (`TestFlight-4.48.0`); archive/export in `~/Developer/CIV-releases/4.48.0/`.
- Uploaded 2026-12-30 20:47 AEDT, build ID `11ccc151-4d0a-403d-823d-b2aedc5c348d`; finished
  processing at 20:49 AEDT, VALID, APP_STORE_ELIGIBLE. Only validation warning: SDK 90725.
- App Store version 4.48 created (`562db5e0-6d82-4cc8-aab0-9a3169ebb934`; 4.47 was READY_FOR_SALE at
  start), release type AFTER_APPROVAL as in 4.47. Build 4.48.0 attached.
- App Store Connect auto-carried the zh-Hans metadata, review details and all 18 screenshots to
  localization `4b2cc65d-fbcd-4f21-93c3-d20133aa58ed` (APP_IPHONE_61, APP_IPHONE_67,
  APP_IPAD_PRO_3GEN_129; 6 COMPLETE screenshots each, checksums matched 4.47). Only the zh-Hans
  `whatsNew` notes changed; 4.47 had no English localization.
- Export compliance (no non-exempt encryption), content rights (DOES_NOT_USE_THIRD_PARTY_CONTENT)
  and age rating (9+) verified unchanged from 4.47.
- Scripts and submitted notes: `~/Developer/CIV-releases/4.48.0/asc_*.rb` and `asc-whatsnew-zh-Hans.txt`.
- Review submission `b12b5e79-4205-4282-89c6-04acd8fb5c53` created, version 4.48 item added, and
  submitted: state **WAITING_FOR_REVIEW**, submittedDate 2026-12-30T10:35:49.469Z
  (21:35:49 AEDT); appStoreVersion state WAITING_FOR_REVIEW.

### Step 13 — 4.48 (build 4.48.1) upload and App Store review resubmission (2026-12-30)

- Built from `888035ed`, including the composer dice chip beside SAGE (`442e8a37`); archive/export
  in `~/Developer/CIV-releases/4.48.1/`.
- Uploaded 2026-12-30 22:35 AEDT, delivery/build ID `7e6039da-9873-4bc6-b46f-1c3c84a3d47d`;
  processing VALID, APP_STORE_ELIGIBLE. Only validation warning: SDK 90725.
- Previous review submission `b12b5e79-4205-4282-89c6-04acd8fb5c53` was confirmed COMPLETE before
  attaching build 4.48.1 to existing App Store version 4.48 `562db5e0-6d82-4cc8-aab0-9a3169ebb934`.
- Same 18 screenshots, other metadata, release type AFTER_APPROVAL and compliance settings.
  Added one zh-Hans release-note line: 发帖和回复时可直接点按 SAGE 旁的「骰子」按钮，插入 [0,9]。
- Review submission `74d2374f-5792-4fb1-9c1c-4b73f345fb87` state **WAITING_FOR_REVIEW**,
  submittedDate 2026-12-30T11:38:04.551Z (22:38:04 AEDT).
