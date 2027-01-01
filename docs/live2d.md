# 葵的 Live2D 运行模型

## 播放

0.4.0 的画室、专注和顶部预览使用同一个 MOC3 模型。预览循环 12 秒，正式专注时葵会持续作画、偶尔抬头。画室里的「Live2D 角色動畫」默认打开。关闭画室动态效果、启用系统减少动态效果或缺少可用模型时显示静态插画。

[模型](../Live2D/Aoi.moc3) 有 9 个绘制部件和 10 个控制参数。两份 model3 清单共用几何和动作，分别引用两套衣服。应用通过资产目录解析已有 PNG，额外的眼周素材放在 Live2D 目录。请用下文的打包命令导出完整目录。

| 参数 | 用途 |
| --- | --- |
| ParamFocus | 从看向用户到低头，按颈部支点、脸部深度和肩部权重计算姿势 |
| ParamBreath、ParamHairFront | 呼吸和发梢跟随 |
| ParamEyeBallY、ParamEyeLOpen、ParamEyeROpen | 视线下移、左右眼闭合 |
| ParamPenX、ParamPenY | 笔尖相对原画的位置，握笔手和笔同步运动 |
| ParamStroke、ParamInk | 笔迹长度与透明度 |

这是针对 A 版画室构图编写的初版模型。它使用原画纹理和手工标定的网格，眼睑依靠局部贴图混合。暂不支持自由转头、口型、任意角度衣物或其他角色的遮罩和混合模式。源码保存在 [rig_aoi.py](../Tools/rig_aoi.py)，没有 Cubism Editor 的 cmo3 工程。

## 运行库与构建

[渲染器](../Aoi/AoiLive2D.swift) 使用 Metal 和 [C 接口](../Aoi/AoiRig.c)，只读取随包可信的 MOC3。应用直接按时间设置参数，不需要下载动作。MTKView 请求 60 fps，页面被覆盖或 App 不在前台时暂停。实际帧率由设备和系统决定。

默认源码包含 MIT 许可的 [Purism Core](https://github.com/SakuraMotion/PurismCore/tree/1069334965522df5d0b791e97f01e26b19c45456)，由该版本的 scripts/bundle.sh 生成单头文件，许可证在 ThirdParty/Purism 和应用资源内。此兼容运行库独立于 Live2D Inc.。

如需使用官方 Core，可在同意 [Cubism SDK for Native](https://www.live2d.com/en/sdk/download/native/) 的条款后，解压 SDK，执行以下命令并重新构建。

```bash
bash Tools/use-cubism.sh "/path/to/CubismSdkForNative"
```

脚本只复制本地头文件和静态库到 Vendor/Cubism，写入 Cubism.local.xcconfig。真机使用 arm64 库，找不到相应架构的模拟器库时模拟器仍用 Purism。两条路径使用同一模型和 Metal 绘制逻辑。SDK 和本地配置均不纳入 Git。移走本地 xcconfig 可恢复默认后端。发布前请单独核对所选运行库和素材的发行条件。

## 样片与完整模型包

在 macOS 项目根目录运行以下命令。离线视频通过随仓库提供的 Purism Core 渲染，需要 Metal 和 FFmpeg。模型包包含米白、海蓝两份清单、MOC3、全部贴图和同一条时间线导出的 motion3 动作。

```bash
bash Tools/preview.sh          # .build/motion/Aoi-Preview.mp4
bash Tools/preview.sh --teal   # 海蓝版，写到同一路径
bash Tools/pack-live2d.sh      # .build/Aoi-Live2D.zip
```

## 重新生成网格

仅在调整绑定时需要。导出器调用 [live2d-autorig-claude](https://github.com/realwandering/live2d-autorig-claude/tree/9c21423559cd4dafebf4c4304f1b2dacdd9f7d31) 的 MIT 格式写入模块。网格顶点、绑定和动作由 Aoi 项目定义，生成脚本不会改写原画。

```bash
mkdir -p .build/rig
git clone https://github.com/realwandering/live2d-autorig-claude.git .build/rig/exporter
git -C .build/rig/exporter checkout 9c21423559cd4dafebf4c4304f1b2dacdd9f7d31
python3 -m venv .build/rig/venv
.build/rig/venv/bin/python -m pip install numpy==2.6.0 pillow==13.0.0 mapbox-earcut==2.1.0
PYTHONPATH=.build/rig/exporter/src .build/rig/venv/bin/python Tools/rig_aoi.py
```
