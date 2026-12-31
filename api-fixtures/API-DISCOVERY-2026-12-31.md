# X岛 API discovery & implementation gap review — 2026-12-31

**Date:** 2026-12-31 (AEDT; live probes ran 2026-12-30 23:45 – 2026-12-31 00:10 UTC)
**Scope:** Live backend at `https://www.nmbxd1.com` (and backup `https://api.nmb.best`), compared
against the current app code in `CustomImageBoardViewer/`.
**Supersedes:** `API-DISCOVERY-2026-12-24.md` where the two disagree (see §2.9).

**Method / caveats**

- All probes were unauthenticated (no `userhash` cookie, no account session). No posts were created
  or modified. Temporary subscription UUIDs were throwaway values and were cleaned up with
  `delFeed` (verified empty afterwards).
- **Correction (confirmed by maintainer, 2026-12-31):** the page-100 limit observed on `showf`,
  `thread` and `po` applies to requests **without a valid `userhash` cookie**. With a valid cookie
  the server allows paging much further. All pagination probes below were anonymous, so the
  page-100 clamp describes the anonymous/invalid-cookie state only; do not treat 100 as a global
  page cap.
- Account login, cookie apply/delete/export, authenticated posting success and the response shape of
  a *valid* `getLastPost` could only be checked at the HTML-form/error-page level; those are marked
  unverified below.
- `api-fixtures/liveness_check.py` still passes 23/23, but it only exercises the pinned thread
  `52752005` for `/Api/po`, and every reply there belongs to the OP — so it cannot detect the
  `ReplyCount` semantic change in §2.2.
- The working tree had unrelated uncommitted edits in composer/posting files while this review ran.
  Findings on stable API files are unaffected; posting notes reflect the tree as observed during
  the review.

---

## 1. Highest-impact findings (summary)

| # | Severity | Area | Gap |
| --- | --- | --- | --- |
| 1 | **High** | Pagination (anonymous/invalid cookie) | The server clamps `showf`, `thread` (and `po`) to **page 100 only when there is no valid `userhash` cookie**; a valid cookie can page much further. The app never dedupes and does not react to repeated pages. In the anonymous/invalid-cookie state, pages above 100 repeat page 100, so long threads / forum lists append duplicate threads/replies (e.g. `ReplyCount=6001` → 316 pages, but pages 100–316 all return page 100). Do **not** hard-cap authenticated paging at 100. |
| 2 | **High** | PO mode | `/Api/po` `ReplyCount` is now the **number of PO replies**, not the full thread's reply count. Several code paths/comments/UI decisions still assume the old "total thread count" semantics. PO mode also skips subscription read-progress updates, and a thread with 0 OP replies (`ReplyCount=0`) produces an empty page with `totalPages=0`. |
| 3 | **High** | JSON errors | Error shapes are inconsistent: `showf` (unknown forum) and `thread` (unknown thread) return HTTP 200 with a **bare JSON string** (`"该板块不存在"`, `"该串不存在"`), while `po`/`ref` use `{"success":false,"error":"…"}`. The app only understands arrays/objects and drops the server message. |
| 4 | **High** | AE2 / cookies | Account endpoints return **HTTP 200** with a ThinkPHP "并没有权限访问" HTML jump page when not logged in. `switchToCookieWithID:` treats any 2xx/3xx as success (false success), and `fetchCookieListWithCompletion:` returns an empty list with no error (false logged-in state). |
| 5 | **Medium** | Subscriptions | `/Api/feed` page size is **10** (not 20); the app caps refresh at 20 feed pages = 200 subscriptions, silently truncating larger lists. Feed items still have no `ReplyCount`, so each subscription is probed with `/Api/thread?id=…&page=999999`. Without a valid cookie that probe is clamped to page 100; with a valid cookie it can reach the thread's actual last page. Either way the probe returns a **full page (~10 KB) per subscription**. |
| 6 | **Medium** | Forum metadata | `czzForum` reads a non-existent `lock` field (live has `status`), parses `createdAt`/`updateAt` as epoch-ms although the API returns `YYYY-MM-DD HH:mm:ss` strings, and ignores `forum_fuse_id`. The bundled fallback forum list and the legacy HTTP forum endpoint are both stale vs live. |
| 7 | **Medium** | Backup failover | `userhash` is stored host-only for `www.nmbxd1.com`; a fallback retry on `api.nmb.best` will not send it, so login-gated timelines (2/4/5/6/7) cannot work over the mirror. `getLastPost` has no backup retry. `requiresLoginForTimelineID:` hard-codes IDs 2/4/5/6/7 instead of deriving from the response. |
| 8 | **Medium** | Post confirmation | `getLastPost` confirmation is a single immediate request (no retry/poll). `matchesPostSender:` returns YES for **any** image post regardless of thread/content and ignores the thread ID for text matches. Only the anonymous `null` response has a fixture; the authenticated response shape is untested. |
| 9 | **Medium** | Posting forms | Live posting forms now include a hidden `__hash__` CSRF token (and optional `isManager`); the app never sends either. Unauthenticated POSTs return HTTP 200 with `<p class="error">…</p>`; the app still classifies responses by substring `"成功"` and reports anything else as "无法确认信息发送成功". Whether `__hash__` is enforced for API-style posting is unverified. |
| 10 | **Medium** | Cleartext legacy paths | `forum_list_url` (`http://www.my-realm.com/forums.php`) is still fetched on every forum refresh (plaintext HTTP), `CONFIGURATION_URL` is HTTP and stale, `popup_notification_link` is fetched at launch over HTTP, and `getCookieIfHungry` calls a legacy `/Home/Api/getCookie?deviceid=` with IDFV on `bt_isle_host`. `NSAllowsArbitraryLoads` is true. |
| 11 | **Low** | Upload / picker | Still uses deprecated `UIImagePickerController` + `ALAssetsLibrary` rather than `PHPickerViewController`; `upload_image_pixel_limit` (5,595,136) is dead configuration. The 2048 KB pipeline, format sniffing and GIF handling themselves are present. |
| 12 | **Low** | Docs / tests | `RemainReplies` was parsed then deliberately removed from the app (`cfeca712`); it is still in every non-empty list response. The old discovery doc's page-1-only Tips note, total-ReplyCount PO note, and "search page not usable" notes need the corrections in §2.9. |

---

## 2. Live API discovery (2026-12-31)

### 2.1 Hosts, transport and common behaviour

| Item | Observation |
| --- | --- |
| Primary base | `https://www.nmbxd1.com` (HTTP/2, `server: openresty`, `x-backend-server: hk8`) |
| Backup base | `https://api.nmb.best` — mirrors JSON routes under **both** `/api/...` and `/Api/...`; `/api/backupUrl` returns `["https://api.nmb.best"]`; subscription state is shared with primary (add on primary → visible on backup, `delFeed` on backup → gone on primary) |
| `www.nmbxd.com` | HTTP 301 (root redirects toward the canonical site); use `https://www.nmbxd1.com` |
| Transport | gzip-aware JSON; `content-type: application/json; charset=utf-8`; most responses keep `Cache-Control: no-store/no-cache` |
| Unauthenticated cookie header | Every request without a valid `userhash` gets `set-cookie: userhash=deleted; Max-Age=0` (and a `PHPSESSID`). This is normal, not an outage |
| Verb / header needs | No `appID`/`version` requirement was observed for any JSON read endpoint; all work with plain GET. GET and POST both work for `addFeed`/`delFeed`. `Accept-Language: zh-CN,zh;q=0.9` was not required in curl probes today |
| Envelope | Most error conditions use HTTP 200 + `{"success":false,"error":"…"}`. Exceptions: bare JSON string errors (§2.5), JSON string success/failure payloads for feed mutations, and `null` for anonymous `getLastPost` |

### 2.2 JSON endpoint catalog

Base: `https://www.nmbxd1.com/Api`. All results verified 2026-12-31 unless marked.

| Endpoint | Public? | Live result |
| --- | --- | --- |
| `GET /Api/getForumList` | yes | Array of 6 groups (`4 综合`, `1 亚文化`, `5 创作`, `3 游戏`, `8 生活`, `6 管理`), 62 entries = 61 forums + pseudo-forum `id: "-1"` `时间线` in group 4. Every regular forum field is a **string**. Fields: `id, fgroup, sort, name, showName, msg, interval, safe_mode, auto_delete, thread_count, permission_level, forum_fuse_id, createdAt, updateAt, status`. No `lock` field. `createdAt/updateAt` are `YYYY-MM-DD HH:mm:ss` (or `0000-00-00 00:00:00`); `status` is `"n"`. |
| `GET /Api/getTimelineList` | yes | Array of 7: `{id:int, name, display_name, notice, max_page:int}`. `max_page` = 20 for id 1, 30 for id 2, 20 for 3–7. Notice non-empty for id 1. |
| `GET /Api/showf?id=&page=` (also `/Api/showf/id/{fid}/page/{page}`) | yes | Array of 20 thread objects. Thread fields: `id:int, fid:int, ReplyCount:int, img:str, ext:str, now:str, user_hash:str, name:str, title:str, content:str, sage:int, admin:int, Hide:int, Replies:list (≤5 preview replies), RemainReplies:int`. `RemainReplies` is present only when `ReplyCount` exceeds the preview count (e.g. 7 replies → 2; 14 → 9) and equals `ReplyCount − len(Replies)`. Unknown forum → HTTP 200 bare JSON string `"该板块不存在"`. |
| `GET /Api/timeline?id=&page=` | ids 1, 3 yes; 2,4,5,6,7 gated | Array of 20 thread objects, same shape as `showf` (including `RemainReplies` and the preview `Replies`). Without a valid cookie, gated ids return HTTP 200 `{"success":false,"error":"必须登入领取饼干后才可以访问"}`. Unknown/missing id (0, 999) falls back to the default list (same as id 1). |
| `GET /Api/thread?id=&page=` (also `/Api/thread/id/{id}/page/{page}`) | yes | Thread object: root fields as above (without `RemainReplies`/`max_page`) + `Replies`. Full pages contain **19 real replies + 1 Tips pseudo-reply = 20 items**; page 1 of short threads has fewer real replies + Tips. Out-of-range page on a short thread (15 replies, page 2 / 999999) returns the root object with **only the Tips entry**. Unknown thread → HTTP 200 bare JSON string `"该串不存在"`. |
| `GET /Api/po?id=&page=` | yes | Same thread object shape, but **only OP replies** (matching root `user_hash`) + Tips. Page size 19 PO replies. **`ReplyCount` is the number of PO replies, not the whole-thread count.** Out-of-range PO page → root object with only Tips. Unknown thread → envelope `{"success":false,"error":"该串不存在"}`. |
| `GET /Api/ref?id=` (also `/Api/ref/id/{id}`) | yes | Single post object: `id, img, ext, now, user_hash, name, title, content, sage, status, admin` (no `fid`, `resto`, `Replies`). Unknown id → envelope `{"success":false,"error":"该串不存在"}`. |
| `GET /Api/feed?uuid=&page=` | yes (uuid is the secret) | Array of subscribed thread objects, **10 per page** (verified with 20 temporary subscriptions: page 1 = latest 10, page 2 = next 10). Item fields (all strings): `id, fid, img, ext, now, user_hash, name, email, title, content, admin` — **no `ReplyCount`, no `sage`, no `Hide`, no `Replies`**. Unknown uuid → `[]`. A weak/guessable uuid (e.g. `abc`) can return another user's live list — the UUID is the only credential. |
| `GET|POST /Api/addFeed?uuid=&tid=` | yes | JSON string `"订阅大成功→_→"`; idempotent for already-subscribed tid; non-existent thread → JSON string `"该串不存在"`; missing `tid` → HTTP 404 HTML. Works on backup and shares state. |
| `GET|POST /Api/delFeed?uuid=&tid=` | yes | JSON string `"取消订阅成功!"`; idempotent (did not reject a non-existent tid). |
| `GET /Api/getLastPost` | cookie | Anonymous/invalid cookie → HTTP 200 body `null` (+ `set-cookie: userhash=deleted`). Same on backup. Authenticated shape not captured. |
| `GET /Api/getCdnPath` | yes | `[{"url":"https://image.nmb.best/","rate":0.05},{"url":"https://image.nmb.best/","rate":0.95}]` (duplicate host, weighted). Both `/image/...` and `/thumb/...` on that host return 200 for a sample asset. |
| `GET /Api/backupUrl` | yes | `["https://api.nmb.best"]`. |
| `GET /Api/search` and `/Api/Search` | yes but broken | Both return HTTP 200 `{"success":false,"error":"error"}` on primary and backup. The website's own `/Forum/search.html` JS calls `/Api/Search?pageSize=20&cd=1&format=result&pageNo=1&q=…&forum=…&sortField=…&sortType=…` and expects an Elasticsearch-style `{timed_out, hits:{total, hits:[{_id,_source:{…}}]}}`; the page fails to load results. Old doc only documented `/Api/search?q=&pageNo=` and missed the capital-S web contract. |
| `GET /Api/getCookie` and `/Home/Api/getCookie` | yes | Return JSON string `"error"` without params (legacy device-cookie endpoint). |
| Aliases | yes | `/Home/Api/getForumList` and `/Home/Api/thread` return the same JSON as their `/Api` counterparts. |

#### PO `ReplyCount` evidence (the key semantic correction)

| Thread | `/Api/thread` `ReplyCount` | `/Api/po` `ReplyCount` | PO replies observed |
| --- | ---: | ---: | --- |
| 52752005 (all replies by OP `Admin`) | 7 | 7 | 7 (page 1 only) |
| 68923492 | 6001 | **1393** | 73 full pages × 19 + 6 = 1393 |
| 70017348 | 15 | **5** | 5 on page 1; page 2 only Tips |
| 68787797 | 36 | **6** | 6 |
| 70020362 | 5 | **1** | 1 |
| 70019873 (OP never replied) | 1 | **0** | 0; page 1 only Tips |

`Tips` pseudo-reply: `id: 9999999`, `user_hash: "Tips"`, `title: "Tips"`, `now: "2099-01-01 00:00:01"`,
`content: "(=ﾟωﾟ)=是不是冷场了，埋一下"`, no `fid`. It is included on **every** thread/PO page
(page 1, page 2, and out-of-range pages all had one), not just page 1, and is never counted in
`ReplyCount`.

### 2.3 Pagination, caps and out-of-range behaviour (anonymous probes)

All rows below were measured **without a valid `userhash` cookie**. Maintainer clarification:
the page-100 limit is cookie-dependent — a valid cookie can page much further on
`showf`/`thread`/`po`. The authenticated limit was not measured here.

| Endpoint | Page size | Anonymous (no/invalid cookie) behaviour | Evidence |
| --- | --- | --- | --- |
| `/Api/showf` | 20 threads | **Capped at page 100 for anonymous requests**: pages 100, 101, 200, 9999, 20000, 999999 all return the same 20 thread IDs (69900955 … 69897717) for forum 4, despite `thread_count=264740`; with a valid cookie, paging goes much further | forum 4 probes + maintainer correction |
| `/Api/timeline` | 20 threads | Clamped to `max_page` from `getTimelineList` (id 1: page 20 == page 21) | timeline probes |
| `/Api/thread` | 19 real replies (+1 Tips) | **Capped at page 100 for anonymous requests**: thread 68923492 has `ReplyCount=6001` (→ 316 pages at 19/page); pages 98/99 differ, page 100 = replies `69228544…69231560`, and anonymous pages 101–999999 repeat page 100; with a valid cookie these later pages are reachable. For short threads an out-of-range page (e.g. 70017348 page 2 or 999999) returns only Tips, not page 1 | thread probes + maintainer correction |
| `/Api/po` | 19 PO replies (+1 Tips) | Anonymous probes: page 74 of 68923492 has the final 6 PO replies, pages 75/100/999999 return only Tips. The same cookie-dependent page-100 limit is expected for PO but was not exercised with >1900 PO replies | po probes + maintainer correction |
| `/Api/feed` | **10 threads** | Not tested past page 3; stop when page returns `[]` | 20-subscription probe |

Consequences for clients:

- `page=999999` is **not** a cheap "count probe" for large threads: anonymously it returns the full
  page-100 payload (~10 KB); with a valid cookie it reaches the actual last page, also a full page
  payload, plus the root `ReplyCount`.
- `ReplyCount=0` is valid for `/Api/po` (OP has no replies) and should render an explicit empty PO
  state rather than page math.
- `showf` invalid page 0 is treated as page 1.

### 2.4 Response shapes / types

- `showf` / `timeline` / `thread` / `po` thread + reply fields are numbers for
  `id, fid, ReplyCount, sage, admin, Hide`, strings for everything else. `getForumList` and `feed`
  return numeric-looking values as **strings** (`"52752005"`, `"4"`, `"1"`).
- `showf`/`timeline` thread `Replies` preview holds up to 5 reply objects; `RemainReplies` is the
  remaining count (`ReplyCount - len(Replies)`) and is **absent** when there is no remainder.
- `thread` root has no `max_page`; compute pages from `ceil(ReplyCount / 19)`. With a valid
  cookie all pages can be requested; without a valid cookie the server repeats page 100 beyond
  page 100, so stop/dedupe on repeated pages (do not assume a global 100-page cap).
- `ref` includes `status` (observed `"n"` on `52752007`) and `sage`/`admin`.
- `feed` items lack `ReplyCount`, `sage`, `Hide`, `Replies`; `name`/`email`/`title` can be empty
  strings. `id`/`fid`/`admin` are strings.

### 2.5 Error formats (inconsistent)

| Endpoint / case | Live response |
| --- | --- |
| `timeline` gated id, `po` unknown thread, `ref` unknown id, `search` | `{"success":false,"error":"…"}` (HTTP 200) |
| `thread` unknown id, `showf` unknown forum | **bare JSON string** (`"该串不存在"`, `"该板块不存在"`), HTTP 200 |
| `addFeed` / `delFeed` | bare JSON string message (`"订阅大成功→_→"`, `"取消订阅成功!"`, `"该串不存在"`) — success and failure are distinguished by text |
| `getLastPost` anonymous | JSON `null` |
| `addFeed` missing `tid` | HTTP 404 HTML ThinkPHP page |
| HTML posting/account when unauthenticated / method wrong | HTTP **200** HTML ThinkPHP jump page with `<p class="error">…</p>` and JS redirect (not 302) |

### 2.6 HTML endpoints: posting and account/cookie flows

**Posting forms** (`/Home/Forum/doPostThread.html`, `/Home/Forum/doReplyThread.html`)

- Desktop forms are `multipart/form-data`; hidden `fid` (new thread) or `resto` (reply);
  fields `name`, `email`, `title` (maxlength 100), `content` (maxlength 10000), optional
  `isManager=true` (admin-only checkbox), `water=true` checkbox (checked by default), `image` file
  input, and a hidden **`__hash__`** CSRF token.
- Unauthenticated POST (empty content) returns HTTP 200 HTML:
  `<p class="error">未应用饼干，请在用户中心应用饼干</p>` with JS redirect to
  `/Member/User/Cookie/index.html`. GET on the posting URLs returns a ThinkPHP "非法访问" page.
- Mobile web has `/Home/Mobile/doPostThread.html` (same field layout) and `/Mobile`, `/m/f/<name>`,
  `/Mobile/timeline/id/<n>` HTML pages plus PWA manifest `/Public/pwa/nmbmobile.webmanifest`.

**Account / cookie HTML flows**

| Path | Without login session |
| --- | --- |
| `/Member/User/Index/login.html` (also `/Member` redirects/lands here) | HTTP 200 login page: `email`, `password`, `verify`, captcha `<img src="/Member/User/Index/verify.html">`, hidden `__hash__`; form `action="#" method="post"` |
| `/Member/User/Index/verify.html` (+ `?t=…`) | HTTP 200 `image/png` (~2.2 KB), session-bound captcha |
| `/Member/User/Cookie/index.html` | HTTP **200** HTML "并没有权限访问_(:з」∠)_" jump page linking `/Member/User/Index/login.html` |
| `/Member/User/Cookie/apply.html`, `/export/id/1.html`, `/switchTo/id/1.html`, `/delete/id/1.html` | Same HTTP **200** permission-denied jump page |
| `/Member/User/Index/sendRegister.html`, `/sendForgotPassword.html` | HTTP 200 HTML web forms (registration / password reset) |

No server-side "my posts" API exists. The website's `/Home/Forum/myPost.html` builds its list from
`localStorage` and `/Public/Js/h.desktop.js` calls `/Api/getLastPost` after posting and stores
returned posts locally (same approach as the app's `czzMyPostsManager`).

### 2.7 Other website routes observed

- `/Forum` (HTML index), `/Forum/timeline/id/<n>`, `/Forum/showf?id=<fid>`, `/t/<threadID>`,
  `/f/<forumName>`, `/Home/Forum/feed.html` (login page when no cookie).
- `/Forum/search.html?q=…` and `/Forum/searchIndex.html` exist; `/Public/Js/h.desktop.search.js`
  uses `/Api/Search?...` (capital S) and expects ES-style hits; currently returns
  `{"success":false,"error":"error"}`.
- `/Admin/Api/isManager` (200 JSON, web admin check), `/Home/Forum/ref?id=` (HTML reference),
  `/Home/Mobile/ref?id=` (HTML tooltip).
- `/Public/Js/{h.desktop.js, h.desktop.mypost.js, h.desktop.search.js, h.mobile.js}` were inspected;
  no additional JSON API routes beyond the above.

### 2.8 Legacy / auxiliary endpoints still referenced by the app

| URL in config/code | Live behaviour |
| --- | --- |
| `http://www.my-realm.com/forums.php?version=com.craig.ac-channel-browser-4.48.1&appID=A-Island-IOS-App` | HTTP 200 JSON **configuration array** (AC + BT) but stale old forum names/groups (e.g. AC 6 groups/61 forums: 综合 22, 二次元 11, 游戏 18 …). With `version=4.48` (no bundle prefix) it returns a flat 11-entry legacy forum list. Plain HTTP. |
| `http://my-realm.com/php/remote_configuration.php` | HTTP 200 stale config pointing at `adnmb.com` / `adnmb3.com`; `downloadSettings` is commented out in init so this is dormant unless called. Plain HTTP. |
| `http://nmb.ovear.info/nmb-notice.json`, `http://cover.acfunwiki.org/nmb-notice.json` | HTTP 200 launch-notice JSON (liveness passes); fetched at launch over plain HTTP in `czzSettingsCentre init`. |
| `http://civ.atwebpages.com/php/...` (`database_host`) | Legacy blacklist/notification/feedback backend; notification banner path is dormant; plain HTTP. |
| `https://www.nmbxd1.com/homepage` (`forum_list_detail_url`) | 404 |
| `https://www.nmbxd1.com/forum/get?forumName=…` | 200 empty body |
| `https://image.nmb.best/image/...`, `/thumb/...` | Work (200 image/jpeg) |

### 2.9 Corrections to the 2026-12-24 discovery doc

1. **PO `ReplyCount`**: was "still reflects total replies" — now equals the PO (OP-authored) reply
   count (§2.2). The old 52752005 fixture cannot reveal this because all its replies are by the OP.
2. **Tips pseudo-reply**: was "page 1 can include" — now appears on **every** thread/PO page,
   including out-of-range pages that contain only Tips.
3. **Pagination caps**: cookie-dependent — **anonymous/no-valid-cookie** requests on
   `showf`/`thread` (and presumably `po`) clamp at page 100, with pages beyond repeating page 100
   for showf/thread; with a valid `userhash` cookie, pages much further are allowed. Timeline
   clamps to `max_page`.
4. **Feed**: page size is **10**; item fields are all strings and omit `sage`/`Hide`/`Replies`/
   `ReplyCount`; page 2+ paging works; backup mirror shares feed state; a guessable UUID (`abc`)
   returned a non-empty live subscription list.
5. **Search**: the web front-end calls `/Api/Search` (capital S) with `pageSize`, `cd`,
   `format=result`, `pageNo`, `q`, `forum`, `sortField`, `sortType`, expects ES-style `hits`;
   both capitalization variants still return the error envelope.
6. **Forum metadata**: everything is a string; no `lock` key (live uses `status`); new fields
   `auto_delete`, `createdAt`, `updateAt`, `forum_fuse_id`, `safe_mode`, `thread_count`,
   `permission_level`, `interval`; `createdAt`/`updateAt` are formatted date strings.
7. **Errors**: some JSON endpoints return bare JSON string errors, not just the
   `{"success":false}` envelope.
8. **Account pages**: unauthenticated cookie endpoints return HTTP 200 ThinkPHP jump pages, not
   302 redirects; login page now carries hidden `__hash__`; posting forms now carry hidden
   `__hash__` and `isManager`.
9. **Mobile web**: `/Mobile`, `/m/f/...`, `/Mobile/timeline/id/N`, `/Home/Mobile/doPostThread.html`
   and a PWA manifest now exist alongside the desktop site.

---

## 3. Implementation gaps in current code

### P0 — correctness / user-visible failure

#### 3.1 Anonymous/invalid-cookie 100-page clamp and duplicate pages are not handled

- **Where:**
  - `CustomImageBoardViewer/czzThreadDownloader.m:300-301` computes
    `totalPages = ceil(ReplyCount / response_per_page)` (316 for `ReplyCount=6001`).
  - `CustomImageBoardViewer/czzThreadViewManager.m:382-384` repeats the same formula.
  - `CustomImageBoardViewer/czzThreadViewManager.m:328-333` returns `NSIntegerMax` for PO mode.
  - `CustomImageBoardViewer/czzHomeViewManager.m:350-353` returns `totalPages`; for forum lists
    `czzThreadDownloader.threadListProcessed:` reports `total:INT32_MAX`
    (`czzThreadDownloader.m:288-297`), so there is effectively no cap.
  - `CustomImageBoardViewer/czzMassiveThreadDownloader.m:68-80` keeps fetching until
    `pageNumber >= totalPages` with no dedupe.
- **What happens live:** *without a valid `userhash` cookie* (logged out, expired or rejected
  cookie), pages above 100 return page 100 again. The app appends that page each time (no
  thread/reply ID dedupe), duplicating up to 216 pages for a 6001-reply thread, or continuing
  forever for `showf` page loading (same last 20 threads appended repeatedly). **With a valid
  cookie those later pages are real** and must not be capped at 100.
- **Also:** interactive `loadMoreThreads:` uses `realThreadCount >= 19` to advance, which stays
  true on the repeated page, so scrolling never ends.
- **Suggested:** never hard-cap authenticated paging at 100. Dedupe appended threads/replies by ID
  and detect repeated-page signatures (same thread IDs / reply IDs) to stop; treat a repeated page
  in the anonymous state as end-of-list and surface the expired/missing-cookie state rather than
  appending duplicates. If the cookie is known to be missing/invalid, page 100 is the effective
  anonymous limit.

#### 3.2 PO mode built on the outdated `ReplyCount` assumption

- `CustomImageBoardViewer/czzMassiveThreadDownloader.m:55-66`: comment claims PO `ReplyCount`
  reflects the whole thread; `reachedPOEnd = realReplyCount < 19` hard-codes 19 instead of
  `settingCentre.response_per_page`. With live semantics (`ReplyCount` = PO replies), `totalPages`
  from `czzThreadDownloader.m:300` is already the exact PO page count; the early-stop heuristic
  can stop on a legitimately short page that isn't the last (e.g. deleted replies) and is
  unnecessary when using the count.
- `CustomImageBoardViewer/czzThreadViewController.m:432-438`: hides total PO pages ("PO 第 N 页")
  based on the stale comment; now `page/totalPages` is meaningful.
- `CustomImageBoardViewer/czzThreadViewManager.m:328-333`: returns `NSIntegerMax` for the same
  stale reason, allowing jump-to-page requests far beyond the end.
- `CustomImageBoardViewer/czzThreadViewController.m:667-677`: read-progress updates are skipped
  entirely in PO mode, so reading a subscribed thread in PO mode never decreases unread count.
- **Zero-PO-reply edge case:** `/Api/po` returns `ReplyCount=0` with only Tips. After filtering,
  the page is empty; `totalPages` is 0; `czzThreadViewManager.m:336-341` reloads the same page
  when `realThreadCount < response_per_page`. There is no "no PO replies" empty state.

#### 3.3 Inconsistent JSON error shapes cause lost messages

- Live `thread?id=<unknown>` and `showf?id=<unknown>` return bare JSON strings (HTTP 200), while
  `po`/`ref` return the envelope. `czzAPIClient JSONObjectFromData:` accepts any JSON fragment
  (including strings) as valid, so:
  - `czzJSONProcessor processThreadListFromData:` falls into
    `Unexpected parsed object type: __NSCFString` (`czzJSONProcessor.m:92-95`);
  - `processSubThreadFromData:` reports `Expected a thread object` (`czzJSONProcessor.m:110-125`);
  - `czzThread fetchThreadWithID:` reports `引用内容格式错误` (`czzThread.m:179-183`).
- The actual server message (`该板块不存在` / `该串不存在`) is discarded and English/internal error
  text can surface to users.
- **Suggested:** teach `JSONObjectFromData:`/processors to recognise a top-level NSString as a
  server error (except explicitly for `addFeed`/`delFeed`, whose callers expect a string result).

#### 3.4 Account auth-failure detection is wrong on live HTTP 200 pages

- `CustomImageBoardViewer/czzAccountClient.m:207-228` `loginResponseIndicatesSuccess:` returns YES
  when `location` (the response URL path) contains `/member/user/cookie`. Since unauthenticated
  `/Member/User/Cookie/index.html` returns HTTP 200 at that same URL with a permission-denied page,
  `fetchCookieListWithCompletion:` (`czzAccountClient.m:409-430`) sees `loginResponseIndicatesSuccess == YES`
  and returns `@[]` + `nil` error instead of `需要先登录账号`.
- `CustomImageBoardViewer/czzAccountClient.m:455-463` `switchToCookieWithID:` treats any HTTP
  2xx/3xx as success; the live unauthenticated endpoint returns HTTP 200 with "并没有权限访问" →
  false "已切换服务器端饼干" (and the UI then adds the local cookie after export succeeded, export
  fails earlier in that path, but the false success can still be triggered when session expires
  between export and switch).
- **Suggested:** detect the permission page body/redirect link (`并没有权限访问`,
  `/Member/User/Index/login.html`), do not infer success from status code or path alone.

### P1 — medium / reliability / UX

#### 3.5 Feed constraints and probe cost

- `czzSubscriptionManager.m:17,1015-1025` caps feed refresh at 20 pages; live feed page size is
  **10**, so subscriptions beyond ~200 are silently ignored.
- No `ReplyCount` in feed items (`nmbxd1-feed-sample.json` already noted this); the app probes
  `/Api/thread?id=&page=999999` per thread (`czzSubscriptionManager.m:1134-1150`). Anonymous
  callers are clamped to page 100; authenticated callers reach the actual last page. Either way
  the response is a full page (~10 KB) per thread, 3 probes at a time. Works for the count but is
  expensive; consider a lighter path if the server adds one, or parse `ReplyCount` from the
  response without decoding replies and increase backoff/caching.
- Subscription refresh/mutations use **GET** (`addFeed`/`delFeed` via `GETJSONPath`,
  `czzSubscriptionManager.m:1229-1290`); the server accepts GET, but the UUID and tid land in
  URLs/logs and GET-with-side-effects can be retried/cached by intermediaries.
- The live server accepts any UUID string; the app's 32-hex UUID and Keychain storage are good, but
  note a weak UUID (observed `abc`) maps to an existing list. Any import path that accepts short
  UUIDs (`normalizedUUIDString:` allows 8–64 chars, `czzSubscriptionManager.m:204-218`) is weaker
  than generated 32-hex; consider requiring ≥16–32 chars for imports.

#### 3.6 Forum metadata parsing & stale fallbacks

- `CustomImageBoardViewer/czzForum.m:19-30`: `lock` read from `lock` (absent in live); live uses
  `status` (`"n"`), never read. `MoreInfo` (`czzMoreInfoViewController.m:218-224`) therefore
  always shows "公开版块". `createdAt`/`updatedAt` are live strings (`2011-10-21 15:48:43`) but
  code parses as epoch-ms and divides by 1000 → 1970-01-20-ish dates if ever displayed.
  `forum_fuse_id` is not parsed at all.
- `default_forums.json` AC fallback has 70 forums vs 62 live: missing 10 current forums (53 婆罗门一,
  102 战锤, 94 铁道厨, 57 创作茶水间, 91 规则怪谈, 27 AI, 68 鹰角游戏, 47 米哈游, 62 露营, 60 百脑汇)
  plus `-1 时间线`, has 19 obsolete entries (125 旅行, 114 询问3, 40 猫版, 101 虚拟偶像, 99 国漫,
  87 轻小说, 72 DNF, 107 Steam, 24 索尼, 119 彩虹六号, 38 口袋妖怪, 86 战争雷霆, 51 WOT,
  108 辐射, 29 AC大逃杀, 16 AKB, 100 SNH48, 13 COSPLAY, 55 声优), and 20 names differ
  (e.g. 98 姐妹1 → DANGER_U, 17 创意 → 绘画, 19 小说 → 故事, 14 动画 → 动画综合).
- The legacy `forums.php` snapshot fetched in `czzForumManager.m:57-90` is equally stale; it is
  plaintext HTTP and is used as fallback for BT users and if `/Api/getForumList` fails.

#### 3.7 Backup-failover gaps with cookies and per-request scope

- `czzACTokenUtil` creates `userhash` host-only for `www.nmbxd1.com`; `czzAPIClient`
  `backupURLForPrimaryURL:` (`czzAPIClient.m:226-250`) rewrites to `api.nmb.best`, which will not
  receive that cookie. `LatestResponseDownloader`/`czzThreadDownloader` retry gated timelines on
  the backup and will get the login-gate envelope.
- `czzTimelineManager requiresLoginForTimelineID:` (`czzTimelineManager.m:38-41`) hard-codes
  2/4/5/6/7. Today it matches live, but the UI will silently mislabel if the server changes gating;
  derive it from the server response. The label "需登录" is also misleading — the gate is satisfied
  by having a valid `userhash` cookie (import/QR or account login), not necessarily by an account
  session.
- `czzAPIClient GETJSONPath:` (`czzAPIClient.m:318-410`) fails over across cached backup hosts,
  but `czzThreadDownloader handleDownloadOf:` (`czzThreadDownloader.m:233-252`) and
  `czzThread fetchThreadWithID:` (`czzThread.m:120-200`) only try the **first** backup host once.
  `GETJSONPath` also returns the original primary task; cancelling it after failover does not
  cancel the in-flight backup task (callers rely on generation guards).
- `czzMyPostsManager fetchLastPostWithCompletion:` uses `backup:NO` (`czzMyPostsManager.m:212`),
  so `getLastPost` has no failover.
- `czzURLDownloader` (`czzURLDownloader.m:74-83`) and `GETJSONPath` send no `Accept-Language`;
  only `czzPostSender`, `czzAccountClient` and `czzThread fetchThreadWithID:` add it. If the front
  proxy throttles/503s requests without it, list/thread/timeline downloads are the exposed paths.

#### 3.8 `getLastPost` confirmation / "my posts" gaps

- `czzMyPostsManager confirmPostSender:` (`czzMyPostsManager.m:261-285`) makes one immediate
  `getLastPost` request on HTML-post success; no retry/poll if the server's last-post view lags or
  transiently fails. A failed confirmation just drops the post from local history.
- `lastPostJSON:matchesPostSender:` (`czzMyPostsManager.m:168-187`) returns **YES for every image
  post** once the cookie has any last post (`return postSender.imgData != nil`), and never checks
  the parent thread ID. A prior/concurrent image post or identical content in another thread can be
  mis-recorded as the new post.
- `postFromJSONDictionary:parentThreadID:` (`czzMyPostsManager.m:138-165`) guesses `parent`/`resto`
  fields. Only the anonymous `null` `getLastPost` response is captured in `api-fixtures/`; the
  authenticated response object has not been verified against this parser.

#### 3.9 Posting form contract incomplete (verify with a logged-in account)

- Live desktop/mobile posting forms include hidden `__hash__` CSRF tokens (plus optional
  `isManager`). `czzPost.makeRequestBody` sends only `fid`/`resto`, optional `access_token`,
  `name`, `email`, `title`, `content`, `water` (image only) and `image`; no `__hash__`. Whether
  the server enforces `__hash__` for API-style clients is unverified.
- `czzPostSender` passes every HTTP 200 response to the delegate as `completedPosting:YES`;
  `czzPostSenderManager.m:115-150` only checks for the substring `成功` (and the sensitive
  keyword). Live failure responses are HTTP 200 HTML with `<p class="error">…</p>` (observed
  `未应用饼干，请在用户中心应用饼干`). The code shows a "无法确认信息发送成功" severe warning rather
  than parsing `<p class="error">`/`<p class="success">`; a success page without the literal
  `成功` (e.g. redirect to `/t/<id>`) would be misclassified the same way. `lastFailedPostSender`
  is not set for HTTP-200 error pages (only `severeWarnedPostSender` is), so retry semantics differ
  from genuine network/HTTP failures.
- Current working tree (uncommitted at review time) changed text-only posts to multipart bodies
  too and added a 500-character client cap (`kCzzMaxPostContentLength = 500`,
  `czzPost.m:11,89-92`), while the live form allows `content` up to 10000 characters. Re-check the
  intended limit before shipping.

### P2 — hardening / deliberate omissions / cleanup

#### 3.10 Legacy plaintext network calls

- `czzSettingsCentre.h:13` `CONFIGURATION_URL` is `http://my-realm.com/php/remote_configuration.php`
  and its response still points at `adnmb.com`/`adnmb3.com`. Init has `[self downloadSettings]`
  commented out (`czzSettingsCentre.m:124`), so remote config is not applied at launch today, but
  the code path remains and is HTTP-only.
- `czzForumManager.m:57-90` still downloads `http://www.my-realm.com/forums.php` on every forum
  refresh (in parallel with the HTTPS `/Api/getForumList` call) and feeds the result into the
  shared `completionHandler`. Plaintext, stale names, and a race on which source finishes first.
- `czzSettingsCentre.m:127-138` fetches `popup_notification_link` at init; default AC config uses
  `http://nmb.ovear.info/nmb-notice.json` (plaintext). Both notice hosts returned 200 today.
- `czzCookieManager.m:74,90-100` `getCookieIfHungry` runs when no cookie is present and calls
  `bt_isle_host` (`https://tnmb.org`) `/Home/Api/getCookie?deviceid=<IDFV>`, a legacy endpoint not
  part of X岛's current API (`/Api/getCookie` and `/Home/Api/getCookie` on nmbxd1 return `"error"`).
  It sends the device identifier to a non-X岛 host for a feature the current server no longer supports.
- `NSAppTransportSecurity.NSAllowsArbitraryLoads = true` in `CustomImageBoardViewer-Info.plist`
  permits all of the above.

#### 3.11 `RemainReplies` is intentionally unused

- Live `showf`/`timeline` responses still include `RemainReplies` (when `ReplyCount > preview
  count`). It was parsed in `df80aa18` then removed with the card label in `cfeca712`
  ("did not make sense to the user"). Document this as intentional so future reviews do not re-add
  it as a missing parser.

#### 3.12 Upload / picker

- `czzImageUploadPreparer` implements 2048×1024-byte limit, magic-byte sniffing, PNG/JPEG metadata
  strip, GIF passthrough or rejection, and WebP/BMP/TIFF/HEIC/AVIF → PNG conversion.
- `czzPostViewController` still uses `UIImagePickerController` + `ALAssetsLibrary`
  (`czzPostViewController.m:1744+`, picker setup around 1368) rather than `PHPickerViewController`.
- `upload_image_pixel_limit` (5,595,136) is set/read from config but never used for upload
  decisions (grep shows only declaration/assignment).

#### 3.13 Other API-adjacent omissions

- Search is not implemented in the app and cannot be: `/Api/Search` (capital S, with the web
  parameters) and `/Api/search` both return error envelopes. The website's own search page is
  broken too. Keep search out of scope until backend works, but the real web contract
  (Elasticsearch-style `hits`) is now documented in §2.2/§2.9.
- Registration / forgot-password flows (`/Member/User/Index/sendRegister.html`,
  `sendForgotPassword.html`) are not implemented in the app; login page links to both.
- No server-side "my posts" or "notifications" JSON endpoint exists; notification banner code
  still points at the legacy `database_host` (`http://civ.atwebpages.com/`) and is dormant.
- `feed` has no unread-count API; the app's design (probe `thread` count + local last-seen) is the
  only workable approach, but see the cost/page-clamp issues in §3.5.

---

## 4. Suggested follow-ups (not implemented in this review)

1. Add repeated-page detection and ID-based dedupe/dedupe-stop for `showf`/`thread`/`po`. Do not
   apply a global 100-page cap: with a valid `userhash` cookie the server pages much further. Only
   when the cookie is missing/invalid is page 100 the effective anonymous limit; surface that state
   instead of appending duplicates.
2. Correct PO handling: trust `po.ReplyCount` as PO total, show `page/ceil(ReplyCount / 19)`
   (bounded by the same cookie-dependent behaviour, not a hard 100), handle `ReplyCount == 0`
   explicitly, restore read-progress updates in PO mode.
3. Make JSON error parsing accept bare string errors and surface them; keep string payload
   semantics only for `addFeed`/`delFeed`.
4. Fix account client auth checks using the permission-page markers and add unit tests using the
   live unauthenticated HTML probes (captured as fixtures).
5. Harden confirmation: retry `getLastPost` with backoff, require thread/content match for image
   posts, and capture one authenticated response (redacted) to pin the parser.
6. Update fallback config/forum data; remove or retire HTTP legacy calls (`forum_list_url`,
   `CONFIGURATION_URL`, notice URLs, `getCookieIfHungry`); require HTTPS for all API/config hosts.
7. Update `api-fixtures/manifest.json` + `liveness_check.py`: use a thread whose OP replies are a
   strict subset for the PO fixture, add `RemainReplies`/tips-on-page-2/duplicate-page checks that
   account for the cookie-dependent clamp, and add bare-string error fixtures for `showf`/`thread`.
