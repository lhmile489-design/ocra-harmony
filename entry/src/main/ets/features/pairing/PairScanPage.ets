/**
 * B1-04 扫码配对（M1-04）。
 * 自定义相机预览使用 Scan Kit customScan + XComponent；扫描结果交给 B1-05 配对确认，
 * 不在扫码页静默绑定主机。设计依据：docs/design/B1-04-pair-scan-*-spec.png。
 */
import { AppI18n } from '../../core/i18n/AppI18n';
import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { display, window } from '@kit.ArkUI';
import { customScan, scanBarcode, scanCore } from '@kit.ScanKit';
import { PairCodeSheet } from './PairCodeSheet';
import { PairConfirmParam } from './PairConfirmPage';
import { getPairingRuntime } from './PairingRuntime';
import { PairingResult } from './PairingService';
import { hasCameraPermission, requestCameraOnSetting, requestCameraPermission } from './CameraPermission';
import { SessionViewPreference } from '../onboarding/SessionViewPreference';

enum ScanPhase {
  LOADING = 'loading',
  SCANNING = 'scanning',
  DENIED = 'denied',
  ERROR = 'error'
}

@ComponentV2
export struct PairScanContent {
  @Param pathStack: NavPathStack = new NavPathStack();
  @Local phase: ScanPhase = ScanPhase.LOADING;
  @Local errorText: string = '';
  @Local pasteVisible: boolean = false;
  private xController: XComponentController = new XComponentController();
  private surfaceId: string = '';
  private started: boolean = false;
  private released: boolean = false;
  private handled: boolean = false;
  private disposed: boolean = false;

  aboutToAppear(): void {
    this.setScanStatusBar();
    this.prepare();
  }

  aboutToDisappear(): void {
    this.disposed = true;
    this.releaseScan();
    this.restoreStatusBar();
  }

  private async prepare(): Promise<void> {
    const context = getContext(this) as common.UIAbilityContext;
    try {
      const granted: boolean = await hasCameraPermission(context);
      if (granted) {
        this.phase = ScanPhase.SCANNING;
        return;
      }
      const requested: boolean = await requestCameraPermission(context);
      if (this.disposed) {
        return;
      }
      if (requested) {
        this.phase = ScanPhase.SCANNING;
      } else {
        this.phase = ScanPhase.DENIED;
        this.restoreStatusBar();
      }
    } catch (error) {
      this.phase = ScanPhase.DENIED;
      this.restoreStatusBar();
    }
  }

  private async retryPermission(): Promise<void> {
    this.phase = ScanPhase.LOADING;
    this.setScanStatusBar();
    const context = getContext(this) as common.UIAbilityContext;
    let granted: boolean = await requestCameraOnSetting(context);
    if (!granted && !this.disposed) {
      granted = await requestCameraPermission(context);
    }
    if (this.disposed) {
      return;
    }
    if (granted) {
      this.phase = ScanPhase.SCANNING;
    } else {
      this.phase = ScanPhase.DENIED;
      this.restoreStatusBar();
    }
  }

  private retryScan(): void {
    this.errorText = '';
    this.started = false;
    this.released = false;
    this.handled = false;
    this.surfaceId = '';
    this.phase = ScanPhase.LOADING;
    this.setScanStatusBar();
    this.prepare();
  }

  private startScanning(): void {
    if (this.phase !== ScanPhase.SCANNING || this.started || this.released ||
      this.surfaceId.length === 0 || this.disposed) {
      return;
    }
    if (!canIUse('SystemCapability.Multimedia.Scan.ScanBarcode')) {
      this.failScan(AppI18n.text('m3_089'));
      return;
    }
    this.started = true;
    try {
      const options: scanBarcode.ScanOptions = {
        scanTypes: [scanCore.ScanType.QR_CODE],
        enableMultiMode: false,
        enableAlbum: false
      };
      customScan.init(options);
      const info = display.getDefaultDisplaySync();
      const viewControl: customScan.ViewControl = {
        width: this.getUIContext().px2vp(info.width),
        height: this.getUIContext().px2vp(info.height),
        surfaceId: this.surfaceId
      };
      customScan.start(viewControl).then((results: Array<scanBarcode.ScanResult>): void => {
        if (this.disposed || this.handled || results.length === 0) {
          return;
        }
        const value: string = results[0].originalValue;
        if (value.length === 0) {
          this.failScan(AppI18n.text('m3_090'));
          return;
        }
        this.handled = true;
        this.releaseScan();
        this.restoreStatusBar();
        this.pathStack.pushPath({
          name: 'PairConfirm',
          param: new PairConfirmParam(value)
        });
      }).catch((error: Error): void => {
        this.failScan(AppI18n.text('m3_091'));
      });
    } catch (error) {
      this.failScan(AppI18n.text('m3_091'));
    }
  }

  private failScan(message: string): void {
    if (this.disposed) {
      return;
    }
    this.errorText = message;
    this.phase = ScanPhase.ERROR;
    this.started = false;
    this.releaseScan();
    this.restoreStatusBar();
  }

  private async releaseScan(): Promise<void> {
    if (this.released) {
      return;
    }
    this.released = true;
    try {
      await customScan.stop();
    } catch (error) {
      // 未启动或已停止时忽略。
    }
    try {
      await customScan.release();
    } catch (error) {
      // 未初始化时忽略。
    }
  }

  private async applySystemBars(contentColor: string, backgroundColor: string): Promise<void> {
    try {
      const win = await window.getLastWindow(getContext(this) as common.UIAbilityContext);
      await win.setWindowSystemBarProperties({
        statusBarColor: backgroundColor,
        statusBarContentColor: contentColor,
        navigationBarColor: backgroundColor
      });
    } catch (error) {
      // 系统栏设置失败不阻断扫码。
    }
  }

  private setScanStatusBar(): void {
    this.applySystemBars('#FFFFFF', '#000000');
  }

  private restoreStatusBar(): void {
    const context = getContext(this) as common.UIAbilityContext;
    const dark: boolean =
      context.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    if (dark) {
      this.applySystemBars('#FFFFFF', '#0A0A0A');
    } else {
      this.applySystemBars('#000000', '#FFFFFF');
    }
  }

  private async continueAfterPaste(result: PairingResult): Promise<void> {
    this.pasteVisible = false;
    this.restoreStatusBar();
    try {
      const runtime = await getPairingRuntime(getContext(this) as common.Context);
      const preference = new SessionViewPreference(runtime.kv);
      if (await preference.hasStored()) {
        this.pathStack.clear();
      } else {
        this.pathStack.pushPath({ name: 'Onboarding' });
      }
    } catch (error) {
      this.pathStack.pushPath({ name: 'Onboarding' });
    }
  }

  @Builder
  scanHeader() {
    Stack({ alignContent: Alignment.Center }) {
      Row() {
        Stack({ alignContent: Alignment.Center }) {
          SymbolGlyph($r('sys.symbol.chevron_left'))
            .fontSize(20)
            .fontColor([Color.White])
        }
        .width(40)
        .height(40)
        .borderRadius($r('app.float.radius_pill'))
        .backgroundColor('#66000000')
        .onClick(() => {
          this.pathStack.pop();
        })
        Blank()
      }
      .width('100%')

      Text(AppI18n.text('m3_033'))
        .fontSize($r('app.float.text_title_size'))
        .fontWeight(600)
        .fontColor(Color.White)
    }
    .width('100%')
    .height(56)
  }

  @Builder
  lightHeader(withTitle: boolean) {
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

      if (withTitle) {
        Text(AppI18n.text('m3_033'))
          .fontSize($r('app.float.text_title_size'))
          .fontWeight(600)
          .fontColor($r('app.color.text_primary'))
      }
      Blank()
    }
    .width('100%')
    .height(56)
  }

  @Builder
  scanningView() {
    Stack() {
      XComponent({ type: XComponentType.SURFACE, controller: this.xController })
        .width('100%')
        .height('100%')
        .onLoad(() => {
          this.surfaceId = this.xController.getXComponentSurfaceId();
          this.startScanning();
        })

      Column() {
        this.scanHeader()

        Column() {
          Image($r('app.media.scan_frame'))
            .width(223)
            .height(223)
            .objectFit(ImageFit.Contain)
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
        .alignItems(HorizontalAlign.Center)

        Text(AppI18n.text('m3_092'))
          .fontSize($r('app.float.text_body_size'))
          .fontColor(Color.White)
          .textAlign(TextAlign.Center)

        Button() {
          Row({ space: 8 }) {
            Image($r('app.media.ic_clipboard_scan'))
              .width(18)
              .height(18)
              .objectFit(ImageFit.Contain)
            Text(AppI18n.text('m3_034'))
              .fontSize($r('app.float.text_body_size'))
              .fontWeight(500)
              .fontColor('#0a0a0a')
          }
        }
        .height(44)
        .padding({ left: 20, right: 20 })
        .margin({ top: 16 })
        .backgroundColor('#CCFFFFFF')
        .borderRadius($r('app.float.radius_pill'))
        .onClick(() => {
          this.pasteVisible = true;
        })
      }
      .width('100%')
      .height('100%')
      .padding({ left: 16, right: 16, top: 12, bottom: 28 })
      .backgroundColor('#33000000')
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Black)
  }

  @Builder
  loadingView() {
    Stack() {
      Column() {
        this.scanHeader()
        Column() {
          LoadingProgress()
            .width(32)
            .height(32)
            .color(Color.White)
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      }
      .width('100%')
      .height('100%')
      .padding({ left: 16, right: 16, top: 12 })
    }
    .width('100%')
    .height('100%')
    .backgroundColor(Color.Black)
  }

  @Builder
  emptyView() {
    Column() {
      this.lightHeader(true)

      Column({ space: 8 }) {
        Image($r('app.media.ic_camera_off'))
          .width(24)
          .height(24)
          .objectFit(ImageFit.Contain)
        Text(AppI18n.text('m3_093'))
          .fontSize($r('app.float.text_title_size'))
          .fontWeight(600)
          .fontColor($r('app.color.text_primary'))
          .margin({ top: 8 })
        Text(AppI18n.text('m3_094'))
          .fontSize($r('app.float.text_body_size'))
          .fontColor($r('app.color.text_secondary'))
          .textAlign(TextAlign.Center)
        Row({ space: 8 }) {
          Button(AppI18n.text('m3_034'))
            .height(44)
            .padding({ left: 20, right: 20 })
            .fontSize($r('app.float.text_body_size'))
            .fontWeight(600)
            .fontColor($r('app.color.text_primary'))
            .backgroundColor($r('app.color.bg_raised'))
            .borderRadius($r('app.float.radius_control'))
            .onClick(() => {
              this.pasteVisible = true;
            })
          Button(AppI18n.text('m3_095'))
            .height(44)
            .padding({ left: 20, right: 20 })
            .fontSize($r('app.float.text_body_size'))
            .fontWeight(600)
            .fontColor($r('app.color.text_primary'))
            .backgroundColor($r('app.color.bg_raised'))
            .borderRadius($r('app.float.radius_control'))
            .onClick(() => {
              this.retryPermission();
            })
        }
        .margin({ top: 12 })
      }
      .width('100%')
      .layoutWeight(1)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
    }
    .width('100%')
    .height('100%')
    .padding({ left: 16, right: 16, top: 12 })
    .backgroundColor($r('app.color.bg_base'))
  }

  @Builder
  errorView() {
    Column() {
      this.lightHeader(false)

      Column({ space: 8 }) {
        Image($r('app.media.ic_alert_circle'))
          .width(24)
          .height(24)
          .objectFit(ImageFit.Contain)
        Text(AppI18n.text('m3_096'))
          .fontSize($r('app.float.text_title_size'))
          .fontWeight(600)
          .fontColor($r('app.color.text_primary'))
          .margin({ top: 8 })
        Text(this.errorText.length > 0 ? this.errorText : AppI18n.text('m3_097'))
          .fontSize($r('app.float.text_body_size'))
          .fontColor($r('app.color.text_secondary'))
          .textAlign(TextAlign.Center)
          .constraintSize({ maxWidth: 280 })
        Row({ space: 8 }) {
          Button(AppI18n.text('m3_034'))
            .height(44)
            .padding({ left: 20, right: 20 })
            .fontSize($r('app.float.text_body_size'))
            .fontWeight(600)
            .fontColor($r('app.color.text_primary'))
            .backgroundColor($r('app.color.bg_raised'))
            .borderRadius($r('app.float.radius_control'))
            .onClick(() => {
              this.pasteVisible = true;
            })
          Button(AppI18n.text('m3_029'))
            .height(44)
            .padding({ left: 20, right: 20 })
            .fontSize($r('app.float.text_body_size'))
            .fontWeight(600)
            .fontColor($r('app.color.text_primary'))
            .backgroundColor($r('app.color.bg_raised'))
            .borderRadius($r('app.float.radius_control'))
            .onClick(() => {
              this.retryScan();
            })
        }
        .margin({ top: 12 })
      }
      .width('100%')
      .layoutWeight(1)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)
    }
    .width('100%')
    .height('100%')
    .padding({ left: 16, right: 16, top: 12 })
    .backgroundColor($r('app.color.bg_base'))
  }

  @Builder
  pasteSheet() {
    PairCodeSheet({
      onCancel: () => {
        this.pasteVisible = false;
      },
      onPaired: (result: PairingResult) => {
        this.continueAfterPaste(result);
      }
    })
  }

  build() {
    NavDestination() {
      Stack() {
        if (this.phase === ScanPhase.LOADING) {
          this.loadingView()
        } else if (this.phase === ScanPhase.SCANNING) {
          this.scanningView()
        } else if (this.phase === ScanPhase.DENIED) {
          this.emptyView()
        } else {
          this.errorView()
        }
      }
      .width('100%')
      .height('100%')
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.TOP, SafeAreaEdge.BOTTOM])
      .bindSheet(this.pasteVisible, this.pasteSheet(), {
        height: 300,
        showClose: false,
        dragBar: false,
        backgroundColor: Color.Transparent,
        onDisappear: () => {
          this.pasteVisible = false;
        }
      })
    }
    .hideTitleBar(true)
    .onHidden(() => {
      this.releaseScan();
      this.restoreStatusBar();
    })
    .onShown(() => {
      if (this.phase === ScanPhase.SCANNING && !this.handled && !this.disposed) {
        this.released = false;
        this.started = false;
        this.setScanStatusBar();
        this.startScanning();
      }
    })
    .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
    .backgroundColor(this.phase === ScanPhase.SCANNING || this.phase === ScanPhase.LOADING
      ? Color.Black
      : $r('app.color.bg_base'))
  }
}
