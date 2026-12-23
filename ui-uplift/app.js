(function () {
  "use strict";

  const screens = window.CIVScreens || [];
  const mockups = window.CIVMockups || {};
  const labels = {
    core: "Reading & navigation",
    compose: "Posting & drafts",
    library: "Settings, tools & cookies",
    info: "Info & notifications",
    appearance: "Appearance",
    other: "Debug & legacy",
  };
  const filterDefs = [
    { key: "all", label: "All screens" },
    { key: "core", label: "Reading" },
    { key: "compose", label: "Posting" },
    { key: "library", label: "Settings & tools" },
    { key: "info", label: "Info" },
    { key: "appearance", label: "Appearance" },
    { key: "other", label: "Debug & legacy" },
  ];

  const list = document.getElementById("screen-list");
  const filters = document.getElementById("filters");
  const themeButtons = Array.from(document.querySelectorAll("[data-theme-set]"));
  const lightbox = document.getElementById("lightbox");
  const lightboxBody = document.getElementById("lightbox-body");
  const lightboxTitle = document.getElementById("lightbox-title");
  const lightboxMeta = document.getElementById("lightbox-meta");
  const lightboxClose = document.getElementById("lightbox-close");

  const mockHtmlByKey = new Map();

  function tagMarkup(tags) {
    return (tags || [])
      .map((tag) => `<span class="tag ${tag.cls || ""}">${tag.label}</span>`)
      .join("");
  }

  function cardMarkup(screen) {
    const renderer = mockups[screen.render];
    const mockHtml = renderer ? renderer() : "";
    mockHtmlByKey.set(screen.key, mockHtml);
    const changes = (screen.changes || []).map((item) => `<li>${item}</li>`).join("");
    return `
      <article class="screen-card" id="screen-${screen.key}" data-group="${screen.group}">
        <header class="screen-head">
          <div class="screen-title-wrap">
            <div class="screen-title">
              <span class="screen-num">${screen.id}</span>
              <h3>${screen.title}</h3>
            </div>
            <p class="screen-cn">${screen.cn} · ${labels[screen.group] || screen.group}</p>
          </div>
          <div class="tags">${tagMarkup(screen.tags)}</div>
        </header>
        <div class="compare-grid">
          <figure class="shot">
            <figcaption class="shot-caption">
              <span>Existing 4.45</span>
              <span class="kind">Simulator capture</span>
              <button class="zoom-btn" type="button" data-zoom="${screen.key}" aria-label="Enlarge ${screen.title} comparison">Zoom</button>
            </figcaption>
            <div class="device device-existing">
              <div class="device-inner">
                <img src="${screen.existing}" alt="Existing 4.45 screenshot of ${screen.title}">
              </div>
            </div>
          </figure>
          <figure class="shot">
            <figcaption class="shot-caption">
              <span>UI uplift</span>
              <span class="kind">Concept mockup</span>
              <button class="zoom-btn" type="button" data-zoom="${screen.key}" aria-label="Enlarge ${screen.title} comparison">Zoom</button>
            </figcaption>
            <div class="device device-uplift">
              <div class="device-inner">${mockHtml}</div>
            </div>
          </figure>
          <aside class="notes">
            <h4>What was wrong</h4>
            <p>${screen.problem}</p>
            <h4>Uplift</h4>
            <p>${screen.uplift}</p>
            <ul>${changes}</ul>
            <div class="audit-verdict">Reviewed against iOS HIG and the 44pt / 4.5:1 floor.</div>
          </aside>
        </div>
      </article>`;
  }

  const viewKey = new URLSearchParams(location.search).get("view");
  const singleScreen = viewKey ? screens.find((item) => item.key === viewKey) : null;
  if (singleScreen) {
    document.body.classList.add("single-view");
    list.innerHTML = cardMarkup(singleScreen);
  } else {
    list.innerHTML = screens.map(cardMarkup).join("");
  }

  if (location.hash) {
    requestAnimationFrame(() => {
      const target = document.querySelector(location.hash);
      if (target) target.scrollIntoView({ block: "start" });
    });
  }

  // Filters
  const counts = screens.reduce((acc, screen) => {
    acc.all = (acc.all || 0) + 1;
    acc[screen.group] = (acc[screen.group] || 0) + 1;
    return acc;
  }, {});

  filters.innerHTML = filterDefs
    .map(
      (def) => `
        <button class="filter" type="button" data-filter="${def.key}" aria-pressed="${def.key === "all"}">
          ${def.label} <span style="opacity:.6;font-variant-numeric:tabular-nums;">${counts[def.key] || 0}</span>
        </button>`
    )
    .join("");

  let activeFilter = "all";
  function applyFilter(key) {
    activeFilter = key;
    filters.querySelectorAll(".filter").forEach((button) => {
      button.setAttribute("aria-pressed", button.dataset.filter === key ? "true" : "false");
    });
    list.querySelectorAll(".screen-card").forEach((card) => {
      card.hidden = key !== "all" && card.dataset.group !== key;
    });
  }

  filters.addEventListener("click", (event) => {
    const button = event.target.closest(".filter");
    if (button) applyFilter(button.dataset.filter);
  });

  // Dark preview for mockups
  let darkPreview = false;
  function applyTheme(theme) {
    darkPreview = theme === "dark";
    document.body.classList.toggle("dark-preview", darkPreview);
    themeButtons.forEach((button) => {
      button.setAttribute("aria-pressed", button.dataset.themeSet === theme ? "true" : "false");
    });
  }

  themeButtons.forEach((button) => {
    button.addEventListener("click", () => applyTheme(button.dataset.themeSet));
  });

  const initialTheme = new URLSearchParams(location.search).get("theme");
  if (initialTheme === "dark" || initialTheme === "light") {
    applyTheme(initialTheme);
  }

  // Lightbox
  let lastFocused = null;
  function openLightbox(key) {
    const screen = screens.find((item) => item.key === key);
    if (!screen) return;
    lastFocused = document.activeElement;
    lightboxTitle.textContent = `${screen.id} · ${screen.title}`;
    lightboxMeta.textContent = `${screen.cn} — existing 4.45 capture next to the redesigned concept`;
    const mockHtml = mockHtmlByKey.get(key) || "";
    lightboxBody.innerHTML = `
      <figure class="shot">
        <figcaption class="shot-caption"><span>Existing 4.45</span><span class="kind">Simulator capture</span></figcaption>
        <div class="device"><div class="device-inner"><img src="${screen.existing}" alt="Existing 4.45 screenshot of ${screen.title}"></div></div>
      </figure>
      <figure class="shot">
        <figcaption class="shot-caption"><span>UI uplift</span><span class="kind">Concept mockup</span></figcaption>
        <div class="device"><div class="device-inner">${mockHtml}</div></div>
      </figure>`;
    lightbox.hidden = false;
    document.body.classList.add("lightbox-open");
    lightboxClose.focus();
  }

  function closeLightbox() {
    lightbox.hidden = true;
    document.body.classList.remove("lightbox-open");
    lightboxBody.innerHTML = "";
    if (lastFocused && typeof lastFocused.focus === "function") lastFocused.focus();
  }

  list.addEventListener("click", (event) => {
    const button = event.target.closest("[data-zoom]");
    if (button) openLightbox(button.dataset.zoom);
  });

  lightboxClose.addEventListener("click", closeLightbox);
  lightbox.addEventListener("click", (event) => {
    if (event.target === lightbox) closeLightbox();
  });
  document.addEventListener("keydown", (event) => {
    if (event.key === "Escape" && !lightbox.hidden) closeLightbox();
  });
})();
