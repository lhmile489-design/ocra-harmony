/**
 * M3-03 设置首页（B1-15）与外观/语言（B1-16）。
 * 设置项按设计稿分组；M3-04/M3-05 页面未接入的入口先提示后续版本。
 */
import { bundleManager, common } from '@kit.AbilityKit';
import { promptAction } from '@kit.ArkUI';
import { AppI18n } from '../../core/i18n/AppI18n';
import { AppAppearance, AppTheme, UsagePercentageDisplay } from '../../core/settings/AppAppearance';
import BuildProfile from 'BuildProfile';

@ComponentV2
export struct SettingsContent {
  @Param pathStack: NavPathStack = new NavPathStack();
  @Local appearanceLabel: string = '';
  @Local aboutVersion: string = '';
  @Local languageTick: number = 0;
  private appearanceUnsubscribe: (() => void) | null = null;
  private languageUnsubscribe: (() => void) | null = null;

  aboutToAppear(): void {
    this.refreshAppearance();
    this.appearanceUnsubscribe = AppAppearance.subscribe((): void => {
      this.refreshAppearance();
    });
    this.languageUnsubscribe = AppI18n.subscribe((): void => {
      this.languageTick++;
      this.refreshAppearance();
    });
    this.loadVersion();
  }

  aboutToDisappear(): void {
    if (this.appearanceUnsubscribe !== null) {
      this.appearanceUnsubscribe();
      this.appearanceUnsubscribe = null;
    }
    if (this.languageUnsubscribe !== null) {
      this.languageUnsubscribe();
      this.languageUnsubscribe = null;
    }
  }

  private refreshAppearance(): void {
    const theme: AppTheme = AppAppearance.getTheme();
    this.appearanceLabel = theme === 'light'
      ? AppI18n.text('settings_theme_light')
      : theme === 'dark'
        ? AppI18n.text('settings_theme_dark')
        : AppI18n.text('settings_theme_system');
  }

  private async loadVersion(): Promise<void> {
    try {
      const info: bundleManager.BundleInfo = await bundleManager.getBundleInfoForSelf(
        bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT
      );
      this.aboutVersion = `v${info.versionName} (${info.versionCode})`;
    } catch (error) {
      this.aboutVersion = 'v?.?.?';
    }
  }

  private toast(message: string): void {
    try {
      promptAction.showToast({ message: message, duration: 1500 });
    } catch (error) {
      // Toast 失败不阻断设置。
    }
  }

  private openExternal(url: string): void {
    const context = getContext(this) as common.UIAbilityContext;
    context.openLink(url).catch((): void => {
      this.toast(AppI18n.text('settings_link_failed'));
    });
  }

  @Builder
  row(icon: Resource, label: string, value: string, action: () => void) {
    Row({ space: 12 }) {
      SymbolGlyph(icon)
        .fontSize(20)
        .fontColor([$r('app.color.text_secondary')])
        .width(28)
      Text(label)
        .fontSize($r('app.float.text_body_size'))
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)
      if (value.length > 0) {
        Text(value)
          .fontSize($r('app.float.text_body_small_size'))
          .fontColor($r('app.color.text_muted'))
      }
      SymbolGlyph($r('sys.symbol.chevron_right'))
        .fontSize(16)
        .fontColor([$r('app.color.text_muted')])
    }
    .width('100%')
    .height(56)
    .padding({ left: 16, right: 16 })
    .onClick(action)
  }

  @Builder
  imageRow(icon: Resource, label: string, value: string, action: () => void) {
    Row({ space: 12 }) {
      Image(icon)
        .width(20)
        .height(20)
        .objectFit(ImageFit.Contain)
      Text(label)
        .fontSize($r('app.float.text_body_size'))
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)
      if (value.length > 0) {
        Text(value)
          .fontSize($r('app.float.text_body_small_size'))
          .fontColor($r('app.color.text_muted'))
      }
      SymbolGlyph($r('sys.symbol.chevron_right'))
        .fontSize(16)
        .fontColor([$r('app.color.text_muted')])
    }
    .width('100%')
    .height(56)
    .padding({ left: 16, right: 16 })
    .onClick(action)
  }

  @Builder
  externalImageRow(icon: Resource, label: string, action: () => void) {
    Row({ space: 12 }) {
      Image(icon)
        .width(20)
        .height(20)
        .objectFit(ImageFit.Contain)
      Text(label)
        .fontSize($r('app.float.text_body_size'))
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)
      SymbolGlyph($r('sys.symbol.arrow_up_right'))
        .fontSize(16)
        .fontColor([$r('app.color.text_muted')])
    }
    .width('100%')
    .height(56)
    .padding({ left: 16, right: 16 })
    .onClick(action)
  }

  @Builder
  externalRow(icon: Resource, label: string, action: () => void) {
    Row({ space: 12 }) {
      SymbolGlyph(icon)
        .fontSize(20)
        .fontColor([$r('app.color.text_secondary')])
        .width(28)
      Text(label)
        .fontSize($r('app.float.text_body_size'))
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)
      SymbolGlyph($r('sys.symbol.arrow_up_right'))
        .fontSize(16)
        .fontColor([$r('app.color.text_muted')])
    }
    .width('100%')
    .height(56)
    .padding({ left: 16, right: 16 })
    .onClick(action)
  }

  @Builder
  group() {
    Column() {
      this.row($r('sys.symbol.sun_max'), AppI18n.text('settings_appearance'), this.appearanceLabel, () => {
        this.pathStack.pushPath({ name: 'Appearance' });
      })
      Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 56 })
      this.row($r('sys.symbol.bell'), AppI18n.text('settings_notifications'), '', () => {
        this.pathStack.pushPath({ name: 'NotificationSettings' });
      })
      Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 56 })
      this.row($r('sys.symbol.mic'), AppI18n.text('settings_voice'), '', () => {
        this.toast(AppI18n.text('settings_coming_soon'));
      })
    }
    .width('100%')
    .backgroundColor($r('app.color.bg_panel'))
    .borderRadius($r('app.float.radius_surface'))
  }

  @Builder
  surfacesGroup() {
    Column() {
      this.imageRow($r('app.media.ic_task'), AppI18n.text('settings_terminal'), '', () => {
        this.pathStack.pushPath({ name: 'TerminalSettings' });
      })
      Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 56 })
      this.row($r('sys.symbol.message'), AppI18n.text('settings_chat'), '', () => {
        this.toast(AppI18n.text('settings_coming_soon'));
      })
      Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 56 })
      this.imageRow($r('app.media.ic_wifi'), AppI18n.text('settings_browser'), '', () => {
        this.toast(AppI18n.text('settings_coming_soon'));
      })
    }
    .width('100%')
    .backgroundColor($r('app.color.bg_panel'))
    .borderRadius($r('app.float.radius_surface'))
  }

  @Builder
  helpGroup() {
    Column() {
      this.imageRow($r('app.media.ic_settings'), AppI18n.text('settings_troubleshoot'), '', () => {
        this.pathStack.pushPath({ name: 'Troubleshoot' });
      })
      Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 56 })
      this.imageRow($r('app.media.ic_alert_circle'), AppI18n.text('settings_about'), this.aboutVersion, () => {
        this.pathStack.pushPath({ name: 'About' });
      })
      Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 56 })
      this.externalImageRow($r('app.media.ic_alert_circle'), AppI18n.text('settings_privacy'), () => {
        this.openExternal('https://orca.dev/privacy');
      })
      Divider().strokeWidth(0.5).color($r('app.color.border_subtle')).margin({ left: 56 })
      this.externalImageRow($r('app.media.ic_settings'), AppI18n.text('settings_support'), () => {
        this.openExternal('https://github.com/stablyai/orca/issues');
      })
    }
    .width('100%')
    .backgroundColor($r('app.color.bg_panel'))
    .borderRadius($r('app.float.radius_surface'))
    .gesture(LongPressGesture().onAction((): void => {
      if (!BuildProfile.DEBUG) {
        return;
      }
      this.pathStack.pushPath({ name: 'DevTools' });
    }))
  }

  build() {
    NavDestination() {
      Scroll() {
        Column({ space: 16 }) {
          this.group()
          this.surfacesGroup()
          this.helpGroup()
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 16, bottom: 32 })
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
      .backgroundColor($r('app.color.bg_base'))
    }
    .title(AppI18n.text('settings_title'))
    .backgroundColor($r('app.color.bg_base'))
  }
}

class LanguageOption {
  value: string = '';
  label: string = '';
}

@ComponentV2
export struct AppearanceContent {
  @Param pathStack: NavPathStack = new NavPathStack();
  @Local themeIndex: number = 0;
  @Local usage: UsagePercentageDisplay = 'used';
  @Local currentLanguage: string = 'system';
  @Local languageTick: number = 0;

  aboutToAppear(): void {
    this.themeIndex = this.themeIndexOf(AppAppearance.getTheme());
    this.usage = AppAppearance.getUsage();
    this.currentLanguage = AppI18n.getLanguage();
  }

  private toast(message: string): void {
    try {
      promptAction.showToast({ message: message, duration: 1500 });
    } catch (error) {
      // Toast 失败不阻断外观页。
    }
  }

  private systemLanguageName(): string {
    const language: string = AppI18n.resolvedLanguage();
    return language.toLowerCase().startsWith('zh') ? '简体中文'
      : language.toLowerCase().startsWith('en') ? 'English' : language;
  }

  private languageLabel(value: string): string {
    if (value === 'system') {
      return AppI18n.text('settings_language_system_current', this.systemLanguageName());
    }
    return value === 'en_US' ? 'English' : '简体中文';
  }

  private languageOptions(): LanguageOption[] {
    const options: LanguageOption[] = [];
    const system = new LanguageOption();
    system.value = 'system';
    system.label = this.languageLabel('system');
    const en = new LanguageOption();
    en.value = 'en_US';
    en.label = 'English';
    const zh = new LanguageOption();
    zh.value = 'zh_CN';
    zh.label = '简体中文';
    options.push(system, en, zh);
    return options;
  }

  private themeIndexOf(theme: AppTheme): number {
    return theme === 'light' ? 1 : theme === 'dark' ? 2 : 0;
  }

  private themeAt(index: number): AppTheme {
    return index === 1 ? 'light' : index === 2 ? 'dark' : 'system';
  }

  private async chooseTheme(index: number): Promise<void> {
    this.themeIndex = index;
    await AppAppearance.setTheme(getContext(this) as common.Context, this.themeAt(index));
    this.themeIndex = this.themeIndexOf(AppAppearance.getTheme());
  }

  private async chooseLanguage(language: string): Promise<void> {
    this.currentLanguage = language;
    await AppI18n.setLanguage(getContext(this) as common.Context, language as 'system' | 'zh_CN' | 'en_US');
    this.languageTick++;
  }

  private async chooseUsage(usage: UsagePercentageDisplay): Promise<void> {
    this.usage = usage;
    await AppAppearance.setUsage(getContext(this) as common.Context, usage);
  }

  @Builder
  segment(label: string, selected: boolean, action: () => void) {
    Text(label)
      .fontSize($r('app.float.text_body_size'))
      .fontWeight(selected ? 600 : 400)
      .fontColor($r('app.color.text_primary'))
      .height(36)
      .layoutWeight(1)
      .textAlign(TextAlign.Center)
      .borderRadius($r('app.float.radius_control'))
      .backgroundColor(selected ? $r('app.color.bg_raised') : Color.Transparent)
      .onClick(action)
  }

  @Builder
  languageRow(option: LanguageOption) {
    Row() {
      Text(option.label)
        .fontSize($r('app.float.text_body_size'))
        .fontColor($r('app.color.text_primary'))
        .layoutWeight(1)
      if (this.currentLanguage === option.value) {
        SymbolGlyph($r('sys.symbol.checkmark'))
          .fontSize(18)
          .fontColor([$r('app.color.accent_blue')])
      }
    }
    .width('100%')
    .height(52)
    .padding({ left: 16, right: 16 })
    .onClick(() => {
      this.chooseLanguage(option.value);
    })
  }

  build() {
    NavDestination() {
      Scroll() {
        Column({ space: 16 }) {
          Column({ space: 8 }) {
            Text(AppI18n.text('settings_theme'))
              .fontSize($r('app.float.text_body_small_size'))
              .fontColor($r('app.color.text_secondary'))
              .width('100%')
            Row({ space: 4 }) {
              ForEach([0, 1, 2], (index: number) => {
                this.segment(
                  index === 0 ? AppI18n.text('settings_theme_system')
                    : index === 1 ? AppI18n.text('settings_theme_light')
                      : AppI18n.text('settings_theme_dark'),
                  this.themeIndex === index,
                  () => {
                    this.chooseTheme(index);
                  }
                )
              }, (index: number) => `${index}-${this.themeIndex}-${this.languageTick}`)
            }
            .width('100%')
            .padding(4)
            .backgroundColor($r('app.color.bg_panel'))
            .borderRadius($r('app.float.radius_surface'))
            Text(AppI18n.text('settings_theme_hint'))
              .fontSize($r('app.float.text_body_small_size'))
              .fontColor($r('app.color.text_muted'))
              .width('100%')
          }

          Column({ space: 8 }) {
            Text(AppI18n.text('settings_language'))
              .fontSize($r('app.float.text_body_small_size'))
              .fontColor($r('app.color.text_secondary'))
              .width('100%')
            Column() {
              ForEach(this.languageOptions(), (option: LanguageOption) => {
                this.languageRow(option)
              }, (option: LanguageOption) => `${option.value}-${this.languageTick}`)
            }
            .width('100%')
            .backgroundColor($r('app.color.bg_panel'))
            .borderRadius($r('app.float.radius_surface'))
            Text(AppI18n.text('settings_language_hint'))
              .fontSize($r('app.float.text_body_small_size'))
              .fontColor($r('app.color.text_muted'))
              .width('100%')
          }

          Column({ space: 8 }) {
            Text(AppI18n.text('settings_usage'))
              .fontSize($r('app.float.text_body_small_size'))
              .fontColor($r('app.color.text_secondary'))
              .width('100%')
            Row({ space: 4 }) {
              ForEach([0, 1], (index: number) => {
                this.segment(
                  index === 0 ? AppI18n.text('settings_usage_used') : AppI18n.text('settings_usage_remaining'),
                  index === 0 ? this.usage === 'used' : this.usage === 'remaining',
                  () => {
                    this.chooseUsage(index === 0 ? 'used' : 'remaining');
                  }
                )
              }, (index: number) => `${index}-${this.usage}-${this.languageTick}`)
            }
            .width('100%')
            .padding(4)
            .backgroundColor($r('app.color.bg_panel'))
            .borderRadius($r('app.float.radius_surface'))
          }
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 16, bottom: 32 })
      }
      .width('100%')
      .height('100%')
      .scrollBar(BarState.Off)
      .backgroundColor($r('app.color.bg_base'))
    }
    .title(AppI18n.text('settings_appearance'))
    .backgroundColor($r('app.color.bg_base'))
  }
}
