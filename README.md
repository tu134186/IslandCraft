# IslandCraft

从零原创的灵动岛（Dynamic Island）美化 tweak，面向 iOS 16 越狱设备（iPhone 14 Pro Max / iOS 16.5 / Dopamine rootless 验证目标）。

> 这是学习性质的原创项目。所有代码为本项目编写，未使用任何商业插件的代码、素材或授权机制，也不绕过任何付费校验。

## 当前进度：MVP v0.1

已实现的功能：

| 功能 | 状态 |
|---|---|
| 自定义灵动岛颜色 + 透明度 | ✅ |
| 自定义缩放 | ✅ |
| 闲置时隐藏灵动岛幕布 | ✅ |
| 隐藏彩色描边 | ✅ |
| 系统设置面板（纯 plist，XML 格式） | ✅ v0.0.2 修复白屏报错 |
| 云编译产出 rootless .deb | ✅ 已产出，arm64+arm64e 双架构 |

尚未实现（后续迭代）：

- GIF / MP4 动态背景
- 光圈特效（彩虹环 / 流星 / 跑马灯）
- 左右两侧 PNG 帧动画
- 录屏时隐藏原生岛黑块

## 目录结构

```
IslandCraft/
├── Makefile                 # Theos 构建配置
├── control                  # 包元数据（rootless）
├── Tweak.xm                 # 核心 hook 逻辑（原创）
├── IslandCraft.plist        # tweak 注入过滤（SpringBoard）
├── layout/.../Preferences/  # 系统设置面板
└── .github/workflows/build.yml  # 云编译
```

## 云编译

仓库根即 Theos 项目根。push 到 `main` 或手动触发 Actions，会产出 rootless `.deb` 到 Artifacts。

## 开发路线

1. ✅ 搭项目 + 云编译
2. ✅ MVP：颜色/缩放/隐藏
3. ⬜ 真机验证 MVP（需 .deb 装入 14 Pro Max）
4. ⬜ 逐个加特效：GIF 背景 → 光圈 → 帧动画
5. ⬜ 稳定性与异常处理

## 技术说明

被 hook 的私有类名来自公开的越狱社区知识（SpringBoard 的 SystemAperture 视图层级），属于公开接口事实。具体实现为原创。
