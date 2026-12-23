# X岛 4.45 — New build vs. UI uplift mock (side-by-side review)

> **Status update:** this is the baseline review at `d451a7cd`. Round-2 review is
> [`round-2/REVIEW.md`](round-2/REVIEW.md); final round-3 verification is
> [`round-3/REVIEW.md`](round-3/REVIEW.md) / [`round-3/index.html`](round-3/index.html). The
> step-by-step log and re-capture playbook are in [`MEMORY.md`](MEMORY.md).

**Date:** 2026-12-23
**Build reviewed:** `feature/ui-uplift-implementation` @ `d451a7cd`, Debug configuration
**Device:** iPhone 17 Pro simulator, iOS 26.4.1, 402 × 874 pt, 3× (captures are 1206 × 2622 px)
**Screens:** 33 states (all mockup cards in `ui-uplift/mockups.js`)

Open `index.html` in this folder for the visual side-by-side comparison. Mock images were rendered
from the same `mockups.js` / `styles.css` / SVG sprite at the same 402 × 874 @3× size, so every pair
is pixel-comparable.

## How the captures were made

- A **temporary in-app tour harness** (built in a `/tmp` copy of the repo, not committed) drove the
  real view controllers in the app host. For each screen it wrote a marker file into the app's
  Documents container; a host watcher took `xcrun simctl io screenshot`, acknowledged, and the
  harness moved on. Light/dark shots were switched with `xcrun simctl ui appearance`.
- **Seeded local state:** one current cookie + one archived cookie (via
  `czzCookieManager.setACCookie:forURL:`), 4 markers (pending / highlighted / blocked),
  2 drafts, 3 favourites + 3 history rows, and 5 image assets copied into the app's
  `Library/Images` + `Library/Thumbnails` cache.
- **Live data:** forum list, home feed and thread replies came from the live `nmbxd1.com` API in
  the simulator; the thread captured for screens 05–07/35 was a 746-reply, 40-page thread.
- **Synthetic / forced states for capture:** launch notice payload, report target, cookie detail
  value, QR share value, More info, debug settings.
- Mocks were rendered with headless Chrome from `ui-uplift/mockups.js?…` using the same sprite and
  `styles.css`; screenshots are 1206 × 2622 px like the simulator captures.
- The simulator was shut down after the run. The harness and its `/tmp` copy are not part of the
  repo; the artifacts in this folder are uncommitted.

## Verdict at a glance

| Result | Count | Screens |
| --- | --- | --- |
| Clean matches | 13 | 01, 08, 09, 11, 12, 19, 20, 21, 24, 26, 27, 29, 33 |
| Minor copy/layout deltas (acceptable or polish) | 11 | 02, 04, 14, 15, 16, 17, 23, 28, 30, 32, 34 |
| Visible defects / mismatches to fix | 7 | 03, 05, 06, 07, 10, 13, 35 (thread issues shared) |
| State could not be verified as mocked | 2 | 18 (cookie count), 25 (cookie manager) |

The overall design direction is clearly in place: warm-paper canvas, white surfaces, reserved
signal-orange accent on primary actions/badges, 16pt feed body with 1.5-ish line rhythm, rounded
image cards, OP tint + PO pills, hairline-separated replies with accent-soft `>>No.` quote tokens,
labeled bottom toolbars, grabber sheets, inset grouped settings with accent switches, live counts,
and a proper layered graphite dark palette. Strongest matches: launch notice, mini thread, photo
browser, emoji picker, text size, theme, cookie detail, QR share, image downloads, More info, custom
forum manager and both dark appearances.

## Findings that should be fixed

### F1 — Global navigation styling never applies (root cause: Swift class lookup)

**Evidence:** every nav-bar action button renders in the default system blue (Home's menu/info
icons, composer 发送, debug/edit buttons), and nav bars use UIKit's default appearance instead of
the designed ink/accent tint and custom title styling. Mock expects ink-neutral bar items and an
accent 发送.

**Cause:** `CustomImageBoardViewer/UINavigationController+Util.m:16` looks up
`NSClassFromString(@"CIVStyle")`. `CIVStyle` is a Swift class exposed to Objective-C under its
module-qualified runtime name (`CustomImageBoardViewer.CIVStyle` / `_TtC…`), so the lookup returns
nil and `CIVStyle.configureWithLargeTitleNavigationController:` is never called. Every screen is
affected (`czzNavigationController`, `CustomAppearanceNavigationController` both call
`applyAppearance`).

**Suggested fix:** annotate the Swift class `@objc(CIVStyle)` (or add a module-qualified fallback in
the ObjC lookup), then verify: note `CIVStyle` currently sets `navigationBar.tintColor = accent`,
which would turn Home's neutral menu/info icons orange — set neutral bar items explicitly to
`CIVPalette.ink()` (and keep accent for primary actions like 发送) to match the mock.

### F2 — `CIVTextField` placeholders are clipped to a sliver

**Evidence:** `debug-settings.png` (search field shows only a 2–3 px high dash where "筛选配置项"
should be), `post-new.png` / `post-reply.png` (name/email placeholders clipped), `forums-menu.png`
(drawer search placeholder clipped). Full-resolution crop:
`screenshots/debug-settings.png` at y≈1400–1520.

**Cause:** `CustomImageBoardViewer/CIVDesignSystem.swift` (`CIVTextField`) overrides
`textRect(forBounds:)`, `editingRect(forBounds:)` and `placeholderRect(forBounds:)` by insetting
`super`'s rect with `UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)`. On iOS 26
`super`'s rect is already vertically tight (~24 pt), so the extra 20 pt vertical inset leaves ~4 pt
and clips the text. Typed text in these fields is likely clipped the same way — verify search
filtering input.

**Suggested fix:** stop applying vertical insets to `super`'s rect (use the super rect, or inset the
field bounds horizontally to account for the left icon); keep the 44 pt minimum height.

### F3 — Thread bottom toolbar page counter is clipped off the right edge

**Evidence:** `thread-detail.png`, `thread-replies.png`, `thread-load-more.png`, `thread-dark.png`:
the bottom-right `CIVPageButton` shows only a peach circle with the chevron and a fragment of the
page text ("/ 4…"), cut by the screen edge. Mock shows a readable "1 / 7" pill.

**Cause:** `CIVPageButton` in a `UIBarButtonItem` custom view on the iOS 26 toolbar
(`czzThreadViewController.m` `buildToolbarItems`). The configuration-based button's intrinsic width
(title + chevron + insets) is wider than the wrapper allows, so it overflows past the trailing edge.

**Suggested fix:** constrain the button to an explicit compact width/size, or use a
`CIVToolbarButton`-style fixed-width view for the counter; verify on iOS 26 that the pill ends
inside the toolbar safe area.

### F4 — Thread nav title falls back to "串详情" instead of the forum name

**Evidence:** every thread capture shows `< 串详情` in the nav bar; the mock shows `综合版1` with
subtitle `No.… · N 条回复`. `czzThreadViewController.m` `updateNavigationTitle` uses
`threadViewManager.forum.name` and falls back to `@"串详情"`; `commonInit` creates the manager with
`andForum:nil`, so threads opened from Home always fall back.

**Suggested fix:** resolve the forum from `parentThread.fid` via `czzForumManager` (the same lookup
already used by the cell footers and mini-thread), or pass the Home forum into the pushed
controller.

### F5 — Quick-scroll capsule overlaps the bottom tab bar

**Evidence:** `home-quick-scroll.png`: the 顶部/底部 capsule sits on top of the 收藏/跳页/发帖/设置
bar, hiding labels. Mock floats the capsule clearly above the tab bar.

**Cause:** `czzOnScreenCommandViewController.m` `updateVerticalFrame` uses
`bounds.height - size.height - insets.bottom - 10` (y ≈ 760–808 on 852 pt), which is inside the
floating tab bar. Mock keeps 16–20 pt separation above it.

**Suggested fix:** anchor the capsule above the bottom bar height (or to
`view.safeAreaLayoutGuide.bottomAnchor` minus tab-bar height), and keep it clear of the image
queue FAB.

### F6 — Cookie manager: empty state captured, plus duplicate primary CTA

**Evidence:** `cookie-manager.png` shows "还没有饼干" even though the harness seeded a current
cookie first via `czzCookieManager.setACCookie:forURL:` (settings tools also shows
`饼干管理器 0 个`). Either the capture seed did not reach `NSHTTPCookieStorage` for the active host
or the cookie persistence path has a bug — needs a manual "扫描 → 确认 → 启用并保存 → 饼干管理器"
pass to verify.

Independent of seeding, the captured empty state renders **two identical primary buttons**
("扫描 / 导入饼干" in the footer and again inside the empty state), which the mock does not do.

**Suggested fix:** when `cookiesDataSource.count == 0`, hide the footer action (or hide the
empty-state action) and keep one primary CTA; verify the seeded current-cookie list afterwards.

### F7 — Extra floating controls overlap thread content and the load-more footer

**Evidence:** in all thread captures two orange circular FABs (image queue with photo icon, and the
one-tap "download all" arrow) float over the reply text and the load-more footer area. Neither
appears in the mock (thread screens only show the bottom toolbar; the image-queue affordance is a
Home element in mock 02).

**Suggested fix (design decision):** hide the image-queue FAB on Thread detail, or dock the
download control into the toolbar so it does not cover replies or the 加载下一页 button.

### F8 — Composer polish / copy deltas

- **Nav copy:** New-thread title is `新内容` (mock `发布新串`); reply title is `回复:6960504`
  (mock `回复 #69968010`); composers and the report screen have no forum/thread subtitle
  (mock `综合版1` / `综合版1 · No.…`). Align strings if the mock copy is authoritative.
- **发送 button:** renders system blue — covered by F1.
- **New-thread hint** "支持引用串号、插入图片与表情" is partly covered by the keyboard accessory bar;
  add bottom padding above the accessory when the keyboard is up.
- **Image slot:** capture shows the empty "添加图片" tile (correct per the single-image product rule
  when nothing is picked); the mock shows the picked-image preview state. Both states exist in the
  flow; a picked-image capture is recommended for the final showcase.
- **Draft selector** was captured over the new-thread composer (still reachable from the reply
  composer; same sheet).

### F9 — Debug settings: link-coloured values and clipped search

- Search placeholder is clipped (F2).
- Values that contain URLs are auto-detected and rendered in system blue instead of ink/secondary;
  set `linkTextAttributes` on the value text view to the palette accent/ink or disable data
  detectors for values.
- The list dumps all ~60 configuration properties (complete, but noisier than the mock's curated
  "当前配置" list). Acceptable for a DEBUG-only screen; consider filtering to the mock's keys.

## Minor deltas (mostly acceptable / copy or context)

- **02 Home:** top bar uses iOS 26 glass pills; mock's neutral bar icons are replaced by blue ones
  (F1). Mock also shows a search bar item; the app exposes the page pill there instead. Real feed
  content differs from mock sample.
- **04 Forums drawer:** rows use per-forum glyphs instead of mock chevrons; footer only shows the
  version (the mock's `管理自定义板块` link is intentionally unreachable in 4.45 per the brief).
- **15 Favourites:** mock's footer note "收藏的串会保存在本机，换设备后不会自动同步。" is not
  rendered.
- **16 History:** the visit time is in the row footer (`综合版1 · 1 条回复 · 18:14`) rather than
  the top-right meta line; section label says `4 条记录 · 自动保存 100 条` instead of `最近浏览`.
- **23 Marker manager:** copy reads `已标记 · 未设置昵称` / `已标记 · 昵称：…` rather than the mock's
  colour names (`橙旗 · …`, `蓝色 · …`).
- **24 Marker colour picker:** 8 swatches (including grey) and an explicit `屏蔽该用户` row; mock
  shows 7 swatches. Both are plausible; keep the extra controls.
- **28 QR scanner:** simulator has no camera, so the capture shows the "当前设备没有可用相机"
  state; the viewfinder also sits higher than the mock's centred frame and the animated scan line
  is not visible in the still (camera-permission/reduce-motion state).
- **30 More info:** no `版规与说明` heading; live rules text is longer than the mock sample and the
  callout sits after the body.
- **32 Debug settings:** DEBUG-only screen, not in Release 4.45; settings top also shows a DEBUG
  nav button in this Debug build (hidden in Release).
- **01 Launch notice:** opt-out switch is off in capture (state), fake payload text differs from
  mock.
- **12 Draft selector / 29 Image downloads:** sheets use the medium/large detents and render
  slightly taller than the mock's static sheet.

## Per-screen notes

| # | Screen | Build capture | Verdict / notes |
| --- | --- | --- | --- |
| 01 | Launch notice | `screenshots/launch-notice.png` | Match — card, callout, opt-out row, primary 我知道了; switch off vs mock on |
| 02 | Home | `screenshots/home.png` | Match — large title, host subtitle, page pill, feed cards, labeled bottom bar, image-queue FAB. Blue bar icons (F1) |
| 03 | Quick scroll | `screenshots/home-quick-scroll.png` | **Issue** — capsule overlaps tab bar (F5) |
| 04 | Forums drawer | `screenshots/forums-menu.png` | Match — brand header, search, 全部板块/收藏, section labels, accent-soft active row. Glyph icons vs chevrons; placeholder clipped (F2) |
| 05 | Thread detail | `screenshots/thread-detail.png` | **Issues** — title `串详情` (F4), clipped page counter (F3), extra FABs (F7) |
| 06 | Thread replies | `screenshots/thread-replies.png` | **Issues** — same as 05. Quote tokens `>>No.` accent-soft + tabular fonts match |
| 07 | Load-more footer | `screenshots/thread-load-more.png` | Footer matches — 加载下一页 · 第 1 / 40 页 + 已显示 19 / 746 条回复; same thread issues (F3/F4/F7) |
| 08 | Mini thread | `screenshots/mini-thread.png` | Match — grabber sheet, ID/subtitle, 88 pt image + excerpt + meta, 打开完整串 + 分享 |
| 09 | Photo browser | `screenshots/photo-browser.png` | Match — black stage, 1/1, share, caption card |
| 10 | Reply composer | `screenshots/post-reply.png` | **Issues** — blue 发送 (F1), clipped field placeholders (F2); prefilled `>>No.`, context chip, accessory bar, keyboard present |
| 11 | Emoji picker | `screenshots/emoji-picker.png` | Match — grabber sheet, readable 颜文字/表情/表情包 tabs, 54 pt 4-column bordered cells |
| 12 | Draft selector | `screenshots/draft-selector.png` | Match — 2 cards, accent-soft selected card, timestamps, hint, 清空全部草稿; captured over new-thread composer |
| 13 | New thread composer | `screenshots/post-new.png` | **Issues** — blue send, clipped placeholders, hint under accessory; empty image slot shown (mock shows picked image state) |
| 14 | Report composer | `screenshots/post-report.png` | Match — context card, type chips, selected state, prefilled URL/>>No./理由; blue send + no nav subtitle; app adds `举报类型：…` line |
| 15 | Favourites | `screenshots/favourites.png` | Match — segmented, count + swipe hint, 58 pt thumb rows, star; mock footnote note absent |
| 16 | History | `screenshots/history.png` | Match — 收藏/历史 + 浏览/发送/回复 segments, rows, 清空浏览记录; time placement differs |
| 17 | Settings top | `screenshots/settings-top.png` | Match — inset grouped 阅读与显示/图片/草稿与记录, accent switches; DEBUG button in Debug build |
| 18 | Settings tools | `screenshots/settings-tools.png` | Match except 饼干管理器 count `0 个` (F6 seed) — image/marker counts live, 清空缓存 sub, About, footer |
| 19 | Text size | `screenshots/text-size.png` | Match — sheet, 4 radio rows with live sample text, 完成 |
| 20 | Theme selector | `screenshots/theme-selector.png` | Match — sheet, 3 preview tiles, check mark, 完成 |
| 21 | Image cache manager | `screenshots/image-manager.png` | Match — segmented 大图/缩图/全部, trash, summary line, 3-col rounded grid + selection rings, hint |
| 23 | Marker manager | `screenshots/marker-manager.png` | Match — callout, 待定/已标记/已屏蔽 sections with counts and colored tiles; copy differs slightly |
| 24 | Marker colour picker | `screenshots/marker-colour-picker.png` | Match — sheet, UID header, preview+昵称, swatches with selected ring, 取消/保存标记; extra grey swatch + 屏蔽 row |
| 25 | Cookie manager | `screenshots/cookie-manager.png` | **Not matched** — empty state captured instead of seeded cookie row; duplicate 扫描/导入饼干 CTAs (F6) |
| 26 | Cookie detail | `screenshots/cookie-detail.png` | Match — mono value + eye/copy, 主岛 + 仅支持, callout, 重置/启用并保存, 分享与安全 rows |
| 27 | Cookie QR share | `screenshots/cookie-qr-share.png` | Match — white QR card + value, instructions, 保存到相册 / 系统分享, security warning |
| 28 | QR scanner | `screenshots/qr-scanner.png` | Match intent — dark stage, viewfinder, instructions, library import; simulator camera-unavailable state |
| 29 | Image downloads | `screenshots/image-downloads.png` | Match — sheet over dimmed Home, 全部暂停, empty state + 打开图片管理器, cached summary |
| 30 | More info | `screenshots/more-info.png` | Match — modal close/share, hero banner, native rules + accent underlined links, callout; no 版规与说明 heading |
| 32 | Debug settings | `screenshots/debug-settings.png` | Mostly — warning callout, mono key/value list, footer; search placeholder clipped (F2), URL values blue, dumps all props |
| 33 | Custom forum manager | `screenshots/add-custom-forum.png` | Match — empty state, primary 添加自定义板块, 4.45 unreachable note (callout at top vs mock bottom) |
| 34 | Home (dark) | `screenshots/home-dark.png` | Match — layered graphite, brighter accent 发帖, distinct surfaces; blue top icons (F1) |
| 35 | Thread (dark) | `screenshots/thread-dark.png` | Match palette/contrast; same thread issues (F3/F4/F7) |

## Suggested fix order

1. **F1** navigation appearance lookup (single fix, lifts every screen's bar styling).
2. **F2** `CIVTextField` rects (fixes search, composer fields, debug filter).
3. **F3** thread page-counter layout (and F4 title fallback while in the same file).
4. **F5** quick-scroll placement above the tab bar.
5. **F6** cookie seed verification + single primary CTA on empty state.
6. **F7/F8** thread FAB overlap and composer copy/hint spacing.
7. Minor copy polish (F9, F10 and the table above) and a re-capture of the picked-image composer,
   populated cookie manager and a dark-mode setup screen to complete the showcase set.
