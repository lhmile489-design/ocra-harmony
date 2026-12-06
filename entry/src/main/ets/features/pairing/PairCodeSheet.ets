/**
 * B1-03 粘贴配对码半模态（M1-03）。
 * 设计依据：docs/design/B1-03-pair-code-*-spec.png；DESIGN.md 第 5、8、9 节。
 * 保存 = 解析配对码并直连配对；成功后由首页进入首次引导。
 */
import { AppI18n } from '../../core/i18n/AppI18n';
import { common } from '@kit.AbilityKit';
import { getPairingRuntime } from './PairingRuntime';
import { pairingIntake } from './PairingIntake';
import { PairingOffer, parsePairingCode } from './PairingOffer';
import { offerErrorMessage, pairingFailureMessage } from './PairingMessages';
import { PairingResult } from './PairingService';

@ComponentV2
export struct PairCodeSheet {
  @Event onCancel: () => void = () => {};
  @Event onPaired: (result: PairingResult) => void = (result: PairingResult) => {};
  @Local code: string = '';
  @Local busy: boolean = false;
  @Local error: string = '';

  private async save(): Promise<void> {
    if (this.busy) {
      return;
    }
    const parsed = parsePairingCode(this.code);
    const offer: PairingOffer | null = parsed.offer;
    if (offer === null) {
      this.error = offerErrorMessage(parsed.error);
      return;
    }
    this.busy = true;
    this.error = '';
    try {
      const runtime = await getPairingRuntime(getContext(this) as common.Context);
      const result: PairingResult = await runtime.service.pair(offer);
      pairingIntake.notifyPaired(result.hostId);
      this.busy = false;
      this.onPaired(result);
    } catch (error) {
      this.busy = false;
      this.error = pairingFailureMessage(error as Error);
    }
  }

  build() {
    Column() {
      Row()
        .width(36)
        .height(5)
        .borderRadius($r('app.float.radius_pill'))
        .backgroundColor($r('app.color.text_muted'))
        .opacity(0.35)
        .alignSelf(ItemAlign.Center)
        .margin({ top: 8 })

      Row() {
        Text(AppI18n.text('m3_024'))
          .fontSize($r('app.float.text_body_large_size'))
          .fontWeight(500)
          .fontColor($r('app.color.text_primary'))
          .opacity(this.busy ? 0.4 : 1)
          .onClick(() => {
            if (!this.busy) {
              this.onCancel();
            }
          })

        Blank()

        Text(AppI18n.text('m3_034'))
          .fontSize($r('app.float.text_title_size'))
          .fontWeight(600)
          .fontColor($r('app.color.text_primary'))

        Blank()

        Row({ space: 6 }) {
          if (this.busy) {
            LoadingProgress()
              .width(16)
              .height(16)
              .color($r('app.color.text_primary'))
          }
          Text(AppI18n.text('m3_078'))
            .fontSize($r('app.float.text_body_large_size'))
            .fontWeight(600)
            .fontColor($r('app.color.text_primary'))
        }
        .opacity(this.code.trim().length === 0 || this.busy ? 0.4 : 1)
        .onClick(() => {
          if (this.code.trim().length > 0 && !this.busy) {
            this.save();
          }
        })
      }
      .width('100%')
      .height(52)
      .padding({ left: 16, right: 16 })

      TextInput({ text: this.code, placeholder: AppI18n.text('m3_079') })
        .width('100%')
        .height(48)
        .padding({ left: 14, right: 14 })
        .fontSize($r('app.float.text_body_size'))
        .fontColor($r('app.color.text_primary'))
        .placeholderColor($r('app.color.text_muted'))
        .backgroundColor($r('app.color.bg_base'))
        .border({ width: 1, color: $r('app.color.input_border') })
        .borderRadius($r('app.float.radius_control'))
        .enabled(!this.busy)
        .onChange((value: string) => {
          this.code = value;
          this.error = '';
        })

      Text(AppI18n.text('m3_080'))
        .width('100%')
        .fontSize($r('app.float.text_body_small_size'))
        .fontColor($r('app.color.text_secondary'))
        .margin({ top: 10 })

      if (this.error.length > 0) {
        Text(this.error)
          .width('100%')
          .fontSize($r('app.float.text_body_small_size'))
          .fontColor($r('app.color.status_red'))
          .margin({ top: 8 })
      }
    }
    .width('100%')
    .height(300)
    .padding({ left: 16, right: 16 })
    .backgroundColor($r('app.color.sheet_surface'))
    .alignItems(HorizontalAlign.Start)
  }
}
