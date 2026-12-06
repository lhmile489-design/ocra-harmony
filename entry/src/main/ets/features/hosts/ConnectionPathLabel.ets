/**
 * 连接路径标签（M4-03B）：Orca Relay / 直连 · LAN / Direct · Tailscale。
 * 与 Android mobile-connection-path-label.ts 对齐；Orca Relay 保持专有名。
 */
import { AppI18n } from '../../core/i18n/AppI18n';

export function connectionPathLabel(path: string): string {
  if (path === 'relay') {
    return AppI18n.text('connection_path_relay');
  }
  if (path === 'tailscale') {
    return AppI18n.text('connection_path_direct_tailscale');
  }
  if (path === 'lan') {
    return AppI18n.text('connection_path_direct_lan');
  }
  return '';
}
