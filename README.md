# beauty-cam-mvp

自研 iOS 实时美颜相机的 MVP 工程骨架。目前只有结构和接口，大部分效果是 TODO。

## 范围

- **做**：前摄 1080p@30fps 实时预览；磨皮、美白、一款 LUT 滤镜、瘦脸、大眼，各带强度滑杆；拍照和 1080p 录像。
- **不做**：美妆、贴纸、美体、AI 生成、自训模型；只处理画面中最大的一张脸。
- **系统与机型**：iOS 17+，A14（iPhone 12）及以上。

## 架构

```
Camera ─► CaptureService ─► RenderGraph (Metal) ─► MTKView / Recorder / Photo
                │                 ▲
                ├─► FaceTracker ──┤  (异步，One Euro 平滑)
                └─► PersonSegmenter ┘ (每 2~3 帧一次)
ThermalGovernor ─► QualityTier ─► 各模块降级
```

| 目录 | 模块 | 说明 |
|---|---|---|
| `Sources/Capture` | `CaptureService` | AVCaptureSession，420f，锁 30fps，CVMetalTextureCache 零拷贝 |
| `Sources/Face` | `FaceLandmarkProvider` 协议 | 关键点来源可替换：`MediaPipeFaceTracker` / `VisionFaceTracker` |
| `Sources/Face` | `OneEuroFilter` | 关键点平滑，已实现 |
| `Sources/Segmentation` | `PersonSegmenter` | Vision 人像分割，只用来保护背景 |
| `Sources/Render` | `RenderGraph` + `Shaders.metal` | YUV→RGB → 磨皮 → 美白/LUT → 形变 |
| `Sources/Thermal` | `ThermalGovernor` | thermalState + systemPressureState → 4 档质量，已实现 |
| `Sources/Output` | `Recorder` | AVAssetWriter 录制，TODO |

## 构建

需要 macOS、Xcode 16+、[XcodeGen](https://github.com/yonaskolb/XcodeGen)、CocoaPods。

```bash
xcodegen generate
pod install
open BeautyCamMVP.xcworkspace
```

测试（单元测试和模拟器里的 XCUITest 端到端测试）的命令见 [AGENTS.md](AGENTS.md)。UI 测试用 `-uiTesting` 启动 App，跳过相机采集。

MediaPipe 的 `face_landmarker.task` 模型文件不入库，按 MediaPipe 官方文档下载后放到 `Resources/Models/`。

## 质量档位

| 热状态 | 档位 | 行为 |
|---|---|---|
| nominal | full | 全部开启 |
| fair | reduced | 磨皮降到半分辨率 |
| serious | minimal | 关键点隔帧、关闭分割 |
| critical | survival | 只保留美白，提示用户 |

## 里程碑（一人约 6 到 8 周，估计）

1. 采集到 Metal 预览跑通，帧耗时打点
2. 接入 MediaPipe + 平滑 + 关键点调试叠加层
3. 磨皮、美白、LUT
4. 大眼、瘦脸、背景保护
5. 拍照、录制、中断恢复
6. 热降级、多机型测试、Instruments 剖析
7. 调效果、肤色和光照测试集、TestFlight

## 验收指标

- iPhone 13 室温连续使用 10 分钟：帧率 ≥ 29fps，热状态不进 serious。
- 静止时关键点抖动在 1080p 下小于 1 像素。
- 测试集覆盖不同肤色、暗光、逆光、侧脸、眼镜、口罩，无明显穿帮。

## 上线前要核对的许可

- [ ] MediaPipe Face Landmarker 模型卡上的许可是否允许商用分发。
- [ ] 不使用任何只限非商用的数据集（如 CelebAMask-HQ）或由其训练的模型。
- [x] 本仓库代码以 MIT 许可发布（见 LICENSE）；第三方模型和依赖各自遵循其许可。

## 状态

骨架未在 Xcode 里编译验证（在 Linux 上写成），第一次构建可能需要小修。

## 隐私

全部处理在端侧完成，不上传照片或人脸数据。按 App Store 审核指南 5.1.2，人脸数据不得用于营销、广告或数据挖掘。
