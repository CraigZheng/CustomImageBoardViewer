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
