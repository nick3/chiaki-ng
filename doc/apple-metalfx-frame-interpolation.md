# iPadOS 与 macOS 原生客户端的 MetalFX 帧插值可行性

2026 年 12 月 2 日。范围为 Swift 原生客户端，主仓库版本 `71eec683`，Swift 子模块版本 `2cd4d15`。目标场景为把 PS5 的 60 fps 串流在客户端呈现到 120 Hz 屏幕。[移植范围](../ios/README.md)

**MetalFX 可以接入，生产版宜继续使用现有的 VideoToolbox 低延迟插帧。** M4 Pro Mac 已用普通 Metal 命令缓冲在 1080p 生成中间帧。iPad Pro M4 满足 Apple 公布的 GPU 家族要求，iPadOS 目标已通过编译和链接。决定是否值得交付的是客户端能否仅靠解码视频估准运动和遮挡，并在显示期限内完成处理。实测的全分辨率光流方案在画质和耗时上都没有给出替换现有后端的理由。[Apple GPU 功能表](https://developer.apple.com/metal/Metal-Feature-Set-Tables.pdf) · [帧插值 API](https://developer.apple.com/documentation/metalfx/mtlfxframeinterpolatordescriptor) · [本项目的视频桥接输入](../ios/chiaki-ng-swift/lib/bridge/include/chiaki_bridge/stream.hpp#L22)

## 当前版本怎样生成中间帧

| 环节 | 当前行为及对接入的影响 |
|---|---|
| PS5 → 解码器 | 桥接层传压缩数据、头部、编解码标志和帧序号。VideoToolbox 解码为双平面 YUV 图像。播放器回调丢弃 PTS，送入呈现层的只有像素缓冲。此接口没有游戏的运动纹理、深度、相机参数或独立 HUD。[桥接接口](../ios/chiaki-ng-swift/lib/bridge/include/chiaki_bridge/stream.hpp#L22) · [解码回调](../ios/chiaki-ng-swift/Sources/Video/LiveVideoPlayer.mm#L598) |
| 插帧 | 默认按源帧率播放。选择生成帧后，现有后端保留上一张原帧，在当前原帧到达时调用 `VTLowLatencyFrameInterpolationParameters`，以 0.5 相位生成一帧，然后依次提交中间帧和当前原帧。输入为 720p 或 1080p 的 IOSurface，还会检查设备支持的像素格式。主机串流的 HEVC HDR 配置关闭这条路径，目标屏幕须支持至少两倍源帧率。[默认值](../ios/chiaki-ng-swift/Sources/ChiakiModels/Settings/Picture/PictureSettings.swift#L76) · [启用条件](../ios/chiaki-ng-swift/Sources/ChiakiNG/Playback/Live/NativeStreamPlayer.swift#L419) · [插值与格式检查](../ios/chiaki-ng-swift/Sources/Video/FrameInterpolationClient.m#L217) |
| 缩放和显示 | 生成帧与原帧进入同一个两槽队列，队列满时优先舍弃生成帧。渲染器随后做 YUV 转 RGB、按设置执行 MetalFX 空间超分并呈现。现有的“MetalFX 空间渲染”和“生成帧”可以组合。两者分别控制输出分辨率和显示帧率。[送显顺序](../ios/chiaki-ng-swift/Sources/Video/LiveVideoPlayer.mm#L1707) · [队列规则](../ios/chiaki-ng-swift/Sources/Video/PendingFrames.hpp#L27) · [空间超分](../ios/chiaki-ng-swift/Sources/Video/VideoSurface.mm#L868) |

## MetalFX 所需的输入

Apple 的常规帧插值接口从 macOS 26、iPadOS 26 起可用，支持现有的 `MTLCommandBuffer`。在 26 系统的示例中，应用绑定两张相邻的颜色纹理、一张运动纹理、一张深度纹理和一张输出纹理。按像素计量时，运动矢量从当前像素指向它在前一帧的位置。还应匹配深度远近约定、时间间隔和相机参数。可选的 `scaler` 支持兼容的时间超分器，现有空间超分可以继续单独执行。本机实验将 `scaler` 留空。[Apple 帧插值演示](https://developer.apple.com/videos/play/wwdc2025/211/?time=490) · [插值器参数](https://developer.apple.com/documentation/metalfx/mtlfxframeinterpolatorbase) · [描述符](https://developer.apple.com/documentation/metalfx/mtlfxframeinterpolatordescriptor)

**从视频估计光流有一条可实现的路径，遮挡和游戏 HUD 更难。** Apple Vision 和 VideoToolbox 都有从相邻图像估计光流的接口；背景刚从前景后方露出时，上一帧往往没有可对应的像素。编码器的块运动信息描述压缩用的参考块，现有硬解回调也没有导出该信息。把游戏 HUD 和字幕烧进最终画面后，客户端缺少可供分离的纯场景图。iPad 触控覆盖层和客户端菜单则可以在插帧之后叠加。[Vision 光流](https://developer.apple.com/documentation/vision/vngenerateopticalflowrequest) · [VideoToolbox 光流](https://developer.apple.com/documentation/videotoolbox/vtopticalflowconfiguration) · [压缩运动矢量的字段](https://ffmpeg.org/doxygen/trunk/structAVMotionVector.html) · [Apple 的 UI 合成方案](https://developer.apple.com/videos/play/wwdc2025/211/?time=533)

## 本机验证

- 在 **M4 Pro Mac**（macOS 27.2.1、Xcode 27.2）上，`supportsDevice` 返回真，普通命令缓冲和独立插值器通过 Metal API Validation。测试方块中心从 607.5 到 615.5 像素，使用准确运动和分层深度时，中间帧中心在 611.5 像素。
- 对 **iPadOS**，用 iPhoneOS SDK 27.2 为 `arm64-apple-ios26.0` 编译并链接了查询 GPU 和创建插值器的探针。M4 属于 Apple9，Apple 的插帧支持表从 Apple5 起列。iPad Pro M4 真机上的创建、输出、温升和 120 Hz 呈现仍待实测。[Apple GPU 功能表](https://developer.apple.com/metal/Metal-Feature-Set-Tables.pdf)
- 仓库自带的 **VideoEffectsProbe** 在同一台 Mac 通过，8 位输入生成中间帧，Main10 测试走原帧回退。本机 1080p 纯时域 VideoToolbox 配置报告的像素格式为 `420v`（8 位双平面、视频范围）。其他机型和系统应查询各自的配置。[仓库探针](../ios/chiaki-ng-swift/Tools/VideoEffectsProbe/main.m#L520) · [Apple 低延迟配置](https://developer.apple.com/documentation/videotoolbox/vtlowlatencyframeinterpolationconfiguration)

### 同一运动画面的对照

在 1920×1080、静止棋盘背景上，让带纹理的 240×270 亮方块每个源帧向右移动 8 像素。理想中间帧可直接绘制在 4 像素处。每组输入 9 张原帧，对齐比较编号 2 至 8 的 7 张中间帧。亮度误差取方块扫过的 66,960 像素区域，单位为 0–255 灰度级，越小越好。前景错分用同一亮度阈值 128 计算。它能揭示仅看物体质心时容易漏掉的边缘重影。

| 后端和输入 | 平均亮度绝对误差 | 每帧平均前景错分像素 |
|---|---:|---:|
| MetalFX，提供已知的逐像素运动和前后景深度 | 0.039 | 0 |
| MetalFX，提供已知的逐像素运动，全图使用同一深度 | 0.582 | 97 |
| MetalFX，全零运动，全图使用同一深度 | 5.877 | 561 |
| MetalFX，仅从两张颜色帧估计运动，全图使用同一深度 | 2.802 | 186 |
| 现有 VideoToolbox，仅提供相邻视频帧 | 1.801 | 0 |

客户端可获得的输入对应最后两组。估计运动改善了 MetalFX 的边缘，但在这个方块上，现有 VideoToolbox 的前景轮廓更接近真值。VideoToolbox 使用中性灰 `420v` 输入，MetalFX 使用 RGBA8。将视频范围换回相同灰度标尺后，VideoToolbox 原帧回读的单像素误差最高为 1。VideoToolbox 在此例中生成了 8 张中间帧，没有旁路或处理失败。画质结果仅适用于该图案。

**全分辨率估计的成本已经超过源帧周期。** 光流组使用 Vision revision 1、Medium 精度、全分辨率半精度双通道输出。先用独立的纹理图校准，画面向右 8、向下 4 像素，对应测得指向前帧的中位矢量为 (−7.996, −4.000)。在 1080p 方块试验中，7 帧的同步光流计算加结果拷贝耗时中位数为 **20.61 ms**，范围为 18.22–34.11 ms，首次为 138.68 ms。计时范围不含解码、输入图像准备、后续 MetalFX 执行或显示。这一实现已超过 60 fps 源的 16.67 ms 帧间隔。降低估计分辨率、消除 CPU 回拷是否足以改善，需要分别测量。[Vision 光流接口](https://developer.apple.com/documentation/vision/vngenerateopticalflowrequest) · [本地实验附件（源码、命令与逐帧日志）](../.build/evidence/apple-frame-interpolation-20261202.zip)

## 接入方式和发布判断

1. **生产版优先沿用现有 VideoToolbox。** 它直接用两个解码帧生成中间图，与 Remote Play 已有输入相符。保留源帧率选项，想减少显示延迟时可直接使用。若开展 MetalFX 实验，先以 1080p SDR、60→120 为范围，保持相同分辨率以单独比较插帧效果。[Apple 的实时视频插帧示例](https://developer.apple.com/videos/play/wwdc2025/300/?time=895)
2. **把实验放在颜色转换与呈现之间。** MetalFX 使用 RGB 颜色纹理，建议让相邻原帧各有可保留的离屏纹理，生成帧写到独立输出，再接现有显示调度。用真实帧序号和可用时间信息决定两帧能否配对，在丢帧、切镜、恢复、分辨率或颜色格式变化后重置历史。当前插帧器按配置帧率合成时间戳，忙时会直接送出新原帧；新后端需延续原帧优先的策略。[当前时间戳和忙碌旁路](../ios/chiaki-ng-swift/Sources/Video/FrameInterpolationClient.m#L165) · [现有显示调度](../ios/chiaki-ng-swift/Sources/Video/VideoSurface.mm#L692)
3. **以同源素材比较画质，再做真机串流。** 先将有真实中间帧的 120 fps 素材隔帧采样为 60 fps，以保留的原始中间帧作参照。分别看快速转镜、人物遮挡、透明粒子、准星、滚动字幕及切镜。再用同一 PS5、相同网络和画质设置，在 M4 iPad Pro 与连接 120 Hz 屏幕的 Mac 上比较源帧率、现有 VideoToolbox、实验 MetalFX 三种模式。
4. **以按时显示和操作延迟决定去留。** 60 fps 每 16.67 ms 到一张原帧，120 Hz 每 8.33 ms 有一次显示机会。须等后一张原帧到达才能生成两帧之间的图；生成帧先显示还会影响最新原帧的呈现时刻。记录实际呈现间隔的 P50/P95/P99、错过刷新、合成帧舍弃，以及解码、运动估计、插值和排队各阶段耗时。固定场景下以高速相机测按键到屏幕响应，另在 iPad 上持续运行观察功耗和降频。只有在真实 HUD 和运动边缘有可重复的改善，且输入延迟、原帧交付和持续运行表现可接受时，才值得向用户开放。[Apple 帧间隔建议](https://developer.apple.com/videos/play/wwdc2025/211/?time=608) · [项目现有显示统计](../ios/chiaki-ng-swift/Sources/ChiakiFeatures/Playback/StreamDiagnosticsReport.swift#L776)
