/**
 * M2-02 终端引擎设备自检（工程脚手架，非设计稿页面）。
 * 验证 rawfile xterm 加载、固定深色背景、中文渲染、输入桥与选择复制。
 */
import { common } from '@kit.AbilityKit';
import { LogicalRpcClient } from '../core/transport/logical-rpc-client';
import { RpcResponse } from '../core/transport/rpc-envelope';
import { StoredHostProfile } from '../core/store/HostProfile';
import { getPairingRuntime } from '../features/pairing/PairingRuntime';
import { WorktreeRow } from '../features/worktrees/WorktreeModels';
import { TerminalEngineController, TerminalEngineView } from '../features/terminal/TerminalEngineView';

@ComponentV2
export struct TerminalProbeContent {
  @Param pathStack: NavPathStack = new NavPathStack();
  @Local status: string = '加载终端引擎…';
  @Local detail: string = '';
  @Local inputBytes: string = '';
  @Local streamStatus: string = '传输订阅未启动';
  @Local streamEvents: number = 0;
  @Local perfStatus: string = '';
  @Local continuousStatus: string = '';
  @Local continuousWrites: number = 0;
  @Local continuousBytes: number = 0;
  private controller: TerminalEngineController = new TerminalEngineController();
  private continuousTimer: number = 0;
  private continuousStart: number = 0;
  private continuousRunning: boolean = false;
  private client: LogicalRpcClient | null = null;
  private subscriptionId: string = '';
  private streamTerminal: string = '';

  private startContinuousOutput(): void {
    if (this.continuousRunning) {
      this.stopContinuousOutput('stopped');
      return;
    }
    this.continuousRunning = true;
    this.continuousStart = Date.now();
    this.continuousWrites = 0;
    this.continuousBytes = 0;
    this.continuousStatus = 'running 30 min';
    this.scheduleContinuousWrite();
  }

  private stopContinuousOutput(reason: string): void {
    this.continuousRunning = false;
    if (this.continuousTimer !== 0) {
      clearTimeout(this.continuousTimer);
      this.continuousTimer = 0;
    }
    const elapsed = this.continuousStart > 0 ? Math.floor((Date.now() - this.continuousStart) / 1000) : 0;
    this.continuousStatus = `${reason} · ${this.continuousWrites} writes / ${this.continuousBytes} chars / ${elapsed}s`;
    this.appendDetail(this.continuousStatus);
  }

  private scheduleContinuousWrite(): void {
    if (!this.continuousRunning) {
      return;
    }
    const line = `continuous output ${this.continuousWrites} 0123456789abcdefghijklmnopqrstuvwxyz 中文

`;
    this.controller.write(line);
    this.continuousWrites++;
    this.continuousBytes += line.length;
    const elapsed = Date.now() - this.continuousStart;
    if (elapsed >= 30 * 60 * 1000) {
      this.stopContinuousOutput('completed');
      return;
    }
    this.continuousStatus = `running ${Math.floor(elapsed / 1000)}s · ${this.continuousWrites} writes · ${this.continuousBytes} chars`;
    this.continuousTimer = setTimeout((): void => {
      this.continuousTimer = 0;
      this.scheduleContinuousWrite();
    }, 250);
  }

  private writeOneMegabyte(): void {
    const line = '0123456789abcdefghijklmnopqrstuvwxyz 中文 terminal performance line\r\n';
    let block = '';
    for (let i = 0; i < 256; i++) {
      block += line;
    }
    const start = Date.now();
    let bytes = 0;
    for (let i = 0; i < 100; i++) {
      const text = `${block}block ${i}

`;
      this.controller.write(text);
      bytes += text.length;
    }
    const elapsed = Date.now() - start;
    this.perfStatus = `1MB dispatch ${elapsed} ms · ${bytes} units`;
    this.appendDetail(this.perfStatus);
  }

  aboutToDisappear(): void {
    if (this.continuousRunning) {
      this.stopContinuousOutput('page hidden');
    }
  }

  private appendDetail(line: string): void {
    this.detail = this.detail.length === 0 ? line : `${this.detail}\n${line}`;
  }

  private async startMockStream(): Promise<void> {
    try {
      this.stopMockStream();
      const runtime = await getPairingRuntime(getContext(this) as common.Context);
      const hosts: StoredHostProfile[] | null = await runtime.hosts.loadHosts();
      if (hosts === null) {
        this.streamStatus = '无主机';
        return;
      }
      let client: LogicalRpcClient | null = null;
      let hostId: string = '';
      for (let i = 0; i < hosts.length; i++) {
        const candidate = runtime.connections.getClient(hosts[i].id);
        if (candidate !== null) {
          client = candidate;
          hostId = hosts[i].id;
          break;
        }
      }
      if (client === null) {
        this.streamStatus = '无在线主机';
        return;
      }
      this.client = client;
      let worktreeId: string = '';
      const rows: WorktreeRow[] = runtime.worktrees.getRows(hostId);
      if (rows.length > 0) {
        worktreeId = `id:${rows[0].worktreeId}`;
      }
      const listParams: Record<string, Object> = {
        'includePreview': false
      };
      if (worktreeId.length > 0) {
        listParams['worktree'] = worktreeId;
      }
      const listResponse: RpcResponse =
        await client.request('terminal.list', listParams, 5000);
      if (!listResponse.ok || listResponse.result === undefined) {
        this.streamStatus = 'terminal.list 失败';
        return;
      }
      const result = listResponse.result as Record<string, Object>;
      const terminalsValue: Object = result['terminals'];
      if (!Array.isArray(terminalsValue)) {
        this.streamStatus = 'terminal.list 无 terminals';
        return;
      }
      const items: Object[] = terminalsValue as Object[];
      if (items.length === 0) {
        this.streamStatus = '无终端句柄';
        return;
      }
      const terminalRecord = items[0] as Record<string, Object>;
      const handleValue: Object = terminalRecord['handle'];
      if (typeof handleValue !== 'string') {
        this.streamStatus = '终端句柄无效';
        return;
      }
      this.streamTerminal = handleValue as string;
      const viewport: Record<string, Object> = { 'cols': 80, 'rows': 24 };
      const clientInfo: Record<string, Object> = { 'id': 'terminal-probe', 'type': 'mobile' };
      const capabilities: Record<string, Object> = { 'outputAck': 1 };
      const subscribeParams: Record<string, Object> = {
        'terminal': this.streamTerminal,
        'client': clientInfo,
        'viewport': viewport,
        'capabilities': capabilities
      };
      this.streamEvents = 0;
      this.streamStatus = '订阅中…';
      this.subscriptionId = client.subscribe(
        'terminal.subscribe',
        subscribeParams,
        (response: RpcResponse): void => {
          if (!response.ok || response.result === undefined) {
            this.streamStatus = '订阅收到错误帧';
            return;
          }
          const record = response.result as Record<string, Object>;
          const typeValue: Object = record['type'];
          const type: string = typeof typeValue === 'string' ? typeValue as string : 'unknown';
          this.streamEvents += 1;
          this.streamStatus = `收到 ${type} (${this.streamEvents})`;
          if (type === 'data' && this.streamEvents >= 2) {
            this.stopMockStream();
          }
        },
        (error: Error): void => {
          this.streamStatus = `订阅错误: ${error.message}`;
        },
        5000
      );
    } catch (error) {
      this.streamStatus = '订阅启动失败';
    }
  }

  private stopMockStream(): void {
    const client = this.client;
    const id = this.subscriptionId;
    if (client !== null && id.length > 0) {
      client.unsubscribe(id);
      const params: Record<string, Object> = {
        'subscriptionId': id,
        'terminal': this.streamTerminal
      };
      client.request('terminal.unsubscribe', params, 3000).catch((): void => {});
    }
    this.subscriptionId = '';
    this.client = null;
  }

  build() {
    NavDestination() {
      Column() {
        Row({ space: 12 }) {
          Text(this.status)
            .fontSize($r('app.float.text_body_small_size'))
            .fontColor($r('app.color.text_secondary'))
            .layoutWeight(1)
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 8, bottom: 8 })
        .backgroundColor($r('app.color.bg_panel'))

        Row({ space: 8 }) {
          Button('订阅 Mock 流')
            .height(32)
            .fontSize(12)
            .backgroundColor($r('app.color.bg_raised'))
            .fontColor($r('app.color.text_primary'))
            .onClick(() => {
              this.startMockStream();
            })
          Text(`${this.streamStatus} · ${this.streamEvents}`)
            .fontSize(11)
            .fontColor($r('app.color.text_muted'))
            .layoutWeight(1)
          Button('停止')
            .height(32)
            .fontSize(12)
            .backgroundColor($r('app.color.bg_raised'))
            .fontColor($r('app.color.text_primary'))
            .onClick(() => {
              this.stopMockStream();
              this.streamStatus = '已停止';
            })
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 4, bottom: 4 })
        .backgroundColor($r('app.color.bg_panel'))

        Row({ space: 8 }) {
          Button(this.continuousRunning ? '停止持续输出' : '持续输出 30 分钟')
            .height(32)
            .fontSize(12)
            .backgroundColor($r('app.color.bg_raised'))
            .fontColor($r('app.color.text_primary'))
            .onClick(() => {
              this.startContinuousOutput();
            })
          Text(this.continuousStatus)
            .fontSize(11)
            .fontColor($r('app.color.text_muted'))
            .layoutWeight(1)
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 4, bottom: 4 })
        .backgroundColor($r('app.color.bg_panel'))

        Row({ space: 8 }) {
          Button('写入 1MB')
            .height(32)
            .fontSize(12)
            .backgroundColor($r('app.color.bg_raised'))
            .fontColor($r('app.color.text_primary'))
            .onClick(() => {
              this.writeOneMegabyte();
            })
          Text(this.perfStatus)
            .fontSize(11)
            .fontColor($r('app.color.text_muted'))
            .layoutWeight(1)
        }
        .width('100%')
        .padding({ left: 12, right: 12, top: 4, bottom: 4 })
        .backgroundColor($r('app.color.bg_panel'))

        TerminalEngineView({
          controller: this.controller,
          demoOnReady: false,
          onReady: () => {
            this.controller.init(80, 24, 'Orca terminal performance probe\r\n$ ');
            this.status = '引擎就绪；可写入 1MB 或订阅 Mock 流';
          },
          onInput: (bytes: string) => {
            this.inputBytes = bytes;
            this.appendDetail(`input: ${bytes}`);
          },
          onSelection: (text: string) => {
            this.appendDetail(`selection: ${text.substring(0, 80)}`);
          },
          onEngineError: (message: string) => {
            this.status = '引擎错误';
            this.appendDetail(`error: ${message}`);
          }
        })
        .layoutWeight(1)
        .width('100%')

        if (this.detail.length > 0) {
          Scroll() {
            Text(this.detail)
              .fontSize(11)
              .fontColor($r('app.color.text_muted'))
              .width('100%')
          }
          .width('100%')
          .height(72)
          .padding({ left: 12, right: 12, top: 6, bottom: 6 })
          .backgroundColor($r('app.color.bg_panel'))
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.bg_base'))
    }
    .title('终端引擎自检')
    .backgroundColor($r('app.color.bg_base'))
  }
}
