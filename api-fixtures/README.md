# API fixtures & liveness check

> For the latest live contract, findings and implementation gaps, see
> `API-DISCOVERY-2026-12-31.md` (supersedes `API-DISCOVERY-2026-12-24.md` where they differ).

This folder holds live responses from the public endpoints the app talks to, captured so development,
tests and debugging can run against a stable sample instead of hitting `nmbxd1.com` (and the legacy
notice/forum hosts) on every run.

- **Captured:** 2026-12-23 (original 14 endpoints, branch `feature/ui-uplift-implementation`,
  app identity `appID=A-Island-IOS-App`, `version=com.craig.ac-channel-browser-4.45`) and
  2026-12-24 (new endpoints: timelines, PO, subscriptions, backup API, last-post, search error).
- **Contents:** `manifest.json` describes every endpoint (URL, file, HTTP status, content type,
  byte count, SHA-256, capture time, whether it is critical for liveness, and a semantic check id).
  `responses/` contains the raw JSON bodies; `samples/` holds a captured non-empty feed item example.
- **Privacy:** no cookies, tokens, device IDs or authenticated requests are stored. The endpoints are
  public. Note `nmbxd1.com` answers *any* request carrying a synthetic `userhash` cookie with
  `set-cookie: userhash=deleted; Max-Age=0`, so the fixtures (and the app's cookie handling) must not
  treat a deleted cookie as a server outage.

## What was captured

| Fixture | Endpoint | Purpose |
| --- | --- | --- |
| `responses/nmbxd1-getForumList.json` | `https://www.nmbxd1.com/Api/getForumList` | Forum index (includes 综合版1, id 4) |
| `responses/nmbxd1-showf-4-page1.json`, `-page2.json` | `https://www.nmbxd1.com/Api/showf/id/4/page/{1,2}` | Home thread list pages |
| `responses/nmbxd1-thread-52752005-page1.json` | `https://www.nmbxd1.com/Api/thread/id/52752005/page/1` | Pinned thread content (OP + 8 replies) |
| `responses/nmbxd1-ref-52752005.json` | `https://www.nmbxd1.com/Api/ref/id/52752005` | Quote-reference response for the pinned thread |
| `responses/nmbxd1-thread-69979737-page{1,2,3}.json`, `nmbxd1-ref-69979737.json` | `.../Api/thread/id/69979737/page/{1,2,3}`, `.../Api/ref/id/69979737` | Richer sample thread (3 pages, 45 replies, quoted replies); **optional** because a normal thread can rotate or be deleted |
| `responses/nmbxd1-timeline.json` | `https://www.nmbxd1.com/Api/timeline` | Timeline / latest responses feed |
| `responses/nmbxd1-getCdnPath.json` | `https://www.nmbxd1.com/Api/getCdnPath` | CDN host weights used by `ImageCDNConfiguration` |
| `responses/my-realm-forums.json` | `http://www.my-realm.com/forums.php?version=...&appID=...` | Legacy forum list configuration; **optional** |
| `responses/notice-nmb-ovear.json`, `notice-cover-acfunwiki.json` | `http://nmb.ovear.info/nmb-notice.json`, `http://cover.acfunwiki.org/nmb-notice.json` | Launch notice payloads; **optional** |
| `responses/nmbxd1-getTimelineList.json` | `https://www.nmbxd1.com/Api/getTimelineList` | The 7 timeline descriptors (`id`, `name`, `display_name`, `notice`, `max_page`) |
| `responses/nmbxd1-timeline-line1-page1.json` | `https://www.nmbxd1.com/Api/timeline?id=1&page=1` | Timeline via the query-style `id` route |
| `responses/nmbxd1-po-52752005-page1.json` | `https://www.nmbxd1.com/Api/po?id=52752005&page=1` | Server-side PO filter response shape |
| `responses/nmbxd1-feed-empty.json` + `samples/nmbxd1-feed-sample.json` | `https://www.nmbxd1.com/Api/feed?uuid=...&page=1` | Empty subscription list in liveness; feed item shape (no `ReplyCount`) in `samples/` |
| `responses/nmbxd1-backupUrl.json` + `nmb-best-getForumList.json` | `https://www.nmbxd1.com/Api/backupUrl`, `https://api.nmb.best/api/getForumList` | Backup API discovery and mirror contract; mirror is optional |
| `responses/nmbxd1-getLastPost-anonymous.json` | `https://www.nmbxd1.com/Api/getLastPost` | Cookie-less response (`null`): documents that this endpoint requires auth |
| `responses/nmbxd1-search-error.json` | `https://www.nmbxd1.com/Api/search?q=test&pageNo=1` | Current broken-search error envelope; optional (a warning means it changed) |
| `responses/nmbxd1-timeline-line7-login-gate.json` | `https://www.nmbxd1.com/Api/timeline?id=7&page=1` | Login-gated timeline error envelope; optional |

The `nmbxd1` URLs include the query suffix the app appends in `czzURLDownloader`
(`?&appID=A-Island-IOS-App&version=com.craig.ac-channel-browser-4.45`).

## Using the fixtures for development

- The test target's `Threads.json` and `ThreadContent.json` resources are refreshed from
  `nmbxd1-showf-4-page1.json` and `nmbxd1-thread-52752005-page1.json`; `czzThreadTest` parses the
  current API shape (thread list array; thread object with a `Replies` array) from them, so the test
  runs offline and deterministic.
- When adding new parsers or debugging a payload, load the matching file in
  `api-fixtures/responses/` (or copy it into a scratch server) rather than relying on live content.
- If you really need a live check during development, use the liveness script below.

## Liveness + contract check

Run from the repo root (needs network access):

```sh
python3 api-fixtures/liveness_check.py
```

For every endpoint in `manifest.json` it:

1. fetches the live URL (no cookies; gzip-aware; 25 s timeout by default),
2. requires HTTP 2xx and a JSON body,
3. compares the live JSON **structure** against the saved baseline (object keys present, same
   JSON types, arrays that were non-empty stay non-empty), ignoring dynamic values/counts,
4. runs endpoint-specific semantic checks: forum index still contains 综合版1 (id 4), thread lists
   have the required fields, thread pages contain a non-empty `Replies` list with reply objects,
   CDN entries have `url` + numeric `rate`, notices have `content` + `enable`, timeline lists have
   `id`/`name`/`notice`/`max_page`, feed responses are arrays, backup URLs are http(s) strings,
   last-post is nullable/object, and error-envelope fixtures keep `success=false` + `error`.

Exit code is `0` when every **critical** endpoint passes; failures on `critical: false` endpoints
(legacy hosts, rotating sample threads) are printed as `WARN` and do not fail the run.

Useful flags:

```sh
python3 api-fixtures/liveness_check.py --list                  # show endpoints + critical flags
python3 api-fixtures/liveness_check.py --only thread_52752005_page_1
python3 api-fixtures/liveness_check.py --refresh               # re-fetch and overwrite fixtures
python3 api-fixtures/liveness_check.py --timeout 30
```

`--refresh` rewrites `responses/*.json` and updates the manifest's `captured_at`, `status`,
`content_type`, `bytes`, `sha256` and `captured_at`. After refreshing, run the check once more and
commit the refreshed fixtures together with the manifest.

### Notes / limitations

- The liveness check validates *contract shape*, not exact content. Thread lists, reply text and
  timestamps change constantly.
- The pinned thread `52752005` (Admin's 综合版1 welcome post) is the stable thread fixture. The
  `69979737` sample thread is warning-only because normal threads rotate or get deleted.
- Forum id `4` is 综合版1 in the current forum index; if the server renames or renumbers forums the
  semantic check will flag it.
- The server's `set-cookie: userhash=deleted` response to unauthenticated/synthetic requests is
  expected and is not stored.
- Posting and account/cookie flows are HTML form endpoints (`Home/Forum/doPostThread.html`,
  `doReplyThread.html`, `Member/User/...`); they are documented in `API-DISCOVERY-2026-12-24.md`
  and are not captured here because they require session auth, captcha or mutating requests.
- A subscription feed is keyed by a client-chosen UUID. Liveness only checks an empty list with a
  fixed unused UUID; `samples/nmbxd1-feed-sample.json` was captured with a temporary UUID and the
  tentative subscription was removed afterwards.
