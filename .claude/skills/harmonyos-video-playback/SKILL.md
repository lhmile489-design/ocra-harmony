---
name: harmonyos-video-playback
description: >-
  HarmonyOS 视频播放开发技能。覆盖 AVPlayer 长视频（状态机管理、多格式源、字幕、倍速、后台播放）、
  ArkUI Video 组件短视频（Swiper 列表、前后台感知、手势加速）、视频水印、编码转换、画面比例裁剪等场景。
  触发：AVPlayer / Video组件 / 视频播放 / 视频水印 / 视频编码 / 倍速播放 / 后台播放 / 短视频列表
  场景：实现长视频播放器（含进度条/倍速/字幕/后台控制）、短视频上下滑列表、视频添加水印、视频编码格式转换、视频比例裁剪。
---

# harmonyos-video-playback

> HarmonyOS 视频播放专项技能。所有代码来自真实示例项目，标注来源。
> 与 `harmonyos-media-image` 的边界：输入是静态图/PixelMap → 用 `harmonyos-media-image`；输入是视频流/帧处理/AVPlayer → 用本技能。

## 何时加载（When to load）

- 当任务涉及 `media.AVPlayer` 或 ArkUI `Video` 组件的使用时加载。
- 当需要实现视频播放控制（播放/暂停/进度跳转/倍速/静音）时加载。
- 当需要视频添加水印、画面裁剪、格式转换等视频处理时加载。
- 当需要后台持续播放视频并支持锁屏控制时加载。

## 何时不加载 / 边界（Boundaries）

- 若任务是音频播放（无视频画面）→ 也可使用 AVPlayer，但关注音频焦点管理而非视频渲染。
- 若任务是静态图片处理（PixelMap 编辑、GIF 合成等）→ 用 `harmonyos-media-image`。
- 若任务是视频 UI 在多端适配（折叠屏/平板界面布局）→ 同时参考 `harmonyos-cross-device`。

---

## 核心用法

### 1. AVPlayer 状态机（必须掌握）

```
idle → [设置fdSrc/url] → initialized → [prepare()] → prepared → [play()] → playing
playing → [pause()] → paused → [play()] → playing
playing/paused → [onFinish/completed] → completed → [play()循环]
任意状态 → [error] → [reset()] → idle
资源释放 → [release()] → 实例销毁（不可复用）
```

**关键规则**：
- `surfaceId` 必须在 `initialized` 状态设置（在 `prepare()` 调用之前）
- 切换视频源必须先 `reset()`
- 使用完必须 `release()`

### 2. AVPlayer 初始化与状态管理

```typescript
// 来源：基于AVPlayer实现长视频播放/entry/src/main/ets/controller/AvPlayerController.ets

// 创建 AVPlayer 并注册回调
public async initAVPlayer(avPlayer: media.AVPlayer, source: VideoData, surfaceId: string) {
  this.avPlayer = avPlayer;
  this.surfaceID = surfaceId;
  this.setAVPlayerCallback();  // 注册所有事件监听

  // 设置媒体源（根据类型分支）
  switch (source.type) {
    case VideoDataType.RAW_FILE:
      let fd = await context.resourceManager.getRawFd(source.videoSrc);
      this.avPlayer.fdSrc = fd;
      break;
    case VideoDataType.URL:
      this.avPlayer.url = source.videoSrc;
      break;
    case VideoDataType.RAW_M3U8FILE:
      let m3u8Fd = await context.resourceManager.getRawFd(source.videoSrc);
      let fdUrl = `fd://${m3u8Fd.fd}?offset=${m3u8Fd.offset}&size=${m3u8Fd.length}`;
      let mediaSource = media.createMediaSourceWithUrl(fdUrl);
      mediaSource.setMimeType(media.AVMimeTypes.APPLICATION_M3U8);
      let strategy: media.PlaybackStrategy = { preferredBufferDuration: 20, showFirstFrameOnPrepare: true };
      await this.avPlayer.setMediaSource(mediaSource, strategy);
      break;
  }
}

// stateChange 回调处理各状态
this.avPlayer.on('stateChange', async (state) => {
  switch (state) {
    case 'initialized':
      this.avPlayer.surfaceId = this.surfaceID;  // 必须在这里设置
      await this.avPlayer.setPlaybackStrategy({ preferredBufferDuration: 20, showFirstFrameOnPrepare: true });
      this.avPlayer.prepare();
      break;
    case 'prepared':
      this.durationTime = this.avPlayer.duration;
      this.avPlayer.audioInterruptMode = audio.InterruptMode.SHARE_MODE;
      if (this.seekTime) this.avPlayer.seek(this.seekTime, media.SeekMode.SEEK_CLOSEST);
      break;
    case 'playing':
      this.isPlaying = true;
      break;
    case 'completed':
      this.videoPlay();  // 循环播放
      break;
  }
});
```

### 3. 音频焦点管理

```typescript
// 来源：基于AVPlayer实现长视频播放/entry/src/main/ets/controller/AvPlayerController.ets
this.avPlayer.on('audioInterrupt', async (interruptEvent: audio.InterruptEvent) => {
  if (interruptEvent.forceType === audio.InterruptForceType.INTERRUPT_FORCE) {
    switch (interruptEvent.hintType) {
      case audio.InterruptHint.INTERRUPT_HINT_PAUSE:
      case audio.InterruptHint.INTERRUPT_HINT_STOP:
        this.isPlaying = false;  // 更新 UI 状态
        break;
    }
  } else if (interruptEvent.forceType === audio.InterruptForceType.INTERRUPT_SHARE) {
    if (interruptEvent.hintType === audio.InterruptHint.INTERRUPT_HINT_RESUME) {
      this.videoPlay();  // 音频焦点恢复，恢复播放
    }
  }
});
```

### 4. 倍速播放

```typescript
// 来源：基于AVPlayer实现长视频播放/entry/src/main/ets/controller/AvPlayerController.ets
this.avPlayer.setSpeed(media.PlaybackSpeed.SPEED_FORWARD_1_00_X);   // 1x
this.avPlayer.setSpeed(media.PlaybackSpeed.SPEED_FORWARD_1_25_X);   // 1.25x
this.avPlayer.setSpeed(media.PlaybackSpeed.SPEED_FORWARD_1_75_X);   // 1.75x
this.avPlayer.setSpeed(media.PlaybackSpeed.SPEED_FORWARD_2_00_X);   // 2x
```

### 5. 字幕

```typescript
// 来源：基于AVPlayer实现长视频播放/entry/src/main/ets/controller/AvPlayerController.ets
// 添加字幕文件（.srt）
let fdSub = await context.resourceManager.getRawFd('captions.srt');
this.avPlayer.addSubtitleFromFd(fdSub.fd, fdSub.offset, fdSub.length);

// 监听字幕更新
this.avPlayer.on('subtitleUpdate', (info: media.SubtitleInfo) => {
  this.currentCaption = info?.text ?? '';
});
```

### 6. Video 组件短视频列表

```typescript
// 来源：基于Video组件播放短视频/entry/src/main/ets/view/VideoPlayer.ets

// 监听活跃索引切换（上下滑 Swiper 时）
@Prop @Watch('activeIndexChange') activeIndex: number = 0;
private controller: VideoController = new VideoController();

activeIndexChange() {
  this.currentTime = 0;
  this.controller.reset();   // 重置
  this.controller.start();   // 立即播放
}

// 前后台感知
@Watch('foregroundStatus') @StorageLink('isForeGround') isForeGround: boolean = false;
foregroundStatus() {
  if (this.isForeGround) { this.controller.start(); }
  else { this.controller.pause(); }
}

// Video 组件
Video({
  src: videoList[this.activeIndex].uri,
  controller: this.controller,
  currentProgressRate: this.curRate   // PlaybackSpeed 枚举
})
.autoPlay(true)
.loop(false)
.controls(false)  // 隐藏系统控件
.onPrepared((event) => { this.durationTime = event.duration; })   // 秒
.onUpdate((event) => { this.currentTime = event.time; })          // 秒
.onFinish(() => { this.swiperController?.showNext(); })           // 自动切下一个
```

### 7. 长按加速手势

```typescript
// 来源：基于Video组件播放短视频/entry/src/main/ets/view/VideoPlayer.ets
Column()
  .gesture(
    LongPressGesture({ repeat: true })
      .onAction((event) => {
        if (event?.repeat) {
          this.isAccelerate = true;
          this.curRate = PlaybackSpeed.Speed_Forward_2_00_X;
        }
      })
      .onActionEnd(() => {
        this.isAccelerate = false;
        this.curRate = PlaybackSpeed.Speed_Forward_1_00_X;
      })
  )
```

---

## AVPlayer vs Video 组件对比

| 特性 | `media.AVPlayer` | ArkUI `Video` 组件 |
|------|------------------|--------------------|
| 适用场景 | 长视频、流媒体、精细控制 | 短视频、简单播放 |
| 时间单位 | 毫秒（ms） | 秒（s） |
| 后台播放 | ✅ 支持（配合 AVSession） | ❌ 不支持 |
| 字幕 | ✅ 支持 | ❌ 不支持 |
| M3U8/HLS | ✅ 支持 | ❌ 不支持 |

---

## 常见陷阱

| 陷阱 | 说明 | 来源 |
|------|------|------|
| `surfaceId` 设置时机 | 必须在 `initialized` 状态设置，其他状态无效 | `AvPlayerController.ets` |
| `prepare()` 调用时机 | 必须等 `stateChange → initialized` 回调后调用 | `AvPlayerController.ets` |
| 切换视频源 | 必须先 `reset()` 再赋值新 `url/fdSrc` | `AvPlayerController.ets` |
| `release()` 后不可复用 | 需重新 `createAVPlayer()` | `AvPlayerController.ets` |
| `timeUpdate` vs `onUpdate` | AVPlayer 是毫秒；Video 组件 `onUpdate.time` 是秒 | — |
| 来电拔耳机 | 需处理 `audioInterrupt` 和 `audioOutputDeviceChangeWithInfo` | `AvPlayerController.ets` |

---

## 来源（Sources）

- `基于AVPlayer实现长视频播放/entry/src/main/ets/controller/AvPlayerController.ets`
- `基于Video组件播放短视频/entry/src/main/ets/view/VideoPlayer.ets`
- `多设备长视频界面/`（cross-device 布局参考）
- `实现视频添加水印功能/entry/src/main/ets/`（CameraKit + drawing.Canvas 水印）
- `视频画面比例裁剪/`（VideoScalingMode 参考）
- `视频编码转换/`（VideoDecoder/VideoEncoder/AVMuxer 参考）
- `视频静态水印添加/`（PixelMap + Canvas 叠加参考）
