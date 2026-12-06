/**
 * Relay WebSocket 抽象（M4-02B）：纯接口便于本地单测；系统实现单独放在同目录。
 */
export interface RelaySocketEvents {
  opened(): void;
  text(value: string): void;
  binary(value: ArrayBuffer): void;
  closed(code: number, reason: string): void;
  error(message: string): void;
}

export interface RelaySocket {
  connect(url: string, events: RelaySocketEvents): void;
  sendText(value: string): boolean;
  sendBinary(value: ArrayBuffer): boolean;
  close(): void;
}

export type RelaySocketFactory = () => RelaySocket;
