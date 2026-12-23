# Feature review — what we can build on the existing codebase

Date: 2026-12-24 · Branch: `feature/ui-uplift-implementation` · App: X岛 4.46.3

Scope: repository-wide review of `CustomImageBoardViewer/`, `api-fixtures/`, project targets, local
storage, remote configuration and tests. This is a planning report, not a commitment to build.

## 1. What already exists (capability map)

| Area | Building blocks in the codebase | What is missing / notable |
| --- | --- | --- |
| Feed & paging | `czzHomeViewManager`, `czzThreadDownloader`, `ContentPage`, timeline via `LatestResponseDownloader`, page jump, `loadPreviousPage` / `loadMoreThreads` | No unread or "new since last visit" state; timeline and forums are both fetched on demand |
| Thread reading | `czzThreadViewManager` (jump, PO-only filter, full-thread `czzMassiveThreadDownloader`, per-thread recorded page in `NSUserDefaults`, max 200 entries), `czzThread`, quoted replies, `czzMiniThreadViewController`, `PhotoBrowserViewController` (pinch/double-tap zoom, captions, share) | Recorded state is page only, not reply/scroll position; no offline archive/export |
| Composing | `czzPostViewController`, `czzPost`, `czzPostSender`, `czzPostSenderManager`, report mode, emoji picker, image compression, watermark flag, one-image rule | `DraftManager.swift` stores only 10 plain strings + dates (no forum/thread/title/image); photo picker uses deprecated `UIImagePickerController` + `ALAssetsLibrary` (`czzPostViewController.m:1049`); one image per post |
| Library | `czzFavouriteManager`, `czzHistoryManager` (browser / posted / responded lists, cap 100 each), `DraftManager`, `czzMarkerManager` with colour, nickname, block and temporary highlight | All local-only, no sync/export/import, no local search across them |
| Markers & filtering | `czzMarkerManager` (highlight/block by UID, colours, nicknames), UID highlight/block actions in the thread menu, `ContentPage.showOnlyUserID` filter hook | No keyword/regex filters, no marker list import/export; `czzAddForumTableViewController` / custom forums are present in source but unreachable in the current drawer |
| Cookies & hosts | `czzCookieManager` (in-use + archived cookies, QR share, QR scanner, token cookie creation), `czzCookieManagerViewController`, `CookieDetailTableViewController`, `czzACTokenUtil`; remote config has AC (`nmbxd1.com`) and BT (`tnmb.org`) hosts | BT host is hidden in the UI (`czzCookieManagerViewController.m:353`); cookies are stored with `NSFileProtectionNone`; no profiles or expiry reminders |
| Images & cache | `czzImageDownloaderManager` (parallel thumb/full downloads, progress, background tasks in `czzImageDownloader.m:137`), `czzImageCacheManager` (thumb/full caches, sizes, clear), image manager screen, automatic image manager FAB option | No Wi-Fi-only / low-data policy, no reachability check anywhere; no per-thread bulk download/export; no cache size cap/eviction |
| Deep links & sharing | `CFBundleURLSchemes` `adnmb` and `tnmb`; `czzURLHandler.swift` handles `adnmb://t/ID`, `adnmb://f/ID`, `tnmb://t/ID`; `share_post_url` config; share actions in mini-thread and photo browser | `czzURLHandler.swift:27-29` has two identical `case ("tnmb", "t")` branches, so `tnmb://f/ID` is broken; no `https://` universal links or paste-link detection |
| Notifications | `czzNotificationManager`, `czzNotificationDownloader` (legacy XML endpoint), `czzNotificationBannerViewController`, `notification_refresh_interval` config, `czzLaunchPopUpNotification` (launch notice) | No `UNUserNotificationCenter`, no background refresh; the banner/downloader path is dormant and depends on a retired endpoint; launch notice is only a one-shot modal |
| Config & platform | `czzSettingsCentre` with bundled `default_configuration.json`, remote config refresh, AC/BT host config, feature switches; launch notice viewer; `czzWatchKitManager` + `CIVWatchApp` sources; unused `ThreadModel.xcdatamodeld` | Only 3 native targets exist (app, tests, `AC-emoticon`); the Watch app/WatchKit manager is not built as a target; Core Data model is unused |
| Quality assets | `api-fixtures/` (14 public endpoints, manifest + contract/liveness check), `CustomImageBoardViewerTests` (68/72 passing; 4 pre-existing legacy failures), layout/regression tests such as `VerifyFrames`, `VerifyBarButtons` | Test coverage is mostly layout/controller checks; no UI test target; screenshot tour harness lives in `/tmp/civ-tour` and is not committed |

## 2. Opportunity matrix

Effort: **S** ≤ 1 day, **M** 2–4 days, **L** > 1 week (rough, one developer). Risk is delivery risk,
not product value. All items below use existing data/APIs unless noted.

### Tier A — strongest value-to-effort ratio

| # | Opportunity | Existing building blocks | What to build | Effort | Risk |
| --- | --- | --- | --- | --- | --- |
| A1 | **Followed-thread updates / unread replies** | Favourites store `czzThread` (ID, `responseCount`, `UID`, snapshot); `czzThreadDownloader` can fetch thread page 1; `LatestResponseDownloader` fetches timeline; 收藏与历史 UI | Store `lastSeenResponseCount` + `lastCheckedAt` on favourites; refresh on launch/foreground or from timeline; badge in 收藏与历史 and an optional "只看新回复" filter; show new-reply count in the list | M | Medium — polling/rate limits and background budget; start foreground-only |
| A2 | **Offline thread archive + export** | `czzThreadViewManager` / `czzMassiveThreadDownloader` already download all pages; `czzThread` renders attributed text; `czzImageCacheManager` stores images; share sheet infrastructure exists | "保存离线 / 导出" action in thread detail: persist all pages (+ optional images) in an archive store, list under a new 离线 segment in 收藏与历史, export HTML/Markdown/PDF via share sheet | M–L | Medium — storage growth, long threads, image retention; add size cap and delete controls |
| A3 | **Resume reading to the exact reply** | `czzThreadViewManager` already saves per-thread page (bounded at 200) and restores it; `czzThreadTableViewManager` scrolls to content offsets; history records visited threads | Save last viewed reply ID + offset alongside the page; scroll to that reply/highlight it on reopen; expose a "继续阅读" row in history | S–M | Low–Medium — layout shifts while images load; anchor by reply after data arrives |
| A4 | **Drafts 2.0 (context + image)** | `DraftManager.swift` (10 strings + dates), `czzPostViewController` already persists name/email and has draft selector; image compression pipeline | Replace draft tuple with Codable `{text, forumID, threadID, title, pickedImageFile, updatedAt}`; show context chip in draft selector; restore into the right mode; migrate old drafts | S–M | Low — clean migration; clean up image files on delete |
| A5 | **Wi-Fi-only auto-download & data saver** | `userDefShouldAutoDownloadImage`, `czzImageDownloaderManager`, image manager; no network monitor today | Add `NWPathMonitor` check (`isExpensive` / `isConstrained`), setting "仅 Wi-Fi 自动下载大图" (default on), and a visible low-data hint in the image manager | S | Low |
| A6 | **Deep links & shared links open in app** | URL schemes `adnmb` / `tnmb`, `czzURLHandler.swift`, `share_post_url`, `czzThreadViewController` / `czzForumsViewController`; fix duplicate `("tnmb", "t")` case | Fix the duplicate case; parse `/t/<id>`, `/f/<id>` links from web URLs and custom schemes; add Universal Links or `openURL` handling for `nmbxd1.com` / `tnmb.org`; optional clipboard "打开链接" prompt | S–M | Low — requires associated domains for true universal links; custom-scheme parsing works offline |
| A7 | **Forum favourites: make it discoverable** | `favoriteForumIDs` already persisted in `kFavoriteForumIDsKey`; context-menu star toggle and 收藏 filter exist in the drawer | Add an explicit star/edit affordance in the drawer, pin a "收藏板块" section at the top, allow reorder; remove or restore the unreachable custom-forum manager | S | Low |
| A8 | **Local search across library** | Favourites, history, drafts and markers are local arrays/files; thread snippets and UIDs are already in memory | Add a search bar to 收藏与历史 (title, ID, UID, content snippet) and drafts; later back it with SQLite FTS if lists grow | S–M | Low — UI and in-memory filtering first |

### Tier B — bigger differentiation, still close to the existing code

| # | Opportunity | Existing building blocks | What to build | Effort | Risk |
| --- | --- | --- | --- | --- | --- |
| B1 | **Local notifications & background refresh** | Dormant `czzNotificationManager` / `czzNotificationBannerViewController`, `notification_refresh_interval` config, favourites/history; no `UNUserNotificationCenter` usage yet | Request notification permission; use `BGAppRefreshTask` + local notifications for new replies on followed threads, cookie expiry and unsent drafts; retire or isolate the legacy XML banner path | M | Medium — iOS background scheduling limits; must be opt-in and local-first |
| B2 | **Cookie profiles, expiry reminders, secure backup** | `czzCookieManager` archive/in-use model, QR share/scan, cookie detail; local files use `NSFileProtectionNone` (`czzAppDelegate.m:255`, `czzCookieManager.m`) | Named cookie profiles, expiry status + local reminder, encrypted export/import (or Keychain-backed storage), optionally `NSFileProtectionComplete` with background exception; revisit hidden BT host | M | Medium — server cookie behaviour and privacy; never log tokens |
| B3 | **Backup / restore for local library** | Favourites / history / markers / drafts are local archives or defaults; no export path | Export/import JSON (Files app / share sheet) with schema version; optional CloudKit private sync later, merging by thread ID / UID | M | Medium — schema migrations, conflict policy, privacy copy |
| B4 | **Keyword & marker filtering 2.0** | `czzMarkerManager` (highlight/block by UID), menu actions, `ContentPage.showOnlyUserID` filter, `czzHomeTableViewManager` cell config | Add keyword/regex hide/highlight rules on top of UID markers, filter chips (只看 PO / 只看标记 / 折叠屏蔽), and copy/import marker lists | M | Medium — regex performance, false positives, rule precedence |
| B5 | **Thread reader navigation polish** | Quoted-reply parsing, `czzMiniThreadViewController`, `czzThreadViewManager` page map, content-offset scrolling | A reply navigator ("跳到被引用楼", jump to first/last/unread reply), per-thread page bookmarks, and a floating "新回复" jump pill that reuses the page metadata | S–M | Medium — layout/scroll anchoring; shares work with A1/A3 |
| B6 | **Share extension / save-to-app** | Web share URLs, `czzURLHandler`, local library; no extension target yet | Share extension that accepts thread/forum URLs and queues them for the app (App Group), or at minimum a richer share sheet with preview; pairs with A6 | M | Medium — new target, signing, App Group, review |
| B7 | **Modern image picker & upload controls** | Single-image `czzPost.imgData`/imageFormat, `upload_image_pixel_limit`, compression and watermark flags | Replace `UIImagePickerController`/`ALAssetsLibrary` with `PHPickerViewController`, support HEIC and modern formats, add crop/quality/pixel-budget preview before sending | S–M | Low–Medium — image format compatibility with the server; multi-image requires API validation |
| B8 | **Offline-first data layer** | Unused `ThreadModel.xcdatamodeld`, JSON processors, local file caches | Introduce SQLite/Core Data (or GRDB) for threads, favourites, history, offline archive and FTS; one migration layer for existing archives | M–L | Medium — migration and scope; only worth it once A2/A8/B3 exist |

### Tier C — later / dependent on outside decisions

| # | Opportunity | What exists | Blocker / prerequisite |
| --- | --- | --- | --- |
| C1 | **Watch app revival** | `CIVWatchApp` sources, `czzWatchKitManager`, `czzWatchKitCommand` (forums, home, thread, watch thread, image) | No active Watch target in the Xcode project; needs target restoration and watchOS QA |
| C2 | **Multi-image upload** | `czzPost` holds one `imgData` / `imageFormat`; UI has one-image rule | Needs confirmation that the posting endpoint accepts multiple images; pair with B7 |
| C3 | **Server search / notifications / user profile** | No search, notification or profile endpoint in `api-fixtures/manifest.json` or `default_configuration.json` | Confirm backend availability before designing UI; local approximations are safer |
| C4 | **Widgets / Live Activities** | Offline data layer (B8) would provide the shared store | Needs App Group + WidgetKit target; best after A1/B8 |
| C5 | **English/localised UI** | UI copy is hard-coded Chinese in ObjC/Swift; `en.lproj` only covers bundle metadata | String-catalog refactor if localisation is a goal |
| C6 | **iPad / multi-window / keyboard shortcuts** | Programmatic Auto Layout, rotation handling in several screens | Needs layout audit and new adaptive presentations |
| C7 | **Feedback / retired features** | Old feedback backend, 备胎岛 host, notification centre notes in `ui-uplift/README.md` | Do not restore until the backing service exists |

## 3. Recommended sequence

1. **Quick wins first (1–2 weeks):** A6 deep links (fix the `tnmb` bug), A5 Wi-Fi-only download, A7 forum
   favourites discoverability, A4 drafts v2, plus A8 local search. These are small, testable and do not
   depend on new backend work.
2. **Reading loop (next):** A1 followed-thread updates → A3 resume to reply → B5 reply navigator →
   B1 local notifications once the foreground refresh is trusted.
3. **Archive & export (differentiator):** A2 offline thread archive/export, then B3 backup/restore and
   B8 data layer if the archive grows beyond what files can hold.
4. **Hardening:** B2 cookie profiles/secure storage, B4 keyword filters, B7 modern image picker.
5. **Only with product/backend sign-off:** C2 multi-image, C3 server search/notifications, C1 Watch,
   C4 widgets.

## 4. Risks, constraints and engineering notes

- **API surface:** `api-fixtures/` covers public read endpoints and launch notices; posting/reporting
  use HTML form endpoints from `default_configuration.json`. There is no search, notification, user
  profile or bookmark API in the fixtures. Local-first features avoid blocking on backend work.
- **Local data:** favourites/history/cookies/notifications are archived with `NSKeyedArchiver` or
  `UserDefaults`; image caches are files. Any backup/sync feature must version its schema and avoid
  exporting cookies unencrypted. Several directories currently use `NSFileProtectionNone`.
- **Reliability:** 4 legacy unit tests fail consistently (`testNotification`,
  `testNotificationDownloader`, `testSettingsCentre`, `czzMassiveThreadDownloaderTest/testMassiveDownloader`);
  68/72 pass. New features should add focused tests and keep `api-fixtures/liveness_check.py` green.
- **Platform:** iOS 15 deployment target, Xcode 26.5 SDK; only app, tests and `AC-emoticon` targets are
  active. Use iOS 16+ APIs behind availability checks (`sheet detents`, `PHPicker`, `BGTaskScheduler`).
- **Design fidelity:** keep the 4.46.x visual language (`CIVDesignSystem`, `CIVPalette`, `CIVTypography`)
  and documented deltas in `ui-uplift/build-review-2026-12-23/round-4/REVIEW.md` unless a feature
  intentionally introduces a new pattern.

## 5. Practical first sprint

If you want to start with a small, low-risk sprint, I’d pick:

1. Fix `czzURLHandler.swift` duplicate case + parse `https://` thread links.
2. Drafts v2 with context and image cleanup.
3. Resume reading to the last reply (A3).
4. Wi-Fi-only auto-download toggle (A5).

Each is small enough to test with the existing `CustomImageBoardViewerTests` and the simulator tour
harness without introducing a backend dependency.
