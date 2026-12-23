(function () {
  "use strict";

  window.CIVScreens = [
    {
      id: "01",
      key: "launch-notice",
      title: "Launch notice",
      cn: "启动公告",
      group: "core",
      existing: "existing/01-launch-notice.png",
      render: "launchNotice",
      tags: [
        { label: "Live notice", cls: "live" },
        { label: "Modal overlay", cls: "state" },
      ],
      problem:
        "The notice is raw HTML inside a dark grey WKWebView block, with a floating switch bar below it. Body copy runs edge to edge and the modal has no clear brand or action hierarchy.",
      uplift:
        "A centered notice sheet with the X岛 mark, comfortable reading measure, a quiet maintenance callout, a labeled opt-out row, and one unmistakable primary action.",
      changes: [
        "Replace the grey WebView block with a warm paper surface and readable 14.5px body text.",
        "Separate status from instructions using a single accent-tinted callout.",
        "Turn the confirmation into a full-width primary button and label the opt-out switch.",
      ],
    },
    {
      id: "02",
      key: "home",
      title: "Home / thread list",
      cn: "首页 · 板块列表",
      group: "core",
      existing: "existing/02-home.png",
      render: "home",
      tags: [
        { label: "Live data", cls: "live" },
        { label: "Root screen", cls: "state" },
      ],
      problem:
        "The navigation title truncates to “综合版1 - www.nmbxd1....”, the four toolbar actions are unlabeled icons, and the floating image button is an unmarked orange X that competes with content.",
      uplift:
        "A calm large-title header, a scannable thread feed with tabular IDs and consistent reply counts, a labeled bottom bar with one primary post action, and a clear image-queue button with a badge.",
      changes: [
        "Promote 综合版1 to a large title and move the host into a small subtitle.",
        "Give every toolbar action an icon plus label; 发帖 is the only filled accent button.",
        "Move thread metadata into a quiet header row and keep reply counts tabular and right-aligned.",
      ],
    },
    {
      id: "03",
      key: "home-quick-scroll",
      title: "Quick-scroll controls",
      cn: "快速滑动浮层",
      group: "core",
      existing: "existing/03-home-quick-scroll.png",
      render: "homeQuickScroll",
      tags: [
        { label: "Live data", cls: "live" },
        { label: "Overlay state", cls: "state" },
      ],
      problem:
        "The quick-scroll control is two unlabeled chevrons stacked on the right edge. Users have to guess which one goes to the top and which goes to the bottom.",
      uplift:
        "A centered floating capsule with labeled 顶部 / 底部 targets, 44pt minimum height, and clear placement above the bottom bar.",
      changes: [
        "Label both actions and pair each with a chevron icon.",
        "Use a centered, thumb-friendly capsule instead of an edge-hugging stack.",
        "Keep the overlay visually separate from the image-queue button and the action bar.",
      ],
    },
    {
      id: "04",
      key: "forums-menu",
      title: "Forum side menu",
      cn: "板块侧边栏",
      group: "core",
      existing: "existing/04-forums-menu.png",
      render: "forumsMenu",
      tags: [
        { label: "Live data", cls: "live" },
        { label: "Drawer", cls: "state" },
      ],
      problem:
        "The side menu is a plain table with a blue selection highlight, no brand context, no search, and no visual indication of the active forum.",
      uplift:
        "A branded drawer with search, a 全部板块 / 收藏 switch, clear section labels, and an accent-tinted active forum row with a checkmark.",
      changes: [
        "Add the X岛 mark and a one-line purpose statement at the top.",
        "Introduce a search field and a segmented 全部板块 / 收藏 filter.",
        "Use a 46px row rhythm, consistent chevrons, and an accent-soft active state.",
      ],
    },
    {
      id: "05",
      key: "thread-detail",
      title: "Thread detail",
      cn: "串详情",
      group: "core",
      existing: "existing/05-thread-detail.png",
      render: "threadDetail",
      tags: [
        { label: "Live data", cls: "live" },
        { label: "Primary reading screen", cls: "state" },
      ],
      problem:
        "Posts, images, badges, and reply counts sit on white with little hierarchy. The orange floating button, orange download button, and orange toolbar all compete, and the PO marker is only a small text label.",
      uplift:
        "A reading-first thread feed: OP surface tint, PO pill, restrained markers, large rounded images, clear reply actions, and a bottom bar with a primary reply action plus page progress.",
      changes: [
        "Tint the OP post surface and add a compact PO pill instead of relying on color alone.",
        "Use rounded image cards and right-align reply counts for fast scanning.",
        "Replace unlabeled floating actions with a labeled bottom toolbar and a 1 / 7 page counter.",
      ],
    },
    {
      id: "06",
      key: "thread-replies",
      title: "Thread replies",
      cn: "串回复列表",
      group: "core",
      existing: "existing/06-thread-replies.png",
      render: "threadReplies",
      tags: [
        { label: "Live data", cls: "live" },
        { label: "Reading", cls: "state" },
      ],
      problem:
        "Long replies are uniform text blocks; quoted numbers are embedded without affordance and the author/time row does not stand out enough when scrolling quickly.",
      uplift:
        "Quotes become tappable accent-soft tokens, reply headers use a consistent tabular ID + time rhythm, and the PO badge makes the original poster easy to spot.",
      changes: [
        "Style >>No. quotes as inline accent-soft tokens with tabular numerals.",
        "Separate replies with hairline dividers inside one grouped surface, never nested cards.",
        "Keep the thread toolbar persistent for reply, favourite, share, and page progress.",
      ],
    },
    {
      id: "07",
      key: "thread-load-more",
      title: "Thread load-more footer",
      cn: "加载下一页",
      group: "core",
      existing: "existing/07-thread-load-more.png",
      render: "threadLoadMore",
      tags: [
        { label: "Live data", cls: "live" },
        { label: "Pagination state", cls: "state" },
      ],
      problem:
        "The load-more control is a small yellow rounded rectangle floating inside the last cell, and the page progress is only visible as a tiny line of text.",
      uplift:
        "A full-width secondary button with a chevron, explicit page progress, and a simple count of loaded replies.",
      changes: [
        "Use a full-width 46px secondary button with an icon and clear verb.",
        "Show “已显示 19 / 126 条回复” under the button for orientation.",
        "Keep the persistent thread toolbar visible so pagination never strands the user.",
      ],
    },
    {
      id: "08",
      key: "mini-thread",
      title: "Mini thread preview",
      cn: "浮层预览串",
      group: "core",
      existing: "existing/08-mini-thread.png",
      render: "miniThread",
      tags: [
        { label: "Live data", cls: "live" },
        { label: "Modal sheet", cls: "state" },
      ],
      problem:
        "The preview is a single table cell floating in the middle of a dimmed screen with no context, no dismiss affordance, and no clear path to the full thread.",
      uplift:
        "A bottom sheet with grabber, thread identity, image + excerpt, and a single primary “打开完整串” action plus share.",
      changes: [
        "Present the preview as a bottom sheet so it reads as a temporary layer.",
        "Include thread ID, forum, reply count, and PO excerpt in one compact block.",
        "Provide a clear primary path to the full thread and a secondary share action.",
      ],
    },
    {
      id: "09",
      key: "photo-browser",
      title: "Photo browser",
      cn: "图片浏览",
      group: "core",
      existing: "existing/09-photo-browser.png",
      render: "photoBrowser",
      tags: [
        { label: "Live image", cls: "live" },
        { label: "Immersive viewer", cls: "state" },
      ],
      problem:
        "The viewer is mostly empty black space with a flat orange navigation bar and no context about where the image came from or what it shows.",
      uplift:
        "An immersive viewer with translucent controls, contained image framing, and a compact caption card showing source and post text.",
      changes: [
        "Use dark translucent controls over the image instead of a solid orange bar.",
        "Add a bottom caption card with forum, poster, and post text.",
        "Keep the image stage edge-to-edge on pure black so the photo stays the subject.",
      ],
    },
    {
      id: "10",
      key: "post-reply",
      title: "Reply composer",
      cn: "回复编辑器",
      group: "compose",
      existing: "existing/10-post-reply.png",
      render: "postReply",
      tags: [
        { label: "Live data", cls: "live" },
        { label: "Keyboard state", cls: "state" },
      ],
      problem:
        "The composer has no reply context beyond the title, the text area is a bare floating area, and emoji/image/draft actions are unlabeled icons in an orange accessory bar.",
      uplift:
        "A contextual composer with a removable reply chip, compact name/email fields, a clear writing surface, and a labeled accessory row with character count before the keyboard.",
      changes: [
        "Show a removable “回复 No.69968010” context chip at the top of the sheet.",
        "Move character count and keyboard dismissal into the accessory bar; label actions.",
        "Use a 176px writing surface with the quoted reference visibly separated from the caret.",
      ],
    },
    {
      id: "11",
      key: "emoji-picker",
      title: "Emoji picker",
      cn: "表情选择器",
      group: "compose",
      existing: "existing/11-emoji-picker.png",
      render: "emojiPicker",
      tags: [
        { label: "Bundled content", cls: "live" },
        { label: "Bottom sheet", cls: "state" },
      ],
      problem:
        "The picker opens as a mostly empty white sheet with an orange toolbar, cramped segmented labels, and a 4-column grid whose cells have no rhythm or labels.",
      uplift:
        "A bottom sheet with a clear title, human-readable tabs (颜文字 / 表情 / 表情包), a generous 4-column grid, and light surface cards for each kaomoji.",
      changes: [
        "Replace raw tab names “1 / 2 / 表情包” with readable content labels.",
        "Give each kaomoji a 54px tap target with a hairline border.",
        "Keep the composer visible above the sheet so users know where text will land.",
      ],
    },
    {
      id: "12",
      key: "draft-selector",
      title: "Draft selector",
      cn: "草稿选择",
      group: "compose",
      existing: "existing/12-draft-selector.png",
      render: "draftSelector",
      tags: [
        { label: "Seeded drafts", cls: "live" },
        { label: "Bottom sheet", cls: "state" },
      ],
      problem:
        "Drafts appear in a tiny popover anchored over the composer, with black text on white and a destructive red “清空” row detached from the content.",
      uplift:
        "A bottom sheet with draft cards, timestamps, a selected state, a clear destructive action at the bottom, and guidance on swipe-to-delete.",
      changes: [
        "Use full-width 14px draft cards with a leading document icon.",
        "Show a timestamp and truncate long previews to one line.",
        "Separate “清空全部草稿” into a destructive action below the list.",
      ],
    },
    {
      id: "13",
      key: "post-new",
      title: "New thread composer",
      cn: "发布新串",
      group: "compose",
      existing: "existing/13-post-new.png",
      render: "postNew",
      tags: [
        { label: "Live data", cls: "live" },
        { label: "Keyboard state", cls: "state" },
      ],
      problem:
        "The new-post screen is an almost empty white page with rounded fields, no attachment preview, and no visible forum context beyond the title.",
      uplift:
        "A structured composer with a forum chip, compact metadata fields, a clear writing surface, an image attachment tray with preview and remove, and labeled tools.",
      changes: [
        "Add a forum context chip and an explicit partial-draft chip.",
        "Show picked image as a 74px preview with a remove action next to an add-image tile.",
        "Keep the accessory bar and keyboard layout from the reply composer for consistency.",
      ],
    },
    {
      id: "14",
      key: "post-report",
      title: "Report composer",
      cn: "举报",
      group: "compose",
      existing: "existing/14-post-report.png",
      render: "postReport",
      tags: [
        { label: "Live data", cls: "live" },
        { label: "Keyboard state", cls: "state" },
      ],
      problem:
        "The report screen reuses the blank composer layout; the target post, report URL, and reason are mixed together in one unformatted text box.",
      uplift:
        "A report form with a target summary card, report-type chips, a dedicated 补充说明 field, and clear submit hierarchy.",
      changes: [
        "Summarize the reported post and author in a context card.",
        "Add report-type chips with one selected state.",
        "Prefill URL and >>No. as visually secondary text inside the explanation field.",
      ],
    },
    {
      id: "15",
      key: "favourites",
      title: "Favourites",
      cn: "收藏",
      group: "library",
      existing: "existing/15-favourites.png",
      render: "favourites",
      tags: [
        { label: "Live data", cls: "live" },
        { label: "Library tab", cls: "state" },
      ],
      problem:
        "The screen uses a segmented control in the title bar, a tiny trash icon, and raw thread cells with no hint about how to remove an item.",
      uplift:
        "A clear title, prominent 收藏 / 历史 switch, saved-thread rows with thumbnails and metadata, filled star state, and an explicit swipe hint.",
      changes: [
        "Move the 收藏 / 历史 switch below the title into a full-width segmented control.",
        "Show thumbnail, ID, excerpt, forum, and reply count in a consistent row.",
        "Replace the unlabeled trash icon with an Edit button and a visible swipe hint.",
      ],
    },
    {
      id: "16",
      key: "history",
      title: "History",
      cn: "浏览历史",
      group: "library",
      existing: "existing/16-history.png",
      render: "history",
      tags: [
        { label: "Live data", cls: "live" },
        { label: "Library tab", cls: "state" },
      ],
      problem:
        "History shows the same two segmented controls as favourites, with no timestamp, no clear current tab, and no way to clear just the current list.",
      uplift:
        "A two-level filter (收藏/历史 then 浏览/发送/回复) that is clearly grouped, plus timestamped rows and a dedicated clear-current-history action.",
      changes: [
        "Separate the top-level switch from the history type filter with vertical spacing.",
        "Add visit time to each history row and keep thumbnails at 52px.",
        "Expose “清空浏览记录” as a ghost destructive action below the list.",
      ],
    },
    {
      id: "17",
      key: "settings-top",
      title: "Settings — reading & display",
      cn: "设置 · 阅读与显示",
      group: "library",
      existing: "existing/17-settings-top.png",
      render: "settingsTop",
      tags: [
        { label: "Live app settings", cls: "live" },
        { label: "Grouped list", cls: "state" },
      ],
      problem:
        "Settings is one long flat table with green switches, no row icons, no explanatory subtitles, and a mix of settings that belong to different mental models.",
      uplift:
        "Native inset-grouped settings with three clear sections, neutral switches with accent active state, calm icons, and short subtitles only where a setting needs explanation.",
      changes: [
        "Group rows into 阅读与显示, 图片, and 草稿与记录.",
        "Use the brand accent for active switches instead of default green.",
        "Add concise subtitles only for settings whose effect is not obvious.",
      ],
    },
    {
      id: "18",
      key: "settings-tools",
      title: "Settings — tools & about",
      cn: "设置 · 工具与关于",
      group: "library",
      existing: "existing/18-settings-tools.png",
      render: "settingsTools",
      tags: [
        { label: "Live app settings", cls: "live" },
        { label: "Grouped list", cls: "state" },
      ],
      problem:
        "The tools section mixes managers, cache clearing, and author links into one list with no status, and the version footer is tiny grey text at the bottom.",
      uplift:
        "Scannable tool rows with icons, cache/count values, destructive actions clearly separated, an About section with version and privacy, and a quieter footer.",
      changes: [
        "Show live counts for 图片管理器, 饼干管理器, 标记管理器.",
        "Separate destructive 清空缓存 from navigation rows with a subtitle.",
        "Give version and privacy their own About section.",
      ],
    },
    {
      id: "19",
      key: "text-size",
      title: "Text size selector",
      cn: "字体偏好",
      group: "library",
      existing: "existing/19-text-size.png",
      render: "textSize",
      tags: [
        { label: "Live app state", cls: "live" },
        { label: "Bottom sheet", cls: "state" },
      ],
      problem:
        "The font-size picker is a translucent overlay with a wheel and an “OK” button in the top right; it looks like a legacy picker and gives no preview of the result.",
      uplift:
        "A bottom sheet with four radio-style options, each with a live text sample in the corresponding size, and a single 完成 action.",
      changes: [
        "Replace the wheel picker with labeled rows and checkmarks.",
        "Preview each size on the actual phrase “这是一段帖子正文…”.",
        "Dismiss with 完成 instead of a floating OK button.",
      ],
    },
    {
      id: "20",
      key: "theme-selector",
      title: "Theme selector",
      cn: "外观 / 黑夜模式",
      group: "library",
      existing: "existing/20-theme-selector.png",
      render: "themeSelector",
      tags: [
        { label: "Live app state", cls: "live" },
        { label: "Bottom sheet", cls: "state" },
      ],
      problem:
        "The theme chooser is a full-screen white page with a wheel and an OK button. It covers the settings screen and shows no visual preview of the themes.",
      uplift:
        "A bottom sheet that keeps settings visible behind it, with three theme options, mini light/dark preview tiles, and a clear selected state.",
      changes: [
        "Use a sheet with a grabber so the user keeps context.",
        "Add mini preview tiles for light, dark, and system modes.",
        "Replace the wheel with three tappable rows and a single 完成 button.",
      ],
    },
    {
      id: "21",
      key: "image-manager",
      title: "Image cache manager",
      cn: "图片管理器",
      group: "library",
      existing: "existing/21-image-manager.png",
      render: "imageManager",
      tags: [
        { label: "Live cache data", cls: "live" },
        { label: "Grid", cls: "state" },
      ],
      problem:
        "The grid has zero gutters, square hard edges, an invisible selection state, and no summary of how many images or how much space is cached. With no images it is just a white page.",
      uplift:
        "A 3-column grid with generous 8px gutters and rounded 14px tiles, a cache summary, selection affordances, and clear management actions.",
      changes: [
        "Add a summary line with count, size, and local-only clarity.",
        "Use 14px rounded image tiles with visible selection circles.",
        "Keep the segmented control in the navigation bar and keep the hint text below the grid.",
      ],
    },
    {
      id: "22",
      key: "feedback",
      title: "Feedback",
      cn: "意见反馈",
      group: "library",
      existing: "existing/22-feedback.png",
      render: "feedback",
      tags: [
        { label: "Live app state", cls: "live" },
        { label: "Keyboard state", cls: "state" },
      ],
      problem:
        "Feedback is one full-screen text view prefilled with “我的联系方式是：”, with no type choice, no contact field, and no privacy explanation.",
      uplift:
        "A guided form with a short purpose statement, feedback-type chips, a dedicated text area, an optional contact field, and a privacy note.",
      changes: [
        "Add 建议 / 问题 / 其他 chips to classify feedback quickly.",
        "Separate the message from the optional contact field.",
        "Explain that feedback goes directly to the developer and is not public.",
      ],
    },
    {
      id: "23",
      key: "marker-manager",
      title: "Marker manager",
      cn: "标记管理器",
      group: "library",
      existing: "existing/23-marker-manager.png",
      render: "markerManager",
      tags: [
        { label: "Seeded markers", cls: "live" },
        { label: "Grouped list", cls: "state" },
      ],
      problem:
        "Markers appear as plain cells with small flag glyphs and brown text colors, making pending, labelled, and blocked users hard to distinguish.",
      uplift:
        "Grouped sections for 待定 / 已标记 / 已屏蔽, colored flag chips, per-user subtitles, and one explanation callout at the top.",
      changes: [
        "Use a colored 32px flag tile per row and a clear subtitle for status.",
        "Explain what marking and blocking actually do before the list.",
        "Keep Edit in the nav bar and preserve the close button for modal use.",
      ],
    },
    {
      id: "24",
      key: "marker-colour-picker",
      title: "Marker colour picker",
      cn: "标记颜色选择",
      group: "library",
      existing: "existing/24-marker-colour-picker.png",
      render: "markerColour",
      tags: [
        { label: "Seeded marker", cls: "live" },
        { label: "Bottom sheet", cls: "state" },
      ],
      problem:
        "The colour picker is a half-height sheet with a thin rainbow slider, a disabled nickname field, and a small flag preview that is easy to miss.",
      uplift:
        "A bottom sheet with a large flag preview, editable nickname, eight large color swatches with a selected ring, and Save / Cancel / Remove actions.",
      changes: [
        "Replace the slider with accessible 44px color swatches.",
        "Group UID, flag preview, and nickname into one preview block.",
        "Give Save the primary button and move Remove to a quiet destructive row.",
      ],
    },
    {
      id: "25",
      key: "cookie-manager",
      title: "Cookie manager",
      cn: "饼干管理器",
      group: "library",
      existing: "existing/25-cookie-manager.png",
      render: "cookieManager",
      tags: [
        { label: "Seeded cookie", cls: "live" },
        { label: "List", cls: "state" },
      ],
      problem:
        "The cookie row packs name, value, domain, and expiry into a 60px cell with four different font sizes; there is no explanation of what a cookie is for and no clear import action.",
      uplift:
        "A privacy callout, a clear “当前使用” group with a status pill, copy affordance, readable cookie value, and a full-width “扫码 / 导入饼干” action.",
      changes: [
        "Explain that a cookie is an identity credential before showing credentials.",
        "Give the cookie row breathing room with a monospace value and 使用中 badge.",
        "Promote 扫描 / 导入饼干 to a full-width primary action.",
      ],
    },
    {
      id: "26",
      key: "cookie-detail",
      title: "Cookie detail",
      cn: "饼干详情",
      group: "library",
      existing: "existing/26-cookie-detail.png",
      render: "cookieDetail",
      tags: [
        { label: "Seeded cookie", cls: "live" },
        { label: "Form", cls: "state" },
      ],
      problem:
        "The detail screen uses stacked bordered buttons in red, orange, and grey; hierarchy is unclear and nothing explains what switching hosts will do.",
      uplift:
        "A focused form with a readable cookie value, 主岛 / 备胎岛 segmented choice, explanation callout, primary save action, and a separate share/delete group.",
      changes: [
        "Show the cookie value in a copyable field with reveal and copy icons.",
        "Turn the host choices into a standard segmented control.",
        "Separate save from share and delete to reduce accidental taps.",
      ],
    },
    {
      id: "27",
      key: "cookie-qr-share",
      title: "Cookie QR share",
      cn: "分享饼干二维码",
      group: "library",
      existing: "existing/27-cookie-qr-share.png",
      render: "cookieQR",
      tags: [
        { label: "Seeded cookie", cls: "live" },
        { label: "Share", cls: "state" },
      ],
      problem:
        "The QR code floats on a black screen with no instruction, no cookie value, and no warning about how sensitive the code is.",
      uplift:
        "A white QR card on a soft surface, a readable cookie value, plain-language import instructions, save/share buttons, and a clear security warning.",
      changes: [
        "Frame the QR code in a white card with 22px radius so it is easy to scan.",
        "Add instructions and a security warning below the card.",
        "Offer 保存到相册 and 系统分享 as distinct actions.",
      ],
    },
    {
      id: "28",
      key: "qr-scanner",
      title: "QR scanner",
      cn: "扫描二维码",
      group: "library",
      existing: "existing/28-qr-scanner.png",
      render: "qrScanner",
      tags: [
        { label: "Simulator camera", cls: "live" },
        { label: "Permission-sensitive", cls: "state" },
      ],
      problem:
        "The scanner is a plain white screen with a prompt and an orange button; there is no viewfinder, no explanation of what to scan, and no visual feedback in the preview area.",
      uplift:
        "A camera-first screen with a framed viewfinder, accent corner brackets and scan line, clear instructions, and a secondary gallery import action.",
      changes: [
        "Add a 252px viewfinder with four accent corners and a subtle scan line.",
        "Explain that the scan fills the cookie value for confirmation.",
        "Keep the gallery import as a clearly labeled secondary button.",
      ],
    },
    {
      id: "29",
      key: "image-downloads",
      title: "Image download manager",
      cn: "图片下载队列",
      group: "library",
      existing: "existing/29-image-downloads.png",
      render: "imageDownloads",
      tags: [
        { label: "Live state", cls: "live" },
        { label: "Empty state", cls: "state" },
      ],
      problem:
        "The empty state is a 160px grey rectangle with a small pixel icon and text, floating transparently over the home feed with no dimming or hierarchy.",
      uplift:
        "A proper bottom sheet with title, pause control, a friendly empty state with a clear explanation, and a path to the image manager.",
      changes: [
        "Present as a sheet over a dimmed feed so focus is unambiguous.",
        "Use a neutral icon tile, heading, explanation, and one secondary action.",
        "Show the cached image summary and a quiet footer.",
      ],
    },
    {
      id: "30",
      key: "more-info",
      title: "More info / forum rules",
      cn: "更多信息 · 版规",
      group: "info",
      existing: "existing/30-more-info.png",
      render: "moreInfo",
      tags: [
        { label: "Live forum data", cls: "live" },
        { label: "Web content", cls: "state" },
      ],
      problem:
        "The forum rules are rendered as black text on a dark grey WKWebView block, creating low contrast and a jarring break from the rest of the app.",
      uplift:
        "A forum hero banner followed by clean, readable rule paragraphs on the app's paper surface with tappable links and an info callout.",
      changes: [
        "Replace the dark grey WebView block with native typography at 13.5px / 1.6 line height.",
        "Add a forum hero with name, type, and posting interval.",
        "Keep links in accent with underline and first-class tap targets.",
      ],
    },
    {
      id: "31",
      key: "notification-centre",
      title: "Notification centre",
      cn: "通知中心",
      group: "info",
      existing: "existing/31-notification-centre.png",
      render: "notificationCentre",
      tags: [
        { label: "Seeded notifications", cls: "live" },
        { label: "List", cls: "state" },
      ],
      problem:
        "Notification titles are tiny 10px labels above raw text views; there is no unread indicator, no time, and no grouping or filter.",
      uplift:
        "A native notification list with unread dots, strong titles, two-line excerpts, timestamps, an 全部 / 未读 switch, and an Edit action.",
      changes: [
        "Give every notification an unread dot, bold title, time, and excerpt.",
        "Add a 全部 / 未读 filter in a standard segmented control.",
        "Keep rows in one inset grouped surface with hairlines.",
      ],
    },
    {
      id: "32",
      key: "debug-settings",
      title: "Debug settings",
      cn: "DEBUG 设置",
      group: "other",
      existing: "existing/32-debug-settings.png",
      render: "debugSettings",
      tags: [
        { label: "DEBUG only", cls: "debug" },
        { label: "Not in Release 4.45", cls: "legacy" },
      ],
      problem:
        "Debug properties render as dense 14px title/description rows with no grouping, search, or warning that this is a developer-only screen.",
      uplift:
        "A clearly flagged developer screen with a warning banner, search field, monospace key / value rows, and separators.",
      changes: [
        "Add a persistent “仅 DEBUG 构建可用” warning at the top.",
        "Use a key–value layout with monospace keys and selectable values.",
        "Provide a filter field for the long configuration list.",
      ],
    },
    {
      id: "33",
      key: "add-custom-forum",
      title: "Custom forum manager",
      cn: "自定义板块管理",
      group: "other",
      existing: "existing/33-add-custom-forum.png",
      render: "addCustomForum",
      tags: [
        { label: "Unreachable in 4.45", cls: "legacy" },
        { label: "Legacy screen", cls: "legacy" },
      ],
      problem:
        "The screen is an empty table with an unlabeled plus toolbar icon and no guidance about what custom forums are. In 4.45 the entry point is hidden entirely.",
      uplift:
        "A purpose-built empty state with clear guidance and one full-width primary “添加自定义板块” action.",
      changes: [
        "Explain what a custom forum is and where it appears.",
        "Make the add action a labeled full-width primary button.",
        "Document that the entry is unreachable in 4.45 because the segmented control was removed.",
      ],
    },
    {
      id: "34",
      key: "home-dark",
      title: "Home — dark appearance",
      cn: "首页 · 黑夜模式",
      group: "appearance",
      existing: "existing/34-home-dark.png",
      render: "homeDark",
      tags: [
        { label: "Dark mode", cls: "live" },
        { label: "Appearance state", cls: "state" },
      ],
      problem:
        "The dark home keeps the saturated orange header and leaves elevated surfaces nearly black, so metadata, separators, and the bottom bar lose separation.",
      uplift:
        "A layered dark palette: warm-black canvas, elevated graphite surfaces, softer orange accent, and consistent secondary text contrast.",
      changes: [
        "Use surface elevation instead of pure black everywhere.",
        "Shift the accent brighter for dark backgrounds while keeping it reserved for actions.",
        "Maintain at least 4.5:1 for body text and 3:1 for large text.",
      ],
    },
    {
      id: "35",
      key: "thread-dark",
      title: "Thread — dark appearance",
      cn: "串详情 · 黑夜模式",
      group: "appearance",
      existing: "existing/35-thread-dark.png",
      render: "threadDark",
      tags: [
        { label: "Dark mode", cls: "live" },
        { label: "Appearance state", cls: "state" },
      ],
      problem:
        "In dark mode the thread keeps a bright orange navigation bar while the feed is near-black, and the bottom action icons lose contrast against the bar.",
      uplift:
        "A fully dark reading surface with muted chrome, high-contrast content, accent only on PO badges and the reply button, and visible toolbar labels.",
      changes: [
        "Use a dark translucent navigation bar with white title text.",
        "Keep image cards and OP tint distinct from the page canvas.",
        "Reserve the accent for PO, reply, and active states only.",
      ],
    },
  ];
})();
