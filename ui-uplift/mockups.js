(function () {
  "use strict";

  const ic = (name, cls) =>
    `<svg class="ic${cls ? " " + cls : ""}" aria-hidden="true"><use href="#i-${name}"></use></svg>`;

  const xMark = (cls) => `
    <svg class="${cls || ""}" viewBox="0 0 32 32" aria-hidden="true">
      <path d="M8 6.5c4.8 4.5 11.3 14.7 16 19M24 6.5C19.2 11 12.7 21.2 8 25.5"
        fill="none" stroke="currentColor" stroke-width="3.6" stroke-linecap="round"/>
      <path d="M19.8 15.5 23.3 19.8 20 24.5" fill="none" stroke="currentColor"
        stroke-width="2.3" stroke-linecap="round" stroke-linejoin="round"/>
    </svg>`;

  const statusIcons = `
    <svg viewBox="0 0 18 14" aria-hidden="true"><rect x="0" y="9" width="3" height="5" rx="1" fill="currentColor"/><rect x="5" y="6" width="3" height="8" rx="1" fill="currentColor"/><rect x="10" y="3" width="3" height="11" rx="1" fill="currentColor"/><rect x="15" y="0" width="3" height="14" rx="1" fill="currentColor"/></svg>
    <svg viewBox="0 0 20 14" aria-hidden="true"><path d="M1.5 5.5C6 1.5 14 1.5 18.5 5.5M4.5 8.5C7.5 5.8 12.5 5.8 15.5 8.5M7.8 11.3C9 10.4 11 10.4 12.2 11.3" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"/></svg>
    <svg viewBox="0 0 27 14" aria-hidden="true"><rect x="0.7" y="1" width="22" height="12" rx="3.5" fill="none" stroke="currentColor" stroke-width="1.2"/><rect x="2.5" y="2.8" width="18.4" height="8.4" rx="2" fill="currentColor"/><path d="M24.5 5V9" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"/></svg>`;

  const status = () => `
    <div class="m-status">
      <span class="m-time">9:41</span>
      <span class="m-island"></span>
      <span class="m-status-icons">${statusIcons}</span>
    </div>`;

  const homeInd = () => `<div class="m-home-ind"></div>`;

  const btn = (icon, cls = "") => `<span class="m-btn ${cls}">${ic(icon)}</span>`;
  const textBtn = (label, cls = "") => `<span class="m-btn text ${cls}">${label}</span>`;

  const nav = ({ left = "", center = "", right = "", line = true }) => {
    const centerMarkup =
      typeof center === "string"
        ? `<div class="m-nav-title">${center}</div>`
        : `<div class="m-nav-title">${center.title}</div>${
            center.sub ? `<div class="m-nav-sub">${center.sub}</div>` : ""
          }`;
    return `
      <div class="m-nav${line ? " line" : ""}">
        <div class="m-nav-side">${left}</div>
        <div class="m-nav-center">${centerMarkup}</div>
        <div class="m-nav-side right">${right}</div>
      </div>`;
  };

  const backNav = (center, right = "", line = true) =>
    nav({ left: btn("chevron-left", "ic-lg"), center, right, line });

  const segmented = (items, active = 0, extra = "") =>
    `<div class="m-seg"${extra ? ` style="${extra}"` : ""}>${items
      .map((item, i) => `<span class="${i === active ? "on" : ""}">${item}</span>`)
      .join("")}</div>`;

  const switchEl = (on) => `<span class="m-switch${on ? " on" : ""}"></span>`;

  const row = ({
    icon = "",
    iconClass = "",
    title,
    sub = "",
    value = "",
    toggle = false,
    toggleOn = false,
    chevron = true,
    danger = false,
    right = "",
  }) => `
    <div class="m-row${danger ? " danger" : ""}">
      ${icon ? `<span class="m-row-icon ${iconClass}">${ic(icon)}</span>` : ""}
      <div class="m-row-main">
        <div class="m-row-title">${title}</div>
        ${sub ? `<div class="m-row-sub">${sub}</div>` : ""}
      </div>
      ${value ? `<span class="m-row-value">${value}</span>` : ""}
      ${right}
      ${toggle ? switchEl(toggleOn) : chevron ? `<span class="m-row-chev">${ic("chevron-right")}</span>` : ""}
    </div>`;

  const tabBar = () => `
    <div class="m-tabbar">
      <span class="m-tab">${ic("bookmark")}<span>收藏</span></span>
      <span class="m-tab">${ic("arrow-up")}<span>跳页</span></span>
      <span class="m-tab primary">${ic("edit")}<span>发帖</span></span>
      <span class="m-tab">${ic("settings")}<span>设置</span></span>
    </div>`;

  const threadToolbar = (starred = false) => `
    <div class="m-toolbar">
      <span class="m-tool primary">${ic("reply")}<span>回复</span></span>
      <span class="m-tool${starred ? " active" : ""}">${ic("star")}<span>收藏</span></span>
      <span class="m-tool">${ic("share")}<span>分享</span></span>
      <span class="m-page-btn">1 / 7</span>
    </div>`;

  const keyboard = () => `
    <div class="m-keyboard">
      <div class="m-kb-suggest"><span>I</span><span>The</span><span>I'm</span></div>
      <div class="m-kb-row">${["Q", "W", "E", "R", "T", "Y", "U", "I", "O", "P"]
        .map((k) => `<span class="m-key">${k}</span>`)
        .join("")}</div>
      <div class="m-kb-row">${["A", "S", "D", "F", "G", "H", "J", "K", "L"]
        .map((k) => `<span class="m-key">${k}</span>`)
        .join("")}</div>
      <div class="m-kb-row"><span class="m-key wide">⇧</span>${["Z", "X", "C", "V", "B", "N", "M"]
        .map((k) => `<span class="m-key">${k}</span>`)
        .join("")}<span class="m-key wide">⌫</span></div>
      <div class="m-kb-row"><span class="m-key wide">123</span><span class="m-key">☺</span><span class="m-key space">space</span><span class="m-key wide">return</span></div>
    </div>`;

  const composeAccessory = () => `
    <div class="m-compose-accessory" style="position:absolute;left:0;right:0;bottom:243px;height:48px;z-index:10;background:var(--bar);border-top:1px solid var(--line);display:flex;align-items:center;justify-content:space-between;padding:0 10px;">
      <span style="display:flex;align-items:center;gap:4px;">
        ${btn("emoji")}${btn("image")}${btn("draft")}
      </span>
      <span style="display:flex;align-items:center;gap:8px;padding-right:6px;">
        <span style="font-size:12px;color:var(--ink-3);font-variant-numeric:tabular-nums;">0 / 500</span>
        ${btn("keyboard")}
      </span>
    </div>`;

  const dim = (soft = false) => `<div class="m-dim${soft ? " soft" : ""}"></div>`;

  const sheet = (content, extra = "") => `
    ${dim()}
    <div class="m-sheet"${extra ? ` style="${extra}"` : ""}>${content}</div>`;

  const phone = (inner, { dark = false, extra = "" } = {}) =>
    `<div class="phone-mock${dark ? " theme-dark" : ""}${extra ? " " + extra : ""}">${inner}</div>`;

  /* ------------------------------------------------------------------ */
  /* Shared content pieces                                              */
  /* ------------------------------------------------------------------ */

  const homeHead = () => `
    <div class="m-home-head">
      <div>
        <h2 class="m-home-title">综合版1</h2>
        <div class="m-home-sub">${ic("globe", "ic-sm")}<span>X岛 · www.nmbxd1.com</span></div>
      </div>
      <span class="m-page-pill">第 1 页 ${ic("chevron-down", "ic-sm")}</span>
    </div>`;

  const homeTopActions = () => `
    <div class="m-top-actions">
      ${btn("menu")}
      ${btn("info")}
      <span style="flex:1"></span>
      ${btn("search")}
    </div>`;

  const homeFeed = () => `
    <div class="m-feed">
      <article class="m-post op">
        <div class="m-post-head">
          <div class="m-post-id"><span class="idnum">52752005</span><span class="m-badge admin">Admin</span></div>
          <span class="m-post-time">16/10/2022, 23:14</span>
        </div>
        <div class="m-post-content strong">欢迎来到X岛，一个半全新的二次元泛ACG讨论区</div>
        <div class="m-post-content small" style="margin-top:4px;">网页端地址：<span class="m-link">www.nmbxd.com</span></div>
        <div class="m-callout green">${ic("check-circle")}<span>注册已开启 · 周六日不定时开放注册</span></div>
        <div class="m-img-row">
          <img class="m-thread-img sm" src="assets/anime-tip.jpg" alt="综合版置顶帖配图">
          <div class="m-img-caption">综合版1<br>新手指引 · 回复 7</div>
        </div>
        <div class="m-post-footer">
          <span class="m-meta">综合版1 <span class="m-badge soft">SAGE</span></span>
          <span class="m-replies">${ic("comment", "ic-sm")} 7</span>
        </div>
      </article>
      <article class="m-post">
        <div class="m-post-head">
          <div class="m-post-id"><span class="idnum">69977487</span> eGGaLz7</div>
          <span class="m-post-time">22/12/2026, 23:44</span>
        </div>
        <div class="m-post-content">和同学聊天时讨论未来的工作会不会被 AI 和机器人通通取代，突然从我嘴里说出来一句：“我生活在最好的黄金时代，但却是时代的牺牲品。”</div>
        <div class="m-post-footer"><span class="m-meta">综合版1</span><span class="m-replies">${ic("comment", "ic-sm")} 4</span></div>
      </article>
      <article class="m-post">
        <div class="m-post-head">
          <div class="m-post-id"><span class="idnum">69968010</span> ySKF9I4</div>
          <span class="m-post-time">21/12/2026, 8:52</span>
        </div>
        <div class="m-post-content">（´ﾟДﾟ\`）图转群，说是有人捡到了两盒吗啡，是不是马上能看到一院领导被开除了</div>
        <div class="m-img-row">
          <img class="m-thread-img sm" src="assets/med-1.jpg" alt="帖子配图">
          <div class="m-img-caption">综合版1<br>126 条回复</div>
        </div>
        <div class="m-post-footer"><span class="m-meta">综合版1</span><span class="m-replies">${ic("comment", "ic-sm")} 126</span></div>
      </article>
    </div>`;

  const postHeader = (id, badges, time) => `
    <div class="m-post-head">
      <div class="m-post-id"><span class="idnum">${id}</span>${badges}</div>
      <span class="m-post-time">${time}</span>
    </div>`;

  /* ------------------------------------------------------------------ */
  /* 01 — Launch notice                                                 */
  /* ------------------------------------------------------------------ */

  function launchNotice() {
    return phone(`
      ${status()}
      ${homeHead()}
      <div class="m-body">
        ${homeFeed()}
        ${dim()}
        <div class="m-center-modal" style="top:49%;padding:24px 20px 18px;">
          <span class="m-close-corner">${ic("close")}</span>
          <div style="display:flex;align-items:center;gap:12px;margin-bottom:14px;">
            <span style="width:42px;height:42px;border-radius:13px;background:var(--accent);color:var(--accent-on);display:grid;place-items:center;flex:none;">${xMark("")}</span>
            <div>
              <div style="font-size:12px;font-weight:650;color:var(--accent-ink);">X岛公告</div>
              <div style="font-size:19px;font-weight:720;letter-spacing:-.015em;">维护与使用提示</div>
            </div>
          </div>
          <div style="font-size:14.5px;line-height:1.65;color:var(--ink);text-wrap:pretty;">
            <p style="margin:0 0 10px;">X岛目前正在进行维护，暂时无法访问，还请大家稍安勿躁。我们会尽快完成维护并恢复服务。</p>
            <p style="margin:0 0 12px;color:var(--ink-2);">最新动态请关注官方微博和微信公众号。请注意发言尺度，敏感问题讨论请务必使用【举报】功能。</p>
          </div>
          <div class="m-callout" style="margin:12px 0 14px;">${ic("alert")}<span>服务维护中，恢复时间以官方通知为准。</span></div>
          <div style="display:flex;align-items:center;justify-content:space-between;padding:10px 0 14px;border-top:1px solid var(--line);">
            <div>
              <div style="font-size:14px;font-weight:600;">不再提示这条公告</div>
              <div style="font-size:11.5px;color:var(--ink-2);margin-top:1px;">下次启动时直接进入社区</div>
            </div>
            ${switchEl(true)}
          </div>
          <div class="m-btn-primary">我知道了</div>
        </div>
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 02 — Home                                                          */
  /* ------------------------------------------------------------------ */

  function home() {
    return phone(`
      ${status()}
      ${homeTopActions()}
      ${homeHead()}
      <div class="m-body">
        <div class="m-scroll">
          ${homeFeed()}
        </div>
        <div class="m-fab" aria-label="图片下载队列">
          ${ic("stack")}
          <span class="badge">3</span>
        </div>
        ${tabBar()}
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 03 — Home quick scroll overlay                                     */
  /* ------------------------------------------------------------------ */

  function homeQuickScroll() {
    return phone(`
      ${status()}
      ${homeTopActions()}
      ${homeHead()}
      <div class="m-body">
        <div class="m-scroll" style="padding-bottom:0;">
          <div class="m-feed">
            <article class="m-post">
              ${postHeader("69968140", `<span class="m-badge admin">标记</span>`, "21/12/2026, 9:27")}
              <div class="m-post-content">谁家的乌纱帽掉地上了(　ﾟ 3ﾟ)</div>
              <div class="m-post-footer"><span class="m-meta">综合版1</span><span class="m-replies">${ic("comment", "ic-sm")} 2</span></div>
            </article>
            <article class="m-post">
              ${postHeader("69968163", "", "21/12/2026, 9:34")}
              <div class="m-post-content">有无神族</div>
              <div class="m-post-footer"><span class="m-meta">综合版1</span><span class="m-replies">${ic("comment", "ic-sm")} 0</span></div>
            </article>
            <article class="m-post">
              ${postHeader("69968182", "", "21/12/2026, 9:37")}
              <div class="m-post-content">里面还有用过的，这下出大事了，po 速速跟进，我要看后续</div>
              <div class="m-post-footer"><span class="m-meta">综合版1</span><span class="m-replies">${ic("comment", "ic-sm")} 0</span></div>
            </article>
            <article class="m-post">
              ${postHeader("69968014", `<span class="m-badge admin">PO</span>`, "21/12/2026, 8:52")}
              <div class="m-post-content">分享图片</div>
              <div class="m-img-row">
                <img class="m-thread-img sm" src="assets/med-2.jpg" alt="帖子配图">
              </div>
              <div class="m-post-footer"><span class="m-meta">综合版1</span><span class="m-replies">${ic("comment", "ic-sm")} 2</span></div>
            </article>
          </div>
        </div>
        <div class="m-quick-scroll">
          <span class="m-quick-btn">${ic("chevron-up")}顶部</span>
          <span class="m-quick-btn">底部${ic("chevron-down")}</span>
        </div>
        ${tabBar()}
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 04 — Forums menu                                                   */
  /* ------------------------------------------------------------------ */

  function forumsMenu() {
    const forum = (name, active = false) => `
      <div style="display:flex;align-items:center;gap:10px;min-height:46px;padding:0 16px;border-radius:12px;${active ? "background:var(--accent-soft);color:var(--accent-ink);font-weight:650;" : "color:var(--ink);"}">
        <span style="flex:1;font-size:15px;">${name}</span>
        ${active ? ic("check") : `<span style="color:var(--ink-3);">${ic("chevron-right", "ic-sm")}</span>`}
      </div>`;
    return phone(`
      ${status()}
      <div style="position:relative;flex:1;min-height:0;">
        <div style="position:absolute;inset:0;background:var(--surface);"></div>
        ${homeHead()}
        <div style="padding:0 16px 10px;">${homeFeed()}</div>
        <div class="m-dim soft" style="z-index:22;"></div>
        <div style="position:absolute;left:0;top:0;bottom:0;width:346px;z-index:24;background:var(--surface);border-right:1px solid var(--line);box-shadow:18px 0 40px rgba(0,0,0,.16);display:flex;flex-direction:column;">
          <div style="padding:14px 18px 12px;display:flex;align-items:center;gap:12px;">
            <span style="width:38px;height:38px;border-radius:12px;background:var(--accent);color:var(--accent-on);display:grid;place-items:center;">${xMark("")}</span>
            <div style="flex:1;">
              <div style="font-size:18px;font-weight:740;letter-spacing:-.015em;">X岛</div>
              <div style="font-size:11.5px;color:var(--ink-2);">匿名版 · 发现讨论</div>
            </div>
            <span class="m-btn">${ic("close")}</span>
          </div>
          <div style="padding:0 16px 10px;">
            <div class="m-field" style="min-height:42px;background:var(--surface-2);">${ic("search", "ic-sm")}<span class="grow placeholder" style="font-size:14px;color:var(--ink-3);">搜索板块</span></div>
          </div>
          <div style="padding:0 16px 10px;">${segmented(["全部板块", "收藏"], 0)}</div>
          <div style="flex:1;overflow:hidden;padding:0 8px;">
            <div class="m-section-label" style="padding:10px 10px 6px;">综合</div>
            ${forum("时间线")}
            ${forum("综合版1", true)}
            ${forum("DANGER/U")}
            ${forum("欢乐恶搞")}
            ${forum("速报2")}
            ${forum("都市怪谈(灵异)")}
            <div class="m-section-label" style="padding:14px 10px 6px;">创作</div>
            ${forum("绘画(二创)")}
            ${forum("故事(小说)")}
            ${forum("跑团")}
          </div>
          <div style="padding:10px 16px 28px;border-top:1px solid var(--line);display:flex;align-items:center;justify-content:space-between;font-size:12.5px;color:var(--ink-2);">
            <span>管理自定义板块</span>
            <span style="color:var(--ink-3);">X岛 4.45</span>
          </div>
        </div>
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 05 — Thread detail                                                 */
  /* ------------------------------------------------------------------ */

  function threadDetail() {
    return phone(`
      ${status()}
      ${backNav({ title: "综合版1", sub: "No.69968010 · 126 条回复" }, `<span class="m-po-toggle"><span>只看 PO</span>${switchEl(false)}</span>`)}
      <div class="m-body">
        <div class="m-scroll" style="padding-bottom:88px;">
          <div class="m-feed" style="border-top:0;">
            <article class="m-post op">
              ${postHeader("69968010", `<span class="m-badge po">PO</span>`, "21/12/2026, 8:52")}
              <div class="m-post-content">（´ﾟДﾟ\`）图转群，说是有人捡到了两盒吗啡，是不是马上能看到一院领导被开除了</div>
              <div class="m-img-row">
                <img class="m-thread-img md" src="assets/med-1.jpg" alt="帖子配图">
              </div>
              <div class="m-post-footer">
                <span class="m-meta">综合版1 · ySKF9I4</span>
                <span class="m-replies">${ic("comment", "ic-sm")} 126</span>
              </div>
            </article>
            <article class="m-post">
              ${postHeader("69968014", `<span class="m-badge po">PO</span>`, "21/12/2026, 8:52")}
              <div class="m-post-content">分享图片</div>
              <div class="m-img-row">
                <img class="m-thread-img sm" src="assets/med-2.jpg" alt="PO 分享的图片">
              </div>
              <div class="m-post-footer"><span class="m-meta">综合版1 · ySKF9I4</span><span class="m-replies">${ic("comment", "ic-sm")} 0</span></div>
            </article>
            <article class="m-post">
              ${postHeader("69968140", `<span class="m-badge admin">标记 · TzzvhGU</span>`, "21/12/2026, 9:27")}
              <div class="m-post-content">谁家的乌纱帽掉地上了(　ﾟ 3ﾟ)</div>
              <div class="m-post-footer"><span class="m-meta"><span class="m-link">回复</span></span><span class="m-replies">${ic("flag", "ic-sm")} 已标记</span></div>
            </article>
            <article class="m-post">
              ${postHeader("69968163", `<span class="m-badge soft">笔记 · 热心岛民</span>`, "21/12/2026, 9:34")}
              <div class="m-post-content">有无神族</div>
              <div class="m-post-footer"><span class="m-meta">综合版1</span><span class="m-replies">${ic("comment", "ic-sm")} 0</span></div>
            </article>
            <article class="m-post" style="background:var(--surface-2);">
              ${postHeader("69968182", "", "21/12/2026, 9:37")}
              <div class="m-post-content" style="color:var(--ink-2);">已屏蔽 1 位用户 · 点按查看</div>
              <div class="m-post-footer"><span class="m-meta">${ic("block", "ic-sm")} 屏蔽列表</span><span class="m-replies">显示</span></div>
            </article>
          </div>
        </div>
        ${threadToolbar(true)}
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 06 — Thread replies                                                */
  /* ------------------------------------------------------------------ */

  function threadReplies() {
    return phone(`
      ${status()}
      ${backNav({ title: "综合版1", sub: "No.69968010 · 只看回复" }, `<span class="m-po-toggle"><span>只看 PO</span>${switchEl(false)}</span>`)}
      <div class="m-body">
        <div class="m-scroll" style="padding-bottom:88px;">
          <div class="m-feed" style="border-top:0;">
            <article class="m-post">
              ${postHeader("69968277", "", "21/12/2026, 10:10")}
              <div class="m-post-content">快去看看，<span class="m-quote">&gt;&gt;No.69968010</span> 的图是不是真的？<br><span class="m-link">查看原串</span></div>
              <div class="m-post-footer"><span class="m-meta">综合版1</span><span class="m-replies">${ic("comment", "ic-sm")} 0</span></div>
            </article>
            <article class="m-post">
              ${postHeader("69968316", `<span class="m-badge po">PO</span>`, "21/12/2026, 10:25")}
              <div class="m-post-content"><span class="m-quote">&gt;&gt;No.69968277</span><br>这真能把老带进去吗（　ﾟ∀。）还是说已经...</div>
              <div class="m-post-footer"><span class="m-meta">综合版1 · ySKF9I4</span><span class="m-replies">${ic("comment", "ic-sm")} 1</span></div>
            </article>
            <article class="m-post">
              ${postHeader("69968328", "", "21/12/2026, 10:29")}
              <div class="m-post-content">有几个我是真怕了(　ﾟ∀。)<br>这下要变成年度热帖了</div>
              <div class="m-post-footer"><span class="m-meta">综合版1</span><span class="m-replies">${ic("comment", "ic-sm")} 0</span></div>
            </article>
            <article class="m-post">
              ${postHeader("69968359", "", "21/12/2026, 10:40")}
              <div class="m-post-content"><span class="m-quote">&gt;&gt;No.69968316</span><br>先别急，等官方通报吧。希望只是虚惊一场。</div>
              <div class="m-post-footer"><span class="m-meta">综合版1</span><span class="m-replies">${ic("comment", "ic-sm")} 2</span></div>
            </article>
          </div>
        </div>
        ${threadToolbar(true)}
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 07 — Thread load more                                              */
  /* ------------------------------------------------------------------ */

  function threadLoadMore() {
    return phone(`
      ${status()}
      ${backNav({ title: "综合版1", sub: "No.69968010 · 19 / 126 条回复" }, `<span class="m-po-toggle"><span>只看 PO</span>${switchEl(false)}</span>`)}
      <div class="m-body">
        <div class="m-scroll" style="padding-bottom:88px;">
          <div class="m-feed" style="border-top:0;">
            <article class="m-post">
              ${postHeader("69968328", "", "21/12/2026, 10:29")}
              <div class="m-post-content">有几个我是真怕了(　ﾟ∀。)<br>这下要变成年度热帖了</div>
              <div class="m-post-footer"><span class="m-meta">综合版1</span><span class="m-replies">${ic("comment", "ic-sm")} 0</span></div>
            </article>
            <article class="m-post">
              ${postHeader("69968359", "", "21/12/2026, 10:40")}
              <div class="m-post-content"><span class="m-quote">&gt;&gt;No.69968316</span><br>先别急，等官方通报吧。希望只是虚惊一场。</div>
              <div class="m-post-footer"><span class="m-meta">综合版1</span><span class="m-replies">${ic("comment", "ic-sm")} 2</span></div>
            </article>
          </div>
          <div class="m-pad" style="padding-top:14px;">
            <div class="m-btn-secondary" style="width:100%;">${ic("chevron-down")}加载下一页 · 第 1 / 7 页</div>
            <div style="text-align:center;margin-top:10px;font-size:12px;color:var(--ink-3);">已显示 19 / 126 条回复</div>
          </div>
        </div>
        ${threadToolbar(true)}
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 08 — Mini thread preview                                           */
  /* ------------------------------------------------------------------ */

  function miniThread() {
    return phone(`
      ${status()}
      ${backNav({ title: "综合版1", sub: "No.69968010 · 126 条回复" }, `<span class="m-po-toggle"><span>只看 PO</span>${switchEl(false)}</span>`)}
      <div class="m-body">
        <div class="m-scroll" style="padding-bottom:88px;">
          <div class="m-feed" style="border-top:0;">
            <article class="m-post op">
              ${postHeader("69968010", `<span class="m-badge po">PO</span>`, "21/12/2026, 8:52")}
              <div class="m-post-content">（´ﾟДﾟ\`）图转群，说是有人捡到了两盒吗啡，是不是马上能看到一院领导被开除了</div>
              <div class="m-img-row"><img class="m-thread-img md" src="assets/med-1.jpg" alt=""></div>
            </article>
          </div>
        </div>
        ${dim()}
        <div class="m-sheet" style="padding-bottom:34px;">
          <div class="m-grabber"></div>
          <div class="m-sheet-head">
            <div>
              <div class="m-sheet-title">No.69968010</div>
              <div class="m-sheet-sub">综合版1 · 126 条回复</div>
            </div>
            <span class="m-btn">${ic("close")}</span>
          </div>
          <div style="display:flex;gap:14px;align-items:flex-start;">
            <img src="assets/med-1.jpg" alt="" style="width:88px;height:88px;border-radius:12px;object-fit:cover;flex:none;">
            <div style="min-width:0;">
              <div style="font-size:15px;line-height:1.5;font-weight:520;">（´ﾟДﾟ\`）图转群，说是有人捡到了两盒吗啡，是不是马上能看到一院领导被开除了</div>
              <div style="font-size:12px;color:var(--ink-2);margin-top:6px;">ySKF9I4 · 21/12/2026, 8:52</div>
            </div>
          </div>
          <div style="display:flex;gap:10px;margin-top:16px;">
            <div class="m-btn-primary" style="flex:1;">打开完整串 ${ic("chevron-right")}</div>
            <div class="m-btn-secondary" style="width:48px;padding:0;">${ic("share")}</div>
          </div>
        </div>
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 09 — Photo browser                                                 */
  /* ------------------------------------------------------------------ */

  function photoBrowser() {
    return phone(
      `
      ${status()}
      ${nav({
        left: btn("chevron-left", "surface"),
        center: "1 / 1",
        right: btn("share", "surface"),
        line: false,
      })}
      <div class="m-photo-stage">
        <img src="assets/anime-tip.jpg" alt="Tips娘：欧尼酱，这个是鱼钩吗？">
        <div class="m-photo-caption">
          <div style="display:flex;align-items:center;justify-content:space-between;gap:10px;">
            <span class="title">综合版1 · Admin</span>
            <span style="font-size:11px;color:rgba(255,255,255,.55);">52752005</span>
          </div>
          <div class="sub">Tips娘：欧尼酱，这个是鱼钩吗？</div>
        </div>
      </div>
      ${homeInd()}`,
      { extra: "m-photo" }
    );
  }

  /* ------------------------------------------------------------------ */
  /* 10 — Reply composer                                                */
  /* ------------------------------------------------------------------ */

  function postReply() {
    return phone(`
      ${status()}
      ${nav({
        left: textBtn("取消", "neutral"),
        center: { title: "回复 #69968010", sub: "综合版1" },
        right: `<span class="m-btn text">发送</span>`,
      })}
      <div class="m-body">
        <div class="m-scroll">
          <div class="m-pad" style="padding-bottom:300px;">
            <div class="m-context">
              <span class="m-avatar-dot"></span>
              <span class="grow">回复 No.69968010 · ySKF9I4</span>
              <span class="m-x">${ic("close")}</span>
            </div>
            <div style="display:grid;grid-template-columns:1fr 1fr;gap:10px;margin-top:12px;">
              <div class="m-field placeholder">名字（选填）</div>
              <div class="m-field placeholder">电邮（选填）</div>
            </div>
            <div class="m-field area" style="margin-top:12px;flex-direction:column;gap:8px;min-height:236px;">
              <span style="color:var(--ink-2);">&gt;&gt;No.69968010</span>
              <span><span class="m-caret"></span></span>
            </div>
            <div style="margin-top:10px;display:flex;justify-content:space-between;font-size:12px;color:var(--ink-3);">
              <span>支持引用串号、插入图片与表情</span>
            </div>
          </div>
        </div>
        ${composeAccessory()}
        ${keyboard()}
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 11 — Emoji picker                                                  */
  /* ------------------------------------------------------------------ */

  function emojiPicker() {
    const faces = [
      "(´∀｀)",
      "(゜-゜)",
      "(￣▽￣)",
      "( ﾟ∀ﾟ)",
      "(*´ω｀*)",
      "(；一_一)",
      "(・_・;)",
      "(￣へ￣)",
      "┐(´д｀)┌",
      "(｀・ω・´)",
      "(๑•̀ㅂ•́)و",
      "(´；ω；`)",
    ];
    return phone(`
      ${status()}
      ${nav({
        left: textBtn("取消", "neutral"),
        center: { title: "回复 #69968010", sub: "综合版1" },
        right: `<span class="m-btn text">发送</span>`,
      })}
      <div class="m-body">
        <div class="m-scroll">
          <div class="m-pad" style="padding-bottom:340px;">
            <div class="m-field area" style="min-height:220px;"><span>&gt;&gt;No.69968010</span><span class="m-caret"></span></div>
          </div>
        </div>
        ${dim()}
        <div class="m-sheet" style="padding-bottom:28px;">
          <div class="m-grabber"></div>
          <div class="m-sheet-head" style="margin-bottom:10px;">
            <div>
              <div class="m-sheet-title">表情</div>
              <div class="m-sheet-sub">点按插入到光标位置</div>
            </div>
            <span class="m-btn">${ic("close")}</span>
          </div>
          ${segmented(["颜文字", "表情", "表情包"], 0)}
          <div class="m-emoji-grid">
            ${faces.map((f) => `<div class="m-emoji-cell">${f}</div>`).join("")}
          </div>
        </div>
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 12 — Draft selector                                                */
  /* ------------------------------------------------------------------ */

  function draftSelector() {
    const draft = (text, time, active = false) => `
      <div style="display:flex;align-items:flex-start;gap:12px;padding:12px;border-radius:14px;border:1px solid ${active ? "var(--accent)" : "var(--line)"};background:${active ? "var(--accent-soft)" : "var(--surface)"};margin-bottom:8px;">
        <span class="m-row-icon" style="background:${active ? "var(--surface)" : "var(--chip)"};">${ic("draft")}</span>
        <div style="flex:1;min-width:0;">
          <div style="font-size:14px;line-height:1.45;color:var(--ink);white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${text}</div>
          <div style="font-size:11.5px;color:var(--ink-2);margin-top:3px;font-variant-numeric:tabular-nums;">${time}</div>
        </div>
        <span style="color:var(--ink-3);">${ic("chevron-right", "ic-sm")}</span>
      </div>`;
    return phone(`
      ${status()}
      ${nav({
        left: textBtn("取消", "neutral"),
        center: { title: "回复 #69968010", sub: "综合版1" },
        right: `<span class="m-btn text">发送</span>`,
      })}
      <div class="m-body">
        <div class="m-scroll">
          <div class="m-pad" style="padding-bottom:340px;">
            <div class="m-field area" style="min-height:220px;"><span>&gt;&gt;No.69968010</span><span class="m-caret"></span></div>
          </div>
        </div>
        ${dim()}
        <div class="m-sheet" style="padding-bottom:28px;">
          <div class="m-grabber"></div>
          <div class="m-sheet-head">
            <div>
              <div class="m-sheet-title">草稿</div>
              <div class="m-sheet-sub">2 条已保存的草稿</div>
            </div>
            <span class="m-btn text">完成</span>
          </div>
          ${draft("新版本界面草案：顶部导航更清爽，帖子卡片更有层次", "13:04 · 今天", true)}
          ${draft("关于帖子字号的一些想法", "12:42 · 今天")}
          <div style="padding:8px 0 6px;text-align:center;font-size:12px;color:var(--ink-3);">点按恢复草稿，左滑可删除单条</div>
          <div class="m-btn-danger" style="margin-top:6px;">${ic("trash")}清空全部草稿</div>
        </div>
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 13 — New thread composer                                           */
  /* ------------------------------------------------------------------ */

  function postNew() {
    return phone(`
      ${status()}
      ${nav({
        left: textBtn("取消", "neutral"),
        center: { title: "发布新串", sub: "综合版1" },
        right: `<span class="m-btn text">发送</span>`,
      })}
      <div class="m-body">
        <div class="m-scroll">
          <div class="m-pad" style="padding-bottom:300px;">
            <div class="m-chiprow" style="margin-bottom:12px;">
              <span class="m-chip on">${ic("globe")}综合版1</span>
              <span class="m-chip">${ic("lock")}仅自己可见草稿</span>
            </div>
            <div style="display:grid;grid-template-columns:1fr 1fr;gap:10px;">
              <div class="m-field placeholder">名字（选填）</div>
              <div class="m-field placeholder">电邮（选填）</div>
            </div>
            <div class="m-field area" style="margin-top:12px;min-height:150px;color:var(--ink-3);">
              <span>说点什么…</span><span class="m-caret"></span>
            </div>
            <div style="display:flex;gap:10px;margin-top:12px;align-items:center;">
              <div style="position:relative;width:74px;height:74px;">
                <img src="assets/med-1.jpg" alt="" style="width:100%;height:100%;object-fit:cover;border-radius:12px;">
                <span style="position:absolute;top:-6px;right:-6px;width:22px;height:22px;border-radius:50%;background:var(--ink);color:var(--surface);display:grid;place-items:center;">${ic("close", "ic-sm")}</span>
              </div>
              <div style="width:74px;height:74px;border-radius:12px;border:1.5px dashed var(--line-strong);display:grid;place-items:center;color:var(--ink-3);">${ic("image")}</div>
              <div style="font-size:12px;color:var(--ink-2);line-height:1.45;padding-left:4px;">支持 JPG / PNG / GIF<br>单张图片自动压缩</div>
            </div>
          </div>
        </div>
        ${composeAccessory()}
        ${keyboard()}
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 14 — Report composer                                               */
  /* ------------------------------------------------------------------ */

  function postReport() {
    return phone(`
      ${status()}
      ${nav({
        left: textBtn("取消", "neutral"),
        center: { title: "举报", sub: "综合版1 · No.69968010" },
        right: `<span class="m-btn text">发送</span>`,
      })}
      <div class="m-body">
        <div class="m-scroll">
          <div class="m-pad" style="padding-bottom:300px;">
            <div class="m-context">
              <span class="m-row-icon" style="background:var(--amber-soft);color:var(--amber);">${ic("flag")}</span>
              <div class="grow">
                <div style="font-size:13px;font-weight:600;color:var(--ink);">举报 No.69968010</div>
                <div style="font-size:11.5px;margin-top:1px;">综合版1 · ySKF9I4</div>
              </div>
            </div>
            <div class="m-label">举报类型</div>
            <div class="m-chiprow">
              <span class="m-chip on">违规内容</span>
              <span class="m-chip">垃圾广告</span>
              <span class="m-chip">人身攻击</span>
              <span class="m-chip">其他</span>
            </div>
            <div class="m-label">补充说明</div>
            <div class="m-field area" style="min-height:160px;flex-direction:column;gap:2px;font-size:14px;line-height:1.6;">
              <span style="color:var(--ink-2);">http://www.nmbxd1.com/t/69968010</span>
              <span style="color:var(--ink-2);">&gt;&gt;No.69968010</span>
              <span>理由：</span>
              <span class="m-caret"></span>
            </div>
          </div>
        </div>
        ${composeAccessory()}
        ${keyboard()}
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 15 — Favourites                                                    */
  /* ------------------------------------------------------------------ */

  function favourites() {
    const savedRow = (id, uid, text, img, replies, forum = "综合版1") => `
      <div style="display:flex;gap:12px;padding:14px 16px;border-bottom:1px solid var(--line);">
        <img src="${img}" alt="" style="width:58px;height:58px;border-radius:12px;object-fit:cover;flex:none;">
        <div style="flex:1;min-width:0;">
          <div style="font-size:12px;color:var(--ink-2);font-variant-numeric:tabular-nums;margin-bottom:3px;">${id} · ${uid}</div>
          <div style="font-size:14.5px;line-height:1.45;color:var(--ink);display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden;">${text}</div>
          <div style="display:flex;align-items:center;gap:8px;margin-top:6px;font-size:11.5px;color:var(--ink-2);">
            <span>${forum}</span><span>·</span><span>${ic("comment", "ic-sm")} ${replies}</span>
          </div>
        </div>
        <span style="color:var(--accent);margin-top:2px;">${ic("star")}</span>
      </div>`;
    return phone(`
      ${status()}
      ${backNav("收藏与历史", `<span class="m-btn">${ic("edit")}</span>`)}
      <div class="m-body">
        <div class="m-scroll">
          <div style="padding:12px 16px 10px;">${segmented(["收藏", "历史"], 0)}</div>
          <div class="m-section-label tight" style="display:flex;justify-content:space-between;align-items:center;">
            <span>已收藏 3 条</span><span style="font-weight:500;color:var(--ink-3);">左滑移除</span>
          </div>
          <div class="m-group" style="border-top:1px solid var(--line);">
            ${savedRow("69968010", "ySKF9I4", "（´ﾟДﾟ`）图转群，说是有人捡到了两盒吗啡，是不是马上能看到一院领导被开除了", "assets/med-1.jpg", 126)}
            ${savedRow("52752005", "Admin", "欢迎来到X岛，一个半全新的二次元泛ACG讨论区", "assets/anime-tip.jpg", 7)}
            ${savedRow("69978574", "无名氏", "本来一直觉得这种转发求福之类的只是大家对美好生活的一个盼头。", "assets/boxes.jpg", 1)}
          </div>
          <div class="m-footer-note">收藏的串会保存在本机，换设备后不会自动同步。</div>
        </div>
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 16 — History                                                       */
  /* ------------------------------------------------------------------ */

  function historyScreen() {
    const histRow = (id, uid, text, img, time) => `
      <div style="display:flex;gap:12px;padding:13px 16px;border-bottom:1px solid var(--line);align-items:flex-start;">
        <img src="${img}" alt="" style="width:52px;height:52px;border-radius:11px;object-fit:cover;flex:none;">
        <div style="flex:1;min-width:0;">
          <div style="display:flex;justify-content:space-between;gap:8px;font-size:11.5px;color:var(--ink-2);font-variant-numeric:tabular-nums;">
            <span>${id} · ${uid}</span><span>${time}</span>
          </div>
          <div style="font-size:14px;line-height:1.45;margin-top:3px;color:var(--ink);display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden;">${text}</div>
        </div>
        <span style="color:var(--ink-3);margin-top:3px;">${ic("chevron-right", "ic-sm")}</span>
      </div>`;
    return phone(`
      ${status()}
      ${backNav("收藏与历史", `<span class="m-btn">${ic("edit")}</span>`)}
      <div class="m-body">
        <div class="m-scroll">
          <div style="padding:12px 16px 8px;">${segmented(["收藏", "历史"], 1)}</div>
          <div style="padding:2px 16px 10px;">${segmented(["浏览", "发送", "回复"], 0)}</div>
          <div class="m-section-label tight" style="display:flex;justify-content:space-between;align-items:center;">
            <span>最近浏览</span><span style="font-weight:500;color:var(--ink-3);">自动保存 100 条</span>
          </div>
          <div class="m-group">
            ${histRow("69968010", "ySKF9I4", "（´ﾟДﾟ`）图转群，说是有人捡到了两盒吗啡，是不是马上能看到一院领导被开除了", "assets/med-1.jpg", "13:10")}
            ${histRow("52752005", "Admin", "欢迎来到X岛，一个半全新的二次元泛ACG讨论区", "assets/anime-tip.jpg", "13:06")}
            ${histRow("69977487", "eGGaLz7", "和同学聊天时讨论未来的工作会不会被 AI 和机器人通通取代…", "assets/paper.jpg", "12:58")}
          </div>
          <div style="padding:16px;">
            <div class="m-btn-ghost">${ic("trash")}清空浏览记录</div>
          </div>
        </div>
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 17 — Settings top                                                  */
  /* ------------------------------------------------------------------ */

  function settingsTop() {
    return phone(`
      ${status()}
      ${backNav("设置")}
      <div class="m-body">
        <div class="m-scroll">
          <div class="m-section-label" style="padding-top:8px;">阅读与显示</div>
          <div class="m-group">
            ${row({ icon: "image", title: "显示图片", toggle: true, toggleOn: true })}
            ${row({ icon: "arrow-down", title: "显示快速滑动按钮", toggle: true, toggleOn: true })}
            ${row({ icon: "collapse", title: "收起超长的内容", sub: "长串里只显示前几段", toggle: true, toggleOn: false })}
            ${row({ icon: "type", title: "字体偏好", value: "默认" })}
            ${row({ icon: "moon", title: "黑夜模式", value: "跟随系统" })}
          </div>
          <div class="m-section-label">图片</div>
          <div class="m-group">
            ${row({ icon: "expand", title: "大图模式", sub: "直接显示原图尺寸", toggle: true, toggleOn: false })}
            ${row({ icon: "download", title: "图片下载完毕自动打开", toggle: true, toggleOn: true })}
            ${row({ icon: "stack", title: "显示图片下载管理器", sub: "首页右下角浮动按钮", toggle: true, toggleOn: true })}
          </div>
          <div class="m-section-label">草稿与记录</div>
          <div class="m-group">
            ${row({ icon: "draft", title: "显示草稿", toggle: true, toggleOn: true })}
          </div>
        </div>
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 18 — Settings tools                                                */
  /* ------------------------------------------------------------------ */

  function settingsTools() {
    return phone(`
      ${status()}
      ${backNav("设置")}
      <div class="m-body">
        <div class="m-scroll">
          <div class="m-section-label" style="padding-top:8px;">草稿与记录</div>
          <div class="m-group">
            ${row({ icon: "draft", title: "显示草稿", toggle: true, toggleOn: true })}
            ${row({ icon: "clock", title: "记录页码", sub: "再次打开串时回到上次位置", toggle: true, toggleOn: true })}
          </div>
          <div class="m-section-label">工具</div>
          <div class="m-group">
            ${row({ icon: "stack", title: "图片管理器", value: "5 张缓存", iconClass: "accent" })}
            ${row({ icon: "cookie", title: "饼干管理器", value: "1 个", iconClass: "accent" })}
            ${row({ icon: "flag", title: "标记管理器", value: "4 个" })}
            ${row({ icon: "trash", title: "清空缓存", sub: "缩图与网络缓存", chevron: false })}
            ${row({ icon: "message", title: "意见反馈", chevron: true })}
            ${row({ icon: "user", title: "作者主页", right: `<span class="m-row-value">${ic("external", "ic-sm")}</span>`, chevron: false })}
          </div>
          <div class="m-section-label">关于</div>
          <div class="m-group">
            ${row({ icon: "info", title: "版本", value: "4.45 (4.45.1)", chevron: false })}
            ${row({ icon: "shield", title: "隐私与数据", value: "仅保存在本机" })}
          </div>
          <div class="m-footer-note" style="text-align:center;padding-top:16px;">X岛 4.45 · 为岛民制作</div>
        </div>
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 19 — Text size selector                                            */
  /* ------------------------------------------------------------------ */

  function textSize() {
    const option = (title, sample, size, on = false) => `
      <div class="m-check-row${on ? " on" : ""}">
        <span class="m-check-mark">${ic("check")}</span>
        <div style="flex:1;min-width:0;">
          <div style="font-size:14px;font-weight:650;color:var(--ink);">${title}</div>
          <div style="font-size:${size}px;line-height:1.4;color:var(--ink-2);margin-top:1px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;">${sample}</div>
        </div>
      </div>`;
    return phone(`
      ${status()}
      ${backNav("设置")}
      <div class="m-body">
        <div class="m-scroll">${settingsTopContent()}</div>
        ${dim()}
        <div class="m-sheet" style="padding-bottom:30px;">
          <div class="m-grabber"></div>
          <div class="m-sheet-head">
            <div>
              <div class="m-sheet-title">字体偏好</div>
              <div class="m-sheet-sub">调整帖子和回复的文字大小</div>
            </div>
            <span class="m-btn">${ic("close")}</span>
          </div>
          ${option("默认", "这是一段帖子正文的默认字号。", 15, true)}
          ${option("偏小", "这是一段帖子正文的偏小字号。", 14)}
          ${option("偏大", "这是一段帖子正文的偏大字号。", 17)}
          ${option("特大", "这是一段帖子正文的特大字号。", 19)}
          <div class="m-btn-primary" style="margin-top:12px;">完成</div>
        </div>
      </div>
      ${homeInd()}`);
  }

  function settingsTopContent() {
    return `
      <div class="m-section-label" style="padding-top:8px;">阅读与显示</div>
      <div class="m-group">
        ${row({ icon: "image", title: "显示图片", toggle: true, toggleOn: true })}
        ${row({ icon: "arrow-down", title: "显示快速滑动按钮", toggle: true, toggleOn: true })}
        ${row({ icon: "collapse", title: "收起超长的内容", toggle: true, toggleOn: false })}
        ${row({ icon: "type", title: "字体偏好", value: "默认" })}
        ${row({ icon: "moon", title: "黑夜模式", value: "跟随系统" })}
      </div>`;
  }

  /* ------------------------------------------------------------------ */
  /* 20 — Theme selector                                                */
  /* ------------------------------------------------------------------ */

  function themeSelector() {
    const preview = (bg, surface, ink) => `
      <span style="width:52px;height:38px;border-radius:9px;background:${bg};border:1px solid var(--line);padding:5px;display:flex;flex-direction:column;gap:3px;flex:none;">
        <span style="width:22px;height:4px;border-radius:9px;background:${ink};opacity:.85;"></span>
        <span style="flex:1;border-radius:5px;background:${surface};"></span>
      </span>`;
    const option = ({ title, sub, previewHtml, on = false }) => `
      <div class="m-check-row${on ? " on" : ""}" style="padding:10px 12px;">
        ${previewHtml}
        <div style="flex:1;min-width:0;">
          <div style="font-size:14px;font-weight:650;color:var(--ink);">${title}</div>
          <div style="font-size:11.5px;color:var(--ink-2);margin-top:1px;">${sub}</div>
        </div>
        <span class="m-check-mark">${ic("check")}</span>
      </div>`;
    return phone(`
      ${status()}
      ${backNav("设置")}
      <div class="m-body">
        <div class="m-scroll">${settingsTopContent()}</div>
        ${dim()}
        <div class="m-sheet" style="padding-bottom:30px;">
          <div class="m-grabber"></div>
          <div class="m-sheet-head">
            <div>
              <div class="m-sheet-title">外观</div>
              <div class="m-sheet-sub">选择你偏好的界面主题</div>
            </div>
            <span class="m-btn">${ic("close")}</span>
          </div>
          ${option({ title: "跟随 iOS 系统设置", sub: "随系统自动切换浅色 / 深色", previewHtml: preview("#f4f2ee", "#ffffff", "#17181a"), on: true })}
          ${option({ title: "普通模式", sub: "始终使用浅色界面", previewHtml: preview("#ffffff", "#f4f2ee", "#5e636a") })}
          ${option({ title: "黑夜模式", sub: "始终使用深色界面", previewHtml: preview("#0f1012", "#202226", "#f3f2ef") })}
          <div class="m-btn-primary" style="margin-top:12px;">完成</div>
        </div>
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 21 — Image cache manager                                           */
  /* ------------------------------------------------------------------ */

  function imageManager() {
    const tile = (src, selected = false, alt = "") => `
      <div class="m-image-tile">
        <img src="${src}" alt="${alt}">
        <span class="sel${selected ? " on" : ""}"></span>
      </div>`;
    return phone(`
      ${status()}
      ${nav({
        left: btn("chevron-left", "ic-lg"),
        center: segmented(["大图", "缩图", "全部"], 1, "width:220px;"),
        right: btn("trash"),
      })}
      <div class="m-body">
        <div class="m-scroll">
          <div style="display:flex;align-items:center;justify-content:space-between;padding:12px 16px 8px;">
            <div>
              <div style="font-size:13px;font-weight:650;">缩图缓存</div>
              <div style="font-size:11.5px;color:var(--ink-2);margin-top:1px;">5 张图片 · 2.1 MB · 本机</div>
            </div>
            <span class="m-btn text">管理</span>
          </div>
          <div class="m-image-grid">
            ${tile("assets/anime-tip.jpg", true, "置顶帖配图")}
            ${tile("assets/med-1.jpg", false, "帖子配图")}
            ${tile("assets/boxes.jpg", false, "帖子配图")}
            ${tile("assets/paper.jpg", false, "帖子配图")}
            ${tile("assets/med-2.jpg", false, "帖子配图")}
          </div>
          <div class="m-footer-note" style="padding-top:4px;">点按查看大图，长按选择图片。清空缩图后再次浏览会自动重新下载。</div>
        </div>
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 22 — Feedback                                                      */
  /* ------------------------------------------------------------------ */

  function feedback() {
    return phone(`
      ${status()}
      ${backNav("意见反馈")}
      <div class="m-body">
        <div class="m-scroll">
          <div class="m-pad" style="padding-bottom:300px;">
            <div style="padding:8px 0 14px;">
              <h3 style="margin:0;font-size:20px;letter-spacing:-.02em;font-weight:720;">告诉我们哪里可以做得更好</h3>
              <p style="margin:5px 0 0;font-size:13px;line-height:1.5;color:var(--ink-2);">你的反馈会直接发送给开发者，不会公开你的联系方式。</p>
            </div>
            <div class="m-label">反馈类型</div>
            <div class="m-chiprow">
              <span class="m-chip on">建议</span>
              <span class="m-chip">问题</span>
              <span class="m-chip">其他</span>
            </div>
            <div class="m-label">内容</div>
            <div class="m-field area" style="min-height:150px;">我的联系方式是：</div>
            <div class="m-label">联系方式（选填）</div>
            <div class="m-field placeholder">邮箱或其它联系方式</div>
            <div style="margin-top:12px;display:flex;gap:8px;font-size:12px;color:var(--ink-2);align-items:flex-start;">
              ${ic("lock", "ic-sm")}<span>反馈内容仅用于改进产品，不包含自动收集的个人信息。</span>
            </div>
          </div>
        </div>
        ${composeAccessory()}
        ${keyboard()}
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 23 — Marker manager                                                */
  /* ------------------------------------------------------------------ */

  function markerManager() {
    const marker = (uid, sub, color, icon = "flag") => `
      <div class="m-row">
        <span class="m-flag-dot" style="background:${color};color:var(--ink);">${ic(icon)}</span>
        <div class="m-row-main">
          <div class="m-row-title" style="font-variant-numeric:tabular-nums;">${uid}</div>
          <div class="m-row-sub">${sub}</div>
        </div>
        <span class="m-row-chev">${ic("chevron-right")}</span>
      </div>`;
    return phone(`
      ${status()}
      ${nav({ left: btn("close"), center: "标记管理", right: textBtn("编辑") })}
      <div class="m-body">
        <div class="m-scroll">
          <div class="m-callout" style="margin:10px 16px;">${ic("info")}<span>标记后会在这位用户的帖子上显示颜色与昵称；屏蔽后默认折叠其内容。</span></div>
          <div class="m-section-label">待定 · 1</div>
          <div class="m-group">
            ${marker("ySKF9I4", "选择颜色后生效", "var(--accent-soft)", "flag")}
          </div>
          <div class="m-section-label">已标记 · 2</div>
          <div class="m-group">
            ${marker("TzzvhGU", "橙旗 · 未设置昵称", "#ffd0b8")}
            ${marker("XMxcx6p", "蓝色 · 昵称：热心岛民", "#c9dcff")}
          </div>
          <div class="m-section-label">已屏蔽 · 1</div>
          <div class="m-group">
            ${marker("THRT5HA", "屏蔽其全部内容", "var(--chip)", "block")}
          </div>
        </div>
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 24 — Marker colour picker                                          */
  /* ------------------------------------------------------------------ */

  function markerColour() {
    return phone(`
      ${status()}
      ${nav({ left: btn("close"), center: "标记管理", right: textBtn("编辑") })}
      <div class="m-body">
        <div class="m-scroll">
          <div class="m-section-label">已标记 · 2</div>
          <div class="m-group">
            <div class="m-row"><span class="m-flag-dot" style="background:var(--chip);">${ic("flag")}</span><div class="m-row-main"><div class="m-row-title">TzzvhGU</div><div class="m-row-sub">橙旗 · 未设置昵称</div></div></div>
          </div>
        </div>
        ${dim()}
        <div class="m-sheet" style="padding-bottom:30px;">
          <div class="m-grabber"></div>
          <div class="m-sheet-head">
            <div>
              <div class="m-sheet-title">标记用户</div>
              <div class="m-sheet-sub">UID · TzzvhGU</div>
            </div>
            <span class="m-btn">${ic("close")}</span>
          </div>
          <div style="display:flex;align-items:center;gap:12px;padding:12px;border-radius:14px;background:var(--surface-2);border:1px solid var(--line);">
            <span class="m-flag-dot" style="width:40px;height:40px;background:#ffd0b8;">${ic("flag")}</span>
            <div style="flex:1;">
              <div class="m-label" style="margin:0 0 4px;">昵称</div>
              <div class="m-field" style="min-height:38px;background:var(--surface);padding:7px 10px;">热心岛民</div>
            </div>
          </div>
          <div class="m-label">标记颜色</div>
          <div class="m-swatches">
            ${["#17181a", "#b93024", "#e94e24", "#d99a1c", "#2f7d4f", "#4169c9", "#6f4bb8"]
              .map((c, i) => `<span class="m-swatch${i === 2 ? " on" : ""}" style="background:${c};"></span>`)
              .join("")}
          </div>
          <div style="display:flex;gap:10px;">
            <div class="m-btn-secondary" style="flex:1;">取消</div>
            <div class="m-btn-primary" style="flex:1.4;">保存标记</div>
          </div>
          <div class="m-btn-ghost" style="margin-top:6px;color:var(--danger);">移除标记</div>
        </div>
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 25 — Cookie manager                                                */
  /* ------------------------------------------------------------------ */

  function cookieManager() {
    return phone(`
      ${status()}
      ${nav({
        left: btn("chevron-left", "ic-lg"),
        center: segmented(["新鲜", "保鲜"], 0, "width:164px;"),
        right: btn("plus"),
      })}
      <div class="m-body">
        <div class="m-scroll">
          <div class="m-callout" style="margin:12px 16px;">${ic("lock")}<span>饼干用于识别发帖身份，相当于登录凭证。请勿把饼干或二维码分享给陌生人。</span></div>
          <div class="m-section-label" style="display:flex;justify-content:space-between;align-items:center;">
            <span>当前使用</span><span style="font-weight:500;color:var(--ink-3);">1 个</span>
          </div>
          <div class="m-group">
            <div style="padding:14px 16px;border-bottom:1px solid var(--line);">
              <div style="display:flex;align-items:center;justify-content:space-between;gap:8px;">
                <div style="display:flex;align-items:center;gap:8px;">
                  <span style="font-size:15px;font-weight:650;">userhash</span>
                  <span class="m-badge green">使用中</span>
                </div>
                <span style="color:var(--ink-3);">${ic("copy", "ic-sm")}</span>
              </div>
              <div style="font-family:var(--mono);font-size:12.5px;color:var(--ink);margin-top:8px;letter-spacing:.01em;">DEMO-4F8A-2C91-7E3B</div>
              <div style="display:flex;align-items:center;justify-content:space-between;gap:8px;margin-top:8px;font-size:12px;color:var(--ink-2);">
                <span>www.nmbxd1.com</span>
                <span>有效至 23/Dec/2027</span>
              </div>
            </div>
            <div class="m-row" style="border-bottom:0;">
              <span class="m-row-icon">${ic("archive")}</span>
              <div class="m-row-main"><div class="m-row-title">保鲜区</div><div class="m-row-sub">已归档 1 个旧饼干</div></div>
              <span class="m-row-chev">${ic("chevron-right")}</span>
            </div>
          </div>
          <div style="padding:16px;">
            <div class="m-btn-primary">${ic("scan")}扫描 / 导入饼干</div>
          </div>
          <div class="m-footer-note" style="text-align:center;">没有饼干也可以只看帖；发帖前需要先导入。</div>
        </div>
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 26 — Cookie detail                                                 */
  /* ------------------------------------------------------------------ */

  function cookieDetail() {
    return phone(`
      ${status()}
      ${backNav("饼干")}
      <div class="m-body">
        <div class="m-scroll">
          <div class="m-pad" style="padding-bottom:36px;">
            <div class="m-label" style="margin-top:4px;">饼干数值</div>
            <div class="m-field" style="justify-content:space-between;">
              <span style="font-family:var(--mono);font-size:13px;letter-spacing:.01em;">DEMO-4F8A-2C91-7E3B</span>
              <span style="display:flex;gap:6px;color:var(--ink-3);">${ic("eye", "ic-sm")}${ic("copy", "ic-sm")}</span>
            </div>
            <div class="m-label">所属岛屿</div>
            ${segmented(["主岛", "备胎岛"], 0)}
            <div class="m-callout" style="margin-top:12px;">${ic("info")}<span>切换岛屿后，会使用对应的域名保存并启用这个饼干。</span></div>
            <div style="display:grid;grid-template-columns:1fr 1.6fr;gap:10px;margin-top:16px;">
              <div class="m-btn-secondary">重置</div>
              <div class="m-btn-primary">启用并保存</div>
            </div>
            <div class="m-section-label" style="padding-left:0;margin-top:8px;">分享与安全</div>
            <div class="m-group inset" style="margin:0;">
              ${row({ icon: "qr", title: "分享饼干二维码", sub: "生成只包含这个饼干的二维码", chevron: true })}
              ${row({ icon: "trash", title: "删除饼干", sub: "删除后需要重新导入", danger: true, chevron: false })}
            </div>
          </div>
        </div>
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 27 — Cookie QR share                                               */
  /* ------------------------------------------------------------------ */

  function cookieQR() {
    return phone(`
      ${status()}
      ${backNav("分享饼干")}
      <div class="m-body">
        <div class="m-scroll">
          <div class="m-share-stage">
            <div class="m-qr-card">
              <img src="assets/cookie-qr.png" alt="饼干二维码">
              <div class="m-qr-value">DEMO-4F8A-2C91-7E3B</div>
            </div>
            <div class="hint">让朋友在客户端「饼干管理器」中扫码，<br>即可导入同一个身份。</div>
          </div>
          <div style="padding:16px;">
            <div class="m-btn-primary">${ic("download")}保存到相册</div>
            <div class="m-btn-secondary" style="margin-top:10px;">${ic("share")}系统分享</div>
            <div class="m-callout" style="margin-top:16px;">${ic("alert")}<span>二维码包含你的发帖身份。只分享给信任的人，任何拿到二维码的人都可以用你的身份发帖。</span></div>
          </div>
        </div>
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 28 — QR scanner                                                    */
  /* ------------------------------------------------------------------ */

  function qrScanner() {
    return phone(
      `
      ${status()}
      ${nav({ left: btn("chevron-left"), center: "扫描饼干二维码", line: false })}
      <div class="m-scanner-stage">
        <div class="m-viewfinder">
          <span></span><span></span><span></span><span></span>
          <div class="m-scan-line"></div>
        </div>
        <div class="m-scanner-copy">
          <h4>将饼干二维码放入框内</h4>
          <p>扫码后自动填入饼干数值，确认后即可启用。</p>
        </div>
        <div class="m-scanner-actions">
          <div class="m-btn-secondary" style="min-height:48px;">${ic("image")}从系统图片库中选择</div>
          <div style="text-align:center;font-size:11.5px;color:rgba(255,255,255,.5);">也可以使用相机扫描本地图片中的二维码</div>
        </div>
      </div>
      ${homeInd()}`,
      { extra: "m-scanner" }
    );
  }

  /* ------------------------------------------------------------------ */
  /* 29 — Image downloads                                               */
  /* ------------------------------------------------------------------ */

  function imageDownloads() {
    return phone(`
      ${status()}
      ${homeTopActions()}
      ${homeHead()}
      <div class="m-body">
        <div class="m-scroll">${homeFeed()}</div>
        ${dim()}
        <div class="m-sheet" style="padding-bottom:30px;min-height:360px;">
          <div class="m-grabber"></div>
          <div class="m-sheet-head">
            <div>
              <div class="m-sheet-title">图片下载</div>
              <div class="m-sheet-sub">下载进度与最近完成</div>
            </div>
            <span class="m-btn text neutral">全部暂停</span>
          </div>
          <div class="m-empty" style="padding:28px 24px 22px;">
            <span class="m-empty-icon">${ic("stack")}</span>
            <h4>没有下载中的图片</h4>
            <p>在帖子里点开图片即可开始下载，进度会显示在这里。</p>
          </div>
          <div class="m-btn-secondary">${ic("stack")}打开图片管理器</div>
          <div class="m-footer-note" style="text-align:center;padding-top:10px;">已下载 5 张缩图 · 2.1 MB</div>
        </div>
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 30 — More info                                                     */
  /* ------------------------------------------------------------------ */

  function moreInfo() {
    return phone(`
      ${status()}
      ${nav({ left: btn("close"), center: "综合版1", right: btn("share") })}
      <div class="m-body">
        <div class="m-scroll">
          <div class="m-hero-banner">
            <span class="mark">${xMark("")}</span>
            <div>
              <h4>综合版1</h4>
              <p>综合讨论 · 发帖间隔 30 秒 · 公开版块</p>
            </div>
          </div>
          <div class="m-rules">
            <h5>版规与说明</h5>
            <p>• 重新出发。请先阅读 <span class="m-link">全岛总版规（No.50000001）</span>，了解发帖与回复的基本约定。</p>
            <p>• 关于 X岛与 A岛关系的说明，请查看置顶串 <span class="m-link">No.50000002</span>。</p>
            <p>• 建议开串时抛弃非必要性的身份标签，直接进入话题，避免不友善的预设。</p>
            <p>• 综合版为综合性版块，请优先选择关联性强的分版：<span class="m-link">围炉</span>、<span class="m-link">速报2</span>、<span class="m-link">日记</span>、<span class="m-link">圈内</span>。</p>
            <div class="m-callout" style="margin-top:14px;">${ic("info")}<span>本版发文间隔为 30 秒。举报不良内容时，请附上串地址和发言者 ID。</span></div>
          </div>
        </div>
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 31 — Notification centre                                           */
  /* ------------------------------------------------------------------ */

  function notificationCentre() {
    const notif = ({ title, body, time, unread = false }) => `
      <div style="display:flex;gap:12px;padding:14px 16px;border-bottom:1px solid var(--line);${unread ? "background:var(--surface);" : ""}">
        <span style="width:8px;height:8px;border-radius:50%;background:${unread ? "var(--accent)" : "transparent"};margin-top:7px;flex:none;"></span>
        <div style="flex:1;min-width:0;">
          <div style="display:flex;align-items:baseline;justify-content:space-between;gap:10px;">
            <div style="font-size:14.5px;font-weight:${unread ? "680" : "550"};color:var(--ink);">${title}</div>
            <span style="font-size:11px;color:var(--ink-3);white-space:nowrap;font-variant-numeric:tabular-nums;">${time}</span>
          </div>
          <div style="font-size:13px;line-height:1.5;color:var(--ink-2);margin-top:3px;display:-webkit-box;-webkit-line-clamp:2;-webkit-box-orient:vertical;overflow:hidden;">${body}</div>
        </div>
      </div>`;
    return phone(`
      ${status()}
      ${backNav("通知中心", `<span class="m-btn">${ic("edit")}</span>`)}
      <div class="m-body">
        <div class="m-scroll">
          <div style="padding:12px 16px 10px;">${segmented(["全部", "未读 2"], 0)}</div>
          <div class="m-section-label tight" style="display:flex;justify-content:space-between;"><span>最近通知</span><span style="font-weight:500;color:var(--ink-3);">左滑管理</span></div>
          <div class="m-group">
            ${notif({ title: "有人回复了你的串", body: ">>No.69968010 我也看到了，蹲一个后续。", time: "13:02", unread: true })}
            ${notif({ title: "客户端公告", body: "近期将优化图片加载与帖子阅读体验，感谢各位岛民的支持。", time: "12:00", unread: true })}
            ${notif({ title: "草稿提醒", body: "草稿已自动保存，可在发布前随时恢复。", time: "11:00" })}
          </div>
          <div class="m-footer-note" style="text-align:center;padding-top:16px;">通知会在打开应用时自动刷新</div>
        </div>
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 32 — Debug settings                                                */
  /* ------------------------------------------------------------------ */

  function debugSettings() {
    const kv = (k, v) => `<div class="m-kv"><dt>${k}</dt><dd>${v}</dd></div>`;
    return phone(`
      ${status()}
      ${backNav("DEBUG 设置")}
      <div class="m-body">
        <div class="m-scroll">
          <div class="m-warning" style="margin-top:12px;">${ic("alert")}<span>仅 DEBUG 构建可用。Release 4.45 的「设置」页不会显示这个入口。</span></div>
          <div style="padding:4px 16px 12px;">
            <div class="m-field" style="min-height:42px;background:var(--surface-2);">${ic("search", "ic-sm")}<span class="grow placeholder" style="font-size:14px;color:var(--ink-3);">筛选配置项</span></div>
          </div>
          <div class="m-section-label tight">当前配置</div>
          <div class="m-group">
            <dl class="m-list-clean">
              ${kv("ac_isle_host", "https://www.nmbxd1.com/")}
              ${kv("forum_list_url", "http://www.nmbxd1.com/homepage")}
              ${kv("thread_list_host", "https://www.nmbxd1.com/Api/showf/id/&lt;kForumID&gt;/page/&lt;kPageNumber&gt;")}
              ${kv("threads_per_page", "20")}
              ${kv("response_per_page", "19")}
              ${kv("upload_image_pixel_limit", "5595136")}
              ${kv("configuration_version", "5")}
            </dl>
          </div>
          <div class="m-footer-note">配置会随远端设置更新，请以实际运行值为准。</div>
        </div>
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 33 — Custom forum manager                                          */
  /* ------------------------------------------------------------------ */

  function addCustomForum() {
    return phone(`
      ${status()}
      ${nav({ left: btn("close"), center: "自定义板块", right: textBtn("编辑") })}
      <div class="m-body">
        <div class="m-scroll">
          <div class="m-empty" style="padding-top:96px;">
            <span class="m-empty-icon">${ic("grid")}</span>
            <h4>还没有自定义板块</h4>
            <p>添加后可以在侧边栏快速进入，适合常看的冷门或自建板块。</p>
          </div>
          <div style="padding:0 20px;">
            <div class="m-btn-primary">${ic("plus")}添加自定义板块</div>
          </div>
          <div class="m-callout" style="margin:22px 16px;">${ic("info")}<span>4.45 版本中板块切换分段控件已移除，此页面暂不可从界面进入；这里保留完整流程供设计参考。</span></div>
        </div>
      </div>
      ${homeInd()}`);
  }

  /* ------------------------------------------------------------------ */
  /* 34 / 35 — Dark appearance                                          */
  /* ------------------------------------------------------------------ */

  function homeDark() {
    return phone(home().replace(/^<div class="phone-mock[^>]*>/, "").replace(/<\/div>$/, ""), { dark: true });
  }

  function threadDark() {
    return phone(
      threadDetail().replace(/^<div class="phone-mock[^>]*>/, "").replace(/<\/div>$/, ""),
      { dark: true }
    );
  }

  window.CIVMockups = {
    launchNotice,
    home,
    homeQuickScroll,
    forumsMenu,
    threadDetail,
    threadReplies,
    threadLoadMore,
    miniThread,
    photoBrowser,
    postReply,
    emojiPicker,
    draftSelector,
    postNew,
    postReport,
    favourites,
    history: historyScreen,
    settingsTop,
    settingsTools,
    textSize,
    themeSelector,
    imageManager,
    feedback,
    markerManager,
    markerColour,
    cookieManager,
    cookieDetail,
    cookieQR,
    qrScanner,
    imageDownloads,
    moreInfo,
    notificationCentre,
    debugSettings,
    addCustomForum,
    homeDark,
    threadDark,
  };
})();
