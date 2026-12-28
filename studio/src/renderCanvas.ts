import type { BlueprintItem, BlueprintSection, BlueprintTab } from "./mygo";
import { badgeGradient, escapeHTML, matchedTabSubtitle, renderSymbolSVG } from "./catalog";
import type { StudioStore } from "./state";

function formatBytes(mb: number): string {
  if (mb <= 0) return "0 KB";
  if (mb >= 1024) return `${(mb / 1024).toFixed(1)} GB`;
  return `${mb} MB`;
}

function appDisplayName(bundleId: string): string {
  const known: Record<string, string> = {
    "com.apple.keychainaccess": "钥匙串访问",
    "com.apple.Passwords": "密码",
    "com.apple.Safari": "Safari 浏览器",
    "com.apple.Terminal": "终端",
    "com.apple.Notes": "备忘录",
    "com.1password.1password": "1Password",
  };
  return known[bundleId] ?? bundleId.split(".").pop() ?? bundleId;
}

export function renderCanvasHTML(store: StudioStore): string {
  const bp = store.blueprint;
  const width = Math.min(Math.max(bp.window.width || 780, 720), 960);
  const height = Math.min(Math.max(bp.window.height || 560, 480), 760);
  const isDesign = store.mode === "design";
  const isAppSelected = isDesign && store.selection.kind === "app";

  const schemeClass =
    store.canvasScheme === "dark"
      ? "theme-dark"
      : store.canvasScheme === "light"
        ? "theme-light"
        : "";

  // Sidebar filtering & grouping
  const query = store.searchQuery.trim();
  const matched: { tab: BlueprintTab; subtitle: string | null }[] = [];
  for (const tab of bp.tabs) {
    if (!query) {
      matched.push({ tab, subtitle: null });
    } else {
      const sub = matchedTabSubtitle(tab, query);
      if (sub !== null) matched.push({ tab, subtitle: sub || null });
    }
  }

  const groupMap = new Map<number, { tab: BlueprintTab; subtitle: string | null }[]>();
  for (const entry of matched) {
    const arr = groupMap.get(entry.tab.group) ?? [];
    arr.push(entry);
    groupMap.set(entry.tab.group, arr);
  }
  const sortedGroups = [...groupMap.entries()].sort((a, b) => a[0] - b[0]);

  const sidebarRowsHTML =
    matched.length === 0
      ? `<div class="mac-sidebar-empty">无匹配设置项</div>`
      : sortedGroups
          .map(([, entries], gIdx) => {
            const rows = entries
              .map(({ tab, subtitle }) => {
                const isActive = store.selectedTabId === tab.id;
                const isDirectlySelected =
                  isDesign && store.selection.kind === "tab" && store.selection.tabId === tab.id;
                const canDeleteTab = isDesign && bp.tabs.length > 1;
                return `
                  <div
                    class="mac-sidebar-row ${isActive ? "is-active" : ""} ${isDirectlySelected ? "is-selected-node" : ""}"
                    role="button"
                    tabindex="0"
                    data-tab-select="${escapeHTML(tab.id)}"
                    ${isDesign ? `draggable="true" data-drag-payload="tab:${escapeHTML(tab.id)}" data-drop-tab="${escapeHTML(tab.id)}"` : ""}
                  >
                    <span class="mac-badge" style="background:${badgeGradient(tab.badgePreset)}">
                      ${renderSymbolSVG(tab.symbol, 12)}
                    </span>
                    <span class="mac-sidebar-labels">
                      <span class="mac-sidebar-title">${escapeHTML(tab.title)}</span>
                      ${subtitle ? `<span class="mac-sidebar-sub">${escapeHTML(subtitle)}</span>` : ""}
                    </span>
                    ${
                      canDeleteTab
                        ? `<button type="button" class="mac-sidebar-del" data-tab-del="${escapeHTML(tab.id)}" title="删除标签页" aria-label="删除标签页">×</button>`
                        : ""
                    }
                  </div>
                `;
              })
              .join("");
            return `<div class="mac-sidebar-group ${gIdx > 0 ? "has-gap" : ""}">${rows}</div>`;
          })
          .join("");

  const activeTab = store.activeTab;
  const detailSectionsHTML = activeTab
    ? activeTab.sections.length === 0
      ? `<div class="mac-empty-drop" data-drop-tab-empty="${escapeHTML(activeTab.id)}">
           <span>从左侧拖拽控件到此处，或点击「+ 添加分组」</span>
         </div>`
      : activeTab.sections.map((sec) => renderSectionHTML(store, activeTab, sec)).join("")
    : `<div class="mac-sidebar-empty">未选择标签页</div>`;

  return `
    <div class="mac-window ${schemeClass} ${isAppSelected ? "is-app-selected" : ""}" style="width:${width}px;height:${height}px">
      <aside class="mac-sidebar">
        <div class="mac-sidebar-chrome">
          <div class="mac-traffic-lights" aria-hidden="true">
            <span class="tl-close"></span>
            <span class="tl-min"></span>
            <span class="tl-zoom"></span>
          </div>
          ${
            isDesign
              ? `<button type="button" class="mac-chrome-btn ${isAppSelected ? "is-active" : ""}" data-select-app title="应用与窗口设置">
                   ${renderSymbolSVG("display", 12)}
                 </button>`
              : ""
          }
        </div>

        <div class="mac-search-wrap">
          <span class="mac-search-icon" aria-hidden="true">
            <svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"><circle cx="11" cy="11" r="7"/><path d="M20 20l-3.5-3.5"/></svg>
          </span>
          <input
            type="text"
            class="mac-search-input"
            data-canvas-search
            placeholder="搜索设置"
            value="${escapeHTML(store.searchQuery)}"
          />
          ${
            store.searchQuery
              ? `<button type="button" class="mac-search-clear" data-clear-search aria-label="清除搜索">×</button>`
              : ""
          }
        </div>

        <div class="mac-sidebar-scroll">
          ${sidebarRowsHTML}
        </div>

        ${
          isDesign
            ? `<div class="mac-sidebar-footer">
                 <button type="button" class="mac-add-tab-btn" data-add-tab>
                   <span>+</span>
                   <span>添加标签页</span>
                 </button>
               </div>`
            : ""
        }
      </aside>

      <section class="mac-detail">
        <header class="mac-detail-toolbar">
          <div class="mac-nav-pills">
            <button type="button" class="mac-nav-btn" data-nav-back ${store.canGoBack ? "" : "disabled"} aria-label="后退">
              <svg width="11" height="11" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"><path d="M15 18l-6-6 6-6"/></svg>
            </button>
            <button type="button" class="mac-nav-btn" data-nav-forward ${store.canGoForward ? "" : "disabled"} aria-label="前进">
              <svg width="11" height="11" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round"><path d="M9 18l6-6-6-6"/></svg>
            </button>
          </div>
          <h2 class="mac-detail-title">${escapeHTML(activeTab?.title ?? bp.appName)}</h2>
          <div class="mac-detail-spacer"></div>
          ${
            isDesign && activeTab
              ? `<button type="button" class="mac-mini-btn" data-add-section="${escapeHTML(activeTab.id)}">+ 分组</button>`
              : ""
          }
        </header>

        <div class="mac-form-scroll">
          <div class="mac-form">
            ${detailSectionsHTML}
            ${
              isDesign && activeTab
                ? `<button type="button" class="mac-add-section-row" data-add-section="${escapeHTML(activeTab.id)}">+ 添加分组</button>`
                : ""
            }
          </div>
        </div>
      </section>
    </div>
  `;
}

function renderSectionHTML(store: StudioStore, tab: BlueprintTab, sec: BlueprintSection): string {
  const isDesign = store.mode === "design";
  const isSecSelected =
    isDesign &&
    store.selection.kind === "section" &&
    store.selection.tabId === tab.id &&
    store.selection.sectionId === sec.id;

  const headerHTML = isDesign
    ? `<div
         class="mac-section-header is-editable ${isSecSelected ? "is-selected-text" : ""}"
         data-select-section="${escapeHTML(sec.id)}"
         data-tab-id="${escapeHTML(tab.id)}"
         draggable="true"
         data-drag-payload="section:${escapeHTML(sec.id)}"
         data-drop-section="${escapeHTML(sec.id)}"
       >
         <span>${escapeHTML(sec.title || "未命名分组")}</span>
         <span class="mac-section-actions">
           <button type="button" class="mac-icon-micro" data-delete-section="${escapeHTML(sec.id)}" data-tab-id="${escapeHTML(tab.id)}" title="删除分组">×</button>
         </span>
       </div>`
    : sec.title
      ? `<div class="mac-section-header">${escapeHTML(sec.title)}</div>`
      : "";

  const rowsHTML =
    sec.items.length === 0
      ? `<div
           class="mac-empty-section"
           data-select-section="${escapeHTML(sec.id)}"
           data-tab-id="${escapeHTML(tab.id)}"
           data-drop-section="${escapeHTML(sec.id)}"
         >${isDesign ? "将左侧控件拖入此分组" : "暂无设置项"}</div>`
      : sec.items.map((item) => renderItemWrapperHTML(store, tab, sec, item)).join("") +
        (isDesign
          ? `<div class="mac-drop-tail" data-drop-section="${escapeHTML(sec.id)}" data-tab-id="${escapeHTML(tab.id)}"></div>`
          : "");

  const footerHTML = sec.footer
    ? `<div class="mac-section-footer">${escapeHTML(sec.footer)}</div>`
    : "";

  return `
    <div class="mac-section">
      ${headerHTML}
      <div class="mac-group-card ${isSecSelected ? "is-section-selected" : ""}">
        ${rowsHTML}
      </div>
      ${footerHTML}
    </div>
  `;
}

function renderItemWrapperHTML(
  store: StudioStore,
  tab: BlueprintTab,
  sec: BlueprintSection,
  item: BlueprintItem,
): string {
  const isDesign = store.mode === "design";
  const isSelected =
    isDesign &&
    store.selection.kind === "item" &&
    store.selection.tabId === tab.id &&
    store.selection.sectionId === sec.id &&
    store.selection.itemId === item.id;

  const isEnabled = isDesign ? true : store.isItemEnabledInPreview(item, tab);
  const controlHTML = renderControlHTML(store, item, isEnabled);

  const agentStrip =
    isDesign && item.agentNote
      ? `<div class="mac-agent-meta-strip">
           <span class="mac-agent-note-tag">备注：${escapeHTML(item.agentNote)}</span>
         </div>`
      : "";

  if (isDesign) {
    return `
      <div
        class="mac-row-wrap is-design ${isSelected ? "is-selected" : ""}"
        data-select-item="${escapeHTML(item.id)}"
        data-section-id="${escapeHTML(sec.id)}"
        data-tab-id="${escapeHTML(tab.id)}"
        draggable="true"
        data-drag-payload="item:${escapeHTML(item.id)}"
        data-drop-before-item="${escapeHTML(item.id)}"
      >
        <div class="mac-row-design-inner">${controlHTML}</div>
        ${agentStrip}
        ${
          isSelected
            ? `<div class="mac-row-floating-tools">
                 <button type="button" data-item-move-up="${escapeHTML(item.id)}" data-section-id="${escapeHTML(sec.id)}" data-tab-id="${escapeHTML(tab.id)}" title="上移">↑</button>
                 <button type="button" data-item-move-down="${escapeHTML(item.id)}" data-section-id="${escapeHTML(sec.id)}" data-tab-id="${escapeHTML(tab.id)}" title="下移">↓</button>
                 <button type="button" data-item-dup="${escapeHTML(item.id)}" data-section-id="${escapeHTML(sec.id)}" data-tab-id="${escapeHTML(tab.id)}" title="复制">⧉</button>
                 <button type="button" class="is-danger" data-item-del="${escapeHTML(item.id)}" data-section-id="${escapeHTML(sec.id)}" data-tab-id="${escapeHTML(tab.id)}" title="删除">×</button>
               </div>`
            : ""
        }
      </div>
    `;
  }

  return `
    <div class="mac-row-wrap ${isEnabled ? "" : "is-disabled"}">
      ${controlHTML}
    </div>
  `;
}

function renderRowTitle(title: string, description?: string): string {
  return `
    <div class="mac-row-title-block">
      <div class="mac-row-title">${escapeHTML(title)}</div>
      ${description ? `<div class="mac-row-desc">${escapeHTML(description)}</div>` : ""}
    </div>
  `;
}

function renderControlHTML(store: StudioStore, item: BlueprintItem, isEnabled: boolean): string {
  const rt = store.runtime;
  const disabledAttr = isEnabled ? "" : "disabled";

  switch (item.type) {
    case "toggle": {
      const checked = rt.boolValues[item.id] ?? item.defaultBool ?? false;
      return `
        <div class="mac-row">
          ${renderRowTitle(item.title, item.description)}
          <label class="mac-switch">
            <input type="checkbox" data-preview-toggle="${escapeHTML(item.id)}" ${checked ? "checked" : ""} ${disabledAttr} />
            <span class="mac-switch-track"><span class="mac-switch-thumb"></span></span>
          </label>
        </div>
      `;
    }

    case "badgedToggle": {
      const checked = rt.boolValues[item.id] ?? item.defaultBool ?? true;
      return `
        <div class="mac-row">
          <div class="mac-badged-title">
            <span class="mac-badge" style="background:${badgeGradient(item.badgePreset ?? "orange")}">
              ${renderSymbolSVG(item.symbol ?? "bell.fill", 12)}
            </span>
            ${renderRowTitle(item.title, item.description)}
          </div>
          <label class="mac-switch">
            <input type="checkbox" data-preview-toggle="${escapeHTML(item.id)}" ${checked ? "checked" : ""} ${disabledAttr} />
            <span class="mac-switch-track"><span class="mac-switch-thumb"></span></span>
          </label>
        </div>
      `;
    }

    case "segmented": {
      const opts = item.options?.length ? item.options : ["Compact", "Balanced", "Comfortable"];
      const current = rt.optionValues[item.id] ?? item.defaultOption ?? opts[0] ?? "";
      const activeIdx = Math.max(0, opts.indexOf(current));
      return `
        <div class="mac-row">
          ${renderRowTitle(item.title, item.description)}
          <div class="lg-segmented" data-preview-segmented="${escapeHTML(item.id)}" data-active-idx="${activeIdx}">
            <span class="lg-segmented-lens"></span>
            ${opts
              .map(
                (opt, idx) =>
                  `<button type="button" class="lg-seg-btn ${idx === activeIdx ? "is-active" : ""}" data-seg-item="${escapeHTML(item.id)}" data-seg-opt="${escapeHTML(opt)}" ${disabledAttr}>${escapeHTML(opt)}</button>`,
              )
              .join("")}
          </div>
        </div>
      `;
    }

    case "popup": {
      const opts = item.options?.length ? item.options : ["Option A", "Option B"];
      const current = rt.optionValues[item.id] ?? item.defaultOption ?? opts[0] ?? "";
      const hasSheet = Boolean(item.sheetItems && item.sheetItems.length > 0);
      return `
        <div class="mac-row">
          ${renderRowTitle(item.title, item.description)}
          <div class="mac-inline-end">
            <select class="mac-popup" data-preview-popup="${escapeHTML(item.id)}" ${disabledAttr}>
              ${opts
                .map(
                  (opt) =>
                    `<option value="${escapeHTML(opt)}" ${opt === current ? "selected" : ""}>${escapeHTML(opt)}</option>`,
                )
                .join("")}
            </select>
            ${
              hasSheet
                ? `<button type="button" class="mac-info-btn" data-open-sheet="${escapeHTML(item.id)}" title="Options">${renderSymbolSVG("info.circle.fill", 15)}</button>`
                : ""
            }
          </div>
        </div>
      `;
    }

    case "detentSlider": {
      const val = rt.doubleValues[item.id] ?? item.defaultValue ?? item.detent ?? 0.5;
      const detent = item.detent ?? 0.5;
      const pct = Math.round(val * 100);
      const detentPct = Math.round(detent * 100);
      return `
        <div class="mac-row">
          ${renderRowTitle(item.title, item.description)}
          <div class="mac-slider-wrap">
            <span class="mac-slider-icon">${renderSymbolSVG("speaker.wave.2.fill", 12)}</span>
            <div class="lg-slider" data-detent-slider="${escapeHTML(item.id)}" data-detent="${detent}">
              <div class="lg-slider-track">
                <div class="lg-slider-fill" style="width:${pct}%"></div>
                <div class="lg-slider-tick ${val >= detent - 0.002 ? "is-filled" : ""}" style="left:${detentPct}%"></div>
              </div>
              <div class="lg-slider-knob" style="left:${pct}%"></div>
              <input type="range" min="0" max="1" step="0.005" value="${val}" data-preview-detent="${escapeHTML(item.id)}" data-detent="${detent}" ${disabledAttr} />
            </div>
            <span class="mac-slider-icon">${renderSymbolSVG("speaker.wave.2.fill", 13)}</span>
          </div>
        </div>
      `;
    }

    case "stepSlider": {
      const opts = item.options?.length ? item.options : ["Low", "Medium", "High"];
      const current = rt.optionValues[item.id] ?? item.defaultOption ?? opts[0] ?? "";
      const idx = Math.max(0, opts.indexOf(current));
      const maxIdx = Math.max(1, opts.length - 1);
      const pct = (idx / maxIdx) * 100;
      const ticks = opts
        .map((_, ti) => {
          const tp = (ti / maxIdx) * 100;
          return `<div class="lg-slider-tick ${ti <= idx ? "is-filled" : ""}" style="left:${tp}%"></div>`;
        })
        .join("");
      return `
        <div class="mac-row">
          ${renderRowTitle(item.title, item.description)}
          <div class="mac-slider-wrap">
            <span class="mac-step-label">${escapeHTML(opts[idx] ?? "")}</span>
            <div class="lg-slider lg-step-slider">
              <div class="lg-slider-track">
                <div class="lg-slider-fill" style="width:${pct}%"></div>
                ${ticks}
              </div>
              <div class="lg-slider-knob" style="left:${pct}%"></div>
              <input type="range" min="0" max="${maxIdx}" step="1" value="${idx}" data-preview-step="${escapeHTML(item.id)}" ${disabledAttr} />
            </div>
          </div>
        </div>
      `;
    }

    case "appearanceCards": {
      const current = rt.optionValues[item.id] ?? item.defaultOption ?? "system";
      const cards: { id: string; label: string }[] = [
        { id: "system", label: "跟随系统" },
        { id: "light", label: "浅色" },
        { id: "dark", label: "深色" },
      ];
      return `
        <div class="mac-appearance-row">
          ${cards
            .map(
              (c) => `
            <button type="button" class="mac-scheme-card ${current === c.id ? "is-selected" : ""}" data-preview-scheme="${escapeHTML(item.id)}" data-scheme-val="${c.id}">
              <span class="mac-scheme-ring">
                <span class="mac-scheme-thumb is-${c.id}">
                  <span class="mini-win mini-light">
                    <span class="mini-bar"><i></i><i></i><i></i></span>
                    <span class="mini-body"><b></b><span><em></em><em></em></span></span>
                  </span>
                  ${
                    c.id === "system" || c.id === "dark"
                      ? `<span class="mini-win mini-dark ${c.id === "system" ? "is-diag" : ""}">
                           <span class="mini-bar"><i></i><i></i><i></i></span>
                           <span class="mini-body"><b></b><span><em></em><em></em></span></span>
                         </span>`
                      : ""
                  }
                </span>
              </span>
              <span class="mac-scheme-label">${c.label}</span>
            </button>
          `,
            )
            .join("")}
        </div>
      `;
    }

    case "shortcut": {
      const current = rt.shortcutValues[item.id] ?? item.defaultShortcut ?? "";
      const def = item.defaultShortcut ?? "";
      const isRecording = rt.recordingShortcutId === item.id;
      const isCustom = current !== def;
      const pillLabel = isRecording
        ? rt.liveModifiers
          ? `${rt.liveModifiers}…`
          : "请按下快捷键"
        : current || "录制快捷键";
      return `
        <div class="mac-row mac-shortcut-row">
          ${renderRowTitle(item.title, item.description)}
          <div class="mac-inline-end">
            ${
              isCustom
                ? `<button type="button" class="mac-shortcut-reset" data-shortcut-reset="${escapeHTML(item.id)}" title="恢复默认">↺</button>`
                : ""
            }
            <div class="mac-shortcut-pill ${isRecording ? "is-recording" : ""} ${!current && !isRecording ? "is-placeholder" : ""}" data-shortcut-record="${escapeHTML(item.id)}" tabindex="0">
              <span class="mac-shortcut-text">${escapeHTML(pillLabel)}</span>
              ${
                current && !isRecording
                  ? `<button type="button" class="mac-shortcut-clear" data-shortcut-clear="${escapeHTML(item.id)}" title="清除">×</button>`
                  : ""
              }
            </div>
          </div>
        </div>
      `;
    }

    case "storageBar": {
      const isCleared = rt.clearedStorageIds.has(item.id);
      const pMB = isCleared ? 0 : (item.primaryCategoryMB ?? 148);
      const sMB = isCleared ? 0 : (item.secondaryCategoryMB ?? 42);
      const total = pMB + sMB;
      const count = isCleared ? 0 : (item.itemCount ?? 1284);
      const pPct = total > 0 ? Math.max(3, Math.min(97, (pMB / total) * 100)) : 0;
      const sPct = total > 0 ? 100 - pPct : 0;
      return `
        <div class="mac-storage">
          <div class="mac-storage-head">
            <span class="mac-row-title">${escapeHTML(item.title)}</span>
            <span class="mac-storage-total">${formatBytes(total)} · ${count.toLocaleString()} 项</span>
          </div>
          <div class="mac-storage-bar">
            ${pMB > 0 ? `<span class="mac-storage-seg is-primary" style="width:${pPct}%"></span>` : ""}
            ${sMB > 0 ? `<span class="mac-storage-seg is-secondary" style="width:${sPct}%"></span>` : ""}
          </div>
          <div class="mac-storage-legend">
            <span><i class="dot-primary"></i>${escapeHTML(item.primaryCategoryLabel ?? "Media")} ${formatBytes(pMB)}</span>
            <span><i class="dot-secondary"></i>${escapeHTML(item.secondaryCategoryLabel ?? "Database & Index")} ${formatBytes(sMB)}</span>
          </div>
        </div>
      `;
    }

    case "appList": {
      const apps = rt.appLists[item.id] ?? item.sampleApps ?? [];
      return `
        <div class="mac-applist">
          ${
            apps.length === 0
              ? `<div class="mac-applist-empty">暂无应用</div>`
              : apps
                  .map(
                    (bid) => `
                  <div class="mac-applist-row">
                    <span class="mac-app-mini-icon">${escapeHTML(appDisplayName(bid).slice(0, 1).toUpperCase())}</span>
                    <span class="mac-applist-name">${escapeHTML(appDisplayName(bid))}</span>
                    <button type="button" class="mac-applist-remove" data-app-remove="${escapeHTML(item.id)}" data-bundle-id="${escapeHTML(bid)}" title="移除">×</button>
                  </div>
                `,
                  )
                  .join("")
          }
          <button type="button" class="mac-applist-add" data-app-add="${escapeHTML(item.id)}">+ ${escapeHTML(item.buttonLabel || "添加应用程序…")}</button>
        </div>
      `;
    }

    case "updateBanner": {
      const channels = item.options?.length ? item.options : ["稳定版", "测试版"];
      const current = rt.optionValues[item.id] ?? item.defaultOption ?? channels[0] ?? "稳定版";
      const checking = rt.checkingUpdateIds.has(item.id);
      const hasSheet = Boolean(item.sheetItems && item.sheetItems.length > 0);
      const mainHeading = item.title || `${store.blueprint.appName} 已是最新版本`;
      const subHeading = item.description || "上次检查：刚刚";
      const btnText = item.buttonLabel || "立即检查";
      return `
        <div class="mac-update-card">
          <div class="mac-update-top">
            <div class="mac-app-icon-box">
              <span class="mac-app-icon-glyph">${escapeHTML((store.blueprint.appName || "S").slice(0, 1).toUpperCase())}</span>
              <span class="mac-status-dot ${checking ? "is-checking" : "is-ok"}">${checking ? "↻" : "✓"}</span>
            </div>
            <div class="mac-row-title-block">
              <div class="mac-row-title is-semibold">${checking ? "正在检查更新…" : escapeHTML(mainHeading)}</div>
              <div class="mac-row-desc">${checking ? "正在查询新版本" : escapeHTML(subHeading)}</div>
            </div>
            <button type="button" class="mac-capsule-btn" data-check-update="${escapeHTML(item.id)}" ${checking ? "disabled" : ""}>
              ${checking ? "检查中…" : escapeHTML(btnText)}
            </button>
          </div>
          <div class="mac-inner-divider"></div>
          <div class="mac-update-bottom">
            <span class="mac-row-title">更新通道</span>
            <div class="mac-inline-end">
              <select class="mac-popup" data-preview-popup="${escapeHTML(item.id)}">
                ${channels.map((ch) => `<option value="${escapeHTML(ch)}" ${ch === current ? "selected" : ""}>${escapeHTML(ch)}</option>`).join("")}
              </select>
              ${
                hasSheet
                  ? `<button type="button" class="mac-info-btn" data-open-sheet="${escapeHTML(item.id)}" title="更新选项">${renderSymbolSVG("info.circle.fill", 15)}</button>`
                  : ""
              }
            </div>
          </div>
        </div>
      `;
    }

    case "actionButton": {
      return `
        <div class="mac-row">
          ${renderRowTitle(item.title, item.description)}
          <button type="button" class="mac-action-btn ${item.destructive ? "is-destructive" : ""}" data-preview-action="${escapeHTML(item.id)}" ${disabledAttr}>
            ${escapeHTML(item.buttonLabel ?? "Run…")}
          </button>
        </div>
      `;
    }

    case "linkRow": {
      return `
        <div class="mac-row">
          ${renderRowTitle(item.title, item.description)}
          <a class="mac-link" href="${escapeHTML(item.url ?? "#")}" target="_blank" rel="noreferrer">
            <span>${escapeHTML(item.buttonLabel ?? item.url ?? "Open")}</span>
            <span>↗</span>
          </a>
        </div>
      `;
    }

    case "aboutHeader": {
      return `
        <div class="mac-about-header">
          <div class="mac-about-icon">${escapeHTML((item.title || store.blueprint.appName || "A").slice(0, 1).toUpperCase())}</div>
          <div>
            <div class="mac-about-name">${escapeHTML(item.title || store.blueprint.appName)}</div>
            <div class="mac-about-version">版本 ${escapeHTML(item.versionText ?? "1.0.0 (1)")}</div>
          </div>
        </div>
      `;
    }

    default:
      return `<div class="mac-row">${renderRowTitle(item.title, item.description)}</div>`;
  }
}
