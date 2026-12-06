/**
 * 首次引导“会话打开方式”偏好（M1-03）。
 * 契约：mobile/src/storage/session-view-preferences.ts；键 orca:defaultSessionView，
 * 值 chat/terminal，默认 terminal。
 */
import { KeyValueStore } from '../../core/store/KeyValueStore';

export const DEFAULT_SESSION_VIEW_KEY: string = 'orca:defaultSessionView';

export enum MobileSessionView {
  CHAT = 'chat',
  TERMINAL = 'terminal'
}

export class SessionViewPreference {
  private kv: KeyValueStore;

  constructor(kv: KeyValueStore) {
    this.kv = kv;
  }

  async read(): Promise<MobileSessionView> {
    const raw: string | null = await this.kv.getString(DEFAULT_SESSION_VIEW_KEY);
    if (raw === MobileSessionView.CHAT) {
      return MobileSessionView.CHAT;
    }
    return MobileSessionView.TERMINAL;
  }

  async hasStored(): Promise<boolean> {
    const raw: string | null = await this.kv.getString(DEFAULT_SESSION_VIEW_KEY);
    return raw === MobileSessionView.CHAT || raw === MobileSessionView.TERMINAL;
  }

  async save(view: MobileSessionView): Promise<void> {
    await this.kv.putString(DEFAULT_SESSION_VIEW_KEY, view);
  }
}
