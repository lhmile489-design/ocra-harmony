/**
 * B1-06 底部 Tab 图标（Android home-tab-icons 的 SVG 路径移植）。
 * 选中/未选中与浅色/深色由资源目录限定符选择，避免在 HdsTabs 自定义 Tab 内缩放 Shape。
 */
@ComponentV2
export struct OrcaTabIcon {
  @Param kind: string = 'feed';
  @Param active: boolean = false;

  private iconResource(): Resource {
    if (this.kind === 'bots') {
      return this.active ? $r('app.media.tab_bots_active') : $r('app.media.tab_bots_idle');
    }
    if (this.kind === 'agents') {
      return this.active ? $r('app.media.tab_agents_active') : $r('app.media.tab_agents_idle');
    }
    if (this.kind === 'usage') {
      return this.active ? $r('app.media.tab_usage_active') : $r('app.media.tab_usage_idle');
    }
    if (this.kind === 'automations') {
      return this.active
        ? $r('app.media.tab_automations_active')
        : $r('app.media.tab_automations_idle');
    }
    return this.active ? $r('app.media.tab_feed_active') : $r('app.media.tab_feed_idle');
  }

  build() {
    Image(this.iconResource())
      .width(this.kind === 'bots' ? 28 : 24)
      .height(this.kind === 'bots' ? 28 : 24)
      .objectFit(ImageFit.Contain)
  }
}
