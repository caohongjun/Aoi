# Aoi With You · iOS 首版技术选型

0.4.0 的人物动画实现见 [Live2D 画室](live2d.md)。下文保留首版选型记录。

首发平台为 iOS。建议先适配 iPhone 竖屏，最低版本暂定 iOS 17，首发语言为台湾繁体中文。角色尚未定稿，以下用 A 版海边画室说明动画流程。第一轮只制作一个角色的一处场景。

## 开发方案

| 模块 | 选择 | 职责 |
| --- | --- | --- |
| 应用界面 | Swift、SwiftUI | 主导航、计时、选项对话、剧情、日记。按钮和文字放在原生界面，适配安全区和不同屏幕比例 |
| 场景 | SpriteKit，通过 [SpriteView](https://developer.apple.com/documentation/spritekit/spriteview) 嵌入 | 分层插画、局部序列帧、光影及环境效果。前台先试 30 fps，低电量时可静态显示 |
| 角色 | Swift 状态机 + [SKAction 局部帧动画](https://developer.apple.com/documentation/spritekit/animating-a-sprite-by-changing-its-texture) | 按专注和剧情事件切换姿势，表情、视线与身体动作分开调度 |
| 音效 | AVFoundation | 环境音和动作音分轨控制。落笔时才有笔声，停笔时停声。首轮仅前台播放 |
| 内容 | 随包 JSON + Codable | 使用稳定的季、章、对话节点 ID，记录解锁条件、繁中台词、选项、下一节点及动作提示。首版离线运行 |
| 存档 | [SwiftData](https://developer.apple.com/documentation/swiftdata/modelcontainer) | 保存专注记录、碎片发放记录、解锁章节和玩家选择。文案修改不改变存档 ID |
| 提醒 | [UserNotifications](https://developer.apple.com/documentation/usernotifications/scheduling-a-notification-locally-from-your-app) | 获授权后按结束时间安排本地通知，提前终止时撤销。拒绝通知仍可正常计时 |

## 动画素材与制作顺序

[四张概念稿](../doc/mobile/index.html)是带界面的合成图，无法直接独立控制视线、笔尖或手指。原型先采用 A 版，两张无 UI 插画分别表现待机和专注。正式插画要保留可编辑分层源文件，补全角色背后的背景和各部件被遮挡区域。确定稿件后按统一画布、定位点和缩放比例导出透明素材。

1. **场景底图**。移除所有界面与角色。背景和前景桌面分开，边缘留出裁切空间。窗帘、光斑等按需单独导出。
2. **两个关键姿势**。首页看向玩家，专注时低头看纸。绘制两者之间的转场关键帧，先在手机尺寸检查脸和颈肩是否自然。
3. **局部动作**。眼睛准备睁眼、半闭、闭眼，按姿势调整眼神。手、袖口、笔和纸面笔迹按同一时间轴制作局部动画，包含落笔、短划、停顿、抬笔。头部过渡期间停笔，避免手腕和笔尖滑动。
4. **动作编排**。用户开始后收回视线、低头、落笔。专注中切换短划、观察和停顿，偶尔眨眼，不主动弹出对白。结束后停笔、抬头、微笑，交给 SwiftUI 显示结算。中断时回待机，不发奖励。

## 计时与验证

专注记录拥有唯一 ID、开始时间、目标结束时间和状态。界面刷新只负责显示剩余时间。锁屏或进入后台暂停渲染，离开前保存会话，按约定将锁屏时间计入专注。回前台或重启时按结束时间恢复。结算先检查同一会话 ID 是否已经发放碎片，避免通知、重启和重复进入导致重复发放。奖励入账独立于动画播放。

| 验证 | 通过条件 |
| --- | --- |
| 约 30 秒的演示模式 | 覆盖待机、低头、绘画、停笔、抬头微笑。动作切换无闪帧，笔尖没有离纸书写，界面始终可操作 |
| 真机 25 分钟 | 对比同亮度静态和动画两种模式的能耗、温升、内存和掉帧。检查循环是否显得机械，是否影响专注 |
| 生命周期 | 分别验证锁屏、切后台、拒绝通知、主动放弃、结束后重新启动、重复打开。完成只发一次，放弃不发 |
| 画面适配 | 小屏和大屏 iPhone 均无遮挡，脸、手和主要按钮始终可见 |

## 何时重新选型

若需要大量对话特写、连续转头、口型或多套共用动作的服装，先比较补画帧和绑定模型的实际工作量，再评估 [Live2D Cubism Native + Metal](https://docs.live2d.com/en/cubism-sdk-manual/platform/)。需要[分层原画](https://docs.live2d.com/en/cubism-editor-manual/psd-import/)、网格绑定和动作制作。保留独立的动作指令接口，计时与剧情不依赖具体渲染器。

竞品资料见 [Nestopi 开发团队对 Unity 的说明](https://game.creators-guild.com/g4c/interview-indiegames-20250717/?type=AMP) 和 [3D 画面与陪伴体验访谈](https://news.denfaminicogamer.jp/interview/260417u)。这两份资料没有确认 iOS 版具体的动作制作工具。
