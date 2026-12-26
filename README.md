# Aoi With You

一款原生 iPhone 竖屏陪伴游戏。单女主葵在海边画室陪你专注。界面使用繁体中文，内容和记录保存在本地。

<img src="doc/screenshots/home.png" width="280" alt="模拟器首页"> <img src="doc/screenshots/focus.png" width="280" alt="专注状态">

以上为 iPhone 模拟器截图，专注页使用自动化测试的短计时。

## 运行

用 Xcode 打开 [Aoi.xcodeproj](Aoi.xcodeproj)，选择共享方案 Aoi 和 iOS 17 以上的 iPhone 模拟器，按 ⌘R。真机运行需要在 Signing & Capabilities 选择自己的开发团队，必要时更换 Bundle ID。无需服务端、API Key 或第三方 SDK。

工程已提交。新增文件或修改构建配置时，先编辑 [project.yml](project.yml)，再用 XcodeGen 2.44.1 执行 `xcodegen generate`。在 Xcode 中按 ⌘U 运行单元测试和界面测试。

## 体验

### 0.3 原生动画试播

点击首页顶部的圆形播放按钮，观看 [12 秒动作样片](doc/preview/Aoi-Preview.mp4)。可以切换衣服并点「在畫室使用動畫」启用，或在设置中关闭「原生角色動畫」回到原版插画。试播不启动专注或发放碎片。衣柜选择会保留。系统「减少动态效果」开启时暂停动画。

画室底图由 A 版分离，角色是为测试动作重绘的矢量版本。使用 SwiftUI Canvas 和 Core Graphics，无 Cubism 运行库或模型。动作由 [AoiMotion](Aoi/AoiMotion.swift) 控制，[AoiPainter](Aoi/AoiPainter.swift) 分层绘制角色。正式专注期间会有更长的连续绘画时间。当前笔迹用于模拟短线练习，不会保存。

在安装了 FFmpeg 的 macOS 上从仓库根目录运行 `bash Tools/preview.sh` 导出无界面竖版视频到 `.build/motion/Aoi-Preview.mp4`。加参数 `--teal` 导出海蓝色穿搭。视频和手机共用绘制逻辑，视频裁掉下方界面区域并按 30 fps 离线输出。

### 计时与互动

- 首屏可填写目标。点击「開始專注」进入 25 分钟绘画场景。Debug 构建可在右上角设置开启「30 秒體驗模式」，它同样会计入测试设备上的日记和碎片。
- 锁屏或切后台继续计时。返回前台按结束时间结算。提前结束不发放碎片。可以选择保持亮屏、开启本地通知或关闭光影。
- 点击葵或「聊天」选择话题，可以把读书、工作带入目标。下次聊天会记住最近一次选择。
- 「故事」按累计 0、3、8、15、24 枚碎片开放五段试读，支持翻页、书签和重读。正式剧本后续替换。「日記」查看完成记录。
- 「衣櫃」随时切换两套穿搭，发夹随服装切换。原版插画采用两个静态姿势，连续书写仅在原生动画模式下提供。
- 设置中可启用海浪声并调整音量。前台循环播放，静音模式及切到后台时不播放。卸载应用会删除本地记录。

## 文件

| 路径 | 内容 |
| --- | --- |
| [Aoi/Focus.swift](Aoi/Focus.swift) | SwiftData 会话和结算逻辑、本地通知、章节数据模型 |
| [Aoi/Resources/Season01.json](Aoi/Resources/Season01.json) | 章节门槛、试读页、日常对话与后续问候。替换脚本时保持 ID 稳定 |
| [Aoi/Ambience.swift](Aoi/Ambience.swift) | 前台环境音、音量和中断处理 |
| [Aoi/StudioView.swift](Aoi/StudioView.swift) | 姿势切换和 SpriteKit 光影 |
| [doc/mobile](doc/mobile) | 四张竖版设计稿，仅作参考，不打入应用 |
| [doc/art-prompts.md](doc/art-prompts.md) | 原型美术制作说明 |
| [docs/ios-technology.md](docs/ios-technology.md) | 技术规划和后续动画制作要求 |
