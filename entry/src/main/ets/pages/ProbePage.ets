import { webSocket } from '@kit.NetworkKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';

const DOMAIN = 0x0001;
const TAG = 'NetProbe';

/**
 * 明文 ws:// 连通性探针（M0-03 工程脚手架，非设计稿页面）。
 * 用于核实：未配置 network_config 时明文 ws:// 是否被拦截、配置后是否放行。
 * 联调对象只有 Mock Server（宿主 6769），不连接真实 Orca 桌面。
 */
@ComponentV2
export struct ProbeContent {
  @Local host: string = '10.0.2.2';
  @Local port: string = '6769';
  @Local state: string = 'idle';
  @Local logText: string = '';

  private ws: webSocket.WebSocket | null = null;

  private log(line: string): void {
    this.logText = `${this.logText}[${new Date().toISOString().substring(11, 19)}] ${line}\n`;
    hilog.info(DOMAIN, TAG, '%{public}s', line);
  }

  private reset(): void {
    this.ws = null;
    this.logText = '';
    this.state = 'idle';
  }

  private connect(): void {
    this.reset();
    const url = `ws://${this.host}:${this.port}`;
    this.state = 'connecting';
    this.log(`connect ${url}`);

    const ws = webSocket.createWebSocket();
    this.ws = ws;

    ws.on('open', (err: BusinessError, value: Object) => {
      if (err) {
        this.state = 'error';
        this.log(`open error ${err.code}: ${err.message}`);
        return;
      }
      this.state = 'open';
      this.log('OPEN: 连接建立（明文未被拦截）');
    });

    ws.on('message', (err: BusinessError, value: string | ArrayBuffer) => {
      if (err) {
        this.log(`message error ${err.code}: ${err.message}`);
        return;
      }
      const text = typeof value === 'string' ? value : '<binary>';
      this.log(`MESSAGE: ${text.substring(0, 120)}`);
    });

    ws.on('close', (err: BusinessError, value: webSocket.CloseResult) => {
      this.state = 'closed';
      this.log(`CLOSE: code=${value?.code ?? 0} reason=${value?.reason ?? ''}`);
    });

    ws.on('error', (err: BusinessError) => {
      this.state = 'error';
      this.log(`ERROR: code=${err.code} message=${err.message}`);
    });

    ws.connect(url, (err: BusinessError, ok: boolean) => {
      if (err) {
        this.state = 'error';
        this.log(`connect callback error ${err.code}: ${err.message}`);
        return;
      }
      this.log(`connect accepted=${ok}`);
    });
  }

  private disconnect(): void {
    if (this.ws) {
      try {
        this.ws.close({ code: 1000 });
      } catch (e) {
        this.log(`close threw: ${(e as Error).message}`);
      }
      this.ws = null;
    }
    this.state = 'closed';
  }

  build() {
    NavDestination() {
      Column({ space: 10 }) {
      Row({ space: 8 }) {
        Text('连接探针（M0 脚手架）')
          .fontSize($r('app.float.text_headline_size'))
          .fontWeight(600)
          .fontColor($r('app.color.text_primary'))
          .layoutWeight(1)
      }
      .width('100%')
      .padding({ left: 12, right: 12, top: 12 })

      Row({ space: 8 }) {
        TextInput({ text: this.host, placeholder: 'host' })
          .layoutWeight(1)
          .height(40)
          .onChange((v: string) => {
            this.host = v;
          })
        TextInput({ text: this.port, placeholder: 'port' })
          .width(90)
          .height(40)
          .onChange((v: string) => {
            this.port = v;
          })
      }
      .width('100%')
      .padding({ left: 12, right: 12 })

      Row({ space: 8 }) {
        Button('Connect')
          .height($r('app.float.touch_min'))
          .onClick(() => this.connect())
        Button('Disconnect')
          .height($r('app.float.touch_min'))
          .onClick(() => this.disconnect())
      }
      .padding({ left: 12 })

      Text(`state: ${this.state}`)
        .fontSize($r('app.float.text_body_small_size'))
        .fontColor($r('app.color.text_secondary'))
        .width('100%')
        .padding({ left: 12, right: 12 })

      Scroll() {
        Text(this.logText)
          .fontSize(12)
          .fontFamily('monospace')
          .width('100%')
          .padding(8)
          .textAlign(TextAlign.Start)
      }
      .layoutWeight(1)
      .width('100%')
      .backgroundColor($r('app.color.bg_panel'))
      }
      .width('100%')
      .height('100%')
      .backgroundColor($r('app.color.bg_base'))
    }
    .title('连接探针')
  }
}
