import { HomeFrameContent } from '../features/home/HomeFrame';

/**
 * 应用入口：B1-06 首页框架。
 * 设计依据见 docs/design/B1-06-home-frame-*-spec.png；M1-02 只交付框架与状态稿。
 */
@Entry
@ComponentV2
struct Index {
  build() {
    Column() {
      HomeFrameContent()
    }
    .width('100%')
    .height('100%')
  }
}
