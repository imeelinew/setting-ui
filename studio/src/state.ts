import type {
  BlueprintItem,
  BlueprintSection,
  BlueprintTab,
  SettingsBlueprint,
  ValidationIssue,
  ValidationResult,
} from "./mygo";
import { BADGE_MAP, CONTROL_MAP, uniqueSlug } from "./catalog";

export type StudioMode = "design" | "preview";
export type CanvasScheme = "system" | "light" | "dark";

export type StudioSelection =
  | { kind: "app" }
  | { kind: "tab"; tabId: string }
  | { kind: "section"; tabId: string; sectionId: string }
  | { kind: "item"; tabId: string; sectionId: string; itemId: string };

export interface RuntimePreviewState {
  boolValues: Record<string, boolean>;
  optionValues: Record<string, string>;
  doubleValues: Record<string, number>;
  appLists: Record<string, string[]>;
  shortcutValues: Record<string, string>;
  recordingShortcutId: string | null;
  liveModifiers: string;
  clearedStorageIds: Set<string>;
  checkingUpdateIds: Set<string>;
  sheetBoolValues: Record<string, boolean>;
  activeSheetItem: BlueprintItem | null;
  activeConfirmation: {
    item: BlueprintItem;
    pendingStepTarget?: string;
  } | null;
}

const ID_RE = /^[a-zA-Z][a-zA-Z0-9_-]*$/;

export function validateBlueprintLocal(bp: SettingsBlueprint): ValidationResult {
  const errors: ValidationIssue[] = [];
  const warnings: ValidationIssue[] = [];
  let controlCount = 0;

  if (bp.schemaVersion !== 1) {
    errors.push({
      id: "schemaVersion",
      severity: "error",
      message: `不支持的 schemaVersion ${bp.schemaVersion}，应为 1。`,
    });
  }
  if (!bp.appName.trim()) {
    errors.push({ id: "appName-empty", severity: "error", message: "应用名称不能为空。" });
  }
  if (bp.window.width < 720 || bp.window.width > 960) {
    errors.push({
      id: "window-width",
      severity: "error",
      message: `窗口宽度 ${bp.window.width} 须在 720–960 之间。`,
    });
  }
  if (bp.window.height < 480 || bp.window.height > 760) {
    errors.push({
      id: "window-height",
      severity: "error",
      message: `窗口高度 ${bp.window.height} 须在 480–760 之间。`,
    });
  }
  if (bp.tabs.length === 0) {
    errors.push({ id: "tabs-empty", severity: "error", message: "蓝图至少需要包含一个标签页。" });
  }

  const seenTabs = new Set<string>();
  const seenItems = new Set<string>();

  for (const tab of bp.tabs) {
    if (!ID_RE.test(tab.id)) {
      errors.push({ id: `invalid-tab-${tab.id}`, severity: "error", message: `标签页标识「${tab.id}」格式无效（需以字母开头）。`, tabId: tab.id });
    } else if (seenTabs.has(tab.id)) {
      errors.push({ id: `dup-tab-${tab.id}`, severity: "error", message: `标签页标识「${tab.id}」重复。`, tabId: tab.id });
    }
    seenTabs.add(tab.id);

    if (!BADGE_MAP[tab.badgePreset]) {
      errors.push({ id: `badge-${tab.id}`, severity: "error", message: `未知的徽章色「${tab.badgePreset}」。`, tabId: tab.id });
    }

    const toggleIds = new Set(
      tab.sections
        .flatMap((s) => s.items)
        .filter((i) => CONTROL_MAP[i.type]?.isToggleProvider)
        .map((i) => i.id),
    );

    for (const sec of tab.sections) {
      for (const item of sec.items) {
        controlCount++;
        if (!ID_RE.test(item.id)) {
          errors.push({ id: `invalid-item-${item.id}`, severity: "error", message: `控件标识「${item.id}」格式无效（需以字母开头）。`, tabId: tab.id, itemId: item.id });
        } else if (seenItems.has(item.id)) {
          errors.push({ id: `dup-item-${item.id}`, severity: "error", message: `控件标识「${item.id}」重复。`, tabId: tab.id, itemId: item.id });
        }
        seenItems.add(item.id);

        if (!CONTROL_MAP[item.type]) {
          errors.push({ id: `type-${item.id}`, severity: "error", message: `未知的控件类型「${item.type}」。`, tabId: tab.id, itemId: item.id });
        }

        if (item.description && item.description.length > 95) {
          warnings.push({
            id: `desc-${item.id}`,
            severity: "warning",
            message: `「${item.title}」的说明超过单行建议长度（${item.description.length} 字符）。`,
            tabId: tab.id,
            itemId: item.id,
          });
        }

        if (item.enabledWhen) {
          if (item.enabledWhen === item.id) {
            errors.push({ id: `self-dep-${item.id}`, severity: "error", message: `「${item.title}」不能依赖自身。`, tabId: tab.id, itemId: item.id });
          } else if (!toggleIds.has(item.enabledWhen)) {
            errors.push({
              id: `missing-dep-${item.id}`,
              severity: "error",
              message: `「${item.title}」依赖的开关「${item.enabledWhen}」在「${tab.title}」中不存在。`,
              tabId: tab.id,
              itemId: item.id,
            });
          }
        }

        if (item.type === "segmented" || item.type === "stepSlider" || item.type === "popup") {
          const count = item.options?.length ?? 0;
          if (count < 2) {
            errors.push({ id: `opts-${item.id}`, severity: "error", message: `「${item.title}」至少需要 2 个选项。`, tabId: tab.id, itemId: item.id });
          } else if (item.type === "segmented" && count > 5) {
            warnings.push({
              id: `seg-many-${item.id}`,
              severity: "warning",
              message: `「${item.title}」包含 ${count} 个分段；780pt 窗口下建议 2–4 个。`,
              tabId: tab.id,
              itemId: item.id,
            });
          }
        }
      }
    }
  }

  return {
    valid: errors.length === 0,
    tabCount: bp.tabs.length,
    controlCount,
    errors,
    warnings,
  };
}

export class StudioStore {
  blueprint: SettingsBlueprint;
  filePath = "";
  isAgentSession = false;
  isDirty = false;
  mode: StudioMode = "design";
  canvasScheme: CanvasScheme = "system";
  selection: StudioSelection = { kind: "app" };
  selectedTabId = "general";
  searchQuery = "";
  paletteFilter = "";
  showingHandoff = false;
  showingValidation = false;
  toastMessage: string | null = null;

  private toastTimer: number | null = null;
  private backStack: string[] = [];
  private forwardStack: string[] = [];
  private undoStack: SettingsBlueprint[] = [];
  private redoStack: SettingsBlueprint[] = [];
  private listeners = new Set<() => void>();

  runtime: RuntimePreviewState = {
    boolValues: {},
    optionValues: {},
    doubleValues: {},
    appLists: {},
    shortcutValues: {},
    recordingShortcutId: null,
    liveModifiers: "",
    clearedStorageIds: new Set(),
    checkingUpdateIds: new Set(),
    sheetBoolValues: {},
    activeSheetItem: null,
    activeConfirmation: null,
  };

  constructor(initial: SettingsBlueprint) {
    this.blueprint = structuredClone(initial);
    this.selectedTabId = initial.tabs[0]?.id ?? "general";
    this.selection = initial.tabs[0] ? { kind: "tab", tabId: initial.tabs[0].id } : { kind: "app" };
    this.syncRuntimeDefaults();
  }

  subscribe(fn: () => void): () => void {
    this.listeners.add(fn);
    return () => this.listeners.delete(fn);
  }

  notify(): void {
    for (const fn of this.listeners) fn();
  }

  get validation(): ValidationResult {
    return validateBlueprintLocal(this.blueprint);
  }

  get canUndo(): boolean {
    return this.undoStack.length > 0;
  }

  get canRedo(): boolean {
    return this.redoStack.length > 0;
  }

  get canGoBack(): boolean {
    return this.backStack.length > 0;
  }

  get canGoForward(): boolean {
    return this.forwardStack.length > 0;
  }

  get activeTab(): BlueprintTab | undefined {
    return this.blueprint.tabs.find((t) => t.id === this.selectedTabId) ?? this.blueprint.tabs[0];
  }

  loadDocument(bp: SettingsBlueprint, filePath: string, resetUndo = true): void {
    this.blueprint = structuredClone(bp);
    this.filePath = filePath;
    this.isDirty = false;
    if (resetUndo) {
      this.undoStack = [];
      this.redoStack = [];
    }
    this.resetRuntime();
    if (!this.blueprint.tabs.some((t) => t.id === this.selectedTabId)) {
      this.selectedTabId = this.blueprint.tabs[0]?.id ?? "general";
    }
    this.reconcileSelection();
    this.notify();
  }

  showToast(msg: string): void {
    this.toastMessage = msg;
    if (this.toastTimer !== null) window.clearTimeout(this.toastTimer);
    this.toastTimer = window.setTimeout(() => {
      this.toastMessage = null;
      this.notify();
    }, 2800);
    this.notify();
  }

  mutate(fn: (bp: SettingsBlueprint) => void, recordHistory = true): void {
    const prev = structuredClone(this.blueprint);
    const next = structuredClone(this.blueprint);
    fn(next);
    if (JSON.stringify(prev) === JSON.stringify(next)) return;
    if (recordHistory) {
      this.undoStack.push(prev);
      if (this.undoStack.length > 80) this.undoStack.shift();
      this.redoStack = [];
    }
    this.blueprint = next;
    this.isDirty = true;
    this.syncRuntimeDefaults();
    this.reconcileSelection();
    this.notify();
  }

  undo(): void {
    const prev = this.undoStack.pop();
    if (!prev) return;
    this.redoStack.push(structuredClone(this.blueprint));
    this.blueprint = prev;
    this.isDirty = true;
    this.syncRuntimeDefaults();
    this.reconcileSelection();
    this.notify();
  }

  redo(): void {
    const next = this.redoStack.pop();
    if (!next) return;
    this.undoStack.push(structuredClone(this.blueprint));
    this.blueprint = next;
    this.isDirty = true;
    this.syncRuntimeDefaults();
    this.reconcileSelection();
    this.notify();
  }

  selectTab(tabId: string, recordHistory = true, updateSelection = true): void {
    if (!this.blueprint.tabs.some((t) => t.id === tabId)) return;
    if (tabId !== this.selectedTabId) {
      if (recordHistory) {
        this.backStack.push(this.selectedTabId);
        this.forwardStack = [];
      }
      this.selectedTabId = tabId;
    }
    if (updateSelection) {
      this.selection = { kind: "tab", tabId };
    }
    this.notify();
  }

  goBack(): void {
    const prev = this.backStack.pop();
    if (!prev || !this.blueprint.tabs.some((t) => t.id === prev)) return;
    this.forwardStack.push(this.selectedTabId);
    this.selectedTabId = prev;
    if (this.mode === "design") this.selection = { kind: "tab", tabId: prev };
    this.notify();
  }

  goForward(): void {
    const next = this.forwardStack.pop();
    if (!next || !this.blueprint.tabs.some((t) => t.id === next)) return;
    this.backStack.push(this.selectedTabId);
    this.selectedTabId = next;
    if (this.mode === "design") this.selection = { kind: "tab", tabId: next };
    this.notify();
  }

  focusIssue(issue: ValidationIssue): void {
    this.mode = "design";
    this.showingValidation = false;
    if (issue.tabId) {
      this.selectedTabId = issue.tabId;
      const tab = this.blueprint.tabs.find((t) => t.id === issue.tabId);
      if (tab && issue.itemId) {
        const sec = tab.sections.find((s) => s.items.some((i) => i.id === issue.itemId));
        if (sec) {
          this.selection = { kind: "item", tabId: tab.id, sectionId: sec.id, itemId: issue.itemId };
          this.notify();
          return;
        }
      }
      this.selection = { kind: "tab", tabId: issue.tabId };
    } else {
      this.selection = { kind: "app" };
    }
    this.notify();
  }

  // ---- Tab Mutations ----

  addTab(): void {
    const ids = new Set(this.blueprint.tabs.map((t) => t.id));
    const newId = uniqueSlug("tab", ids);
    const maxGroup = this.blueprint.tabs.reduce((m, t) => Math.max(m, t.group), 0);
    const presets = Object.keys(BADGE_MAP);
    const badgePreset = presets[this.blueprint.tabs.length % presets.length] ?? "blue";
    const tab: BlueprintTab = {
      id: newId,
      title: "新标签页",
      group: maxGroup,
      symbol: "slider.horizontal.3",
      badgePreset,
      sections: [{ id: `${newId}-sec`, title: "选项", items: [] }],
    };
    this.mutate((bp) => bp.tabs.push(tab));
    this.selectTab(newId);
  }

  duplicateTab(tabId: string): void {
    const idx = this.blueprint.tabs.findIndex((t) => t.id === tabId);
    if (idx < 0) return;
    const src = this.blueprint.tabs[idx]!;
    const tabIds = new Set(this.blueprint.tabs.map((t) => t.id));
    const itemIds = new Set(this.blueprint.tabs.flatMap((t) => t.sections.flatMap((s) => s.items.map((i) => i.id))));
    const newTabId = uniqueSlug(src.id, tabIds);
    const sections: BlueprintSection[] = src.sections.map((s, si) => ({
      id: `${newTabId}-sec-${si + 1}`,
      title: s.title,
      footer: s.footer,
      items: s.items.map((item) => {
        const nid = uniqueSlug(item.id, itemIds);
        itemIds.add(nid);
        return { ...structuredClone(item), id: nid };
      }),
    }));
    const copy: BlueprintTab = {
      id: newTabId,
      title: `${src.title} 副本`,
      group: src.group,
      symbol: src.symbol,
      badgePreset: src.badgePreset,
      sections,
    };
    this.mutate((bp) => bp.tabs.splice(idx + 1, 0, copy));
    this.selectTab(newTabId);
  }

  deleteTab(tabId: string): void {
    if (this.blueprint.tabs.length <= 1) return;
    const idx = this.blueprint.tabs.findIndex((t) => t.id === tabId);
    if (idx < 0) return;
    this.mutate((bp) => bp.tabs.splice(idx, 1));
    const next = this.blueprint.tabs[Math.min(idx, this.blueprint.tabs.length - 1)]!;
    this.selectTab(next.id, false);
  }

  moveTab(sourceId: string, beforeTabId: string): void {
    if (sourceId === beforeTabId) return;
    this.mutate((bp) => {
      const from = bp.tabs.findIndex((t) => t.id === sourceId);
      const target = bp.tabs.findIndex((t) => t.id === beforeTabId);
      if (from < 0 || target < 0) return;
      const targetGroup = bp.tabs[target]!.group;
      const [moved] = bp.tabs.splice(from, 1);
      if (!moved) return;
      moved.group = targetGroup;
      const insertAt = bp.tabs.findIndex((t) => t.id === beforeTabId);
      bp.tabs.splice(insertAt < 0 ? bp.tabs.length : insertAt, 0, moved);
    });
  }

  // ---- Section Mutations ----

  addSection(tabId: string, title = "新分组"): void {
    const tab = this.blueprint.tabs.find((t) => t.id === tabId);
    if (!tab) return;
    const secIds = new Set(tab.sections.map((s) => s.id));
    const newId = uniqueSlug(`${tabId}Section`, secIds);
    this.mutate((bp) => {
      const t = bp.tabs.find((x) => x.id === tabId);
      t?.sections.push({ id: newId, title, items: [] });
    });
    this.selection = { kind: "section", tabId, sectionId: newId };
    this.notify();
  }

  deleteSection(tabId: string, sectionId: string): void {
    this.mutate((bp) => {
      const t = bp.tabs.find((x) => x.id === tabId);
      if (!t) return;
      t.sections = t.sections.filter((s) => s.id !== sectionId);
    });
    this.selection = { kind: "tab", tabId };
    this.notify();
  }

  moveSectionOffset(tabId: string, sectionId: string, offset: number): void {
    this.mutate((bp) => {
      const t = bp.tabs.find((x) => x.id === tabId);
      if (!t) return;
      const idx = t.sections.findIndex((s) => s.id === sectionId);
      const dest = idx + offset;
      if (idx < 0 || dest < 0 || dest >= t.sections.length) return;
      const [moved] = t.sections.splice(idx, 1);
      if (moved) t.sections.splice(dest, 0, moved);
    });
  }

  moveSectionBefore(tabId: string, sourceSectionId: string, targetSectionId: string): void {
    if (sourceSectionId === targetSectionId) return;
    this.mutate((bp) => {
      const t = bp.tabs.find((x) => x.id === tabId);
      if (!t) return;
      const from = t.sections.findIndex((s) => s.id === sourceSectionId);
      if (from < 0) return;
      const [moved] = t.sections.splice(from, 1);
      if (!moved) return;
      const to = t.sections.findIndex((s) => s.id === targetSectionId);
      t.sections.splice(to < 0 ? t.sections.length : to, 0, moved);
    });
  }

  // ---- Item Mutations ----

  insertNewItem(controlType: string, tabId?: string, sectionId?: string, beforeItemId?: string): void {
    const meta = CONTROL_MAP[controlType];
    if (!meta) return;
    const resolvedTabId = tabId ?? this.selectedTabId;
    const tab = this.blueprint.tabs.find((t) => t.id === resolvedTabId);
    if (!tab) return;

    const allItemIds = new Set(
      this.blueprint.tabs.flatMap((t) => t.sections.flatMap((s) => s.items.map((i) => i.id))),
    );
    const newId = uniqueSlug(controlType, allItemIds);
    const newItem = meta.createDefault(newId, this.blueprint.appName);

    let chosenSectionId = sectionId;
    if (!chosenSectionId) {
      if (this.selection.kind === "section" && this.selection.tabId === resolvedTabId) {
        chosenSectionId = this.selection.sectionId;
      } else if (this.selection.kind === "item" && this.selection.tabId === resolvedTabId) {
        chosenSectionId = this.selection.sectionId;
      } else {
        chosenSectionId = tab.sections[tab.sections.length - 1]?.id;
      }
    }

    let finalSectionId = chosenSectionId ?? "";
    this.mutate((bp) => {
      const t = bp.tabs.find((x) => x.id === resolvedTabId);
      if (!t) return;
      let sec = t.sections.find((s) => s.id === chosenSectionId);
      if (!sec) {
        const sid = uniqueSlug(`${resolvedTabId}Section`, new Set(t.sections.map((s) => s.id)));
        sec = { id: sid, title: "设置", items: [] };
        t.sections.push(sec);
      }
      finalSectionId = sec.id;
      if (beforeItemId) {
        const bIdx = sec.items.findIndex((i) => i.id === beforeItemId);
        if (bIdx >= 0) {
          sec.items.splice(bIdx, 0, newItem);
          return;
        }
      }
      sec.items.push(newItem);
    });

    this.mode = "design";
    this.selection = { kind: "item", tabId: resolvedTabId, sectionId: finalSectionId, itemId: newId };
    this.notify();
  }

  duplicateItem(tabId: string, sectionId: string, itemId: string): void {
    let copiedId = "";
    this.mutate((bp) => {
      const t = bp.tabs.find((x) => x.id === tabId);
      const s = t?.sections.find((x) => x.id === sectionId);
      if (!s) return;
      const idx = s.items.findIndex((x) => x.id === itemId);
      if (idx < 0) return;
      const allIds = new Set(bp.tabs.flatMap((tb) => tb.sections.flatMap((sc) => sc.items.map((it) => it.id))));
      const copy = structuredClone(s.items[idx]!);
      copiedId = uniqueSlug(copy.id, allIds);
      copy.id = copiedId;
      copy.title = `${copy.title} 副本`;
      s.items.splice(idx + 1, 0, copy);
    });
    if (copiedId) {
      this.selection = { kind: "item", tabId, sectionId, itemId: copiedId };
      this.notify();
    }
  }

  deleteItem(tabId: string, sectionId: string, itemId: string): void {
    this.mutate((bp) => {
      const t = bp.tabs.find((x) => x.id === tabId);
      const s = t?.sections.find((x) => x.id === sectionId);
      if (!t || !s) return;
      s.items = s.items.filter((i) => i.id !== itemId);
      for (const sec of t.sections) {
        for (const it of sec.items) {
          if (it.enabledWhen === itemId) delete it.enabledWhen;
        }
      }
    });
    this.selection = { kind: "section", tabId, sectionId };
    this.notify();
  }

  moveItemOffset(tabId: string, sectionId: string, itemId: string, offset: number): void {
    this.mutate((bp) => {
      const s = bp.tabs.find((x) => x.id === tabId)?.sections.find((x) => x.id === sectionId);
      if (!s) return;
      const idx = s.items.findIndex((i) => i.id === itemId);
      const dest = idx + offset;
      if (idx < 0 || dest < 0 || dest >= s.items.length) return;
      const [moved] = s.items.splice(idx, 1);
      if (moved) s.items.splice(dest, 0, moved);
    });
  }

  moveItemTo(sourceItemId: string, destTabId: string, destSectionId: string, beforeItemId?: string): void {
    if (sourceItemId === beforeItemId) return;
    this.mutate((bp) => {
      let moved: BlueprintItem | undefined;
      for (const t of bp.tabs) {
        for (const s of t.sections) {
          const idx = s.items.findIndex((i) => i.id === sourceItemId);
          if (idx >= 0) {
            moved = s.items.splice(idx, 1)[0];
            break;
          }
        }
        if (moved) break;
      }
      if (!moved) return;
      const destSec = bp.tabs.find((t) => t.id === destTabId)?.sections.find((s) => s.id === destSectionId);
      if (!destSec) return;
      if (beforeItemId) {
        const bIdx = destSec.items.findIndex((i) => i.id === beforeItemId);
        if (bIdx >= 0) {
          destSec.items.splice(bIdx, 0, moved);
          return;
        }
      }
      destSec.items.push(moved);
    });
    this.selection = { kind: "item", tabId: destTabId, sectionId: destSectionId, itemId: sourceItemId };
    this.notify();
  }

  handleCanvasDrop(payload: string, tabId: string, sectionId: string, beforeItemId?: string): boolean {
    if (payload.startsWith("palette:")) {
      const type = payload.slice("palette:".length);
      this.insertNewItem(type, tabId, sectionId, beforeItemId);
      return true;
    }
    if (payload.startsWith("item:")) {
      const id = payload.slice("item:".length);
      this.moveItemTo(id, tabId, sectionId, beforeItemId);
      return true;
    }
    if (payload.startsWith("section:")) {
      const id = payload.slice("section:".length);
      this.moveSectionBefore(tabId, id, sectionId);
      return true;
    }
    return false;
  }

  // ---- Runtime Preview State Helpers ----

  resetRuntime(): void {
    this.runtime.boolValues = {};
    this.runtime.optionValues = {};
    this.runtime.doubleValues = {};
    this.runtime.appLists = {};
    this.runtime.shortcutValues = {};
    this.runtime.recordingShortcutId = null;
    this.runtime.liveModifiers = "";
    this.runtime.clearedStorageIds.clear();
    this.runtime.checkingUpdateIds.clear();
    this.runtime.sheetBoolValues = {};
    this.runtime.activeSheetItem = null;
    this.runtime.activeConfirmation = null;
    this.syncRuntimeDefaults();
  }

  syncRuntimeDefaults(): void {
    for (const tab of this.blueprint.tabs) {
      for (const sec of tab.sections) {
        for (const item of sec.items) {
          if (this.runtime.boolValues[item.id] === undefined && item.defaultBool !== undefined) {
            this.runtime.boolValues[item.id] = item.defaultBool;
          }
          if (this.runtime.optionValues[item.id] === undefined) {
            this.runtime.optionValues[item.id] = item.defaultOption ?? item.options?.[0] ?? "";
          }
          if (this.runtime.doubleValues[item.id] === undefined) {
            this.runtime.doubleValues[item.id] = item.defaultValue ?? item.detent ?? 0.5;
          }
          if (this.runtime.appLists[item.id] === undefined) {
            this.runtime.appLists[item.id] = [...(item.sampleApps ?? [])];
          }
          if (this.runtime.shortcutValues[item.id] === undefined) {
            this.runtime.shortcutValues[item.id] = item.defaultShortcut ?? "";
          }
          if (item.sheetItems) {
            for (const si of item.sheetItems) {
              if (this.runtime.sheetBoolValues[si.id] === undefined) {
                this.runtime.sheetBoolValues[si.id] = si.defaultBool;
              }
            }
          }
        }
      }
    }
  }

  isItemEnabledInPreview(item: BlueprintItem, tab: BlueprintTab): boolean {
    if (!item.enabledWhen) return true;
    const provider = tab.sections.flatMap((s) => s.items).find((i) => i.id === item.enabledWhen);
    if (!provider) return true;
    return this.runtime.boolValues[provider.id] ?? provider.defaultBool ?? false;
  }

  private reconcileSelection(): void {
    if (!this.blueprint.tabs.some((t) => t.id === this.selectedTabId) && this.blueprint.tabs[0]) {
      this.selectedTabId = this.blueprint.tabs[0].id;
    }
    const sel = this.selection;
    if (sel.kind === "app") return;
    const tab = this.blueprint.tabs.find((t) => t.id === sel.tabId);
    if (!tab) {
      this.selection = this.blueprint.tabs[0] ? { kind: "tab", tabId: this.blueprint.tabs[0].id } : { kind: "app" };
      return;
    }
    if (sel.kind === "section") {
      if (!tab.sections.some((s) => s.id === sel.sectionId)) {
        this.selection = { kind: "tab", tabId: tab.id };
      }
    } else if (sel.kind === "item") {
      const sec = tab.sections.find((s) => s.id === sel.sectionId);
      if (!sec || !sec.items.some((i) => i.id === sel.itemId)) {
        this.selection = { kind: "tab", tabId: tab.id };
      }
    }
  }
}
