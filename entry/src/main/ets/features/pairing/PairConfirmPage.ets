/**
 * B1-05 配对确认（M1-03）。
 * 深链接/扫码进入时先让用户确认，防止外部链接静默绑定未知主机。
 * 设计依据：docs/design/B1-05-pair-confirm-*-spec.png。
 */
import { AppI18n } from '../../core/i18n/AppI18n';
import { common } from '@kit.AbilityKit';
import { getPairingRuntime } from './PairingRuntime';
import { pairingIntake } from './PairingIntake';
import { PairingOffer, PairingOfferError, parsePairingCode } from './PairingOffer';
import { offerErrorMessage, pairingFailureBody, pairingFailureMessage } from './PairingMessages';
import { PairingResult } from './PairingService';
import { SessionViewPreference } from '../onboarding/SessionViewPreference';

export class PairConfirmParam {
  code: string = '';

  constructor(code: string) {
    this.code = code;
  }
}

enum PairConfirmPhase {
  LOADING = 'loading',
  READY = 'ready',
  SUBMITTING = 'submitting',
  EMPTY = 'empty',
  ERROR = 'error'
}

@ComponentV2
export struct PairConfirmContent {
  @Param code: string = '';
  @Param pathStack: NavPathStack = new NavPathStack();
  @Local phase: PairConfirmPhase = PairConfirmPhase.LOADING;
  @Local errorText: string = '';
  @Local errorBody: string = '';
  @Local showDetail: boolean = false;
  private offer: PairingOffer | null = null;

  aboutToAppear(): void {
    const raw: string = this.code;
    setTimeout((): void => {
      this.prepare(raw);
    }, 120);
  }

  private prepare(raw: string): void {
    if (raw.trim().length === 0) {
      this.phase = PairConfirmPhase.EMPTY;
      return;
    }
    const parsed = parsePairingCode(raw);
    const offer: PairingOffer | null = parsed.offer;
    if (offer === null) {
      if (parsed.error === PairingOfferError.EMPTY ||
        parsed.error === PairingOfferError.MISSING_CODE) {
        this.phase = PairConfirmPhase.EMPTY;
        return;
      }
      this.errorText = offerErrorMessage(parsed.error);
      this.errorBody = this.errorText;
      this.phase = PairConfirmPhase.ERROR;
      return;
    }
    this.offer = offer;
    this.phase = PairConfirmPhase.READY;
  }

  private async confirm(): Promise<void> {
    const offer: PairingOffer | null = this.offer;
    if (offer === null || this.phase === PairConfirmPhase.SUBMITTING) {
      return;
    }
    this.phase = PairConfirmPhase.SUBMITTING;
    this.showDetail = false;
    try {
      const runtime = await getPairingRuntime(getContext(this) as common.Context);
      const result: PairingResult = await runtime.service.pair(offer);
      pairingIntake.notifyPaired(result.hostId);
      const preference = new SessionViewPreference(runtime.kv);
      if (await preference.hasStored()) {
        this.pathStack.clear();
      } else {
        this.pathStack.pushPath({ name: 'Onboarding' });
      }
    } catch (error) {
      this.errorText = pairingFailureMessage(error as Error);
      this.errorBody = pairingFailureBody(error as Error);
      this.phase = PairConfirmPhase.ERROR;
    }
  }

  @Builder
  backBar() {
    Row() {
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
        this.pathStack.clear();
      })
      Blank()
    }
    .width('100%')
    .height(56)
  }

  @Builder
  centerMessage(icon: Resource | null, title: string, body: string) {
    Column({ space: 8 }) {
      if (icon !== null) {
        Image(icon)
          .width(24)
          .height(24)
          .objectFit(ImageFit.Contain)
      }
      Text(title)
        .fontSize($r('app.float.text_title_size'))
        .fontWeight(600)
        .fontColor($r('app.color.text_primary'))
        .margin({ top: 8 })
      Text(body)
        .fontSize($r('app.float.text_body_size'))
        .fontColor($r('app.color.text_secondary'))
        .textAlign(TextAlign.Center)
        .constraintSize({ maxWidth: 280 })
      if (this.showDetail && this.errorText.length > 0) {
        Text(this.errorText)
          .fontSize($r('app.float.text_body_small_size'))
          .fontColor($r('app.color.text_muted'))
          .textAlign(TextAlign.Center)
          .constraintSize({ maxWidth: 280 })
      }
    }
    .width('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  loadingView() {
    Column() {
      LoadingProgress()
        .width(32)
        .height(32)
        .color($r('app.color.text_secondary'))
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  submittingView() {
    Column({ space: 12 }) {
      LoadingProgress()
        .width(32)
        .height(32)
        .color($r('app.color.text_secondary'))
      Text(AppI18n.text('m3_081'))
        .fontSize($r('app.float.text_body_size'))
        .fontColor($r('app.color.text_secondary'))
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
  }

  @Builder
  failureView() {
    Column() {
      this.centerMessage($r('app.media.ic_alert_circle'), AppI18n.text('m3_082'),
        this.phase === PairConfirmPhase.EMPTY ? AppI18n.text('m3_083') : this.errorBody)
      if (this.phase === PairConfirmPhase.ERROR && this.errorText !== this.errorBody) {
        Text(AppI18n.text('m3_084'))
          .fontSize($r('app.float.text_body_size'))
          .fontColor($r('app.color.text_secondary'))
          .margin({ top: 12 })
          .onClick(() => {
            this.showDetail = !this.showDetail;
          })
      }
      Button(AppI18n.text('m3_085'))
        .height(44)
        .padding({ left: 20, right: 20 })
        .fontSize($r('app.float.text_body_size'))
        .fontWeight(600)
        .fontColor($r('app.color.text_primary'))
        .backgroundColor($r('app.color.bg_raised'))
        .borderRadius($r('app.float.radius_control'))
        .margin({ top: 20 })
        .onClick(() => {
          this.pathStack.clear();
        })
    }
    .width('100%')
    .height('100%')
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
  }

  @Builder
  readyView() {
    Column() {
      Column({ space: 8 }) {
        Image($r('app.media.ic_laptop'))
          .width(24)
          .height(24)
          .objectFit(ImageFit.Contain)
        Text(AppI18n.text('m3_086'))
          .fontSize($r('app.float.text_title_size'))
          .fontWeight(600)
          .fontColor($r('app.color.text_primary'))
          .margin({ top: 12 })
        Text(AppI18n.text('m3_087'))
          .fontSize($r('app.float.text_body_size'))
          .fontColor($r('app.color.text_secondary'))
          .textAlign(TextAlign.Center)
          .constraintSize({ maxWidth: 280 })
      }
      .width('100%')
      .layoutWeight(1)
      .justifyContent(FlexAlign.Center)
      .alignItems(HorizontalAlign.Center)

      Column({ space: 8 }) {
        Button() {
          Text(AppI18n.text('m3_088'))
            .fontSize($r('app.float.text_body_large_size'))
            .fontWeight(600)
            .fontColor($r('app.color.bg_base'))
        }
        .width('100%')
        .height(48)
        .backgroundColor($r('app.color.surface_bright'))
        .borderRadius($r('app.float.radius_control'))
        .onClick(() => {
          this.confirm();
        })

        Button() {
          Text(AppI18n.text('m3_024'))
            .fontSize($r('app.float.text_body_large_size'))
            .fontWeight(500)
            .fontColor($r('app.color.text_secondary'))
        }
        .width('100%')
        .height(44)
        .backgroundColor(Color.Transparent)
        .onClick(() => {
          this.pathStack.clear();
        })
      }
      .width('100%')
    }
    .width('100%')
    .height('100%')
  }

  build() {
    NavDestination() {
      Column() {
        this.backBar()

        if (this.phase === PairConfirmPhase.LOADING) {
          this.loadingView()
        } else if (this.phase === PairConfirmPhase.SUBMITTING) {
          this.submittingView()
        } else if (this.phase === PairConfirmPhase.READY) {
          this.readyView()
        } else {
          this.failureView()
        }
      }
      .width('100%')
      .height('100%')
      .padding({ left: 16, right: 16, top: 8, bottom: 80 })
      .backgroundColor($r('app.color.bg_base'))
    }
    .hideTitleBar(true)
    .backgroundColor($r('app.color.bg_base'))
  }
}
