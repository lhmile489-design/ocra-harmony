/**
 * RelaySocket 的 HarmonyOS WebSocket 实现。
 * SDK：@ohos.net.webSocket（@since 6）；CloseResult.code/reason 已核实声明（@since 12 的字段语义）。
 */
import { webSocket } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { RelaySocket, RelaySocketEvents } from './relay-socket';

export class WebSocketRelaySocket implements RelaySocket {
  private socket: webSocket.WebSocket | null = null;
  private closed: boolean = false;

  connect(url: string, events: RelaySocketEvents): void {
    let socket: webSocket.WebSocket;
    try {
      socket = webSocket.createWebSocket();
    } catch (error) {
      events.error('websocket create failed');
      return;
    }
    this.socket = socket;
    socket.on('open', (err: BusinessError, data: Object): void => {
      if (err !== undefined && err !== null) {
        events.error(`websocket open error: ${err.code}`);
        return;
      }
      if (!this.closed) {
        events.opened();
      }
    });
    socket.on('message', (err: BusinessError, data: string | ArrayBuffer): void => {
      if (err !== undefined && err !== null || this.closed) {
        return;
      }
      if (typeof data === 'string') {
        events.text(data as string);
        return;
      }
      events.binary(data as ArrayBuffer);
    });
    socket.on('close', (err: BusinessError, result: webSocket.CloseResult): void => {
      if (this.closed) {
        return;
      }
      this.closed = true;
      const code: number = result === undefined || result === null ? 1006 : result.code;
      const reason: string = result === undefined || result === null ? '' : (result.reason ?? '');
      events.closed(code === 0 ? 1006 : code, reason);
    });
    socket.on('error', (err: BusinessError): void => {
      if (!this.closed) {
        events.error(`websocket error: ${err.code}`);
      }
    });
    socket.connect(url).then((ok: boolean): void => {
      if (!ok && !this.closed) {
        events.error('websocket connect returned false');
      }
    }).catch((error: BusinessError): void => {
      if (!this.closed) {
        events.error(`websocket connect failed: ${error.code}`);
      }
    });
  }

  sendText(value: string): boolean {
    if (this.socket === null || this.closed) {
      return false;
    }
    this.socket.send(value).catch((): void => {});
    return true;
  }

  sendBinary(value: ArrayBuffer): boolean {
    if (this.socket === null || this.closed) {
      return false;
    }
    this.socket.send(value).catch((): void => {});
    return true;
  }

  close(): void {
    if (this.closed) {
      return;
    }
    this.closed = true;
    if (this.socket !== null) {
      this.socket.close().catch((): void => {});
    }
  }
}
