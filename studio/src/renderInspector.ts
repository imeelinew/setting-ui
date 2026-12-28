import type { BlueprintItem, BlueprintSection, BlueprintTab } from "./mygo";
import {
  BADGE_PRESETS,
  CONTROL_MAP,
  CURATED_SYMBOLS,
  badgeGradient,
  escapeHTML,
  renderSymbolSVG,
} from "./catalog";
import type { StudioStore } from "./state";

export function renderInspectorHTML(store: StudioStore): string {
  const sel = store.selection;
  let headerTitle = "应用与窗口";
  let breadcrumbHTML = "";
  let bodyHTML = "";

  if (sel.kind === "app") {
    bodyHTML = renderAppInspector(store);
  } else if (sel.kind === "tab") {
    const tab = store.blueprint.tabs.find((t) => t.id === sel.tabId);
    if (tab) {
      headerTitle = "页面设置";
      breadcrumbHTML = `
        <nav class="insp-breadcrumb" aria-label="选中路径">
          <button type="button" class="insp-crumb-btn" data-select-app>${escapeHTML(store.blueprint.appName || "应用")}</button>
          <span>›</span>
          <span class="insp-crumb-current">${escapeHTML(tab.title)}</span>
        </nav>
      `;
      bodyHTML = renderTabInspector(store, tab);
    } else {
      bodyHTML = renderAppInspector(store);
    }
  } else if (sel.kind === "section") {
    const tab = store.blueprint.tabs.find((t) => t.id === sel.tabId);
    const sec = tab?.sections.find((s) => s.id === sel.sectionId);
    if (tab && sec) {
      headerTitle = "分组设置";
      breadcrumbHTML = `
        <nav class="insp-breadcrumb" aria-label="选中路径">
          <button type="button" class="insp-crumb-btn" data-select-app>${escapeHTML(store.blueprint.appName || "应用")}</button>
          <span>›</span>
          <button type="button" class="insp-crumb-btn" data-tab-select="${escapeHTML(tab.id)}">${escapeHTML(tab.title)}</button>
          <span>›</span>
          <span class="insp-crumb-current">${escapeHTML(sec.title || "分组")}</span>
        </nav>
      `;
      bodyHTML = renderSectionInspector(tab, sec);
    } else {
      bodyHTML = renderAppInspector(store);
    }
  } else if (sel.kind === "item") {
    const tab = store.blueprint.tabs.find((t) => t.id === sel.tabId);
    const sec = tab?.sections.find((s) => s.id === sel.sectionId);
    const item = sec?.items.find((i) => i.id === sel.itemId);
    if (tab && sec && item) {
      headerTitle = CONTROL_MAP[item.type]?.displayName ?? "设置项";
      breadcrumbHTML = `
        <nav class="insp-breadcrumb" aria-label="选中路径">
          <button type="button" class="insp-crumb-btn" data-select-app>${escapeHTML(store.blueprint.appName || "应用")}</button>
          <span>›</span>
          <button type="button" class="insp-crumb-btn" data-tab-select="${escapeHTML(tab.id)}">${escapeHTML(tab.title)}</button>
          <span>›</span>
          <button type="button" class="insp-crumb-btn" data-select-section="${escapeHTML(sec.id)}" data-tab-id="${escapeHTML(tab.id)}">${escapeHTML(sec.title || "分组")}</button>
        </nav>
      `;
      bodyHTML = renderItemInspector(tab, sec, item);
    } else {
      bodyHTML = renderAppInspector(store);
    }
  }

  return `
    <div class="panel-header">
      <span class="panel-title">${escapeHTML(headerTitle)}</span>
      ${
        sel.kind !== "app"
          ? `<button type="button" class="mini-ghost-btn" data-select-app>应用</button>`
          : ""
      }
    </div>
    ${breadcrumbHTML}
    <div class="panel-scroll inspector-body">
      ${bodyHTML}
    </div>
  `;
}

function renderAppInspector(store: StudioStore): string {
  const bp = store.blueprint;
  const val = store.validation;
  return `
    <div class="insp-section">
      <div class="insp-label">基本信息</div>
      <label class="insp-field">
        <span>应用名称</span>
        <input type="text" data-insp="app.name" value="${escapeHTML(bp.appName)}" />
      </label>
      <div class="insp-row-2">
        <label class="insp-field">
          <span>窗口宽度</span>
          <input type="number" min="720" max="960" data-insp="app.width" value="${bp.window.width}" />
        </label>
        <label class="insp-field">
          <span>窗口高度</span>
          <input type="number" min="480" max="760" data-insp="app.height" value="${bp.window.height}" />
        </label>
      </div>
    </div>

    <div class="insp-section">
      <div class="insp-label">整体需求说明（给 AI 看）</div>
      <label class="insp-field">
        <textarea rows="4" data-insp="app.agentContext" placeholder="用大白话告诉 AI 这个软件是做什么的、有什么偏好…">${escapeHTML(bp.agentContext ?? "")}</textarea>
      </label>
    </div>

    <div class="insp-section">
      <div class="insp-label">当前统计</div>
      <div class="insp-kv"><span>侧边栏页面</span><strong>${val.tabCount} 个</strong></div>
      <div class="insp-kv"><span>设置项</span><strong>${val.controlCount} 项</strong></div>
    </div>
  `;
}

function renderTabInspector(store: StudioStore, tab: BlueprintTab): string {
  return `
    <div class="insp-section">
      <div class="insp-label">侧边栏显示</div>
      <label class="insp-field">
        <span>页面名称</span>
        <input type="text" data-insp="tab.title" value="${escapeHTML(tab.title)}" />
      </label>
      <label class="insp-field">
        <span>所属分组</span>
        <select data-insp="tab.group">
          ${[0, 1, 2, 3, 4]
            .map((g) => `<option value="${g}" ${tab.group === g ? "selected" : ""}>第 ${g + 1} 组</option>`)
            .join("")}
        </select>
      </label>
    </div>

    <div class="insp-section">
      <div class="insp-label">图标颜色</div>
      <div class="swatch-grid">
        ${BADGE_PRESETS.map(
          (b) => `
          <button
            type="button"
            class="swatch-btn ${tab.badgePreset === b.id ? "is-selected" : ""}"
            style="background:${badgeGradient(b.id)}"
            data-insp-tab-badge="${b.id}"
            title="${b.title}"
          ></button>
        `,
        ).join("")}
      </div>
    </div>

    <div class="insp-section">
      <div class="insp-label">图标</div>
      <div class="symbol-grid">
        ${CURATED_SYMBOLS.map(
          (sym) => `
          <button
            type="button"
            class="symbol-btn ${tab.symbol === sym ? "is-selected" : ""}"
            data-insp-tab-symbol="${sym}"
            title="${sym}"
          >${renderSymbolSVG(sym, 13)}</button>
        `,
        ).join("")}
      </div>
    </div>

    <div class="insp-actions">
      <button type="button" class="btn-secondary" data-tab-dup="${escapeHTML(tab.id)}">复制页面</button>
      <button type="button" class="btn-danger-ghost" data-tab-del="${escapeHTML(tab.id)}" ${store.blueprint.tabs.length <= 1 ? "disabled" : ""}>删除页面</button>
    </div>
  `;
}

function renderSectionInspector(tab: BlueprintTab, sec: BlueprintSection): string {
  return `
    <div class="insp-section">
      <div class="insp-label">分组文字</div>
      <label class="insp-field">
        <span>分组标题</span>
        <input type="text" data-insp="sec.title" placeholder="可留空" value="${escapeHTML(sec.title ?? "")}" />
      </label>
      <label class="insp-field">
        <span>底部说明</span>
        <input type="text" data-insp="sec.footer" placeholder="可留空" value="${escapeHTML(sec.footer ?? "")}" />
      </label>
    </div>

    <div class="insp-actions">
      <button type="button" class="btn-secondary" data-sec-up="${escapeHTML(sec.id)}" data-tab-id="${escapeHTML(tab.id)}">上移</button>
      <button type="button" class="btn-secondary" data-sec-down="${escapeHTML(sec.id)}" data-tab-id="${escapeHTML(tab.id)}">下移</button>
      <button type="button" class="btn-danger-ghost" data-delete-section="${escapeHTML(sec.id)}" data-tab-id="${escapeHTML(tab.id)}">删除</button>
    </div>
  `;
}

function renderItemInspector(tab: BlueprintTab, sec: BlueprintSection, item: BlueprintItem): string {
  const toggleProviders = tab.sections
    .flatMap((s) => s.items)
    .filter((i) => CONTROL_MAP[i.type]?.isToggleProvider && i.id !== item.id);

  // Only show text inputs that directly appear on the canvas (100% WYSIWYG parity)
  const hasVisibleTitle = !["appearanceCards", "appList"].includes(item.type);
  const hasVisibleDesc = ![
    "aboutHeader",
    "appearanceCards",
    "storageBar",
    "appList",
  ].includes(item.type);

  const titleLabel =
    item.type === "aboutHeader"
      ? "应用名称"
      : item.type === "updateBanner"
        ? "主标题"
        : "标题";

  const descLabel = item.type === "updateBanner" ? "状态说明" : "副标题";
  const descPlaceholder =
    item.type === "updateBanner" ? "例如：上次检查：刚刚" : "简短说明，可留空";

  return `
    ${
      hasVisibleTitle || hasVisibleDesc
        ? `<div class="insp-section">
             <div class="insp-label">显示文字</div>
             ${
               hasVisibleTitle
                 ? `<label class="insp-field">
                      <span>${titleLabel}</span>
                      <input type="text" data-insp="item.title" value="${escapeHTML(item.title)}" />
                    </label>`
                 : ""
             }
             ${
               hasVisibleDesc
                 ? `<label class="insp-field">
                      <span>${descLabel}</span>
                      <input type="text" data-insp="item.description" placeholder="${descPlaceholder}" value="${escapeHTML(item.description ?? "")}" />
                    </label>`
                 : ""
             }
           </div>`
        : ""
    }

    ${renderTypeSpecificInspector(item)}

    ${
      toggleProviders.length > 0 && item.type !== "aboutHeader" && item.type !== "updateBanner"
        ? `<div class="insp-section">
             <div class="insp-label">开关联动</div>
             <label class="insp-field">
               <span>什么时候可操作</span>
               <select data-insp="item.enabledWhen">
                 <option value="">始终可操作</option>
                 ${toggleProviders
                   .map(
                     (p) =>
                       `<option value="${escapeHTML(p.id)}" ${item.enabledWhen === p.id ? "selected" : ""}>当「${escapeHTML(p.title)}」开启时</option>`,
                   )
                   .join("")}
               </select>
             </label>
           </div>`
        : ""
    }

    <div class="insp-section">
      <div class="insp-label">补充说明（给 AI 看）</div>
      <label class="insp-field">
        <textarea rows="3" data-insp="item.agentNote" placeholder="可选：用自然语言说明点它之后要做什么…">${escapeHTML(item.agentNote ?? "")}</textarea>
      </label>
    </div>

    <div class="insp-actions">
      <button type="button" class="btn-secondary" data-item-dup="${escapeHTML(item.id)}" data-section-id="${escapeHTML(sec.id)}" data-tab-id="${escapeHTML(tab.id)}">复制</button>
      <button type="button" class="btn-danger-ghost" data-item-del="${escapeHTML(item.id)}" data-section-id="${escapeHTML(sec.id)}" data-tab-id="${escapeHTML(tab.id)}">删除</button>
    </div>
  `;
}

function renderTypeSpecificInspector(item: BlueprintItem): string {
  switch (item.type) {
    case "toggle":
      return `
        <div class="insp-section">
          <div class="insp-label">默认状态</div>
          <label class="insp-check">
            <input type="checkbox" data-insp="item.defaultBool" ${item.defaultBool ? "checked" : ""} />
            <span>默认开启</span>
          </label>
        </div>
      `;

    case "badgedToggle":
      return `
        <div class="insp-section">
          <div class="insp-label">图标与状态</div>
          <label class="insp-check">
            <input type="checkbox" data-insp="item.defaultBool" ${item.defaultBool ? "checked" : ""} />
            <span>默认开启</span>
          </label>
          <div class="swatch-grid">
            ${BADGE_PRESETS.map(
              (b) => `
              <button
                type="button"
                class="swatch-btn ${(item.badgePreset ?? "orange") === b.id ? "is-selected" : ""}"
                style="background:${badgeGradient(b.id)}"
                data-insp-item-badge="${b.id}"
                title="${b.title}"
              ></button>
            `,
            ).join("")}
          </div>
          <div class="symbol-grid">
            ${CURATED_SYMBOLS.slice(0, 12)
              .map(
                (sym) => `
              <button
                type="button"
                class="symbol-btn ${(item.symbol ?? "bell.fill") === sym ? "is-selected" : ""}"
                data-insp-item-symbol="${sym}"
                title="${sym}"
              >${renderSymbolSVG(sym, 13)}</button>
            `,
              )
              .join("")}
          </div>
        </div>
      `;

    case "segmented":
    case "popup":
    case "stepSlider":
    case "updateBanner": {
      const opts = item.options ?? [];
      return `
        <div class="insp-section">
          <div class="insp-label">${item.type === "updateBanner" ? "按钮与更新通道" : "选项"}</div>
          ${
            item.type === "updateBanner"
              ? `<label class="insp-field">
                   <span>按钮文字</span>
                   <input type="text" data-insp="item.buttonLabel" value="${escapeHTML(item.buttonLabel ?? "立即检查")}" />
                 </label>`
              : ""
          }
          <div class="options-editor">
            ${opts
              .map(
                (opt, idx) => `
              <div class="option-edit-row">
                <input type="text" data-insp-opt="${idx}" value="${escapeHTML(opt)}" />
                <button type="button" class="mini-icon-btn" data-insp-opt-del="${idx}" ${opts.length <= 2 ? "disabled" : ""} title="移除">×</button>
              </div>
            `,
              )
              .join("")}
            <button type="button" class="mini-ghost-btn" data-insp-opt-add>+ 添加选项</button>
          </div>
          ${
            opts.length > 0
              ? `<label class="insp-field">
                   <span>默认选中</span>
                   <select data-insp="item.defaultOption">
                     ${opts.map((o) => `<option value="${escapeHTML(o)}" ${o === item.defaultOption ? "selected" : ""}>${escapeHTML(o)}</option>`).join("")}
                   </select>
                 </label>`
              : ""
          }
          ${
            item.type === "stepSlider"
              ? `<label class="insp-check">
                   <input type="checkbox" data-insp="item.confirmOnDecrease" ${item.confirmOnDecrease ? "checked" : ""} />
                   <span>调小档位时弹出确认</span>
                 </label>
                 ${item.confirmOnDecrease ? renderConfirmationFields(item) : ""}`
              : ""
          }
        </div>
      `;
    }

    case "detentSlider": {
      const defVal = item.defaultValue ?? 0.5;
      const detent = item.detent ?? 0.5;
      return `
        <div class="insp-section">
          <div class="insp-label">滑块刻度</div>
          <label class="insp-field">
            <span class="field-head"><span>默认位置</span><em>${Math.round(defVal * 100)}%</em></span>
            <input type="range" min="0" max="1" step="0.01" data-insp="item.defaultValue" value="${defVal}" />
          </label>
          <label class="insp-field">
            <span class="field-head"><span>中间吸附点</span><em>${Math.round(detent * 100)}%</em></span>
            <input type="range" min="0" max="1" step="0.01" data-insp="item.detent" value="${detent}" />
          </label>
        </div>
      `;
    }

    case "appearanceCards":
      return `
        <div class="insp-section">
          <div class="insp-label">默认外观</div>
          <label class="insp-field">
            <select data-insp="item.defaultOption">
              <option value="system" ${(item.defaultOption ?? "system") === "system" ? "selected" : ""}>跟随系统</option>
              <option value="light" ${item.defaultOption === "light" ? "selected" : ""}>浅色</option>
              <option value="dark" ${item.defaultOption === "dark" ? "selected" : ""}>深色</option>
            </select>
          </label>
        </div>
      `;

    case "shortcut":
      return `
        <div class="insp-section">
          <div class="insp-label">快捷键</div>
          <label class="insp-field">
            <span>生效范围</span>
            <select data-insp="item.shortcutScope">
              <option value="global" ${(item.shortcutScope ?? "global") === "global" ? "selected" : ""}>全局快捷键</option>
              <option value="local" ${item.shortcutScope === "local" ? "selected" : ""}>软件内快捷键</option>
            </select>
          </label>
          <label class="insp-field">
            <span>默认按键</span>
            <input type="text" data-insp="item.defaultShortcut" value="${escapeHTML(item.defaultShortcut ?? "")}" placeholder="⌥Space" />
          </label>
        </div>
      `;

    case "actionButton":
      return `
        <div class="insp-section">
          <div class="insp-label">按钮</div>
          <label class="insp-field">
            <span>按钮文字</span>
            <input type="text" data-insp="item.buttonLabel" value="${escapeHTML(item.buttonLabel ?? "执行…")}" />
          </label>
          <label class="insp-check">
            <input type="checkbox" data-insp="item.destructive" ${item.destructive ? "checked" : ""} />
            <span>红色危险操作</span>
          </label>
          <label class="insp-check">
            <input type="checkbox" data-insp="item.hasConfirmation" ${item.confirmation ? "checked" : ""} />
            <span>点击前弹出二次确认</span>
          </label>
          ${item.confirmation ? renderConfirmationFields(item) : ""}
        </div>
      `;

    case "storageBar":
      return `
        <div class="insp-section">
          <div class="insp-label">分类名称</div>
          <label class="insp-field">
            <span>第一分类</span>
            <input type="text" data-insp="item.primaryCategoryLabel" value="${escapeHTML(item.primaryCategoryLabel ?? "媒体资源")}" />
          </label>
          <label class="insp-field">
            <span>第二分类</span>
            <input type="text" data-insp="item.secondaryCategoryLabel" value="${escapeHTML(item.secondaryCategoryLabel ?? "其他数据")}" />
          </label>
        </div>
      `;

    case "appList":
      return `
        <div class="insp-section">
          <div class="insp-label">列表按钮</div>
          <label class="insp-field">
            <span>添加按钮文字</span>
            <input type="text" data-insp="item.buttonLabel" value="${escapeHTML(item.buttonLabel ?? "添加应用程序…")}" />
          </label>
        </div>
      `;

    case "linkRow":
      return `
        <div class="insp-section">
          <div class="insp-label">网页链接</div>
          <label class="insp-field">
            <span>链接文字</span>
            <input type="text" data-insp="item.buttonLabel" value="${escapeHTML(item.buttonLabel ?? "")}" />
          </label>
          <label class="insp-field">
            <span>网址</span>
            <input type="text" data-insp="item.url" value="${escapeHTML(item.url ?? "")}" />
          </label>
        </div>
      `;

    case "aboutHeader":
      return `
        <div class="insp-section">
          <div class="insp-label">版本</div>
          <label class="insp-field">
            <span>版本号</span>
            <input type="text" data-insp="item.versionText" value="${escapeHTML(item.versionText ?? "1.0.0 (1)")}" />
          </label>
        </div>
      `;

    default:
      return "";
  }
}

function renderConfirmationFields(item: BlueprintItem): string {
  const conf = item.confirmation;
  return `
    <label class="insp-field">
      <span>弹窗标题</span>
      <input type="text" data-insp="item.confTitle" value="${escapeHTML(conf?.title ?? "")}" />
    </label>
    <label class="insp-field">
      <span>弹窗说明</span>
      <input type="text" data-insp="item.confMessage" value="${escapeHTML(conf?.message ?? "")}" />
    </label>
    <label class="insp-field">
      <span>确认按钮文字</span>
      <input type="text" data-insp="item.confLabel" value="${escapeHTML(conf?.confirmLabel ?? "确认")}" />
    </label>
  `;
}
