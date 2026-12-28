import type { BlueprintItem, BlueprintTab } from "./mygo";

export interface BadgePresetInfo {
  id: string;
  title: string;
  top: string;
  bottom: string;
}

export const BADGE_PRESETS: BadgePresetInfo[] = [
  { id: "slate", title: "石板灰", top: "rgb(143, 150, 163)", bottom: "rgb(102, 110, 122)" },
  { id: "pink", title: "玫粉", top: "rgb(255, 79, 153)", bottom: "rgb(227, 36, 115)" },
  { id: "indigo", title: "靛蓝", top: "rgb(122, 107, 255)", bottom: "rgb(87, 69, 245)" },
  { id: "mint", title: "薄荷绿", top: "rgb(38, 209, 179)", bottom: "rgb(10, 168, 143)" },
  { id: "blue", title: "蔚蓝", top: "rgb(43, 145, 255)", bottom: "rgb(0, 102, 245)" },
  { id: "cyan", title: "天青", top: "rgb(56, 199, 245)", bottom: "rgb(13, 158, 224)" },
  { id: "orange", title: "活力橙", top: "rgb(255, 158, 26)", bottom: "rgb(245, 115, 0)" },
  { id: "green", title: "翠绿", top: "rgb(77, 214, 99)", bottom: "rgb(31, 171, 56)" },
  { id: "red", title: "珊瑚红", top: "rgb(255, 92, 82)", bottom: "rgb(224, 43, 36)" },
  { id: "purple", title: "紫罗兰", top: "rgb(184, 99, 245)", bottom: "rgb(140, 56, 214)" },
];

export const BADGE_MAP: Record<string, BadgePresetInfo> = Object.fromEntries(
  BADGE_PRESETS.map((b) => [b.id, b]),
);

export function badgeGradient(preset: string | undefined): string {
  const b = BADGE_MAP[preset ?? "slate"] ?? BADGE_PRESETS[0]!;
  return `linear-gradient(180deg, ${b.top} 0%, ${b.bottom} 100%)`;
}

export type ControlCategory =
  | "常用选项"
  | "滑块与外观"
  | "系统组件"
  | "操作与关于";

export const CONTROL_CATEGORIES: ControlCategory[] = [
  "常用选项",
  "滑块与外观",
  "系统组件",
  "操作与关于",
];

export interface ControlMeta {
  type: string;
  displayName: string;
  subtitle: string;
  category: ControlCategory;
  symbol: string;
  isToggleProvider?: boolean;
  createDefault: (id: string, appName: string) => BlueprintItem;
}

export const CONTROL_CATALOG: ControlMeta[] = [
  {
    type: "toggle",
    displayName: "开关",
    subtitle: "开 / 关切换行",
    category: "常用选项",
    symbol: "switch.2",
    isToggleProvider: true,
    createDefault: (id) => ({
      id,
      type: "toggle",
      title: "启用功能",
      defaultBool: true,
    }),
  },
  {
    type: "badgedToggle",
    displayName: "带图标开关",
    subtitle: "彩色图标 + 开关",
    category: "常用选项",
    symbol: "bell.fill",
    isToggleProvider: true,
    createDefault: (id) => ({
      id,
      type: "badgedToggle",
      title: "系统通知",
      defaultBool: true,
      symbol: "bell.fill",
      badgePreset: "orange",
    }),
  },
  {
    type: "segmented",
    displayName: "分段选择",
    subtitle: "横向多选切换",
    category: "常用选项",
    symbol: "capsule.lefthalf.filled",
    createDefault: (id) => ({
      id,
      type: "segmented",
      title: "界面密度",
      options: ["紧凑", "适中", "宽松"],
      defaultOption: "适中",
    }),
  },
  {
    type: "popup",
    displayName: "下拉菜单",
    subtitle: "展开选择列表",
    category: "常用选项",
    symbol: "chevron.up.chevron.down",
    createDefault: (id) => ({
      id,
      type: "popup",
      title: "更新通道",
      options: ["稳定版", "测试版"],
      defaultOption: "稳定版",
    }),
  },
  {
    type: "detentSlider",
    displayName: "连续滑块",
    subtitle: "可拖动调节数值",
    category: "滑块与外观",
    symbol: "slider.horizontal.3",
    createDefault: (id) => ({
      id,
      type: "detentSlider",
      title: "提示音量",
      defaultValue: 0.5,
      detent: 0.5,
    }),
  },
  {
    type: "stepSlider",
    displayName: "多档滑块",
    subtitle: "按预设档位切换",
    category: "滑块与外观",
    symbol: "slider.steps",
    createDefault: (id) => ({
      id,
      type: "stepSlider",
      title: "保留历史",
      options: ["1 天", "1 周", "1 个月", "3 个月", "永久"],
      defaultOption: "3 个月",
      confirmOnDecrease: true,
      confirmation: {
        title: "确认缩短保留时长？",
        message: "超出所选时长的记录将被永久删除。",
        confirmLabel: "删除并更改",
        destructive: true,
      },
    }),
  },
  {
    type: "appearanceCards",
    displayName: "外观主题",
    subtitle: "浅色 / 深色 / 自动",
    category: "滑块与外观",
    symbol: "circle.lefthalf.filled",
    createDefault: (id) => ({
      id,
      type: "appearanceCards",
      title: "外观模式",
      defaultOption: "system",
    }),
  },
  {
    type: "shortcut",
    displayName: "快捷键",
    subtitle: "录入键盘组合键",
    category: "系统组件",
    symbol: "command",
    createDefault: (id) => ({
      id,
      type: "shortcut",
      title: "快速呼出",
      shortcutScope: "global",
      defaultShortcut: "⌥Space",
    }),
  },
  {
    type: "storageBar",
    displayName: "空间占用条",
    subtitle: "分类展示已用空间",
    category: "系统组件",
    symbol: "internaldrive.fill",
    createDefault: (id) => ({
      id,
      type: "storageBar",
      title: "已用空间",
      primaryCategoryLabel: "媒体资源",
      primaryCategoryMB: 148,
      secondaryCategoryLabel: "其他数据",
      secondaryCategoryMB: 42,
      itemCount: 1284,
    }),
  },
  {
    type: "appList",
    displayName: "应用列表",
    subtitle: "选择排除或包含的应用",
    category: "系统组件",
    symbol: "app.dashed",
    createDefault: (id) => ({
      id,
      type: "appList",
      title: "排除的应用",
      buttonLabel: "添加应用程序…",
      sampleApps: ["com.apple.keychainaccess", "com.apple.Passwords"],
    }),
  },
  {
    type: "updateBanner",
    displayName: "软件更新卡",
    subtitle: "检查更新与版本通道",
    category: "系统组件",
    symbol: "arrow.down.circle.fill",
    createDefault: (id, appName) => ({
      id,
      type: "updateBanner",
      title: `${appName || "应用"} 已是最新版本`,
      description: "上次检查：刚刚",
      buttonLabel: "立即检查",
      options: ["稳定版", "测试版"],
      defaultOption: "稳定版",
      sheetItems: [
        { id: `${id}_autoCheck`, title: "自动检查更新", defaultBool: true },
        {
          id: `${id}_autoDownload`,
          title: "有新版本时自动下载",
          description: "将在下次启动时安装",
          defaultBool: false,
          enabledWhen: `${id}_autoCheck`,
        },
      ],
    }),
  },
  {
    type: "actionButton",
    displayName: "操作按钮",
    subtitle: "普通或危险操作",
    category: "操作与关于",
    symbol: "hand.tap.fill",
    createDefault: (id) => ({
      id,
      type: "actionButton",
      title: "清理缓存",
      buttonLabel: "清理…",
      destructive: true,
      confirmation: {
        title: "确认清理缓存数据？",
        message: "此操作不可撤销。",
        confirmLabel: "清理数据",
        destructive: true,
      },
    }),
  },
  {
    type: "linkRow",
    displayName: "外部链接",
    subtitle: "点击打开网页链接",
    category: "操作与关于",
    symbol: "arrow.up.right.square",
    createDefault: (id) => ({
      id,
      type: "linkRow",
      title: "官方网站",
      buttonLabel: "example.com",
      url: "https://example.com",
    }),
  },
  {
    type: "aboutHeader",
    displayName: "关于信息",
    subtitle: "应用图标、名称与版本",
    category: "操作与关于",
    symbol: "info.circle.fill",
    createDefault: (id, appName) => ({
      id,
      type: "aboutHeader",
      title: appName || "我的应用",
      versionText: "1.0.0 (1)",
    }),
  },
];

export const CONTROL_MAP: Record<string, ControlMeta> = Object.fromEntries(
  CONTROL_CATALOG.map((c) => [c.type, c]),
);

export const CURATED_SYMBOLS: string[] = [
  "gearshape.fill",
  "paintpalette.fill",
  "command",
  "internaldrive.fill",
  "hand.raised.fill",
  "info.circle.fill",
  "bell.fill",
  "sparkles",
  "icloud.fill",
  "network",
  "lock.fill",
  "person.crop.circle.fill",
  "keyboard.fill",
  "speaker.wave.2.fill",
  "display",
  "puzzlepiece.extension.fill",
  "bolt.fill",
  "folder.fill",
  "terminal.fill",
  "globe",
  "slider.horizontal.3",
  "checkmark.shield.fill",
  "tray.full.fill",
  "wand.and.stars",
];

// Clean 16x16 crisp inline SVG glyphs matching Apple SF Symbol semantics
const SVG_PATHS: Record<string, string> = {
  "gearshape.fill": `<path d="M12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6Z"/><path d="M19.4 15a1.65 1.65 0 0 0 .33 1.82l.06.06a2 2 0 1 1-2.83 2.83l-.06-.06a1.65 1.65 0 0 0-1.82-.33 1.65 1.65 0 0 0-1 1.51V21a2 2 0 1 1-4 0v-.09A1.65 1.65 0 0 0 9 19.4a1.65 1.65 0 0 0-1.82.33l-.06.06a2 2 0 1 1-2.83-2.83l.06-.06a1.65 1.65 0 0 0 .33-1.82 1.65 1.65 0 0 0-1.51-1H3a2 2 0 1 1 0-4h.09A1.65 1.65 0 0 0 4.6 9a1.65 1.65 0 0 0-.33-1.82l-.06-.06a2 2 0 1 1 2.83-2.83l.06.06a1.65 1.65 0 0 0 1.82.33H9a1.65 1.65 0 0 0 1-1.51V3a2 2 0 1 1 4 0v.09a1.65 1.65 0 0 0 1 1.51 1.65 1.65 0 0 0 1.82-.33l.06-.06a2 2 0 1 1 2.83 2.83l-.06.06a1.65 1.65 0 0 0-.33 1.82V9c.26.6.85 1 1.51 1H21a2 2 0 1 1 0 4h-.09a1.65 1.65 0 0 0-1.51 1Z"/>`,
  "paintpalette.fill": `<path d="M12 2C6.5 2 2 6.5 2 12s4.5 10 10 10c.93 0 1.5-.75 1.5-1.5 0-.39-.15-.74-.39-1.01-.23-.26-.38-.61-.38-.99 0-.83.67-1.5 1.5-1.5H16c3.31 0 6-2.69 6-6 0-4.96-4.49-9-10-9Z"/><circle cx="7.5" cy="11.5" r="1.2" fill="currentColor"/><circle cx="10.5" cy="7.5" r="1.2" fill="currentColor"/><circle cx="15" cy="8.5" r="1.2" fill="currentColor"/>`,
  "command": `<path d="M18 3a3 3 0 0 0-3 3v12a3 3 0 0 0 3 3 3 3 0 0 0 3-3 3 3 0 0 0-3-3H6a3 3 0 0 0-3 3 3 3 0 0 0 3 3 3 3 0 0 0 3-3V6a3 3 0 0 0-3-3 3 3 0 0 0-3 3 3 3 0 0 0 3 3h12a3 3 0 0 0 3-3 3 3 0 0 0-3-3Z"/>`,
  "internaldrive.fill": `<rect x="3" y="5" width="18" height="14" rx="2.5"/><path d="M3 14h18"/><circle cx="17" cy="16.5" r="0.9" fill="currentColor"/>`,
  "hand.raised.fill": `<path d="M18 11V6a2 2 0 0 0-4 0v4"/><path d="M14 10V4a2 2 0 0 0-4 0v6"/><path d="M10 10.5V6a2 2 0 0 0-4 0v8"/><path d="M18 8a2 2 0 1 1 4 0v6a8 8 0 0 1-8 8h-2c-2.8 0-4.5-.86-5.99-2.34l-3.6-3.6a2 2 0 0 1 2.83-2.82L7 15"/>`,
  "info.circle.fill": `<circle cx="12" cy="12" r="9"/><path d="M12 16v-4"/><path d="M12 8h.01"/>`,
  "bell.fill": `<path d="M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9"/><path d="M10.3 21a1.94 1.94 0 0 0 3.4 0"/>`,
  "sparkles": `<path d="M12 3l1.9 5.1L19 10l-5.1 1.9L12 17l-1.9-5.1L5 10l5.1-1.9L12 3Z"/><path d="M19 15l.8 2.2L22 18l-2.2.8L19 21l-.8-2.2L16 18l2.2-.8L19 15Z"/>`,
  "icloud.fill": `<path d="M17.5 19H9a7 7 0 1 1 6.71-9h1.79a4.5 4.5 0 1 1 0 9Z"/>`,
  "network": `<circle cx="12" cy="12" r="9"/><path d="M3 12h18"/><path d="M12 3a14 14 0 0 1 0 18"/><path d="M12 3a14 14 0 0 0 0 18"/>`,
  "lock.fill": `<rect x="5" y="11" width="14" height="10" rx="2"/><path d="M8 11V7a4 4 0 0 1 8 0v4"/>`,
  "person.crop.circle.fill": `<circle cx="12" cy="12" r="9"/><circle cx="12" cy="9.5" r="2.8"/><path d="M6.8 18.4a6 6 0 0 1 10.4 0"/>`,
  "keyboard.fill": `<rect x="2.5" y="5.5" width="19" height="13" rx="2.5"/><path d="M6.5 9.5h.01M10 9.5h.01M13.5 9.5h.01M17 9.5h.01M8 14.5h8"/>`,
  "speaker.wave.2.fill": `<path d="M11 5L6 9H3v6h3l5 4V5Z"/><path d="M15.5 8.5a5 5 0 0 1 0 7"/><path d="M18.5 5.5a9 9 0 0 1 0 13"/>`,
  "display": `<rect x="2.5" y="4" width="19" height="13" rx="2"/><path d="M8 21h8M12 17v4"/>`,
  "puzzlepiece.extension.fill": `<path d="M15 4a2 2 0 0 1 2 2v2h1a2 2 0 1 1 0 4h-1v4a2 2 0 0 1-2 2h-4v-1a2 2 0 1 0-4 0v1H5a2 2 0 0 1-2-2v-4h1a2 2 0 1 0 0-4H3V6a2 2 0 0 1 2-2h4v1a2 2 0 1 0 4 0V4h2Z"/>`,
  "bolt.fill": `<path d="M13 2L4 14h7l-1 8 10-12h-7l0-8Z"/>`,
  "folder.fill": `<path d="M3 6a2 2 0 0 1 2-2h4.6a2 2 0 0 1 1.6.8l1.2 1.6H19a2 2 0 0 1 2 2v9a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V6Z"/>`,
  "terminal.fill": `<rect x="3" y="4" width="18" height="16" rx="2.5"/><path d="M7.5 10l3 2.5-3 2.5M12.5 15h4"/>`,
  "globe": `<circle cx="12" cy="12" r="9"/><path d="M3 12h18M12 3a13 13 0 0 1 0 18M12 3a13 13 0 0 0 0 18"/>`,
  "slider.horizontal.3": `<path d="M4 7h16M4 17h16"/><circle cx="9" cy="7" r="2.2" fill="currentColor"/><circle cx="15" cy="17" r="2.2" fill="currentColor"/>`,
  "slider.steps": `<path d="M4 12h16M6 9v6M12 9v6M18 9v6"/><circle cx="12" cy="12" r="2.6" fill="currentColor"/>`,
  "checkmark.shield.fill": `<path d="M12 3l7 3v5c0 4.5-3 8.2-7 10-4-1.8-7-5.5-7-10V6l7-3Z"/><path d="M9 12l2 2 4-4"/>`,
  "tray.full.fill": `<rect x="3" y="5" width="18" height="14" rx="2"/><path d="M3 13h5l2 2.5h4L16 13h5"/>`,
  "wand.and.stars": `<path d="M15 4l5 5-11 11-5-5L15 4Z"/><path d="M12 7l5 5"/>`,
  "switch.2": `<rect x="3" y="7" width="18" height="10" rx="5"/><circle cx="16" cy="12" r="3.2" fill="currentColor"/>`,
  "capsule.lefthalf.filled": `<rect x="3" y="7" width="18" height="10" rx="5"/><rect x="5" y="9" width="7" height="6" rx="3" fill="currentColor"/>`,
  "chevron.up.chevron.down": `<path d="M7 9l5-5 5 5M7 15l5 5 5-5"/>`,
  "circle.lefthalf.filled": `<circle cx="12" cy="12" r="9"/><path d="M12 3a9 9 0 0 0 0 18V3Z" fill="currentColor"/>`,
  "app.dashed": `<rect x="4" y="4" width="16" height="16" rx="4" stroke-dasharray="3 2"/><path d="M12 8v8M8 12h8"/>`,
  "arrow.down.circle.fill": `<circle cx="12" cy="12" r="9"/><path d="M12 8v8M8.5 12.5L12 16l3.5-3.5"/>`,
  "hand.tap.fill": `<rect x="4" y="7" width="16" height="10" rx="5"/><path d="M9 12h6"/>`,
  "arrow.up.right.square": `<rect x="4" y="4" width="16" height="16" rx="3"/><path d="M9.5 14.5l5-5M10 9.5h4.5V14"/>`,
};

export function renderSymbolSVG(symbol: string, size = 13): string {
  const path = SVG_PATHS[symbol] ?? SVG_PATHS["slider.horizontal.3"]!;
  return `<svg width="${size}" height="${size}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${path}</svg>`;
}

export function uniqueSlug(base: string, existing: Set<string>): string {
  const cleaned = base.replace(/[^a-zA-Z0-9_-]/g, "");
  const root = cleaned && /^[a-zA-Z]/.test(cleaned) ? cleaned : `item${cleaned}`;
  if (!existing.has(root)) return root;
  let i = 2;
  while (existing.has(`${root}${i}`)) i++;
  return `${root}${i}`;
}

export function collectTabSearchTerms(tab: BlueprintTab): string[] {
  const terms: string[] = [];
  for (const sec of tab.sections) {
    if (sec.title) terms.push(sec.title);
    for (const item of sec.items) {
      if (item.title) terms.push(item.title);
      if (item.options) terms.push(...item.options);
      if (item.buttonLabel) terms.push(item.buttonLabel);
      if (item.sheetItems) terms.push(...item.sheetItems.map((s) => s.title));
    }
  }
  return terms;
}

export function matchedTabSubtitle(tab: BlueprintTab, query: string): string | null {
  const needle = query.trim().toLowerCase();
  if (!needle) return null;
  if (tab.title.toLowerCase().includes(needle)) return "";
  return collectTabSearchTerms(tab).find((t) => t.toLowerCase().includes(needle)) ?? null;
}

export function escapeHTML(value: string): string {
  return value
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}
