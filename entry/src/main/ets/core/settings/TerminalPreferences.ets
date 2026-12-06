/**
 * M3-04 终端偏好：字号、字体样式、快捷键布局与自定义键。
 * 字号键与 M2 同源：orca:terminalTextScale。
 */
import { common } from '@kit.AbilityKit';
import { PreferencesKeyValueStore } from '../store/PreferencesKeyValueStore';

export const TERMINAL_TEXT_SCALE_KEY: string = 'orca:terminalTextScale';
export const TERMINAL_FONT_STYLE_KEY: string = 'orca:terminalFontStyle';
export const TERMINAL_LAYOUT_KEY: string = 'orca:terminal-accessory-layout';
export const TERMINAL_CUSTOM_KEYS_KEY: string = 'orca:custom-accessory-keys';

export const TERMINAL_MIN_FONT_PX: number = 8;
export const TERMINAL_MAX_FONT_PX: number = 26;
export const DEFAULT_TEXT_SCALE: number = 1;

export type TerminalFontId =
  'system' | 'courier-new' | 'jetbrains-mono' | 'fira-code' | 'geist-mono';

export class TerminalFontStyle {
  font: TerminalFontId = 'system';
  lineHeight: number = 1;
  weight: number = 300;
}

export class TerminalKeyDef {
  id: string = '';
  label: string = '';
  bytes: string = '';
  enter: boolean = false;
}

export class TerminalAccessoryLayout {
  orderedBuiltInIds: string[] = [];
  visibleBuiltInIds: string[] = [];
  directionPadEnabled: boolean = true;
  smartRail: boolean = false;
}

export class TerminalCustomKey {
  id: string = '';
  label: string = '';
  bytes: string = '';
  enter: boolean = false;
  visible: boolean = true;
}

export const TERMINAL_BUILT_IN_KEYS: TerminalKeyDef[] = [
  { id: 'escape', label: 'Esc', bytes: '\u001b', enter: false },
  { id: 'tab', label: 'Tab', bytes: '\t', enter: false },
  { id: 'shiftTab', label: 'Shift+Tab', bytes: '\u001b[Z', enter: false },
  { id: 'ctrlC', label: 'Ctrl+C', bytes: '\u0003', enter: false },
  { id: 'ctrlD', label: 'Ctrl+D', bytes: '\u0004', enter: false },
  { id: 'ctrlL', label: 'Ctrl+L', bytes: '\u000c', enter: false },
  { id: 'ctrlZ', label: 'Ctrl+Z', bytes: '\u001a', enter: false },
  { id: 'ctrlR', label: 'Ctrl+R', bytes: '\u0012', enter: false },
  { id: 'ctrlA', label: 'Ctrl+A', bytes: '\u0001', enter: false },
  { id: 'ctrlE', label: 'Ctrl+E', bytes: '\u0005', enter: false },
  { id: 'arrowUp', label: '↑', bytes: '\u001b[A', enter: false },
  { id: 'arrowDown', label: '↓', bytes: '\u001b[B', enter: false },
  { id: 'arrowLeft', label: '←', bytes: '\u001b[D', enter: false },
  { id: 'arrowRight', label: '→', bytes: '\u001b[C', enter: false },
  { id: 'enter', label: 'Enter', bytes: '\r', enter: false },
  { id: 'space', label: 'Space', bytes: ' ', enter: false },
  { id: 'backspace', label: '⌫', bytes: '\u007f', enter: false }
];

const DEFAULT_VISIBLE: string[] = ['escape', 'tab', 'shiftTab', 'ctrlC', 'arrowUp', 'arrowDown'];

function normalizeFont(value: string | null): TerminalFontStyle {
  const style = new TerminalFontStyle();
  if (value === null) {
    return style;
  }
  try {
    const parsed = JSON.parse(value) as Record<string, Object>;
    const font: Object = parsed['font'];
    if (font === 'courier-new' || font === 'jetbrains-mono' || font === 'fira-code' ||
      font === 'geist-mono' || font === 'system') {
      style.font = font as TerminalFontId;
    }
    const lineHeight: Object = parsed['lineHeight'];
    if (lineHeight === 1 || lineHeight === 1.15 || lineHeight === 1.3) {
      style.lineHeight = lineHeight as number;
    }
    const weight: Object = parsed['weight'];
    if (weight === 300 || weight === 400 || weight === 500) {
      style.weight = weight as number;
    }
  } catch (error) {
    return style;
  }
  return style;
}

function normalizeLayout(value: string | null): TerminalAccessoryLayout {
  const layout = new TerminalAccessoryLayout();
  const allIds: string[] = TERMINAL_BUILT_IN_KEYS.map((key: TerminalKeyDef): string => key.id);
  layout.orderedBuiltInIds = allIds;
  layout.visibleBuiltInIds = DEFAULT_VISIBLE.slice();
  if (value === null) {
    return layout;
  }
  try {
    const parsed = JSON.parse(value) as Record<string, Object>;
    const ordered: Object = parsed['orderedBuiltInIds'];
    const visible: Object = parsed['visibleBuiltInIds'];
    if (Array.isArray(ordered) && Array.isArray(visible)) {
      const known = new Set<string>(allIds);
      const nextOrdered: string[] = [];
      for (const id of (ordered as Object[])) {
        if (typeof id === 'string' && known.has(id as string) && nextOrdered.indexOf(id as string) < 0) {
          nextOrdered.push(id as string);
        }
      }
      for (const id of allIds) {
        if (nextOrdered.indexOf(id) < 0) {
          nextOrdered.push(id);
        }
      }
      const visibleSet = new Set<string>();
      for (const id of (visible as Object[])) {
        if (typeof id === 'string') {
          visibleSet.add(id as string);
        }
      }
      layout.orderedBuiltInIds = nextOrdered;
      layout.visibleBuiltInIds = nextOrdered.filter((id: string): boolean => visibleSet.has(id));
    }
    layout.directionPadEnabled = parsed['directionPadEnabled'] !== false;
    layout.smartRail = parsed['smartRail'] === true;
  } catch (error) {
    return layout;
  }
  return layout;
}

function normalizeCustomKeys(value: string | null): TerminalCustomKey[] {
  if (value === null) {
    return [];
  }
  try {
    const parsed = JSON.parse(value) as Object[];
    if (!Array.isArray(parsed)) {
      return [];
    }
    const keys: TerminalCustomKey[] = [];
    for (const item of parsed) {
      const record = item as Record<string, Object>;
      const label: Object = record['label'];
      const bytes: Object = record['bytes'];
      if (typeof label !== 'string' || typeof bytes !== 'string') {
        continue;
      }
      const key = new TerminalCustomKey();
      key.id = typeof record['id'] === 'string' ? record['id'] as string : `custom-${keys.length}`;
      key.label = label as string;
      key.bytes = bytes as string;
      key.enter = record['enter'] === true;
      key.visible = record['visible'] !== false;
      keys.push(key);
    }
    return keys;
  } catch (error) {
    return [];
  }
}

export class TerminalPreferences {
  private static store: PreferencesKeyValueStore | null = null;

  static async initialize(context: common.Context): Promise<void> {
    if (TerminalPreferences.store === null) {
      try {
        TerminalPreferences.store = await PreferencesKeyValueStore.create(context);
      } catch (error) {
        TerminalPreferences.store = null;
      }
    }
  }

  static async textScale(context: common.Context): Promise<number> {
    await TerminalPreferences.initialize(context);
    if (TerminalPreferences.store === null) {
      return DEFAULT_TEXT_SCALE;
    }
    try {
      const raw: string | null = await TerminalPreferences.store.getString(TERMINAL_TEXT_SCALE_KEY);
      const parsed: number = raw === null ? Number.NaN : parseFloat(raw);
      return Number.isFinite(parsed) && parsed > 0 ? parsed : DEFAULT_TEXT_SCALE;
    } catch (error) {
      return DEFAULT_TEXT_SCALE;
    }
  }

  static async saveTextScale(context: common.Context, scale: number): Promise<void> {
    await TerminalPreferences.initialize(context);
    if (TerminalPreferences.store !== null) {
      try {
        await TerminalPreferences.store.putString(TERMINAL_TEXT_SCALE_KEY, scale.toString());
      } catch (error) {
        // 保留 UI 值，下次启动回退。
      }
    }
  }

  static async fontStyle(context: common.Context): Promise<TerminalFontStyle> {
    await TerminalPreferences.initialize(context);
    if (TerminalPreferences.store === null) {
      return new TerminalFontStyle();
    }
    try {
      return normalizeFont(await TerminalPreferences.store.getString(TERMINAL_FONT_STYLE_KEY));
    } catch (error) {
      return new TerminalFontStyle();
    }
  }

  static async saveFontStyle(context: common.Context, style: TerminalFontStyle): Promise<void> {
    await TerminalPreferences.initialize(context);
    if (TerminalPreferences.store !== null) {
      try {
        await TerminalPreferences.store.putString(
          TERMINAL_FONT_STYLE_KEY,
          JSON.stringify(style)
        );
      } catch (error) {
        // 保留 UI 值，下次启动回退。
      }
    }
  }

  static async layout(context: common.Context): Promise<TerminalAccessoryLayout> {
    await TerminalPreferences.initialize(context);
    if (TerminalPreferences.store === null) {
      return normalizeLayout(null);
    }
    try {
      return normalizeLayout(await TerminalPreferences.store.getString(TERMINAL_LAYOUT_KEY));
    } catch (error) {
      return normalizeLayout(null);
    }
  }

  static async saveLayout(context: common.Context, layout: TerminalAccessoryLayout): Promise<void> {
    await TerminalPreferences.initialize(context);
    if (TerminalPreferences.store !== null) {
      try {
        await TerminalPreferences.store.putString(TERMINAL_LAYOUT_KEY, JSON.stringify(layout));
      } catch (error) {
        // 保留 UI 值。
      }
    }
  }

  static async customKeys(context: common.Context): Promise<TerminalCustomKey[]> {
    await TerminalPreferences.initialize(context);
    if (TerminalPreferences.store === null) {
      return [];
    }
    try {
      return normalizeCustomKeys(await TerminalPreferences.store.getString(TERMINAL_CUSTOM_KEYS_KEY));
    } catch (error) {
      return [];
    }
  }

  static async saveCustomKeys(context: common.Context, keys: TerminalCustomKey[]): Promise<void> {
    await TerminalPreferences.initialize(context);
    if (TerminalPreferences.store !== null) {
      try {
        await TerminalPreferences.store.putString(TERMINAL_CUSTOM_KEYS_KEY, JSON.stringify(keys));
      } catch (error) {
        // 保留 UI 值。
      }
    }
  }

  static async shortcutKeys(context: common.Context): Promise<TerminalKeyDef[]> {
    const layout: TerminalAccessoryLayout = await TerminalPreferences.layout(context);
    const custom: TerminalCustomKey[] = await TerminalPreferences.customKeys(context);
    const byId = new Map<string, TerminalKeyDef>();
    for (const key of TERMINAL_BUILT_IN_KEYS) {
      byId.set(key.id, key);
    }
    const result: TerminalKeyDef[] = [];
    for (const id of layout.orderedBuiltInIds) {
      if (layout.visibleBuiltInIds.indexOf(id) >= 0) {
        const key = byId.get(id);
        if (key !== undefined) {
          result.push(key);
        }
      }
    }
    for (const key of custom) {
      if (key.visible) {
        const def = new TerminalKeyDef();
        def.id = key.id;
        def.label = key.label;
        def.bytes = key.bytes;
        def.enter = key.enter;
        result.push(def);
      }
    }
    return result;
  }
}
