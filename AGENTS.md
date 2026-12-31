# Project memory

## API fixtures & liveness check

- Saved live API responses for development and contract checks are in `api-fixtures/`
  (`manifest.json`, `responses/*.json`, `liveness_check.py`, `README.md`), captured 2026-12-23.
- Prefer `api-fixtures/responses/` (or the test bundle's `Threads.json` / `ThreadContent.json`,
  refreshed from those fixtures) over hitting live hosts in tests and local development.
- Before releases, run the liveness check (needs network):
  `python3 api-fixtures/liveness_check.py`.
  `--refresh` recaptures fixtures and updates the manifest; `--only NAME` narrows the run.
  Critical failures return non-zero; optional legacy/rotating endpoints only warn.
- Never commit real cookies/tokens. `nmbxd1.com` invalidates synthetic `userhash` cookies with
  `set-cookie: userhash=deleted`, which is not an outage.
- Details, endpoint list and caveats: `api-fixtures/README.md`.
- 2026-12-24 API discovery: `api-fixtures/API-DISCOVERY-2026-12-24.md` records newer endpoints
  (`getTimelineList`, `po`, `feed/addFeed/delFeed`, `getLastPost`, `backupUrl`) and account/cookie
  HTML flows; official `Api/search` is broken and image uploads are capped at 2048 KB.
- 2026-12-31 API audit: `api-fixtures/API-DISCOVERY-2026-12-31.md` supersedes the 2026-12-24 doc
  where they differ (PO `ReplyCount` = PO reply count; Tips on every page; feed page size 10;
  `/Api/Search` web params; inconsistent error shapes; account/cookie pages return HTTP 200 when
  logged out).
- Pagination on `showf` / `thread` / `po` is **cookie-dependent**: without a valid `userhash`
  cookie requests clamp at page 100 (pages beyond repeat page 100); with a valid cookie the
  server allows pages much further. Do not hard-code a global 100-page cap for authenticated flows.

## UI uplift build review loop

- Screenshot review artifacts, the side-by-side report and the running worker/fix memory live in
  `ui-uplift/build-review-2026-12-23/` (`REPORT.md`, `index.html`, `MEMORY.md`).
- Re-capture playbook (temporary in-app tour harness in `/tmp/civ-tour` + host watcher
  `/tmp/civ-tour-host.sh`, mock rendering via headless Chrome) is recorded in `MEMORY.md`.

## Release / TestFlight build notes

- App version lives in `CustomImageBoardViewer.xcodeproj` (`MARKETING_VERSION` +
  `CURRENT_PROJECT_VERSION`, Debug + Release) and `AC-emoticon/Info.plist`. The Forums footer and
  Settings version rows read the bundle version; keep any hard-coded release notes version-neutral.
- For a TestFlight archive, `xcodebuild archive` uses automatic development signing
  (`DEVELOPMENT_TEAM=9EBE9MWW9X`). For `-exportArchive` use **manual** signing with the installed
  App Store profile `X岛匿名版 4.46 App Store` (UUID `c6899837-4bea-4a41-bf27-2b342f83420a`,
  includes `Apple Distribution: Haozheng Zheng (9EBE9MWW9X)`); automatic export fails cloud-signing
  and picks a team-store profile with a different certificate.
- Upload/validate with `API_PRIVATE_KEYS_DIR="$HOME/.appstoreconnect/private_keys" xcrun altool
  --upload-app|--validate-app -f <ipa> --type ios --apiKey 9Y482YML4Y --apiIssuer
  69a6de76-d5dd-47e3-e053-5b8c7c11a4d1`, then `altool --build-status --delivery-id <uuid>`.
- 4.46.2 (build 4.46.2) uploaded 2026-12-24, delivery `8be44324-2a15-4fc9-95a0-bc71d5f25f08`,
  processing VALID. Xcode 26.5 SDK warning (90725): from April 2027 uploads require Xcode 27.
- 4.46.3 (build 4.46.3) uploaded 2026-12-24, delivery `87d28d3c-257d-4b94-83d8-dfd8bb9882fe`,
  IMPORT-STATUS/VALID, processing VALID, APP_STORE_ELIGIBLE, min iOS 15.0. Same SDK 90725 warning.
- 4.46 (build 4.46.4) uploaded 2026-12-24, delivery/build `3a776a0d-166d-4444-ab55-e485ba99f78e`,
  processing VALID. App Store version 4.46 submitted for review (review submission
  `87dbbbaa-2cd5-41d1-a017-bfa488705863`, state WAITING_FOR_REVIEW). Fresh screenshots uploaded for
  APP_IPHONE_61 (1206×2622), APP_IPHONE_67 (1320×2868), APP_IPAD_PRO_3GEN_129 (2064×2752); legacy
  inherited sets were removed from 4.46. App Store previously live at 4.45.
- 4.46 (build 4.46.5) uploaded 2026-12-24 for **TestFlight only** (not submitted to App Store
  review), delivery/build `a2b2edec-5ad2-4c7c-badd-32c5ae7f925d`, processing VALID. Restores the
  image download manager as a compact icon-only thread toolbar item (`ee0676a6`, `eded55d3`).
- 4.47 (build 4.47.3) uploaded and submitted for App Store review 2026-12-25; delivery/build
  `ff78f441-29d9-46f6-9860-fd2b8692725d`, IMPORT-STATUS/VALID, processing VALID,
  APP_STORE_ELIGIBLE, min iOS 15.0, same SDK 90725 warning. Fixes the Thread detail floating
  image-manager FAB clipping (`e30f99bf`, `4074dd05`); 4.47.2 was a pre-fix TestFlight-only upload.
  App Store version 4.47 `97629c64-3b47-4438-80aa-e4f0d4611ab3` kept the same 18 screenshots from
  4.46, zh-Hans release notes `修复了一些小问题，提升使用体验。`, build 4.47.3 attached, review
  submission `beaa09d1-688d-4e11-b7af-7dadcdde766b` state WAITING_FOR_REVIEW
  (submitted 2026-12-24T14:37:02.565Z). 4.46 was READY_FOR_SALE before this submission.
- 4.48 (build 4.48.0) uploaded and submitted for App Store review 2026-12-30; delivery/build
  `11ccc151-4d0a-403d-823d-b2aedc5c348d`, processing VALID, APP_STORE_ELIGIBLE, min iOS 15.0,
  same SDK 90725 warning. Built from `8722c976` (`TestFlight-4.48.0`).
  App Store version 4.48 `562db5e0-6d82-4cc8-aab0-9a3169ebb934` kept the same 18 screenshots and
  metadata from 4.47, with new zh-Hans release notes, release type AFTER_APPROVAL, review
  submission `b12b5e79-4205-4282-89c6-04acd8fb5c53` state WAITING_FOR_REVIEW
  (submitted 2026-12-30T10:35:49.469Z, 21:35:49 AEDT). 4.47 was READY_FOR_SALE before this submission.
- 4.48 (build 4.48.1) uploaded and resubmitted for App Store review 2026-12-30; delivery/build
  `7e6039da-9873-4bc6-b46f-1c3c84a3d47d`, processing VALID, APP_STORE_ELIGIBLE, min iOS 15.0,
  same SDK 90725 warning. Built from `888035ed`; includes the dice chip beside SAGE (`442e8a37`).
  Replaces the withdrawn 4.48.0 submission `b12b5e79-4205-4282-89c6-04acd8fb5c53` (COMPLETE).
  App Store version 4.48 `562db5e0-6d82-4cc8-aab0-9a3169ebb934` kept the same 18 screenshots and
  metadata; zh-Hans release notes gained one line about the dice button. Review submission
  `74d2374f-5792-4fb1-9c1c-4b73f345fb87` state WAITING_FOR_REVIEW
  (submitted 2026-12-30T11:38:04.551Z, 22:38:04 AEDT).
