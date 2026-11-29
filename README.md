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

## Xcode Cloud

1. 本地运行 `./ci_scripts/ci_post_clone.sh`，用 Xcode 打开 `BeautyCamMVP.xcworkspace`。在 **Signing & Capabilities** 里选择 Apple Developer 团队，并确认 App 的 Bundle ID 与 App Store Connect 中的 App 一致。如需配置团队或更改 Bundle ID，请更新 `project.yml`，重新生成工程并提交，因为 post-clone 脚本会重新生成工程。Xcode Cloud 会用 Bundle ID 关联工作流。
2. 在 Xcode 的 **Report Navigator → Cloud → Get Started** 选择 `BeautyCamMVP`，创建工作流。按提示在 GitHub 授权 Xcode Cloud 访问 `ICEres/beauty-cam-mvp`。
3. 在工作流中设置 **Pull Request Changes**，来源选任意分支，目标分支选 `main`。为共享的 `BeautyCamMVP` scheme 添加 iOS **Build**（模拟器）和 **Test** action。为 **Test** 选择一个 iPhone 模拟器，启用 **Required To Pass** 并选择 **Use Scheme Settings**，运行 `BeautyCamMVPTests` 和 `BeautyCamMVPUITests`。
4. 在 GitHub PR 的 **Checks** 查看状态，在 **App Store Connect → App → Xcode Cloud** 或 Xcode 的 **Report Navigator → Cloud** 查看构建日志与测试结果。后续可在 App Store Connect 编辑工作流。

仓库包含 Xcode Cloud 在运行 `ci_scripts/ci_post_clone.sh` 前用于发现 scheme 的项目和 workspace。修改目标、scheme 或源文件列表时，先运行 `xcodegen generate`，再暂存生成的 `project.pbxproj`、共享 scheme 和 App 的 `Info.plist`，最后运行 `pod install` 做本地验证。CocoaPods 会为本地和云端构建添加 Pods 引用，提交时保留仅包含 App 工程引用的 workspace。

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
