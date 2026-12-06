/**
 * M2-02 ArkWeb 终端引擎组件。
 * 页面来源：rawfile/terminal/index.html（Android 版 xterm 文档生成，fixed terminal_bg）。
 * 桥：H5 通过 window.orcaTerminal.post(JSON) → ArkTS；ArkTS 通过 window.postMessage(JSON) → H5。
 */
import { AppI18n } from '../../core/i18n/AppI18n';
import { pasteboard } from '@kit.BasicServicesKit';
import { webview } from '@kit.ArkWeb';
import { promptAction } from '@kit.ArkUI';

class TerminalBridge {
  onMessage: ((message: string) => void) | null = null;

  post(message: string): void {
    if (this.onMessage !== null) {
      this.onMessage(message);
    }
  }
}

class TerminalFrameVp {
  width: number = 0;
  height: number = 0;
}

class TerminalFrameSize {
  width: number = 0;
  height: number = 0;
}

export class TerminalEngineController {
  private sender: ((message: Record<string, Object>) => void) | null = null;
  private revealer: (() => void) | null = null;
  private frameWidth: number = 360;
  private frameHeight: number = 600;
  private cellWidth: number = 8;
  private cellHeight: number = 16;
  private textScale: number = 1;
  private fontStyle: Record<string, Object> = {};

  setMetrics(cellWidth: number, cellHeight: number, viewportWidth: number, viewportHeight: number): void {
    if (cellWidth > 0 && cellHeight > 0) {
      this.cellWidth = cellWidth;
      this.cellHeight = cellHeight;
    }
    if (viewportWidth > 0 && viewportHeight > 0) {
      this.frameWidth = viewportWidth;
      this.frameHeight = viewportHeight;
    }
  }

  fitCols(): number {
    return Math.max(10, Math.floor(this.frameWidth / Math.max(1, this.cellWidth)));
  }

  fitRows(): number {
    return Math.max(4, Math.floor(this.frameHeight / Math.max(1, this.cellHeight)));
  }

  columnsForPx(px: number, currentPx: number): number {
    if (px <= 0 || currentPx <= 0 || this.frameWidth <= 0) {
      return 0;
    }
    const currentColumns: number = this.fitCols();
    return Math.max(10, Math.floor(currentColumns * currentPx / px));
  }

  setTextScaleValue(scale: number): void {
    if (scale > 0) {
      this.textScale = scale;
    }
  }

  setTextScale(scale: number): void {
    this.setTextScaleValue(scale);
    this.send({ 'type': 'set-font-scale', 'fontScale': scale });
  }

  setFontStyleValue(style: Record<string, Object>): void {
    this.fontStyle = style;
  }

  setFontStyle(style: Record<string, Object>): void {
    this.fontStyle = style;
    this.send({ 'type': 'set-font-style', 'fontStyle': style });
  }

  setFrame(width: number, height: number): void {
    if (width > 0 && height > 0) {
      this.frameWidth = width;
      this.frameHeight = height;
    }
  }

  attach(sender: (message: Record<string, Object>) => void, revealer: () => void): void {
    this.sender = sender;
    this.revealer = revealer;
  }

  detach(): void {
    this.sender = null;
    this.revealer = null;
  }

  reveal(): void {
    if (this.revealer !== null) {
      this.revealer();
    }
  }

  send(message: Record<string, Object>): boolean {
    if (this.sender === null) {
      return false;
    }
    this.sender(message);
    return true;
  }

  init(cols: number, rows: number, initialData: string): boolean {
    const frame = new TerminalFrameSize();
    frame.width = this.frameWidth;
    frame.height = this.frameHeight;
    const message: Record<string, Object> = {
      'type': 'init',
      'cols': cols,
      'rows': rows,
      'initialData': initialData,
      'fontScale': this.textScale,
      'fontStyle': this.fontStyle,
      'frame': frame,
      'preserveScroll': false
    };
    return this.send(message);
  }

  write(data: string): boolean {
    const message: Record<string, Object> = {
      'type': 'write',
      'data': data
    };
    return this.send(message);
  }

  clear(): boolean {
    const message: Record<string, Object> = { 'type': 'clear' };
    return this.send(message);
  }
}

@ComponentV2
export struct TerminalEngineView {
  @Param controller: TerminalEngineController | null = null;
  @Param demoOnReady: boolean = true;
  @Event onReady: () => void = () => {};
  @Event onInput: (bytes: string) => void = (bytes: string) => {};
  @Event onSelection: (text: string) => void = (text: string) => {};
  @Event onEngineError: (message: string) => void = (message: string) => {};
  @Event onTap: () => void = () => {};
  @Local ready: boolean = false;
  @Local initFailed: boolean = false;
  private webController: webview.WebviewController = new webview.WebviewController();
  private bridge: TerminalBridge = new TerminalBridge();
  private widthVp: number = 0;
  private heightVp: number = 0;
  private cellWidth: number = 8;
  private cellHeight: number = 16;
  private textScale: number = 1;
  private fontStyle: Record<string, Object> = {};
  private initialized: boolean = false;

  aboutToAppear(): void {
    this.bridge.onMessage = (message: string): void => {
      this.handlePageMessage(message);
    };
  }

  aboutToDisappear(): void {
    this.bridge.onMessage = null;
    if (this.controller !== null) {
      this.controller.detach();
    }
  }

  private toast(message: string): void {
    try {
      promptAction.showToast({ message: message, duration: 1500 });
    } catch (error) {
      // Toast 失败不阻断终端。
    }
  }

  private sendToPage(message: Record<string, Object>): void {
    const json: string = JSON.stringify(message);
    const script: string = `window.postMessage(${JSON.stringify(json)}, '*')`;
    this.webController.runJavaScript(script).catch((error: Error): void => {
      this.onEngineError(`bridge send failed: ${error.message}`);
    });
  }

  private cols(): number {
    return Math.max(10, Math.floor(this.widthVp / Math.max(1, this.cellWidth)));
  }

  private rows(): number {
    return Math.max(4, Math.floor(this.heightVp / Math.max(1, this.cellHeight)));
  }

  private sendInit(): void {
    if (this.initialized) {
      return;
    }
    this.initialized = true;
    const frame = new TerminalFrameVp();
    frame.width = this.widthVp;
    frame.height = this.heightVp;
    const demo: string =
      '\u001b[32mOrca Harmony terminal engine\u001b[0m\r\n' +
      '中文双宽: 你好世界 / 鸿蒙\r\n' +
      '\u001b[36m$ \u001b[0m';
    const message: Record<string, Object> = {
      'type': 'init',
      'cols': this.cols(),
      'rows': this.rows(),
      'initialData': demo,
      'fontScale': this.textScale,
      'fontStyle': this.fontStyle,
      'frame': frame,
      'preserveScroll': false
    };
    this.sendToPage(message);
  }

  private revealSurface(): void {
    const script = `(() => {
      const surface = document.getElementById('terminal-surface');
      if (surface) { surface.style.visibility = 'visible'; }
      const screen = document.querySelector('.xterm-screen');
      if (screen) { screen.style.visibility = 'visible'; }
    })()`;
    this.webController.runJavaScript(script).catch((): void => {});
  }

  private sendResize(): void {
    if (!this.initialized) {
      return;
    }
    const frame = new TerminalFrameVp();
    frame.width = this.widthVp;
    frame.height = this.heightVp;
    const message: Record<string, Object> = {
      'type': 'resize',
      'cols': this.cols(),
      'rows': this.rows(),
      'frame': frame
    };
    this.sendToPage(message);
  }

  private readCellBox(record: Record<string, Object>): void {
    const cellBoxValue: Object = record['cellBox'];
    if (cellBoxValue === undefined || cellBoxValue === null) {
      return;
    }
    const cellBox = cellBoxValue as Record<string, Object>;
    const w: Object = cellBox['cellWidth'];
    const h: Object = cellBox['cellHeight'];
    if (typeof w === 'number' && (w as number) > 0) {
      this.cellWidth = w as number;
    }
    if (typeof h === 'number' && (h as number) > 0) {
      this.cellHeight = h as number;
    }
    if (this.controller !== null) {
      this.controller.setMetrics(this.cellWidth, this.cellHeight, this.widthVp, this.heightVp);
    }
  }

  private handlePageMessage(text: string): void {
    let parsed: Object;
    try {
      parsed = JSON.parse(text) as Object;
    } catch (error) {
      this.onEngineError('invalid terminal bridge message');
      return;
    }
    if (parsed === null || typeof parsed !== 'object' || Array.isArray(parsed)) {
      return;
    }
    const record: Record<string, Object> = parsed as Record<string, Object>;
    const typeValue: Object = record['type'];
    if (typeof typeValue !== 'string') {
      return;
    }
    const type: string = typeValue as string;
    if (type === 'web-ready') {
      this.readCellBox(record);
      this.ready = true;
      if (this.controller !== null) {
        this.controller.attach((message: Record<string, Object>): void => {
          this.sendToPage(message);
        }, (): void => {
          this.revealSurface();
        });
      }
      if (this.demoOnReady) {
        this.sendInit();
      }
      this.onReady();
      return;
    }
    if (type === 'cell-box') {
      this.readCellBox(record);
      return;
    }
    if (type === 'terminal-input') {
      const bytes: Object = record['bytes'];
      if (typeof bytes === 'string') {
        this.onInput(bytes as string);
      }
      return;
    }
    if (type === 'terminal-tap') {
      this.onTap();
      return;
    }
    if (type === 'selection') {
      const selected: Object = record['text'];
      if (typeof selected === 'string' && (selected as string).length > 0) {
        const value: string = selected as string;
        this.onSelection(value);
        try {
          const data = pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, value);
          pasteboard.getSystemPasteboard().setData(data).then((): void => {
            this.toast(AppI18n.text('terminal_copied'));
          }).catch((): void => {
            this.toast(AppI18n.text('terminal_copy_failed'));
          });
        } catch (error) {
          this.toast(AppI18n.text('terminal_copy_failed'));
        }
      }
      return;
    }
    if (type === 'error') {
      const message: Object = record['message'];
      this.onEngineError(typeof message === 'string' ? message as string : 'terminal engine error');
    }
  }

  build() {
    Web({ src: $rawfile('terminal/index.html'), controller: this.webController })
      .width('100%')
      .height('100%')
      .backgroundColor('#1a1b26')
      .darkMode(WebDarkMode.Off)
      .javaScriptProxy({
        object: this.bridge,
        name: 'orcaTerminal',
        methodList: ['post'],
        controller: this.webController
      })
      .onAreaChange((oldValue: Area, newValue: Area): void => {
        this.widthVp = parseFloat(newValue.width.toString());
        this.heightVp = parseFloat(newValue.height.toString());
        if (this.controller !== null) {
          this.controller.setFrame(this.widthVp, this.heightVp);
          this.controller.setMetrics(this.cellWidth, this.cellHeight, this.widthVp, this.heightVp);
        }
        this.sendResize();
      })

  }
}
