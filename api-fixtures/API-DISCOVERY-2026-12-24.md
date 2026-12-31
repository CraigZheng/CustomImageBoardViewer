# X岛 / nmbxd1 API discovery report

> **Superseded where it differs by `API-DISCOVERY-2026-12-31.md`** — notably PO `ReplyCount`
> semantics, Tips placement, 100-page caps, feed page size, `/Api/Search` parameters and error shapes.

**Date:** 2026-12-24
**Scope:** Discover the current public API behind https://www.nmbxd1.com/Forum, compare it with the
endpoints used by `CustomImageBoardViewer`, and list features the current API enables.
**Status:** No official API documentation was found on the site itself; findings below combine live
probes against `www.nmbxd1.com` / `api.nmb.best` with current open-source client implementations.

## 1. Executive summary

- **No official API doc exists on the site.** `/Api`, `/Api/`, `/Api/docs`, `/Api/index`, `/api`
  return 404; the Forum page and app download page (`https://app.nmbxd.com/`) contain no API
  documentation links. The main reference is `https://www.nmbxd1.com/Forum` plus the community
  clients listed in §8.
- **The core API is still compatible** with what the app already uses: `getForumList`, `showf`,
  `thread`, `ref`, `timeline`, `getCdnPath`, and HTML posting endpoints (`doPostThread.html`,
  `doReplyThread.html`). Both the old path-style URLs (`/Api/showf/id/4/page/1`) and query-style
  URLs (`/Api/showf?id=4&page=1`) work today.
- **Newer capabilities exist that the app does not use yet:**
  1. **Subscriptions / followed threads** — `Api/feed`, `Api/addFeed`, `Api/delFeed` with a
     client-generated UUID (`uuid`), independent of cookies and login.
  2. **Timeline list and multiple timelines** — `Api/getTimelineList` returns 7 lines; `Api/timeline`
     accepts an `id`. Some lines (2, 4, 5, 6, 7) require a logged-in cookie; 1 and 3 are public.
  3. **Server-side PO filter** — `Api/po?id=&page=` returns only OP replies (plus the Tips
     pseudo-reply), instead of the client downloading everything and filtering.
  4. **Authenticated last-post query** — `Api/getLastPost` returns the last post for the current
     cookie (`null` without a valid cookie); suitable for cookie validation and post confirmation.
  5. **Backup API discovery** — `Api/backupUrl` returns `["https://api.nmb.best"]`, which mirrors the
     JSON endpoints (`/api/...` and `/Api/...` both work).
  6. **Native account / cookie workflow** — captcha (`Member/User/Index/verify.html`), login
     (`Member/User/Index/login.html`), cookie list/export/switch/apply/delete HTML endpoints. These
     are HTML form flows, not JSON, and require the `memberUserspapapa` login session cookie.
- **Official search is unavailable.** `Api/search?q=&pageNo=` returns `{"success":false,"error":"error"}`
  (also on `api.nmb.best`). Community clients explicitly note that official search is down; the web
  search pages exist but are not a usable API. Third-party search sites are outside the official API.
- **Posting remains HTML multipart.** Current community clients document a **2048 KB per-image
  limit** and special handling for non-PNG/JPEG static images (WebP/BMP/HEIC/AVIF → convert to PNG)
  and GIFs. The app's current 5,595,136-pixel JPEG-compression rule can produce uploads that exceed
  the current server size limit.
- **`nmbxd.com` redirects to `nmbxd1.com`** (301), and `/` redirects to `/Forum`. Use `https` and the
  `nmbxd1.com` host or the backup API (`api.nmb.best`) with a fallback.

## 2. How this was verified

1. Fetched `https://www.nmbxd1.com/Forum` and `/Public/Js/h.desktop.js`; inspected links, forms,
   AJAX calls and footer links.
2. Sent live GET/POST probes (no user cookies used) to the endpoints listed below; checked HTTP
   status, content type, response shape and error envelopes. Subscription test used a random UUID
   and was cleaned up with `delFeed`; no account data was read or modified.
3. Compared with actively maintained clients:
   - `orzogc/xdnmb_api` (Dart, URL map and older API reference)
   - `kakenhidesu/CookieJar` (Swift/SwiftUI, updated 2026-12-16)
   - `1077DONG/7Isle` (Kotlin/Compose, updated 2026-12-23; detailed notes on current server quirks)
   - `TransparentLC/xdcmd` (Python CLI)
   - `SayaGoodBye/nmbxd-EX` (userscript/web enhancement)
4. Compared against the app's current config (`CustomImageBoardViewer/default_configuration.json`,
   `default_configuration_v2.json`) and implementation (`czzThreadDownloader`, `czzPost`,
   `czzURLDownloader`, `czzCookieManager`, `czzForumManager`, `czzSettingsCentre`).

All live probes were performed on 2026-12-24; content counts and thread IDs change over time.

## 3. Current app vs. current API

| Area | Current app | Current API / community clients |
| --- | --- | --- |
| Forum list | Legacy `forum_list_url` (`my-realm.com/forums.php`) plus hardcoded `nmbxd1.com/Api/getForumList`; `default_forums.json` fallback | `Api/getForumList` returns all 6 groups / 62 forums, including the `-1 时间线` entry in group 4; see §5 |
| Thread list | `showf` path-style URLs from `default_configuration.json` (still works) | Query style `Api/showf?id=&page=` works too; includes `RemainReplies` |
| Timeline | Single default `/Api/timeline` (`LatestResponseDownloader`) | `Api/getTimelineList` + `Api/timeline?id=&page=`; 7 timelines, some login-gated |
| Thread pages | `Api/thread` path-style; client-side PO filtering | `Api/thread?id=&page=`; `Api/po?id=&page=` server-side PO filter |
| Quote/reference | `czzThread initWithThreadID` via `quote_thread_host` (`Api/ref/id/<id>`) | `Api/ref?id=` (path style also works); adds `status`; HTML fallback `Home/Forum/ref?id=` |
| Subscriptions | Not supported | `Api/feed`, `Api/addFeed`, `Api/delFeed` keyed by client UUID |
| Posting | HTML multipart to `doPostThread.html` / `doReplyThread.html`; JPEG re-encode with 5.6 MP pixel cap; no `Accept-Language`/`Referer` headers | Same HTML endpoints; fields `fid`/`resto`, `name`, `email`, `title`, `content`, `water=true`, `image` file. Current clients use 2048 KB image cap, true format detection, `Accept-Language: zh-CN,zh;q=0.9`, `Referer` |
| Last post / cookie check | No API check; cookie manager only stores/imports | `Api/getLastPost` returns last post for the current cookie; `null` invalid/no cookie; used to verify cookies and confirm posts |
| Images / CDN | Supports `getCdnPath` weighted selection; fallback config still points to old `nmbimg.fastmirror.org` hosts | `getCdnPath` currently returns `image.nmb.best`; `backupUrl` returns `api.nmb.best` |
| Account / cookies | Local paste/QR import, archive, manual in-use cookie; no login | Captcha + login + cookie list/export/switchTo/apply/delete HTML flows |
| Search | Not implemented | `Api/search` is **broken**; do not implement against it |
| Reporting | Report mode posts a new thread to 值班室 (found by name) and also sends a copy to the app's legacy blacklist server | Community clients confirm reporting = normal new thread in `值班室` with `>>No.xxx` quote + reason; no dedicated official report endpoint |

## 4. Endpoint catalog (live-probed 2026-12-24)

Base: `https://www.nmbxd1.com` (primary) and `https://api.nmb.best` (backup; path casing
`/Api/...` and `/api/...` both work).

### 4.1 JSON read endpoints

| Endpoint | Method / auth | Live result | Notes |
| --- | --- | --- | --- |
| `/Api/getForumList` | GET, public | 200 JSON, 6 groups, 62 forums | Group fields: `id`, `sort`, `name`, `status`, `forums[]`. Forum fields include `id`, `fgroup`, `sort`, `name`, `showName`, `msg`, `status`, `thread_count`, etc. Group 4 contains forum `id: "-1"` (`时间线`). |
| `/Api/getTimelineList` | GET, public | 200 JSON array of 7 timelines | Each: `id` (int), `name`, `display_name`, `notice`, `max_page`. Ids: 1 综合线, 2 创作线, 3 非创作线, 4 亚文化线, 5 综合2线, 6 游戏线, 7 生活线. |
| `/Api/showf?id={forum}&page={page}` | GET, public | 200 JSON array of threads | Also works as `/Api/showf/id/{forum}/page/{page}`. Thread fields include `id`, `fid`, `ReplyCount`, `RemainReplies`, `img`, `ext`, `now`, `user_hash`, `name`, `title`, `content`, `sage`, `admin`, `Hide`, `Replies` (preview replies). |
| `/Api/timeline?id={timeline}&page={page}` | GET, public for id 1/3; login required for 2/4/5/6/7 | 200 JSON array or `{"success":false,"error":"必须登入领取饼干后才可以访问"}` | Prefer query param `id=`; community clients report path-style timeline ids can be ignored. Without a cookie, id 1 and 3 return lists; 2/4/5/6/7 return the login error; id 999 falls back to the default list. |
| `/Api/thread?id={thread}&page={page}` | GET, public | 200 JSON thread object | Same path-style route works. Contains OP fields and `Replies[]`; `ReplyCount` is the total reply count. `max_page` is not present in observed responses — compute pages from 19 replies/page + `ReplyCount`/`RemainReplies` like community clients. |
| `/Api/po?id={thread}&page={page}` | GET, public | 200 JSON thread object | Server-side PO filter. Observed: thread 69983741 returned 7 replies via `/thread` and 5 via `/po` (PO author + Tips); thread 69979737 returned 20 replies via `/thread` and only the Tips entry via `/po`. `ReplyCount` still reflects total replies, not PO replies. |
| `/Api/ref?id={post}` | GET, public | 200 JSON single post object | Path style `/Api/ref/id/{post}` also works. Fields: `id`, `img`, `ext`, `now`, `user_hash`, `name`, `title`, `content`, `sage`, `status`, `admin` (no `resto`). HTML fallback: `/Home/Forum/ref?id={post}`. |
| `/Api/feed?uuid={uuid}&page={page}` | GET, public | 200 JSON array (empty `[]` for unknown UUID) | Subscription list for that UUID. Thread fields: `id`, `fid`, `img`, `ext`, `now`, `user_hash`, `name`, `email`, `title`, `content`, `admin` — **no `ReplyCount`**, so unread counts need a thread probe. |
| `/Api/addFeed?uuid={uuid}&tid={thread}` | GET or POST, public | 200 JSON string `"订阅大成功→_→"` | Adds a thread to the subscription list for `uuid`. No login needed; the client picks the UUID. Tested with GET and POST form data. |
| `/Api/delFeed?uuid={uuid}&tid={thread}` | GET or POST, public | 200 JSON string `"取消订阅成功!"` | Removes the thread from that UUID's subscription list. |
| `/Api/getLastPost` | GET, cookie auth | 200 `null` without/invalid cookie | For a valid cookie returns the last post object (some clients handle `[]` as valid-but-empty and `null` as invalid). Used to validate cookies and confirm that a post was actually recorded. |
| `/Api/getCdnPath` | GET, public | 200 JSON array | Elements `{url, rate}`; live returns `image.nmb.best` with weights 0.05/0.95. The app already supports this endpoint. |
| `/Api/backupUrl` | GET, public | 200 JSON array | Live returns `["https://api.nmb.best"]`. Use as backup API base for JSON reads. |
| `/Api/search?q={query}&pageNo={page}` | GET, public | 200 `{"success":false,"error":"error"}` | **Not usable.** Same result on `api.nmb.best`. Do not build a search feature on this endpoint. |
| `/Admin/Api/isManager` | GET, public/session | 200 `{"success":false}` | Web admin check (`/Api/isManager` is 404). Not relevant for a normal client. |

### 4.2 HTML form endpoints used for posting and account/cookie management

| Endpoint | Method / auth | Notes |
| --- | --- | --- |
| `/Home/Forum/doPostThread.html` | POST multipart, cookie (`userhash`) | New thread. Fields: `fid`, `name`, `email`, `title`, `content`, `water=true` (only when an image is attached), multipart `image` file. Success/error is returned as HTML (`<p class="success">…</p>` / `<p class="error">…</p>`, or redirect to `/t/<id>`). |
| `/Home/Forum/doReplyThread.html` | POST multipart, cookie (`userhash`) | Reply. Same fields with `resto={threadID}` instead of `fid`. |
| `/Member/User/Index/verify.html` | GET | PNG captcha image (live 200, `image/png`). Bound to the session that requests it. |
| `/Member/User/Index/login.html` | POST form | Fields `email`, `password`, `verify`; sets the login session cookie (`memberUserspapapa`). Login flow requires the captcha session first. |
| `/Member/User/Cookie/index.html` | GET, login session | Account cookie list (HTML). |
| `/Member/User/Cookie/export/id/{cookieId}.html` | GET, login session | Exports a cookie value (HTML page). |
| `/Member/User/Cookie/switchTo/id/{cookieId}.html` | GET, login session | Switches the active `userhash` cookie (sets `Set-Cookie`). |
| `/Member/User/Cookie/apply.html` | POST form, login session + captcha `verify` | Apply for a new cookie. |
| `/Member/User/Cookie/delete/id/{cookieId}.html` | POST form, login session + captcha `verify` | Delete a cookie. |
| `/Member/User/Index/sendRegister.html`, `/sendForgotPassword.html` | Web forms | Registration / password reset; not needed for client features unless adding account creation. |

### 4.3 Web pages (HTML)

- `GET /Forum` — forum index; the page JS calls `/Admin/Api/isManager` and `/Home/Forum/ref?id=`.
- `GET /Forum/timeline/id/{id}` — timeline page.
- `GET /Forum/showf?id={fid}&page={page}` — forum page.
- `GET /Forum/feed` and `/Forum/feed/page/{page}.html` — subscription page; **requires login**
  (without a cookie it returns a ThinkPHP jump prompt). The JSON subscription API uses `uuid`
  instead and works without login.
- `GET /t/{threadID}` — thread page; `GET /f/{forumName}` — forum.
- `https://www.nmbxd.com/` 301 → `https://www.nmbxd1.com/`; root 301 → `/Forum`.

## 5. Response shapes and server quirks (for parser work)

### 5.1 Representative payloads

`getTimelineList` (trimmed):

```json
[
  {"id":1,"name":"综合线","display_name":"综合线","notice":"不包含部分特殊版块","max_page":20},
  {"id":2,"name":"创作线","display_name":"创作线","notice":"","max_page":30}
]
```

`showf` thread (keys; types):

```text
id int, fid int, ReplyCount int, img str, ext str, now str, user_hash str,
name str, title str, content str, sage int, admin int, Hide int,
Replies list, RemainReplies int
```

`thread` (keys; types):

```text
id int, fid int, ReplyCount int, img str, ext str, now str, user_hash str,
name str, title str, content str, sage int, admin int, Hide int, Replies list
```

Each reply uses: `id`, `user_hash`, `admin`, `title`, `now`, `content`, `img`, `ext`, `name`
(some fields may be absent on the Tips pseudo-reply / older posts).

`feed` (keys; types — note missing `ReplyCount`):

```text
id str, fid str, img str, ext str, now str, user_hash str, name str, email str,
title str, content str, admin str
```

`getForumList` group:

```json
{"id":"4","sort":"1","name":"综合","status":"n","forums":[{"id":"-1","name":"时间线","msg":"..."}, ...]}
```

### 5.2 Quirks seen in live probes / current clients

- **HTTP 200 does not always mean success.** Many endpoints return
  `{"success":false,"error":"…"}` with HTTP 200 (timeline login gate, search failure). Check the
  error envelope, not only the status code.
- **Types are inconsistent.** IDs and numeric fields are strings in `feed` and `getForumList`, but
  integers in `showf`/`thread`/`ref`. Parse leniently.
- **Login-gated timelines.** `timeline?id=2/4/5/6/7` returns the login error without a cookie;
  `timeline?id=1` and `id=3` work without login. Unknown id (e.g. 999) falls back to the default
  timeline.
- **PO endpoint.** `/Api/po` returns OP + replies by the OP's `user_hash` + Tips; `ReplyCount` stays
  the total thread reply count, so page math must still use the root thread metadata. OP's
  `user_hash` is the first item's `user_hash`.
- **Tips pseudo-reply.** Page 1 of a thread can include a non-standard "Tips" entry (no `fid`);
  community clients special-case it, and `ReplyCount` excludes it. Keep any existing Tips handling
  and exclude it from real reply counts.
- **Feed has no `ReplyCount`.** To show "+N new replies" for subscriptions, clients request the
  thread with an out-of-range page (e.g. `page=999999`) as a tiny probe or fetch page 1, then diff
  against the last-seen count. `RemainReplies` on `showf` is not present on `feed`.
- **Subscriptions are keyed only by client UUID.** `addFeed`/`delFeed` require no login; anyone who
  knows the UUID can read or change that subscription list. Treat the UUID as a secret; multiple
  subscription lists = multiple UUIDs. `uuid` can be any client-chosen UUID string (community
  clients generate random UUIDs, sometimes 32 hex chars).
- **`getLastPost` auth semantics.** No/ bogus cookie → `null`; valid cookie with no posts may return
  `[]`; valid cookie with posts returns the latest post. Only this endpoint reflects authentication
  state; public read endpoints do not verify cookies.
- **Posting headers.** 7Isle notes the site's front proxy can return 503 when
  `Accept-Language: zh-CN,zh;q=0.9` is missing, and that posting requires `Cookie` and a `Referer`
  header. `water=true` is sent only when an image is attached. The image is a multipart file field
  named `image`.
- **Image limits (client-observed, 2026-12):** 2048 KB per image. Current Android client converts
  non-PNG/JPEG static images (WebP/BMP/HEIC/AVIF/TIFF) to PNG (keeping orientation and alpha), leaves
  unmodified PNG/JPEG bytes alone if under the limit, and leaves GIFs untouched. The app's current
  JPEG-only 5.6 MP cap is stale relative to these findings.
- **Report has no dedicated API.** It is a normal new thread in the 管理 group's `值班室` (forum id
  18 in the live list): content starts with `>>No.<reportedPost>` followed by the reason; clients
  locate the board by name and do not hard-code its ID.
- **Markup helpers.** `[min,max]` is rolled server-side (rendered as bold result + `<small>[min,max]</small>`);
  `[h]…[/h]` is the spoiler/hidden-text markup. These are rendered from post content, not separate
  API endpoints.
- **Backup API.** `https://api.nmb.best` serves the same JSON routes; `getCdnPath` currently points
  to `https://image.nmb.best/`.

## 6. Features the newer API enables

These are concrete features that can be built from the endpoints above (with 7Isle/CookieJar as
reference designs):

1. **Subscriptions with unread tracking** — subscribe/unsubscribe any thread from the thread view
   (`addFeed`/`delFeed`), list subscriptions (`feed`), and compute "+N new replies" using
   `ReplyCount` probes. Can support multiple subscription UUIDs, local categories, "only updated",
   and migration by copy/paste/QR of the UUID. Works without login.
2. **Timeline picker** — show the 7 timelines from `getTimelineList` with `notice` and `max_page`;
   use `timeline?id=` per line; show a cookie/login requirement for gated lines; remember the last
   selected timeline. Also enables source-forum filtering on timeline threads.
3. **Fast server-side PO mode** — use `Api/po` when "只看 PO" is enabled instead of fetching all
   replies and filtering locally. This reduces payload/bandwidth on long threads and keeps the PO
   view paginated directly. Keep `ReplyCount` semantics in mind.
4. **Post confirmation + "my replies" sync** — after posting, poll `getLastPost` with the used
   cookie to confirm the post and recover thread/reply ID, timestamp and 7-digit identity; validate
   cookies before posting; use the same endpoint to update a local "我的发言" list. Avoid duplicate
   posts when HTML success is ambiguous.
5. **Native account login / cookie management** — captcha image → login with email/password/verify →
   session cookie → list/export/switchTo/apply/delete cookies. This would replace/augment the
   current manual QR/paste cookie manager with real account login, multiple cookies per account,
   active-cookie switching and expiry handling. All forms are HTML scraping endpoints, not JSON.
6. **Resilience with backup API + weighted CDN** — use `backupUrl` to discover and fail over to
   `https://api.nmb.best` on network/DNS/cert errors; use `getCdnPath` values and fallback to
   `https://image.nmb.best` instead of legacy `nmbimg.fastmirror.org` hosts. Avoid per-request
   probing loops; cache and refresh the backup list.
7. **Read/unread + reading position** — combine subscription reply-count probes with the app's
   existing `czzThreadViewManager` recorded pages, and optionally remember exact reply/scroll
   position for a "continue reading" experience (7Isle/CookieJar behavior).
8. **Richer content rendering** — handle `sage`/`admin`/`Hide`/`RemainReplies`, Tips entries and
   server markup (`[h]…[/h]`, dice `[min,max]` result + `<small>` range). Current app already
   handles basic HTML/quotes/images; the newer markup features are not yet rendered specially.
9. **Upload format pipeline** — 2048 KB cap, true format sniffing, PNG/JPEG passthrough, GIF
   passthrough (animation preserved), convert WebP/BMP/HEIC/AVIF to PNG when needed, plus modern
   `PHPickerViewController` instead of deprecated `UIImagePickerController`/`ALAssetsLibrary`.
10. **Subscription UUID sharing** — export/import subscription UUID as text or QR; optional local
    backup of subscriptions, markers, favourites, history and drafts (current community clients
    provide JSON backup; 7Isle/nmbxd-EX include WebDAV). This is client-side, but builds directly on
    the UUID-based subscription API.

## 7. Recommended priorities for this app

**P0 — compatibility & data integrity**
1. Update `default_configuration.json`/fallback URLs to HTTPS `www.nmbxd1.com` (or redirect-aware
   `www.nmbxd.com`) and add backup API/CDN fallback using `backupUrl` and `getCdnPath`.
2. Fix image upload limits: enforce 2048 KB (bytes, not only pixels), sniff true format, preserve
   GIF/PNG, convert unsupported static formats to PNG, and add the `Accept-Language`/`Referer`
   headers.
3. Handle the `{"success":false,"error":...}` JSON envelope for every JSON endpoint; stop treating
   HTTP 200 as unconditional success.
4. Parse `RemainReplies`/`Hide`/`status` and exclude the Tips pseudo-reply from reply counts.

**P1 — high-value features built on new endpoints**
1. Subscriptions (`feed/addFeed/delFeed`) + unread reply counts + subscription UUID backup/QR.
2. Timeline picker (`getTimelineList` + `timeline?id=`) with login gating and `max_page`.
3. Server-side PO listing (`Api/po`) replacing client-side filtering.
4. Post confirmation / cookie validation with `getLastPost`, and a local "my posts" list.
5. Native login + cookie list/switch/apply/delete flows (HTML scraping) layered onto the existing
   cookie manager.

**P2 — polish / later**
- Rich content for spoilers `[h]…[/h]`, server dice results, SAGE/admin badges.
- Read-state sync and multi-subscription profiles; export/import of local data.
- Retire the legacy blacklist server path once 值班室 reporting is the accepted workflow.
- Keep search out of scope until the official endpoint works again (third-party search can only be
  an external link, with explicit consent).

## 8. Sources

- Live site: `https://www.nmbxd1.com/Forum`, `/Public/Js/h.desktop.js`,
  `https://www.nmbxd1.com/Api/*`, `https://api.nmb.best/api/*` (probed 2026-12-24).
- `orzogc/xdnmb_api` — https://github.com/orzogc/xdnmb_api (`lib/src/urls.dart`, `lib/src/xdnmb.dart`)
- `kakenhidesu/CookieJar` — https://github.com/kakenhidesu/CookieJar (`Sources/Core/Net/XDURLs.swift`,
  `Sources/Core/Net/XDAPI.swift`; README notes search API unavailable)
- `1077DONG/7Isle` — https://github.com/1077DONG/7Isle (`NmbApi.kt`, `GuideContent.kt`, `IslandText.kt`,
  `Report.kt`; notes on feed ReplyCount, timeline query ids, posting headers, 2048 KB image cap)
- `TransparentLC/xdcmd` — https://github.com/TransparentLC/xdcmd (`xdnmb/api.py`)
- `SayaGoodBye/nmbxd-EX` — https://github.com/SayaGoodBye/nmbxd-EX (web feature list and endpoint usage)
- Existing repo fixtures: `api-fixtures/manifest.json` and `api-fixtures/README.md` (now 23
  endpoints: the original 14 plus timeline list/line 1, PO, empty feed, backup URL + backup API,
  anonymous last-post, broken search and login-gated timeline; a non-empty feed item sample is in
  `api-fixtures/samples/nmbxd1-feed-sample.json`).
