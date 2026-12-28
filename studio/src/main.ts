import { StudioService, events } from "./mygo";
import { CONTROL_CATALOG, CONTROL_CATEGORIES, escapeHTML, renderSymbolSVG } from "./catalog";
import { renderCanvasHTML } from "./renderCanvas";
import { renderInspectorHTML } from "./renderInspector";
import { StudioStore } from "./state";

const rootEl = document.querySelector<HTMLElement>("#app")!;

// Bootstrap from Go backend
const init = await StudioService.initialState();
const store = new StudioStore(init.blueprint);
store.filePath = init.filePath;
store.isAgentSession = init.isAgentSession;

// Subscribe to external file reloads (when an AI Agent edits the open JSON file)
events.externalReload.on((doc) => {
  if (!doc.canceled) {
    store.loadDocument(doc.blueprint, doc.filePath, false);
    store.showToast("已热重载外部文件更新");
  }
});

// ---- Rendering ----

function renderPaletteHTML(): string {
  const q = store.paletteFilter.trim().toLowerCase();
  const list = q
    ? CONTROL_CATALOG.filter(
        (c) =>
          c.displayName.toLowerCase().includes(q) ||
          c.subtitle.toLowerCase().includes(q) ||
          c.type.toLowerCase().includes(q),
      )
    : CONTROL_CATALOG;

  const groupsHTML = CONTROL_CATEGORIES.map((cat) => {
    const items = list.filter((c) => c.category === cat);
    if (items.length === 0) return "";
    return `
      <div class="palette-group">
        <div class="palette-group-title">${cat}</div>
        ${items
          .map(
            (c) => `
          <div
            class="palette-item"
            draggable="true"
            data-drag-payload="palette:${c.type}"
            data-palette-insert="${c.type}"
          >
            <span class="palette-grip" aria-hidden="true">⋮⋮</span>
            <span class="palette-icon">${renderSymbolSVG(c.symbol, 13)}</span>
            <span class="palette-meta">
              <span class="palette-name">${c.displayName}</span>
              <span class="palette-sub">${c.subtitle}</span>
            </span>
            <button type="button" class="palette-add" data-palette-add="${c.type}" title="插入「${c.displayName}」">+</button>
          </div>
        `,
          )
          .join("")}
      </div>
    `;
  }).join("");

  return `
    <div class="panel-header">
      <span class="panel-title">组件库</span>
      <span class="panel-hint">拖拽或点 +</span>
    </div>
    <div class="palette-search-wrap">
      <input type="text" class="palette-search" data-palette-filter placeholder="筛选控件…" value="${escapeHTML(store.paletteFilter)}" />
    </div>
    <div class="panel-scroll palette-scroll">
      ${groupsHTML || `<div class="palette-empty">无匹配控件</div>`}
    </div>
  `;
}

function renderToolbarHTML(): string {
  const val = store.validation;
  const errCount = val.errors.length;
  const warnCount = val.warnings.length;
  const hasIssues = errCount > 0 || warnCount > 0;
  const statusClass = errCount > 0 ? "is-error" : "is-warn";
  const statusText = errCount > 0 ? `${errCount} 项待修复` : `${warnCount} 项提醒`;

  const schemeLabel =
    store.canvasScheme === "system" ? "自动" : store.canvasScheme === "light" ? "浅色" : "深色";

  return `
    <header class="studio-toolbar">
      <div class="tb-left">
        <div class="tb-template-wrap">
          <select class="tb-select" data-preset-select title="切换预设模板">
            <option value="" selected disabled>模板</option>
            <option value="full">全量示例</option>
            <option value="standard">标准应用</option>
            <option value="menubar">菜单栏工具</option>
            <option value="minimal">空白起步</option>
          </select>
        </div>

        <button type="button" class="tb-btn" data-action="open" title="打开设计文件 (⌘O)">打开</button>
        <button type="button" class="tb-btn ${store.isDirty ? "is-dirty" : ""}" data-action="save" title="保存设计文件 (⌘S)">
          <span>保存</span>${store.isDirty ? `<span class="tb-dirty-dot" aria-hidden="true"></span>` : ""}
        </button>

        <span class="tb-divider" aria-hidden="true"></span>

        <div class="tb-group">
          <button type="button" class="tb-icon-btn" data-action="undo" ${store.canUndo ? "" : "disabled"} title="撤销 (⌘Z)">↶</button>
          <button type="button" class="tb-icon-btn" data-action="redo" ${store.canRedo ? "" : "disabled"} title="重做 (⇧⌘Z)">↷</button>
        </div>
      </div>

      <div class="tb-center">
        <div class="lg-segmented tb-mode-switch" data-active-idx="${store.mode === "design" ? 0 : 1}">
          <span class="lg-segmented-lens"></span>
          <button type="button" class="lg-seg-btn ${store.mode === "design" ? "is-active" : ""}" data-mode="design">设计</button>
          <button type="button" class="lg-seg-btn ${store.mode === "preview" ? "is-active" : ""}" data-mode="preview">预览</button>
        </div>
      </div>

      <div class="tb-right">
        <button type="button" class="tb-btn" data-action="cycle-scheme" title="切换画布浅色/深色">${schemeLabel}</button>

        ${
          hasIssues
            ? `<div class="tb-validation-anchor">
                 <button type="button" class="tb-status-pill ${statusClass}" data-action="toggle-validation">
                   <span class="status-dot"></span>
                   <span>${statusText}</span>
                 </button>
                 ${store.showingValidation ? renderValidationPopoverHTML() : ""}
               </div>`
            : ""
        }

        ${
          store.isAgentSession
            ? `<button type="button" class="tb-btn" data-action="agent-cancel">取消</button>
               <button type="button" class="tb-primary-btn" data-action="agent-apply">发给 AI</button>`
            : `<button type="button" class="tb-primary-btn" data-action="open-handoff">发给 AI</button>`
        }
      </div>
    </header>
  `;
}

function renderValidationPopoverHTML(): string {
  const val = store.validation;
  const issues = [...val.errors, ...val.warnings];
  return `
    <div class="validation-popover">
      <div class="vp-title">蓝图校验</div>
      ${
        issues.length === 0
          ? `<div class="vp-ok">共 ${val.tabCount} 个标签页、${val.controlCount} 个控件，全部符合 SettingsUI 规范。</div>`
          : issues
              .map(
                (iss, idx) => `
              <button type="button" class="vp-issue is-${iss.severity}" data-focus-issue="${idx}">
                <span class="vp-dot"></span>
                <span>${escapeHTML(iss.message)}</span>
              </button>
            `,
              )
              .join("")
      }
    </div>
  `;
}

function renderModalsHTML(): string {
  let html = "";

  // Handoff Modal
  if (store.showingHandoff) {
    const val = store.validation;
    const jsonPreview = JSON.stringify(store.blueprint, null, 2);
    html += `
      <div class="modal-backdrop" data-modal-close="handoff">
        <div class="modal-dialog handoff-modal" role="dialog" aria-modal="true">
          <div class="modal-head">
            <div>
              <h3>把设计方案发给 AI</h3>
              <p>共 ${val.tabCount} 个页面 · ${val.controlCount} 个设置项</p>
            </div>
            <button type="button" class="mini-icon-btn" data-modal-close="handoff">×</button>
          </div>
          <div class="handoff-grid handoff-grid-3">
            <button type="button" class="handoff-card is-primary" data-handoff="prompt">
              <strong>一键复制给 AI</strong>
              <span>直接粘贴到任意 AI 对话，让它按图做好</span>
            </button>
            <button type="button" class="handoff-card" data-handoff="save">
              <strong>保存设计文件</strong>
              <span>保存下来，下次打开还能继续拖改</span>
            </button>
            <button type="button" class="handoff-card" data-handoff="swift" ${val.valid ? "" : "disabled"}>
              <strong>导出代码文件夹</strong>
              <span>${val.valid ? "直接生成可用的设置页文件" : "请先修复标红的设置项"}</span>
            </button>
          </div>
          <details class="handoff-raw-details">
            <summary>查看原始设计数据（可选）</summary>
            <pre class="handoff-code"><code>${escapeHTML(jsonPreview)}</code></pre>
          </details>
          <div class="modal-foot">
            <span class="handoff-status ${val.valid ? "is-ok" : "is-err"}">
              ${val.valid ? "设计方案完整，可以直接交给 AI" : `还有 ${val.errors.length} 处需要补充`}
            </span>
            <button type="button" class="tb-primary-btn" data-modal-close="handoff">完成</button>
          </div>
        </div>
      </div>
    `;
  }

  // Options Sheet Modal (Preview)
  if (store.runtime.activeSheetItem) {
    const item = store.runtime.activeSheetItem;
    const rows = item.sheetItems ?? [];
    html += `
      <div class="modal-backdrop" data-modal-close="sheet">
        <div class="modal-dialog sheet-modal" role="dialog" aria-modal="true">
          <div class="sheet-card">
            ${rows
              .map((row) => {
                const enabled = row.enabledWhen
                  ? (store.runtime.sheetBoolValues[row.enabledWhen] ?? true)
                  : true;
                const checked = store.runtime.sheetBoolValues[row.id] ?? row.defaultBool;
                return `
                  <div class="mac-row ${enabled ? "" : "is-disabled"}">
                    <div class="mac-row-title-block">
                      <div class="mac-row-title">${escapeHTML(row.title)}</div>
                      ${row.description ? `<div class="mac-row-desc">${escapeHTML(row.description)}</div>` : ""}
                    </div>
                    <label class="mac-switch">
                      <input type="checkbox" data-sheet-toggle="${escapeHTML(row.id)}" ${checked ? "checked" : ""} ${enabled ? "" : "disabled"} />
                      <span class="mac-switch-track"><span class="mac-switch-thumb"></span></span>
                    </label>
                  </div>
                `;
              })
              .join("")}
          </div>
          <div class="modal-foot">
            <span></span>
            <button type="button" class="tb-primary-btn" data-modal-close="sheet">完成</button>
          </div>
        </div>
      </div>
    `;
  }

  // Confirmation Dialog (Preview)
  if (store.runtime.activeConfirmation) {
    const { item } = store.runtime.activeConfirmation;
    const conf = item.confirmation;
    html += `
      <div class="modal-backdrop" data-modal-close="confirm">
        <div class="modal-dialog confirm-modal" role="dialog" aria-modal="true">
          <h4>${escapeHTML(conf?.title ?? `确认「${item.title}」？`)}</h4>
          ${conf?.message ? `<p>${escapeHTML(conf.message)}</p>` : ""}
          <div class="confirm-actions">
            <button type="button" class="btn-secondary" data-modal-close="confirm">取消</button>
            <button type="button" class="${conf?.destructive !== false ? "btn-destructive" : "tb-primary-btn"}" data-confirm-accept>
              ${escapeHTML(conf?.confirmLabel ?? "确认")}
            </button>
          </div>
        </div>
      </div>
    `;
  }

  return html;
}

// Keep focused input alive across incremental renders
function captureFocus(): { attr: string; value: string; start: number | null; end: number | null } | null {
  const el = document.activeElement;
  if (!(el instanceof HTMLInputElement || el instanceof HTMLTextAreaElement)) return null;
  for (const attr of ["data-insp", "data-insp-opt", "data-canvas-search", "data-palette-filter"]) {
    const val = el.getAttribute(attr);
    if (val !== null) {
      return { attr, value: val, start: el.selectionStart, end: el.selectionEnd };
    }
  }
  return null;
}

function restoreFocus(saved: ReturnType<typeof captureFocus>): void {
  if (!saved) return;
  const target = rootEl.querySelector<HTMLInputElement | HTMLTextAreaElement>(
    `[${saved.attr}="${CSS.escape(saved.value)}"]`,
  );
  if (!target) return;
  target.focus({ preventScroll: true });
  if (saved.start !== null && saved.end !== null && target.type !== "number" && target.type !== "range") {
    try {
      target.setSelectionRange(saved.start, saved.end);
    } catch {
      // ignore unsupported input types
    }
  }
}

function positionSegmentedLenses(): void {
  for (const seg of rootEl.querySelectorAll<HTMLElement>(".lg-segmented")) {
    const lens = seg.querySelector<HTMLElement>(".lg-segmented-lens");
    const active = seg.querySelector<HTMLElement>(".lg-seg-btn.is-active");
    if (!lens || !active) continue;
    lens.style.width = `${active.offsetWidth}px`;
    lens.style.transform = `translateX(${active.offsetLeft}px)`;
  }
}

function render(): void {
  const focus = captureFocus();
  const isDesign = store.mode === "design";

  rootEl.innerHTML = `
    ${renderToolbarHTML()}
    <div class="studio-workspace ${isDesign ? "" : "is-preview-mode"}">
      ${isDesign ? `<aside class="studio-palette">${renderPaletteHTML()}</aside>` : ""}
      <main class="studio-stage">
        ${
          store.isAgentSession
            ? `<div class="agent-session-pill">AI Agent 会话 · 拖拽调整完成后点击「发送给 AI」</div>`
            : ""
        }
        <div class="canvas-scroll-area">
          ${renderCanvasHTML(store)}
        </div>
        ${store.toastMessage ? `<div class="studio-toast">${escapeHTML(store.toastMessage)}</div>` : ""}
      </main>
      ${isDesign ? `<aside class="studio-inspector">${renderInspectorHTML(store)}</aside>` : ""}
    </div>
    ${renderModalsHTML()}
  `;

  positionSegmentedLenses();
  restoreFocus(focus);
}

store.subscribe(render);
render();

// ---- Event Delegation (Clicks, Inputs, Drag & Drop, Shortcuts) ----

let activeDragPayload: string | null = null;

rootEl.addEventListener("click", async (e) => {
  const target = e.target as HTMLElement | null;
  if (!target) return;

  // Backdrop dismissal
  const closeModal = target.closest<HTMLElement>("[data-modal-close]");
  if (closeModal && (target === closeModal || closeModal.tagName === "BUTTON")) {
    const kind = closeModal.dataset.modalClose;
    if (kind === "handoff") store.showingHandoff = false;
    if (kind === "sheet") store.runtime.activeSheetItem = null;
    if (kind === "confirm") store.runtime.activeConfirmation = null;
    store.notify();
    return;
  }

  // Close validation popover on outside click
  if (store.showingValidation && !target.closest(".tb-validation-anchor")) {
    store.showingValidation = false;
    store.notify();
  }

  // Toolbar Actions
  const actionBtn = target.closest<HTMLElement>("[data-action]");
  if (actionBtn) {
    const act = actionBtn.dataset.action;
    if (act === "open") {
      const res = await StudioService.openBlueprint();
      if (!res.canceled) {
        store.loadDocument(res.blueprint, res.filePath, true);
        store.showToast(`已打开 ${res.filePath.split("/").pop()}`);
      }
      return;
    }
    if (act === "save") {
      await handleSave(false);
      return;
    }
    if (act === "undo") {
      store.undo();
      return;
    }
    if (act === "redo") {
      store.redo();
      return;
    }
    if (act === "cycle-scheme") {
      store.canvasScheme =
        store.canvasScheme === "system" ? "light" : store.canvasScheme === "light" ? "dark" : "system";
      store.notify();
      return;
    }
    if (act === "toggle-validation") {
      store.showingValidation = !store.showingValidation;
      store.notify();
      return;
    }
    if (act === "open-handoff") {
      store.showingHandoff = true;
      store.notify();
      return;
    }
    if (act === "agent-apply") {
      await StudioService.completeAgentSession(store.blueprint, true);
      return;
    }
    if (act === "agent-cancel") {
      await StudioService.completeAgentSession(store.blueprint, false);
      return;
    }
  }

  // Mode toggle
  const modeBtn = target.closest<HTMLElement>("[data-mode]");
  if (modeBtn) {
    store.mode = modeBtn.dataset.mode === "preview" ? "preview" : "design";
    store.runtime.recordingShortcutId = null;
    store.notify();
    return;
  }

  // Focus validation issue
  const issueBtn = target.closest<HTMLElement>("[data-focus-issue]");
  if (issueBtn) {
    const idx = Number(issueBtn.dataset.focusIssue);
    const all = [...store.validation.errors, ...store.validation.warnings];
    const iss = all[idx];
    if (iss) store.focusIssue(iss);
    return;
  }

  // Handoff modal actions
  const handoffBtn = target.closest<HTMLElement>("[data-handoff]");
  if (handoffBtn) {
    const kind = handoffBtn.dataset.handoff;
    if (kind === "prompt") {
      const prompt = await StudioService.handoffPrompt(store.blueprint, store.filePath);
      await StudioService.copyText(prompt);
      store.showToast("已复制 AI Agent 提示词与蓝图");
    } else if (kind === "json") {
      await StudioService.copyText(JSON.stringify(store.blueprint, null, 2) + "\n");
      store.showToast("已复制蓝图 JSON");
    } else if (kind === "save") {
      await handleSave(!store.filePath);
    } else if (kind === "swift") {
      try {
        const res = await StudioService.exportSwift(store.blueprint, true);
        if (!res.canceled) {
          store.showToast(`已导出 ${res.generatedFiles.length} 个 Swift 文件`);
        }
      } catch (err) {
        store.showToast(String(err));
      }
    }
    return;
  }

  // Palette insert button
  const palAdd = target.closest<HTMLElement>("[data-palette-add]");
  if (palAdd?.dataset.paletteAdd) {
    store.insertNewItem(palAdd.dataset.paletteAdd);
    return;
  }

  // Canvas navigation & structure
  if (target.closest("[data-nav-back]")) {
    store.goBack();
    return;
  }
  if (target.closest("[data-nav-forward]")) {
    store.goForward();
    return;
  }
  if (target.closest("[data-clear-search]")) {
    store.searchQuery = "";
    store.notify();
    return;
  }
  if (target.closest("[data-select-app]")) {
    store.selection = { kind: "app" };
    store.notify();
    return;
  }
  if (target.closest("[data-add-tab]")) {
    store.addTab();
    return;
  }
  const addSec = target.closest<HTMLElement>("[data-add-section]");
  if (addSec?.dataset.addSection) {
    store.addSection(addSec.dataset.addSection);
    return;
  }
  const delSec = target.closest<HTMLElement>("[data-delete-section]");
  if (delSec?.dataset.deleteSection && delSec.dataset.tabId) {
    store.deleteSection(delSec.dataset.tabId, delSec.dataset.deleteSection);
    return;
  }
  const secUp = target.closest<HTMLElement>("[data-sec-up]");
  if (secUp?.dataset.secUp && secUp.dataset.tabId) {
    store.moveSectionOffset(secUp.dataset.tabId, secUp.dataset.secUp, -1);
    return;
  }
  const secDown = target.closest<HTMLElement>("[data-sec-down]");
  if (secDown?.dataset.secDown && secDown.dataset.tabId) {
    store.moveSectionOffset(secDown.dataset.tabId, secDown.dataset.secDown, 1);
    return;
  }

  // Floating row tools / Inspector actions
  const moveUp = target.closest<HTMLElement>("[data-item-move-up]");
  if (moveUp?.dataset.itemMoveUp && moveUp.dataset.sectionId && moveUp.dataset.tabId) {
    store.moveItemOffset(moveUp.dataset.tabId, moveUp.dataset.sectionId, moveUp.dataset.itemMoveUp, -1);
    return;
  }
  const moveDown = target.closest<HTMLElement>("[data-item-move-down]");
  if (moveDown?.dataset.itemMoveDown && moveDown.dataset.sectionId && moveDown.dataset.tabId) {
    store.moveItemOffset(moveDown.dataset.tabId, moveDown.dataset.sectionId, moveDown.dataset.itemMoveDown, 1);
    return;
  }
  const dupItem = target.closest<HTMLElement>("[data-item-dup]");
  if (dupItem?.dataset.itemDup && dupItem.dataset.sectionId && dupItem.dataset.tabId) {
    store.duplicateItem(dupItem.dataset.tabId, dupItem.dataset.sectionId, dupItem.dataset.itemDup);
    return;
  }
  const delItem = target.closest<HTMLElement>("[data-item-del]");
  if (delItem?.dataset.itemDel && delItem.dataset.sectionId && delItem.dataset.tabId) {
    store.deleteItem(delItem.dataset.tabId, delItem.dataset.sectionId, delItem.dataset.itemDel);
    return;
  }

  const tabDup = target.closest<HTMLElement>("[data-tab-dup]");
  if (tabDup?.dataset.tabDup) {
    store.duplicateTab(tabDup.dataset.tabDup);
    return;
  }
  const tabDel = target.closest<HTMLElement>("[data-tab-del]");
  if (tabDel?.dataset.tabDel) {
    store.deleteTab(tabDel.dataset.tabDel);
    return;
  }

  // Inspector badge & symbol grids & option list controls
  const tabBadge = target.closest<HTMLElement>("[data-insp-tab-badge]");
  if (tabBadge?.dataset.inspTabBadge && store.selection.kind === "tab") {
    const tid = store.selection.tabId;
    store.mutate((bp) => {
      const t = bp.tabs.find((x) => x.id === tid);
      if (t) t.badgePreset = tabBadge.dataset.inspTabBadge!;
    });
    return;
  }
  const tabSym = target.closest<HTMLElement>("[data-insp-tab-symbol]");
  if (tabSym?.dataset.inspTabSymbol && store.selection.kind === "tab") {
    const tid = store.selection.tabId;
    store.mutate((bp) => {
      const t = bp.tabs.find((x) => x.id === tid);
      if (t) t.symbol = tabSym.dataset.inspTabSymbol!;
    });
    return;
  }
  const itemBadge = target.closest<HTMLElement>("[data-insp-item-badge]");
  if (itemBadge?.dataset.inspItemBadge && store.selection.kind === "item") {
    const { tabId, sectionId, itemId } = store.selection;
    store.mutate((bp) => {
      const it = findItem(bp, tabId, sectionId, itemId);
      if (it) it.badgePreset = itemBadge.dataset.inspItemBadge!;
    });
    return;
  }
  const itemSym = target.closest<HTMLElement>("[data-insp-item-symbol]");
  if (itemSym?.dataset.inspItemSymbol && store.selection.kind === "item") {
    const { tabId, sectionId, itemId } = store.selection;
    store.mutate((bp) => {
      const it = findItem(bp, tabId, sectionId, itemId);
      if (it) it.symbol = itemSym.dataset.inspItemSymbol!;
    });
    return;
  }
  if (target.closest("[data-insp-opt-add]") && store.selection.kind === "item") {
    const { tabId, sectionId, itemId } = store.selection;
    store.mutate((bp) => {
      const it = findItem(bp, tabId, sectionId, itemId);
      if (!it) return;
      it.options = [...(it.options ?? []), `选项 ${(it.options?.length ?? 0) + 1}`];
    });
    return;
  }
  const optDel = target.closest<HTMLElement>("[data-insp-opt-del]");
  if (optDel && store.selection.kind === "item") {
    const idx = Number(optDel.dataset.inspOptDel);
    const { tabId, sectionId, itemId } = store.selection;
    store.mutate((bp) => {
      const it = findItem(bp, tabId, sectionId, itemId);
      if (!it?.options || it.options.length <= 2) return;
      it.options.splice(idx, 1);
      if (it.defaultOption && !it.options.includes(it.defaultOption)) {
        it.defaultOption = it.options[0];
      }
    });
    return;
  }

  // Sidebar tab select
  const tabBtn = target.closest<HTMLElement>("[data-tab-select]");
  if (tabBtn?.dataset.tabSelect) {
    store.selectTab(tabBtn.dataset.tabSelect, true, store.mode === "design");
    return;
  }

  // Design selection: item or section
  if (store.mode === "design") {
    const itemWrap = target.closest<HTMLElement>("[data-select-item]");
    if (itemWrap?.dataset.selectItem && itemWrap.dataset.sectionId && itemWrap.dataset.tabId) {
      store.selection = {
        kind: "item",
        tabId: itemWrap.dataset.tabId,
        sectionId: itemWrap.dataset.sectionId,
        itemId: itemWrap.dataset.selectItem,
      };
      store.notify();
      return;
    }
    const secHead = target.closest<HTMLElement>("[data-select-section]");
    if (secHead?.dataset.selectSection && secHead.dataset.tabId) {
      store.selection = {
        kind: "section",
        tabId: secHead.dataset.tabId,
        sectionId: secHead.dataset.selectSection,
      };
      store.notify();
      return;
    }
  }

  // ---- Preview Mode Interactive Controls ----
  const segBtn = target.closest<HTMLElement>("[data-seg-item]");
  if (segBtn?.dataset.segItem && segBtn.dataset.segOpt !== undefined) {
    store.runtime.optionValues[segBtn.dataset.segItem] = segBtn.dataset.segOpt;
    store.notify();
    return;
  }

  const schemeBtn = target.closest<HTMLElement>("[data-preview-scheme]");
  if (schemeBtn?.dataset.previewScheme && schemeBtn.dataset.schemeVal) {
    const val = schemeBtn.dataset.schemeVal;
    store.runtime.optionValues[schemeBtn.dataset.previewScheme] = val;
    store.canvasScheme = val === "light" ? "light" : val === "dark" ? "dark" : "system";
    store.notify();
    return;
  }

  const openSheet = target.closest<HTMLElement>("[data-open-sheet]");
  if (openSheet?.dataset.openSheet) {
    const it = findItemById(store.blueprint, openSheet.dataset.openSheet);
    if (it) {
      store.runtime.activeSheetItem = it;
      store.notify();
    }
    return;
  }

  const checkUpd = target.closest<HTMLElement>("[data-check-update]");
  if (checkUpd?.dataset.checkUpdate) {
    const id = checkUpd.dataset.checkUpdate;
    store.runtime.checkingUpdateIds.add(id);
    store.notify();
    window.setTimeout(() => {
      store.runtime.checkingUpdateIds.delete(id);
      store.notify();
    }, 850);
    return;
  }

  const actionPreview = target.closest<HTMLElement>("[data-preview-action]");
  if (actionPreview?.dataset.previewAction) {
    const it = findItemById(store.blueprint, actionPreview.dataset.previewAction);
    if (it) {
      if (it.confirmation) {
        store.runtime.activeConfirmation = { item: it };
        store.notify();
      } else {
        store.showToast(`已触发「${it.title}」`);
      }
    }
    return;
  }

  if (target.closest("[data-confirm-accept]") && store.runtime.activeConfirmation) {
    const { item, pendingStepTarget } = store.runtime.activeConfirmation;
    if (pendingStepTarget !== undefined) {
      store.runtime.optionValues[item.id] = pendingStepTarget;
    } else if (item.type === "actionButton") {
      const bar = store.activeTab?.sections.flatMap((s) => s.items).find((i) => i.type === "storageBar");
      if (bar) store.runtime.clearedStorageIds.add(bar.id);
      store.showToast(`已执行「${item.title}」`);
    }
    store.runtime.activeConfirmation = null;
    store.notify();
    return;
  }

  const scClear = target.closest<HTMLElement>("[data-shortcut-clear]");
  if (scClear?.dataset.shortcutClear) {
    store.runtime.shortcutValues[scClear.dataset.shortcutClear] = "";
    store.runtime.recordingShortcutId = null;
    store.notify();
    return;
  }

  const scReset = target.closest<HTMLElement>("[data-shortcut-reset]");
  if (scReset?.dataset.shortcutReset) {
    const it = findItemById(store.blueprint, scReset.dataset.shortcutReset);
    store.runtime.shortcutValues[scReset.dataset.shortcutReset] = it?.defaultShortcut ?? "";
    store.notify();
    return;
  }

  const scRec = target.closest<HTMLElement>("[data-shortcut-record]");
  if (scRec?.dataset.shortcutRecord && store.mode === "preview") {
    const id = scRec.dataset.shortcutRecord;
    store.runtime.recordingShortcutId = store.runtime.recordingShortcutId === id ? null : id;
    store.runtime.liveModifiers = "";
    store.notify();
    return;
  }

  const appRem = target.closest<HTMLElement>("[data-app-remove]");
  if (appRem?.dataset.appRemove && appRem.dataset.bundleId) {
    const id = appRem.dataset.appRemove;
    const list = store.runtime.appLists[id] ?? [];
    store.runtime.appLists[id] = list.filter((x) => x !== appRem.dataset.bundleId);
    store.notify();
    return;
  }

  const appAdd = target.closest<HTMLElement>("[data-app-add]");
  if (appAdd?.dataset.appAdd) {
    const id = appAdd.dataset.appAdd;
    const samplePool = ["com.apple.Safari", "com.apple.Terminal", "com.apple.Notes", "com.1password.1password"];
    const cur = store.runtime.appLists[id] ?? [];
    const next = samplePool.find((b) => !cur.includes(b)) ?? `com.example.App${cur.length + 1}`;
    store.runtime.appLists[id] = [...cur, next];
    store.notify();
    return;
  }
});

// Double-click palette item to insert
rootEl.addEventListener("dblclick", (e) => {
  const pal = (e.target as HTMLElement | null)?.closest<HTMLElement>("[data-palette-insert]");
  if (pal?.dataset.paletteInsert) {
    store.insertNewItem(pal.dataset.paletteInsert);
  }
});

// Input & change events (Inspector + Preview controls + Search)
rootEl.addEventListener("input", (e) => {
  const el = e.target as HTMLInputElement | HTMLTextAreaElement | HTMLSelectElement;
  if (!el) return;

  if (el.hasAttribute("data-canvas-search")) {
    store.searchQuery = el.value;
    store.notify();
    return;
  }
  if (el.hasAttribute("data-palette-filter")) {
    store.paletteFilter = el.value;
    store.notify();
    return;
  }

  // Preview Detent Slider with real magnetic center snap!
  const detentId = el.getAttribute("data-preview-detent");
  if (detentId) {
    const raw = Number(el.value);
    const detent = Number(el.getAttribute("data-detent") ?? "0.5");
    const snapped = Math.abs(raw - detent) <= 0.048 ? detent : raw;
    store.runtime.doubleValues[detentId] = snapped;
    store.notify();
    return;
  }

  // Inspector text/number/range fields
  const inspKey = el.getAttribute("data-insp");
  if (inspKey) {
    applyInspectorField(inspKey, el);
    return;
  }

  const optIdxStr = el.getAttribute("data-insp-opt");
  if (optIdxStr !== null && store.selection.kind === "item") {
    const idx = Number(optIdxStr);
    const { tabId, sectionId, itemId } = store.selection;
    store.mutate((bp) => {
      const it = findItem(bp, tabId, sectionId, itemId);
      if (!it?.options || idx >= it.options.length) return;
      const oldVal = it.options[idx];
      it.options[idx] = el.value;
      if (it.defaultOption === oldVal) it.defaultOption = el.value;
    });
  }
});

rootEl.addEventListener("change", async (e) => {
  const el = e.target as HTMLInputElement | HTMLSelectElement;
  if (!el) return;

  // Template selector
  if (el.hasAttribute("data-preset-select") && el.value) {
    const preset = el.value;
    const presetLabels: Record<string, string> = {
      full: "全量参考套件",
      standard: "标准 Mac 应用",
      menubar: "菜单栏工具",
      minimal: "极简起步",
    };
    el.value = "";
    const doc = await StudioService.loadPreset(preset);
    store.mutate((bp) => {
      Object.assign(bp, doc.blueprint);
    });
    store.resetRuntime();
    if (store.blueprint.tabs[0]) store.selectTab(store.blueprint.tabs[0].id, false, true);
    store.showToast(`已加载模板：${presetLabels[preset] ?? preset}`);
    return;
  }

  // Preview Toggle
  const toggleId = el.getAttribute("data-preview-toggle");
  if (toggleId && el instanceof HTMLInputElement) {
    store.runtime.boolValues[toggleId] = el.checked;
    store.notify();
    return;
  }

  // Sheet Toggle
  const sheetToggleId = el.getAttribute("data-sheet-toggle");
  if (sheetToggleId && el instanceof HTMLInputElement) {
    store.runtime.sheetBoolValues[sheetToggleId] = el.checked;
    store.notify();
    return;
  }

  // Preview Popup
  const popupId = el.getAttribute("data-preview-popup");
  if (popupId) {
    store.runtime.optionValues[popupId] = el.value;
    store.notify();
    return;
  }

  // Preview Step Slider (deferred commit on release / change!)
  const stepId = el.getAttribute("data-preview-step");
  if (stepId) {
    const it = findItemById(store.blueprint, stepId);
    const opts = it?.options ?? [];
    const targetIdx = Number(el.value);
    const targetOpt = opts[targetIdx];
    if (it && targetOpt !== undefined) {
      const currentOpt = store.runtime.optionValues[stepId] ?? it.defaultOption ?? opts[0] ?? "";
      const currentIdx = opts.indexOf(currentOpt);
      if (it.confirmOnDecrease && it.confirmation && targetIdx < currentIdx) {
        store.runtime.activeConfirmation = { item: it, pendingStepTarget: targetOpt };
        store.notify();
      } else {
        store.runtime.optionValues[stepId] = targetOpt;
        store.notify();
      }
    }
    return;
  }

  // Inspector checkbox & select changes
  const inspKey = el.getAttribute("data-insp");
  if (inspKey) {
    applyInspectorField(inspKey, el);
  }
});

// ---- Drag & Drop (Cross-pane Palette -> Canvas, Row/Section/Tab Reorder) ----

rootEl.addEventListener("dragstart", (e) => {
  const el = (e.target as HTMLElement | null)?.closest<HTMLElement>("[data-drag-payload]");
  if (!el?.dataset.dragPayload || !e.dataTransfer) return;
  activeDragPayload = el.dataset.dragPayload;
  e.dataTransfer.setData("text/plain", activeDragPayload);
  e.dataTransfer.effectAllowed = "copyMove";
  el.classList.add("is-dragging");
});

rootEl.addEventListener("dragend", () => {
  activeDragPayload = null;
  for (const node of rootEl.querySelectorAll(".is-dragging, .is-drop-target")) {
    node.classList.remove("is-dragging", "is-drop-target");
  }
});

rootEl.addEventListener("dragover", (e) => {
  if (!activeDragPayload) return;
  const target = (e.target as HTMLElement | null)?.closest<HTMLElement>(
    "[data-drop-before-item], [data-drop-section], [data-drop-tab], [data-drop-tab-empty]",
  );
  if (!target) return;
  e.preventDefault();
  for (const prev of rootEl.querySelectorAll(".is-drop-target")) {
    if (prev !== target) prev.classList.remove("is-drop-target");
  }
  target.classList.add("is-drop-target");
});

rootEl.addEventListener("drop", (e) => {
  const payload = activeDragPayload || e.dataTransfer?.getData("text/plain") || "";
  if (!payload) return;

  const target = (e.target as HTMLElement | null)?.closest<HTMLElement>(
    "[data-drop-before-item], [data-drop-section], [data-drop-tab], [data-drop-tab-empty]",
  );
  if (!target) return;
  e.preventDefault();
  target.classList.remove("is-drop-target");

  if (target.dataset.dropTab && payload.startsWith("tab:")) {
    store.moveTab(payload.slice(4), target.dataset.dropTab);
    return;
  }
  if (target.dataset.dropTabEmpty && payload.startsWith("palette:")) {
    store.insertNewItem(payload.slice(8), target.dataset.dropTabEmpty);
    return;
  }
  if (target.dataset.dropBeforeItem && target.dataset.sectionId && target.dataset.tabId) {
    store.handleCanvasDrop(payload, target.dataset.tabId, target.dataset.sectionId, target.dataset.dropBeforeItem);
    return;
  }
  if (target.dataset.dropSection && target.dataset.tabId) {
    store.handleCanvasDrop(payload, target.dataset.tabId, target.dataset.dropSection);
  }
});

// ---- Keyboard Shortcuts & Live Shortcut Recording ----

window.addEventListener("keydown", async (e) => {
  // Live shortcut capture in Preview mode
  if (store.runtime.recordingShortcutId) {
    e.preventDefault();
    if (e.key === "Escape") {
      store.runtime.recordingShortcutId = null;
      store.runtime.liveModifiers = "";
      store.notify();
      return;
    }
    const mods = `${e.ctrlKey ? "⌃" : ""}${e.altKey ? "⌥" : ""}${e.shiftKey ? "⇧" : ""}${e.metaKey ? "⌘" : ""}`;
    if (["Control", "Alt", "Shift", "Meta"].includes(e.key)) {
      store.runtime.liveModifiers = mods;
      store.notify();
      return;
    }
    const keyLabel = e.key === " " ? "Space" : e.key.length === 1 ? e.key.toUpperCase() : e.key;
    store.runtime.shortcutValues[store.runtime.recordingShortcutId] = `${mods}${keyLabel}`;
    store.runtime.recordingShortcutId = null;
    store.runtime.liveModifiers = "";
    store.notify();
    return;
  }

  const isTyping =
    document.activeElement instanceof HTMLInputElement ||
    document.activeElement instanceof HTMLTextAreaElement ||
    document.activeElement instanceof HTMLSelectElement;

  const mod = e.metaKey || e.ctrlKey;
  if (mod && e.key.toLowerCase() === "s") {
    e.preventDefault();
    await handleSave(e.shiftKey);
    return;
  }
  if (mod && e.key.toLowerCase() === "o") {
    e.preventDefault();
    const res = await StudioService.openBlueprint();
    if (!res.canceled) {
      store.loadDocument(res.blueprint, res.filePath, true);
      store.showToast(`已打开 ${res.filePath.split("/").pop()}`);
    }
    return;
  }
  if (mod && e.key.toLowerCase() === "p") {
    e.preventDefault();
    store.mode = store.mode === "design" ? "preview" : "design";
    store.notify();
    return;
  }
  if (mod && e.key.toLowerCase() === "e") {
    e.preventDefault();
    store.showingHandoff = !store.showingHandoff;
    store.notify();
    return;
  }
  if (mod && e.key.toLowerCase() === "z" && !isTyping) {
    e.preventDefault();
    if (e.shiftKey) store.redo();
    else store.undo();
    return;
  }
  if ((e.key === "Backspace" || e.key === "Delete") && !isTyping && store.mode === "design") {
    if (store.selection.kind === "item") {
      e.preventDefault();
      store.deleteItem(store.selection.tabId, store.selection.sectionId, store.selection.itemId);
    }
  }
  if (e.key === "Escape") {
    if (store.showingHandoff || store.showingValidation || store.runtime.activeSheetItem || store.runtime.activeConfirmation) {
      store.showingHandoff = false;
      store.showingValidation = false;
      store.runtime.activeSheetItem = null;
      store.runtime.activeConfirmation = null;
      store.notify();
    }
  }
});

window.addEventListener("resize", positionSegmentedLenses);

// ---- Helpers ----

async function handleSave(saveAs: boolean): Promise<void> {
  try {
    const res = await StudioService.saveBlueprint(store.blueprint, saveAs);
    if (!res.canceled) {
      store.filePath = res.filePath;
      store.isDirty = false;
      store.showToast(`已保存 ${res.filePath.split("/").pop()}`);
    }
  } catch (err) {
    store.showToast(`保存失败：${String(err)}`);
  }
}

function findItem(
  bp: typeof store.blueprint,
  tabId: string,
  sectionId: string,
  itemId: string,
) {
  return bp.tabs
    .find((t) => t.id === tabId)
    ?.sections.find((s) => s.id === sectionId)
    ?.items.find((i) => i.id === itemId);
}

function findItemById(bp: typeof store.blueprint, itemId: string) {
  for (const t of bp.tabs) {
    for (const s of t.sections) {
      const found = s.items.find((i) => i.id === itemId);
      if (found) return found;
    }
  }
  return undefined;
}

function applyInspectorField(
  key: string,
  el: HTMLInputElement | HTMLTextAreaElement | HTMLSelectElement,
): void {
  const sel = store.selection;
  const val = el.value;
  const checked = el instanceof HTMLInputElement ? el.checked : false;

  if (key === "app.name") {
    store.mutate((bp) => {
      bp.appName = val;
    });
  } else if (key === "app.width") {
    store.mutate((bp) => {
      bp.window.width = Math.min(960, Math.max(720, Number(val) || 780));
    });
  } else if (key === "app.height") {
    store.mutate((bp) => {
      bp.window.height = Math.min(760, Math.max(480, Number(val) || 560));
    });
  } else if (key === "app.agentContext") {
    store.mutate((bp) => {
      bp.agentContext = val || undefined;
    });
  } else if (sel.kind === "tab") {
    const tid = sel.tabId;
    store.mutate((bp) => {
      const t = bp.tabs.find((x) => x.id === tid);
      if (!t) return;
      if (key === "tab.title") t.title = val;
      else if (key === "tab.id") {
        const cleaned = val.replace(/[^a-zA-Z0-9_-]/g, "");
        if (cleaned) {
          if (store.selectedTabId === t.id) store.selectedTabId = cleaned;
          t.id = cleaned;
          store.selection = { kind: "tab", tabId: cleaned };
        }
      } else if (key === "tab.group") t.group = Math.min(9, Math.max(0, Number(val) || 0));
      else if (key === "tab.symbol") t.symbol = val;
    });
  } else if (sel.kind === "section") {
    const { tabId, sectionId } = sel;
    store.mutate((bp) => {
      const s = bp.tabs.find((x) => x.id === tabId)?.sections.find((x) => x.id === sectionId);
      if (!s) return;
      if (key === "sec.title") s.title = val || undefined;
      else if (key === "sec.footer") s.footer = val || undefined;
    });
  } else if (sel.kind === "item") {
    const { tabId, sectionId, itemId } = sel;
    store.mutate((bp) => {
      const it = findItem(bp, tabId, sectionId, itemId);
      if (!it) return;
      switch (key) {
        case "item.title":
          it.title = val;
          break;
        case "item.description":
          it.description = val || undefined;
          break;
        case "item.id": {
          const cleaned = val.replace(/[^a-zA-Z0-9_-]/g, "");
          if (cleaned) {
            it.id = cleaned;
            store.selection = { kind: "item", tabId, sectionId, itemId: cleaned };
          }
          break;
        }
        case "item.enabledWhen":
          it.enabledWhen = val || undefined;
          break;
        case "item.bindingKey":
          it.bindingKey = val || undefined;
          break;
        case "item.agentNote":
          it.agentNote = val || undefined;
          break;
        case "item.defaultBool":
          it.defaultBool = checked;
          break;
        case "item.symbol":
          it.symbol = val;
          break;
        case "item.defaultOption":
          it.defaultOption = val;
          if (it.type === "appearanceCards") {
            store.runtime.optionValues[it.id] = val;
            store.canvasScheme = val === "light" ? "light" : val === "dark" ? "dark" : "system";
          }
          break;
        case "item.defaultValue":
          it.defaultValue = Number(val);
          break;
        case "item.detent":
          it.detent = Number(val);
          break;
        case "item.shortcutScope":
          it.shortcutScope = val;
          break;
        case "item.defaultShortcut":
          it.defaultShortcut = val;
          break;
        case "item.buttonLabel":
          it.buttonLabel = val;
          break;
        case "item.destructive":
          it.destructive = checked;
          break;
        case "item.confirmOnDecrease":
          it.confirmOnDecrease = checked;
          if (checked && !it.confirmation) {
            it.confirmation = {
              title: `确认调小「${it.title}」？`,
              message: "超出范围的历史记录可能会被永久删除。",
              confirmLabel: "继续",
              destructive: true,
            };
          }
          break;
        case "item.hasConfirmation":
          it.confirmation = checked
            ? it.confirmation ?? {
                title: `确认「${it.title}」？`,
                message: "此操作不可撤销。",
                confirmLabel: it.buttonLabel ?? "确认",
                destructive: Boolean(it.destructive),
              }
            : undefined;
          break;
        case "item.confTitle":
          if (it.confirmation) it.confirmation.title = val;
          break;
        case "item.confMessage":
          if (it.confirmation) it.confirmation.message = val || undefined;
          break;
        case "item.confLabel":
          if (it.confirmation) it.confirmation.confirmLabel = val;
          break;
        case "item.primaryCategoryLabel":
          it.primaryCategoryLabel = val;
          break;
        case "item.secondaryCategoryLabel":
          it.secondaryCategoryLabel = val;
          break;
        case "item.url":
          it.url = val;
          break;
        case "item.versionText":
          it.versionText = val;
          break;
      }
    });
  }
}
