/**
 * B1-11/B1-12 会话页（M2-03）。
 * session.tabs.list/subscribe 驱动标签条；terminal.subscribe 驱动回放/实时输出；
 * 空态用 session.tabs.createTerminal；标签菜单支持清空/关闭/其他/左/右/显示模式。
 * 输入区与快捷键行在 M2-04 接入。
 */
import { AppI18n } from '../../core/i18n/AppI18n';
import { common } from '@kit.AbilityKit';
import { promptAction } from '@kit.ArkUI';
import { LogicalRpcClient } from '../../core/transport/logical-rpc-client';
import { RpcResponse } from '../../core/transport/rpc-envelope';
import { StoredHostProfile } from '../../core/store/HostProfile';
import { getPairingRuntime, PairingRuntime } from '../pairing/PairingRuntime';
import { TerminalEngineController, TerminalEngineView } from './TerminalEngineView';
import { TerminalFontStyle, TerminalKeyDef, TerminalPreferences, TERMINAL_BUILT_IN_KEYS } from '../../core/settings/TerminalPreferences';

export class SessionParam {
  hostId: string = '';
  worktreeId: string = '';
  worktreeName: string = '';
  debugTextSize: boolean = false;

  constructor(hostId: string, worktreeId: string, worktreeName: string,
    debugTextSize: boolean = false) {
    this.hostId = hostId;
    this.worktreeId = worktreeId;
    this.worktreeName = worktreeName;
    this.debugTextSize = debugTextSize;
  }
}

class SessionTab {
  id: string = '';
  title: string = '';
  terminal: string = '';
  status: string = '';
  isActive: boolean = false;
}

class TerminalSubscribeParams {
  terminal: string = '';
  client: Record<string, Object> = { 'id': 'orca-harmony-session', 'type': 'mobile' };
  viewport: Record<string, Object> = { 'cols': 80, 'rows': 24 };
}

class SessionCloseParams {
  worktree: string = '';
  tabId: string = '';
  terminal: string = '';
  reason: string = 'user';
}

@ComponentV2
export struct SessionContent {
  @Param hostId: string = '';
  @Param worktreeId: string = '';
  @Param worktreeName: string = '';
  @Param debugTextSize: boolean = false;
  @Param pathStack: NavPathStack = new NavPathStack();
  @Local hostName: string = '';
  @Local tabs: SessionTab[] = [];
  @Local activeTabId: string = '';
  @Local activeTitle: string = '';
  @Local activeTerminal: string = '';
  @Local loading: boolean = true;
  @Local empty: boolean = false;
  @Local errorText: string = '';
  @Local menuTabId: string = '';
  @Local renameVisible: boolean = false;
  @Local renameText: string = '';
  @Local closeTargets: SessionTab[] = [];
  @Local closeVisible: boolean = false;
  @Local displayMode: string = 'auto';
  @Local draft: string = '';
  @Local sending: boolean = false;
  @Local inputFocused: boolean = false;
  @Local liveSent: boolean = false;
  @Local textSizeVisible: boolean = false;
  @Local textSizePx: number = 13;
  @Local textSizePreviewPx: number = 13;
  @Local textSizeColumns: number = 0;
  private runtime: PairingRuntime | null = null;
  private suppressLiveSend: boolean = false;
  private textScale: number = 1;
  private controller: TerminalEngineController = new TerminalEngineController();
  private shortcuts: TerminalKeyDef[] = TERMINAL_BUILT_IN_KEYS.filter((key: TerminalKeyDef): boolean => {
    return key.id === 'escape' || key.id === 'tab' || key.id === 'shiftTab' ||
      key.id === 'ctrlC' || key.id === 'arrowUp' || key.id === 'arrowDown';
  });
  private client: LogicalRpcClient | null = null;
  private tabsSubscriptionId: string = '';
  private terminalSubscriptionId: string = '';
  private terminalReady: boolean = false;
  private hasScrollback: boolean = false;
  private terminalInitialized: boolean = false;
  private scrollbackApplied: boolean = false;
  private initialData: string = '';
  private initialCols: number = 80;
  private initialRows: number = 24;
  private pendingOutput: string[] = [];

  aboutToAppear(): void {
    this.load();
    this.loadTerminalPreferences();
    getPairingRuntime(getContext(this) as common.Context).then((runtime): void => {
      runtime.notifications.setViewing(this.hostId, this.worktreeId);
    }).catch((): void => {});
    if (this.debugTextSize) {
      setTimeout((): void => {
        if (this.debugTextSize) {
          this.openTextSize();
        }
      }, 600);
    }
  }

  aboutToDisappear(): void {
    this.stopSubscriptions();
    if (this.runtime !== null) {
      this.runtime.notifications.clearViewing(this.hostId, this.worktreeId);
    }
  }

  private toast(message: string): void {
    try {
      promptAction.showToast({ message: message, duration: 1800 });
    } catch (error) {
      // Toast 失败不阻断会话。
    }
  }

  private clampScale(scale: number): number {
    const px = Math.round(13 * scale);
    const clamped = Math.min(26, Math.max(8, px));
    return clamped / 13;
  }

  private openTextSize(): void {
    this.textSizePx = Math.round(13 * this.textScale);
    this.textSizePreviewPx = this.textSizePx;
    this.textSizeColumns = this.controller.columnsForPx(this.textSizePx, this.textSizePx);
    this.textSizeVisible = true;
  }

  private previewTextSize(px: number): void {
    this.textSizePreviewPx = px;
    this.textSizeColumns = this.controller.columnsForPx(px, this.textSizePx);
  }

  private commitTextSize(px: number): void {
    const scale = this.clampScale(px / 13);
    this.textScale = scale;
    this.textSizePx = Math.round(13 * scale);
    this.textSizePreviewPx = this.textSizePx;
    this.textSizeColumns = this.controller.columnsForPx(this.textSizePx, this.textSizePx);
    this.controller.setTextScale(scale);
    const runtime = this.runtime;
    if (runtime !== null) {
      runtime.kv.putString('orca:terminalTextScale', scale.toString()).catch((): void => {});
    }
    setTimeout((): void => {
      this.textSizeColumns = this.controller.columnsForPx(this.textSizePreviewPx, this.textSizePx);
    }, 350);
  }

  private clearDraft(): void {
    this.suppressLiveSend = true;
    this.draft = '';
    this.liveSent = false;
    setTimeout((): void => {
      this.suppressLiveSend = false;
    }, 80);
  }

  private diffForLive(oldText: string, newText: string): Record<string, Object> {
    let prefix = 0;
    const maxPrefix = Math.min(oldText.length, newText.length);
    while (prefix < maxPrefix && oldText.charCodeAt(prefix) === newText.charCodeAt(prefix)) {
      prefix++;
    }
    let suffix = 0;
    const maxSuffix = Math.min(oldText.length - prefix, newText.length - prefix);
    while (suffix < maxSuffix &&
      oldText.charCodeAt(oldText.length - 1 - suffix) === newText.charCodeAt(newText.length - 1 - suffix)) {
      suffix++;
    }
    const removed = oldText.length - prefix - suffix;
    const inserted = newText.substring(prefix, newText.length - suffix);
    const result: Record<string, Object> = {
      'removed': removed,
      'inserted': inserted
    };
    return result;
  }

  private async sendLiveChange(value: string, previewText: PreviewText | undefined,
    options: TextChangeOptions | undefined): Promise<void> {
    if (!this.inputFocused || this.suppressLiveSend || previewText !== undefined) {
      return;
    }
    if (this.client === null || this.activeTerminal.length === 0) {
      return;
    }
    const oldText: string = options !== undefined ? options.oldContent : this.draft;
    if (oldText === value) {
      return;
    }
    const diff = this.diffForLive(oldText, value);
    const removed: number = diff['removed'] as number;
    const inserted: string = diff['inserted'] as string;
    if (removed > 0) {
      const backspaces: string = '\u007f'.repeat(removed);
      await this.sendTerminalText(backspaces, false);
    }
    if (inserted.length > 0) {
      const ok: boolean = await this.sendTerminalText(inserted, false);
      if (ok) {
        this.liveSent = true;
      }
    }
    if (value.length === 0) {
      this.liveSent = false;
    }
  }

  private async load(): Promise<void> {
    try {
      const runtime = await getPairingRuntime(getContext(this) as common.Context);
      this.runtime = runtime;
      const storedScale: string | null = await runtime.kv.getString('orca:terminalTextScale');
      if (storedScale !== null) {
        const parsed: number = parseFloat(storedScale);
        if (Number.isFinite(parsed) && parsed > 0) {
          this.textScale = this.clampScale(parsed);
          this.textSizePx = Math.round(13 * this.textScale);
          this.textSizePreviewPx = this.textSizePx;
          this.controller.setTextScaleValue(this.textScale);
        }
      }
      const hosts: StoredHostProfile[] | null = await runtime.hosts.loadHosts();
      if (hosts !== null) {
        for (let i = 0; i < hosts.length; i++) {
          if (hosts[i].id === this.hostId) {
            this.hostName = hosts[i].name;
            break;
          }
        }
      }
      const client = runtime.connections.getClient(this.hostId);
      if (client === null) {
        this.loading = false;
        this.errorText = AppI18n.text('m3_098');
        return;
      }
      this.client = client;
      await this.refreshTabs();
      this.subscribeTabs();
    } catch (error) {
      this.loading = false;
      this.errorText = AppI18n.text('m3_099');
    }
  }

  private tabSelector(): string {
    return `id:${this.worktreeId}`;
  }

  private parseTabs(response: RpcResponse): SessionTab[] | null {
    if (!response.ok || response.result === undefined) {
      return null;
    }
    const result = response.result as Record<string, Object>;
    const tabsValue: Object = result['tabs'];
    if (!Array.isArray(tabsValue)) {
      return null;
    }
    const items: Object[] = tabsValue as Object[];
    const parsed: SessionTab[] = [];
    for (let i = 0; i < items.length; i++) {
      if (items[i] === null || typeof items[i] !== 'object') {
        continue;
      }
      const record = items[i] as Record<string, Object>;
      const typeValue: Object = record['type'];
      if (typeValue !== 'terminal') {
        continue;
      }
      const idValue: Object = record['id'];
      const terminalValue: Object = record['terminal'];
      if (typeof idValue !== 'string' || typeof terminalValue !== 'string' ||
        (idValue as string).length === 0 || (terminalValue as string).length === 0) {
        continue;
      }
      const tab = new SessionTab();
      tab.id = idValue as string;
      tab.terminal = terminalValue as string;
      const titleValue: Object = record['title'];
      tab.title = typeof titleValue === 'string' && (titleValue as string).length > 0
        ? titleValue as string
        : 'Terminal';
      const statusValue: Object = record['status'];
      tab.status = typeof statusValue === 'string' ? statusValue as string : '';
      tab.isActive = record['isActive'] === true;
      parsed.push(tab);
    }
    const activeValue: Object = result['activeTabId'];
    if (typeof activeValue === 'string') {
      for (let i = 0; i < parsed.length; i++) {
        if (parsed[i].id === activeValue) {
          parsed[i].isActive = true;
          break;
        }
      }
    }
    return parsed;
  }

  private async refreshTabs(): Promise<void> {
    const client = this.client;
    if (client === null) {
      return;
    }
    const params: Record<string, Object> = { 'worktree': this.tabSelector() };
    const response: RpcResponse = await client.request('session.tabs.list', params, 5000);
    const parsed = this.parseTabs(response);
    if (parsed === null) {
      this.loading = false;
      this.errorText = AppI18n.text('m3_100');
      return;
    }
    this.applyTabs(parsed);
  }

  private applyTabs(parsed: SessionTab[]): void {
    this.tabs = parsed;
    this.loading = false;
    if (parsed.length === 0) {
      this.empty = true;
      this.activeTabId = '';
      this.activeTerminal = '';
      this.activeTitle = this.worktreeName;
      return;
    }
    this.empty = false;
    let active: SessionTab | null = null;
    for (let i = 0; i < parsed.length; i++) {
      if (parsed[i].id === this.activeTabId) {
        active = parsed[i];
        break;
      }
    }
    if (active === null) {
      for (let i = 0; i < parsed.length; i++) {
        if (parsed[i].isActive) {
          active = parsed[i];
          break;
        }
      }
    }
    if (active === null) {
      active = parsed[0];
    }
    if (this.activeTabId !== active.id) {
      this.activeTabId = active.id;
      this.menuTabId = active.id;
      this.activeTitle = active.title;
      this.activeTerminal = active.terminal;
      this.subscribeTerminal(active.terminal);
    } else {
      this.activeTitle = active.title;
      this.activeTerminal = active.terminal;
    }
  }

  private subscribeTabs(): void {
    const client = this.client;
    if (client === null) {
      return;
    }
    this.unsubscribeTabs();
    const params: Record<string, Object> = { 'worktree': this.tabSelector() };
    try {
      this.tabsSubscriptionId = client.subscribe(
        'session.tabs.subscribe',
        params,
        (response: RpcResponse): void => {
          const parsed = this.parseTabs(response);
          if (parsed !== null) {
            this.applyTabs(parsed);
          }
        },
        (error: Error): void => {
          this.errorText = AppI18n.text('m3_101');
        },
        5000
      );
    } catch (error) {
      this.errorText = AppI18n.text('m3_102');
    }
  }

  private unsubscribeTabs(): void {
    if (this.client !== null && this.tabsSubscriptionId.length > 0) {
      this.client.unsubscribe(this.tabsSubscriptionId);
      this.tabsSubscriptionId = '';
    }
  }

  private subscribeTerminal(terminal: string): void {
    const client = this.client;
    if (client === null || terminal.length === 0) {
      return;
    }
    this.unsubscribeTerminal();
    this.terminalReady = false;
    this.hasScrollback = false;
    this.terminalInitialized = false;
    this.scrollbackApplied = false;
    this.initialData = '';
    this.pendingOutput = [];
    const params = new TerminalSubscribeParams();
    params.terminal = terminal;
    try {
      this.terminalSubscriptionId = client.subscribe(
        'terminal.subscribe',
        params,
        (response: RpcResponse): void => {
          this.handleTerminalEvent(response);
        },
        (error: Error): void => {
          this.errorText = AppI18n.text('m3d_terminal_stream_error', error.message);
        },
        5000
      );
    } catch (error) {
      this.errorText = AppI18n.text('m3_103');
    }
  }

  private unsubscribeTerminal(): void {
    if (this.client !== null && this.terminalSubscriptionId.length > 0) {
      this.client.unsubscribe(this.terminalSubscriptionId);
      this.terminalSubscriptionId = '';
    }
  }

  private stopSubscriptions(): void {
    this.unsubscribeTabs();
    this.unsubscribeTerminal();
    if (this.client !== null) {
      this.client = null;
    }
  }

  private handleTerminalEvent(response: RpcResponse): void {
    if (!response.ok || response.result === undefined) {
      return;
    }
    const record = response.result as Record<string, Object>;
    const typeValue: Object = record['type'];
    if (typeof typeValue !== 'string') {
      return;
    }
    const type: string = typeValue as string;
    if (type === 'scrollback') {
      const serialized: Object = record['serialized'];
      const cols: Object = record['cols'];
      const rows: Object = record['rows'];
      if (typeof serialized === 'string') {
        this.initialData = serialized as string;
      }
      this.hasScrollback = true;
      if (typeof cols === 'number' && (cols as number) > 0) {
        this.initialCols = cols as number;
      }
      if (typeof rows === 'number' && (rows as number) > 0) {
        this.initialRows = rows as number;
      }
  
      this.tryInitTerminal();
      return;
    }
    if (type === 'data') {
      const chunk: Object = record['chunk'];
      if (typeof chunk !== 'string') {
        return;
      }
      this.errorText = '';
      if (!this.terminalInitialized || !this.scrollbackApplied) {
        this.pendingOutput.push(chunk as string);
        return;
      }
      this.controller.write(chunk as string);
    }
  }

  private tryInitTerminal(): void {
    if (!this.terminalReady || !this.hasScrollback || this.terminalInitialized) {
      return;
    }
    const fitCols: number = this.controller.fitCols();
    const fitRows: number = this.controller.fitRows();
    const cols: number = fitCols;
    const rows: number = fitRows;

    if (this.controller.init(cols, rows, this.initialData)) {
      this.terminalInitialized = true;
      this.scrollbackApplied = true;
      for (let i = 0; i < this.pendingOutput.length; i++) {
        this.controller.write(this.pendingOutput[i]);
      }
      this.pendingOutput = [];
      setTimeout((): void => {
        this.controller.reveal();
      }, 250);
    }
  }

  private onEngineReady(): void {
    this.terminalReady = true;
    this.tryInitTerminal();
    if (this.textSizeVisible) {
      this.textSizeColumns = this.controller.columnsForPx(this.textSizePreviewPx, this.textSizePx);
    }
  }

  private isMenuTabActive(): boolean {
    return this.menuTabId === this.activeTabId;
  }

  private menuTab(): SessionTab | null {
    for (let i = 0; i < this.tabs.length; i++) {
      if (this.tabs[i].id === this.menuTabId) {
        return this.tabs[i];
      }
    }
    for (let i = 0; i < this.tabs.length; i++) {
      if (this.tabs[i].id === this.activeTabId) {
        return this.tabs[i];
      }
    }
    return null;
  }

  private selectTab(tab: SessionTab): void {
    if (tab.id === this.activeTabId) {
      return;
    }
    this.activeTabId = tab.id;
    this.menuTabId = tab.id;
    this.activeTitle = tab.title;
    this.activeTerminal = tab.terminal;
    this.subscribeTerminal(tab.terminal);
    const client = this.client;
    if (client !== null) {
      const params: Record<string, Object> = {
        'worktree': this.tabSelector(),
        'tabId': tab.id,
        'terminal': tab.terminal
      };
      client.request('session.tabs.activate', params, 5000).catch((): void => {});
    }
  }

  private async createTerminal(): Promise<void> {
    const client = this.client;
    if (client === null) {
      return;
    }
    const params: Record<string, Object> = {
      'worktree': this.tabSelector(),
      'clientMutationId': `harmony-create-${Date.now()}`,
      'activate': true,
      'select': true
    };
    try {
      const response = await client.request('session.tabs.createTerminal', params, 120000);
      if (!response.ok) {
        this.errorText = AppI18n.text('m3_104');
        return;
      }
      await this.refreshTabs();
      this.empty = false;
    } catch (error) {
      this.errorText = AppI18n.text('m3_104');
    }
  }

  private async clearTerminal(): Promise<void> {
    const tab = this.menuTab();
    if (tab === null || this.client === null) {
      return;
    }
    this.controller.clear();
    const params: Record<string, Object> = { 'terminal': tab.terminal };
    this.client.request('terminal.clearBuffer', params, 5000).catch((): void => {});
  }

  private openRename(): void {
    const tab = this.menuTab();
    if (tab === null) {
      return;
    }
    this.renameText = tab.title;
    this.renameVisible = true;
  }

  private async commitRename(): Promise<void> {
    const tab = this.menuTab();
    if (tab === null || this.client === null) {
      return;
    }
    const title: string = this.renameText.trim();
    if (title.length === 0) {
      this.toast(AppI18n.text('m3_105'));
      return;
    }
    const params: Record<string, Object> = { 'terminal': tab.terminal, 'title': title };
    try {
      const response = await this.client.request('terminal.rename', params, 5000);
      this.renameVisible = false;
      if (response.ok) {
        await this.refreshTabs();
      } else {
        this.toast(AppI18n.text('m3_106'));
      }
    } catch (error) {
      this.renameVisible = false;
      this.toast(AppI18n.text('m3_106'));
    }
  }

  private async closeTabs(tabs: SessionTab[]): Promise<void> {
    const client = this.client;
    if (client === null) {
      return;
    }
    const worktree = this.tabSelector();
    for (let i = 0; i < tabs.length; i++) {
      const params = new SessionCloseParams();
      params.worktree = worktree;
      params.tabId = tabs[i].id;
      params.terminal = tabs[i].terminal;
      params.reason = 'user';
      try {
        await client.request('session.tabs.close', params, 5000);
      } catch (error) {
        // 继续关闭其余标签；失败由刷新后的列表体现。
      }
    }
    this.closeVisible = false;
    this.closeTargets = [];
    await this.refreshTabs();
  }

  private prepareClose(kind: string): void {
    const tab = this.menuTab();
    if (tab === null) {
      return;
    }
    let targets: SessionTab[] = [];
    for (let i = 0; i < this.tabs.length; i++) {
      if (kind === 'current' && this.tabs[i].id === tab.id) {
        targets.push(this.tabs[i]);
      } else if (kind === 'other' && this.tabs[i].id !== tab.id) {
        targets.push(this.tabs[i]);
      } else if (kind === 'left' && i < this.indexOfTab(tab.id)) {
        targets.push(this.tabs[i]);
      } else if (kind === 'right' && i > this.indexOfTab(tab.id)) {
        targets.push(this.tabs[i]);
      }
    }
    if (targets.length === 0) {
      this.toast(AppI18n.text('m3_107'));
      return;
    }
    this.closeTargets = targets;
    this.closeVisible = true;
  }

  private indexOfTab(tabId: string): number {
    for (let i = 0; i < this.tabs.length; i++) {
      if (this.tabs[i].id === tabId) {
        return i;
      }
    }
    return -1;
  }

  private async toggleDisplayMode(): Promise<void> {
    const tab = this.menuTab();
    if (tab === null || this.client === null) {
      return;
    }
    const nextMode: string = this.displayMode === 'auto' ? 'desktop' : 'auto';
    const clientInfo: Record<string, Object> = {
      'id': 'orca-harmony-session',
      'type': 'mobile'
    };
    const viewport: Record<string, Object> = { 'cols': 80, 'rows': 24 };
    const params: Record<string, Object> = {
      'terminal': tab.terminal,
      'mode': nextMode,
      'client': clientInfo,
      'viewport': viewport
    };
    try {
      const response = await this.client.request('terminal.setDisplayMode', params, 5000);
      if (response.ok) {
        this.displayMode = nextMode;
        this.toast(nextMode === 'desktop' ? AppI18n.text('m3_108') : AppI18n.text('m3_109'));
      } else {
        this.toast(AppI18n.text('m3_110'));
      }
    } catch (error) {
      this.toast(AppI18n.text('m3_110'));
    }
  }

  @Builder
  header() {
    Row({ space: 12 }) {
      Stack({ alignContent: Alignment.Center }) {
        SymbolGlyph($r('sys.symbol.chevron_left'))
          .fontSize(20)
          .fontColor([$r('app.color.text_primary')])
      }
      .width(40)
      .height(40)
      .borderRadius($r('app.float.radius_pill'))
      .backgroundColor($r('app.color.bg_raised'))
      .onClick(() => {
        this.pathStack.pop();
      })

      Column({ space: 2 }) {
        Text(this.activeTitle.length > 0 ? this.activeTitle : this.worktreeName)
          .fontSize($r('app.float.text_body_large_size'))
          .fontWeight(600)
          .fontColor($r('app.color.text_primary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
        Text(`${this.worktreeName} · ${this.hostName}`)
          .fontSize($r('app.float.text_meta_size'))
          .fontColor($r('app.color.text_secondary'))
          .maxLines(1)
          .textOverflow({ overflow: TextOverflow.Ellipsis })
      }
      .layoutWeight(1)
      .alignItems(HorizontalAlign.Start)

      Stack({ alignContent: Alignment.Center }) {
        Image($r('app.media.ic_more')).width(20).height(20)
      }
      .width(40)
      .height(40)
      .borderRadius($r('app.float.radius_pill'))
      .backgroundColor($r('app.color.bg_raised'))
      .bindMenu(this.headerMenu)

      Text(`${this.tabs.length}`)
        .fontSize($r('app.float.text_body_size'))
        .fontWeight(600)
        .fontColor($r('app.color.text_primary'))
        .width(40)
        .height(40)
        .textAlign(TextAlign.Center)
        .borderRadius($r('app.float.radius_pill'))
        .backgroundColor($r('app.color.bg_raised'))
    }
    .width('100%')
    .height(56)
    .padding({ left: 12, right: 12 })
  }

  @Builder
  tabBar() {
    Scroll() {
      Row({ space: 6 }) {
        ForEach(this.tabs, (tab: SessionTab) => {
          Row({ space: 6 }) {
            Column()
              .width(8)
              .height(8)
              .borderRadius($r('app.float.radius_pill'))
              .backgroundColor(tab.isActive
                ? $r('app.color.status_green')
                : $r('app.color.text_muted'))
            Text(tab.title)
              .fontSize($r('app.float.text_body_small_size'))
              .fontWeight(tab.id === this.activeTabId ? 600 : 400)
              .fontColor(tab.id === this.activeTabId
                ? $r('app.color.text_primary')
                : $r('app.color.text_secondary'))
              .maxLines(1)
          }
          .height(34)
          .padding({ left: 12, right: 12 })
          .borderRadius($r('app.float.radius_pill'))
          .backgroundColor(tab.id === this.activeTabId
            ? $r('app.color.bg_raised')
            : Color.Transparent)
          .onTouch((event: TouchEvent) => {
            if (event.type === TouchType.Down) {
              this.menuTabId = tab.id;
            }
          })
          .bindContextMenu(this.tabMenuForActive, ResponseType.LongPress)
          .onClick(() => {
            this.menuTabId = tab.id;
            this.selectTab(tab);
          })
        }, (tab: SessionTab) => tab.id)
      }
      .padding({ left: 12, right: 12 })
    }
    .width('100%')
    .height(44)
    .scrollable(ScrollDirection.Horizontal)
    .scrollBar(BarState.Off)
    .backgroundColor($r('app.color.bg_base'))
  }

  @Builder
  headerMenu() {
    Column() {
      this.menuItem(AppI18n.text('m3_111'), () => {
        this.openTextSize();
      })
      this.menuItem(AppI18n.text('m3_112'), () => {
        this.toggleDisplayMode();
      })
    }
    .width(232)
    .padding(8)
    .backgroundColor($r('app.color.sheet_surface'))
    .borderRadius($r('app.float.radius_surface'))
  }

  @Builder
  tabMenuForActive() {
    Column() {
      this.menuItem(AppI18n.text('m3_113'), () => {
        this.openRename();
      })
      this.menuItem(AppI18n.text('m3_114'), () => {
        this.clearTerminal();
      })
      this.menuItem(AppI18n.text('m3_115'), () => {
        this.prepareClose('current');
      })
      this.menuItem(AppI18n.text('m3_116'), () => {
        this.prepareClose('other');
      })
      this.menuItem(AppI18n.text('m3_117'), () => {
        this.prepareClose('left');
      })
      this.menuItem(AppI18n.text('m3_118'), () => {
        this.prepareClose('right');
      })
      this.menuItem(AppI18n.text('m3_112'), () => {
        this.toggleDisplayMode();
      })
    }
    .width(232)
    .padding(8)
    .backgroundColor($r('app.color.sheet_surface'))
    .borderRadius($r('app.float.radius_surface'))
  }

  @Builder
  menuItem(label: string, action: () => void) {
    Row() {
      Text(label)
        .fontSize($r('app.float.text_body_size'))
        .fontColor(label.indexOf(AppI18n.text('m3_121')) >= 0
          ? $r('app.color.status_red')
          : $r('app.color.text_primary'))
      Blank()
    }
    .width('100%')
    .height(44)
    .padding({ left: 12, right: 12 })
    .onClick(action)
  }

  @Builder
  emptyState() {
    Column({ space: 8 }) {
      Text('>_')
        .fontSize(28)
        .fontWeight(600)
        .fontColor(Color.White)
      Text(AppI18n.text('m3_120'))
        .fontSize($r('app.float.text_title_size'))
        .fontWeight(600)
        .fontColor(Color.White)
        .margin({ top: 8 })
      Text(AppI18n.text('m3_121'))
        .fontSize($r('app.float.text_body_size'))
        .fontColor('#b0b0b0')
        .textAlign(TextAlign.Center)
      Button() {
        Row({ space: 6 }) {
          SymbolGlyph($r('sys.symbol.plus')).fontSize(18).fontColor([Color.White])
          Text(AppI18n.text('m3_122'))
            .fontSize($r('app.float.text_body_size'))
            .fontWeight(600)
            .fontColor(Color.White)
        }
      }
      .height(44)
      .padding({ left: 18, right: 18 })
      .margin({ top: 8 })
      .backgroundColor('#33FFFFFF')
      .borderRadius($r('app.float.radius_control'))
      .onClick(() => {
        this.createTerminal();
      })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .backgroundColor('#1a1b26')
  }

  @Builder
  closeDialog() {
    Stack() {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#66000000')
        .onClick(() => {
          this.closeVisible = false;
        })
      Column({ space: 12 }) {
        Text(AppI18n.text('m3d_close_tabs', this.closeTargets.length))
          .fontSize($r('app.float.text_title_size'))
          .fontWeight(600)
          .fontColor($r('app.color.text_primary'))
        Text(AppI18n.text('m3_123'))
          .fontSize($r('app.float.text_body_size'))
          .fontColor($r('app.color.text_secondary'))
        Row({ space: 8 }) {
          Button(AppI18n.text('m3_024'))
            .layoutWeight(1)
            .height(44)
            .fontSize($r('app.float.text_body_size'))
            .fontColor($r('app.color.text_primary'))
            .backgroundColor($r('app.color.bg_raised'))
            .borderRadius($r('app.float.radius_control'))
            .onClick(() => {
              this.closeVisible = false;
            })
          Button(AppI18n.text('m3_119'))
            .layoutWeight(1)
            .height(44)
            .fontSize($r('app.float.text_body_size'))
            .fontWeight(600)
            .fontColor($r('app.color.on_status_red'))
            .backgroundColor($r('app.color.status_red'))
            .borderRadius($r('app.float.radius_control'))
            .onClick(() => {
              this.closeTabs(this.closeTargets);
            })
        }
      }
      .width('84%')
      .padding(20)
      .backgroundColor($r('app.color.sheet_surface'))
      .borderRadius($r('app.float.radius_floating'))
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
  }

  @Builder
  renameDialog() {
    Stack() {
      Column()
        .width('100%')
        .height('100%')
        .backgroundColor('#66000000')
        .onClick(() => {
          this.renameVisible = false;
        })
      Column({ space: 12 }) {
        Text(AppI18n.text('m3_124'))
          .fontSize($r('app.float.text_title_size'))
          .fontWeight(600)
          .fontColor($r('app.color.text_primary'))
        TextInput({ text: this.renameText })
          .width('100%')
          .height(44)
          .fontSize($r('app.float.text_body_size'))
          .backgroundColor($r('app.color.bg_base'))
          .borderRadius($r('app.float.radius_control'))
          .onChange((value: string) => {
            this.renameText = value;
          })
        Row({ space: 8 }) {
          Button(AppI18n.text('m3_024'))
            .layoutWeight(1)
            .height(44)
            .fontColor($r('app.color.text_primary'))
            .backgroundColor($r('app.color.bg_raised'))
            .onClick(() => {
              this.renameVisible = false;
            })
          Button(AppI18n.text('m3_078'))
            .layoutWeight(1)
            .height(44)
            .fontColor($r('app.color.bg_base'))
            .backgroundColor($r('app.color.surface_bright'))
            .onClick(() => {
              this.commitRename();
            })
        }
      }
      .width('84%')
      .padding(20)
      .backgroundColor($r('app.color.sheet_surface'))
      .borderRadius($r('app.float.radius_floating'))
      .alignItems(HorizontalAlign.Start)
    }
    .width('100%')
    .height('100%')
  }

  private async loadTerminalPreferences(): Promise<void> {
    const context = getContext(this) as common.Context;
    try {
      const keys = await TerminalPreferences.shortcutKeys(context);
      if (keys.length > 0) {
        this.shortcuts = keys;
      }
      const style: TerminalFontStyle = await TerminalPreferences.fontStyle(context);
      const styleRecord: Record<string, Object> = {
        'font': style.font,
        'lineHeight': style.lineHeight,
        'weight': style.weight
      };
      this.controller.setFontStyleValue(styleRecord);
      if (this.terminalInitialized) {
        this.controller.setFontStyle(styleRecord);
      }
    } catch (error) {
      // 使用默认快捷键与字体。
    }
  }

  private focusComposer(): void {
    try {
      focusControl.requestFocus('session-composer');
    } catch (error) {
      // 输入框尚未挂载时忽略。
    }
  }

  private canSend(): boolean {
    return this.draft.length > 0 && !this.sending && this.activeTerminal.length > 0;
  }

  private async sendTerminalText(text: string, enter: boolean): Promise<boolean> {
    const client = this.client;
    if (client === null || this.activeTerminal.length === 0) {
      return false;
    }
    const clientInfo: Record<string, Object> = {
      'id': 'orca-harmony-session',
      'type': 'mobile'
    };
    const params: Record<string, Object> = {
      'terminal': this.activeTerminal,
      'text': text,
      'enter': enter,
      'client': clientInfo
    };
    try {
      const response: RpcResponse = await client.request('terminal.send', params, 10000);
      if (!response.ok || response.result === undefined) {
        return false;
      }
      const result = response.result as Record<string, Object>;
      const sendValue: Object = result['send'];
      if (sendValue === undefined || sendValue === null) {
        return true;
      }
      const sendRecord = sendValue as Record<string, Object>;
      return sendRecord['accepted'] !== false;
    } catch (error) {
      return false;
    }
  }

  private async sendInput(): Promise<void> {
    if (this.sending) {
      return;
    }
    const text: string = this.draft;
    if (text.length === 0) {
      return;
    }
    if (this.client === null || this.activeTerminal.length === 0) {
      this.toast(AppI18n.text('m3_125'));
      return;
    }
    this.sending = true;
    const ok: boolean = this.liveSent
      ? await this.sendTerminalText('\r', false)
      : await this.sendTerminalText(text, true);
    this.sending = false;
    if (ok) {
      this.clearDraft();
    } else {
      this.toast(AppI18n.text('m3_126'));
    }
  }

  private async sendShortcut(shortcut: TerminalKeyDef): Promise<void> {
    if (this.client === null || this.activeTerminal.length === 0) {
      this.toast(AppI18n.text('m3_098'));
      return;
    }
    const ok: boolean = await this.sendTerminalText(shortcut.bytes, shortcut.enter);
    if (!ok) {
      this.toast(AppI18n.text('m3d_shortcut_failed', shortcut.label));
    }
  }

  private async sendPageInput(bytes: string): Promise<void> {
    if (bytes.length === 0 || this.client === null || this.activeTerminal.length === 0) {
      return;
    }
    await this.sendTerminalText(bytes, false);
  }

  @Builder
  shortcutBar() {
    Scroll() {
      Row({ space: 8 }) {
        ForEach(this.shortcuts, (shortcut: TerminalKeyDef) => {
          Button(shortcut.label)
            .height(34)
            .padding({ left: 10, right: 10 })
            .fontSize(12)
            .fontWeight(500)
            .fontColor($r('app.color.text_primary'))
            .backgroundColor($r('app.color.bg_raised'))
            .borderRadius($r('app.float.radius_control'))
            .onClick(() => {
              this.sendShortcut(shortcut);
            })
        }, (shortcut: TerminalKeyDef) => shortcut.id)
      }
      .padding({ left: 12, right: 12 })
    }
    .width('100%')
    .height(50)
    .scrollable(ScrollDirection.Horizontal)
    .scrollBar(BarState.Off)
    .backgroundColor($r('app.color.bg_base'))
  }

  @Builder
  textSizeSheet() {
    Column({ space: 8 }) {
      Column()
        .width(36)
        .height(4)
        .backgroundColor($r('app.color.border_subtle'))
        .borderRadius($r('app.float.radius_pill'))
        .margin({ top: 8 })
      Row() {
        Text(AppI18n.text('m3_127'))
          .fontSize($r('app.float.text_body_large_size'))
          .fontWeight(600)
          .fontColor($r('app.color.text_primary'))
        Blank()
        Text(AppI18n.text('m3_128'))
          .fontSize($r('app.float.text_body_size'))
          .fontWeight(600)
          .fontColor($r('app.color.accent_blue'))
          .onClick(() => {
            this.textSizeVisible = false;
          })
      }
      .width('100%')
      .height(52)
      Column({ space: 8 }) {
        Row() {
          Text(AppI18n.text('m3_129'))
            .fontSize($r('app.float.text_body_size'))
            .fontColor($r('app.color.text_primary'))
          Blank()
          Text(this.textSizeColumns > 0
            ? AppI18n.text('m3d_text_size_columns', this.textSizePreviewPx, this.textSizeColumns)
            : AppI18n.text('m3d_text_size', this.textSizePreviewPx))
            .fontSize($r('app.float.text_body_small_size'))
            .fontColor($r('app.color.text_secondary'))
        }
        .width('100%')
        .height(40)
        Slider({
          value: this.textSizePreviewPx,
          min: 8,
          max: 26,
          step: 1,
          style: SliderStyle.OutSet
        })
          .width('100%')
          .selectedColor($r('app.color.accent_blue'))
          .trackColor($r('app.color.bg_raised'))
          .blockColor(Color.White)
          .onChange((value: number, mode: SliderChangeMode) => {
            this.previewTextSize(value);
            if (mode === SliderChangeMode.End) {
              this.commitTextSize(value);
            }
          })
        Divider().color($r('app.color.border_subtle'))
        Row() {
          Text(AppI18n.text('m3_130'))
            .fontSize($r('app.float.text_body_size'))
            .fontColor($r('app.color.text_primary'))
          Blank()
          Text(AppI18n.text('m3_131'))
            .fontSize($r('app.float.text_body_small_size'))
            .fontColor($r('app.color.text_muted'))
        }
        .width('100%')
        .height(48)
        Divider().color($r('app.color.border_subtle'))
        Row() {
          Text(AppI18n.text('m3_132'))
            .fontSize($r('app.float.text_body_size'))
            .fontColor($r('app.color.text_primary'))
          Blank()
          Text('›')
            .fontSize(20)
            .fontColor($r('app.color.text_muted'))
        }
        .width('100%')
        .height(48)
        .onClick(() => {
          this.toast(AppI18n.text('m3_133'));
        })
      }
      .width('100%')
      .padding({ left: 12, right: 12, bottom: 16 })
      .backgroundColor($r('app.color.sheet_group'))
      .borderRadius($r('app.float.radius_surface'))
    }
    .width('100%')
    .padding({ left: 12, right: 12, bottom: 16 })
    .backgroundColor($r('app.color.sheet_surface'))
  }

  @Builder
  composerBar() {
    Column() {
      if (this.inputFocused) {
        Column({ space: 2 }) {
          Text(AppI18n.text('m3_134'))
            .fontSize(12)
            .fontWeight(600)
            .fontColor($r('app.color.status_green'))
          Text(AppI18n.text('m3_135'))
            .fontSize(10)
            .fontColor($r('app.color.text_muted'))
        }
        .width('100%')
        .alignItems(HorizontalAlign.Start)
        .padding({ left: 12, top: 6 })
      }
      Row({ space: 8 }) {
        TextInput({ text: this.draft, placeholder: this.inputFocused ? '' : AppI18n.text('m3_136') })
          .id('session-composer')
          .layoutWeight(1)
          .height(48)
          .fontSize($r('app.float.text_body_size'))
          .fontColor($r('app.color.text_primary'))
          .placeholderColor($r('app.color.text_muted'))
          .backgroundColor(Color.Transparent)
          .padding({ left: 12, right: 12 })
          .enterKeyType(EnterKeyType.Send)
          .onFocus(() => {
            this.inputFocused = true;
          })
          .onBlur(() => {
            this.inputFocused = false;
          })
          .onChange((value: string, previewText?: PreviewText, options?: TextChangeOptions) => {
            this.draft = value;
            this.sendLiveChange(value, previewText, options);
          })
          .onSubmit(() => {
            this.sendInput();
          })

        Button() {
          if (this.sending) {
            LoadingProgress()
              .width(20)
              .height(20)
              .color($r('app.color.bg_base'))
          } else {
            SymbolGlyph($r('sys.symbol.arrow_up'))
              .fontSize(20)
              .fontColor([this.canSend()
                ? $r('app.color.bg_base')
                : $r('app.color.text_muted')])
          }
        }
        .width(40)
        .height(40)
        .borderRadius($r('app.float.radius_pill'))
        .backgroundColor(this.canSend()
          ? $r('app.color.surface_bright')
          : $r('app.color.bg_raised'))
        .enabled(this.canSend())
        .onClick(() => {
          this.sendInput();
        })
      }
      .width('100%')
      .padding(8)
      .backgroundColor($r('app.color.editor_surface'))
      .borderRadius($r('app.float.radius_floating'))
      .border({
        width: this.inputFocused ? 2 : 1,
        color: this.inputFocused
          ? $r('app.color.status_green')
          : $r('app.color.composer_border')
      })
    }
    .width('100%')
    .padding({ left: 8, right: 8, bottom: 8 })
  }

  build() {
    NavDestination() {
      Column() {
          this.header()
          if (this.errorText.length > 0) {
            Row() {
              Text(this.errorText)
                .fontSize($r('app.float.text_body_small_size'))
                .fontColor($r('app.color.status_red'))
              Blank()
            }
            .width('100%')
            .padding({ left: 12, right: 12, top: 6, bottom: 6 })
            .backgroundColor($r('app.color.status_amber_tint'))
          }
          if (this.tabs.length > 0) {
            this.tabBar()
          }
          Stack() {
            TerminalEngineView({
              controller: this.controller,
              demoOnReady: false,
              onReady: () => {
                this.onEngineReady();
              },
              onInput: (bytes: string) => {
                this.sendPageInput(bytes);
              },
              onSelection: (text: string) => {
                // 复制由终端组件直接写剪贴板。
              },
              onTap: () => {
                this.focusComposer();
              },
              onEngineError: (message: string) => {
                this.errorText = message;
              }
            })
            .width('100%')
            .height('100%')

            if (this.loading) {
              Column() {
                LoadingProgress().width(32).height(32).color(Color.White)
              }
              .width('100%')
              .height('100%')
              .justifyContent(FlexAlign.Center)
              .backgroundColor('#1a1b26')
            } else if (this.empty) {
              this.emptyState()
            }
          }
          .layoutWeight(1)
          .width('100%')

          if (this.tabs.length > 0 && !this.loading && !this.empty) {
            this.shortcutBar()
            this.composerBar()
          }
        }
        .width('100%')
        .height('100%')
        .backgroundColor($r('app.color.bg_base'))

    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.bg_base'))
    .bindSheet(this.textSizeVisible, this.textSizeSheet(), {
      height: SheetSize.FIT_CONTENT,
      dragBar: false,
      showClose: false,
      maskColor: '#00000000',
      backgroundColor: $r('app.color.sheet_surface'),
      onDisappear: () => {
        this.textSizeVisible = false;
      }
    })
    .bindContentCover(this.closeVisible, this.closeDialog(), {
      modalTransition: ModalTransition.DEFAULT,
      onDisappear: () => {
        this.closeVisible = false;
      }
    })
    .bindContentCover(this.renameVisible, this.renameDialog(), {
      modalTransition: ModalTransition.DEFAULT,
      onDisappear: () => {
        this.renameVisible = false;
      }
    })
  }
}
