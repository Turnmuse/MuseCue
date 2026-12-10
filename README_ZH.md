<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/banner_dark.jpg" />
    <source media="(prefers-color-scheme: light)" srcset="docs/images/banner_light.jpg" />
    <img src="docs/images/banner_dark.jpg" alt="妙思提词 MuseCue — 真正的“讲到哪，滚到哪”" width="100%" />
  </picture>
</p>

<h1 align="center">妙思提词 · MuseCue</h1>

<p align="center">
  <strong>真正的“讲到哪，滚到哪”</strong><br/>
  <sub>极致轻量模型，性能零负担，低配机也能适配</sub>
</p>

<p align="center">
  <a href="README.md">English</a> | 简体中文
</p>

<p align="center">
  <a href="https://github.com/Turnmuse/MuseCue/releases/latest">
    <img src="https://img.shields.io/github/v/release/Turnmuse/MuseCue?label=%E4%B8%8B%E8%BD%BD%20Android%20%E5%AE%89%E8%A3%85%E5%8C%85&color=6366F1&style=for-the-badge" alt="下载 Android 安装包" />
  </a>
</p>

---

## 界面预览

<p align="center">
  <img src="docs/images/screenshot_home.png" alt="MuseCue 首页稿件库" width="230" />
  &nbsp;&nbsp;
  <img src="docs/images/screenshot_prompter.png" alt="MuseCue 提词界面预览" width="540" />
</p>

---

## 解决了什么问题？

传统提词器常常让口播者“迁就屏幕”：语速一快一慢就对不上、稍微自由发挥或漏词就卡死不动或突然翻页乱跳、想调一下字号和行距还得退出提词页点进好几层设置来回试错。

**妙思提词（MuseCue）** 专为短视频口播、录课讲师与演讲创作者打磨，让提词器真正迁就你的节奏：

### 核心能力一览

* **纯离线语音跟随——开口即滚，停顿即停**
  * **顺滑连续滚动，拒绝翻页感**：跟随你的真实语速柔和推进，始终将当前要念的一行稳稳保持在舒适视线区，无论大字号、大行距还是横竖屏都能精准对齐。
  * **允许自由发挥，不必逐字死扣**：口播时改词、加口语词或跳段都不会卡死或乱跳；停顿思考或遇到环境杂音时稳稳原地等待，绝不抢跑或倒滚。
  * **随时手动接管**：支持触屏滑动与蓝牙遥控器/键盘上下微调，松手即从新位置无缝继续跟随。
  * **完全离线，保护隐私**：所有稿件与语音处理均在本地完成，断网可用、无广告、无订阅、无隐私上传。

* **三种滚动模式自由共存**
  * **语音文字跟随滚动（离线）**：根据口播内容与节奏自适应滚动。
  * **声音分贝触发滚动**：开口即走、闭嘴即停，支持自定义分贝阈值。
  * **自动匀速滚动**：经典稳定匀速提词，适合固定节奏朗读。

* **提词页侧边实时调参，所见即所得**
  * 无需退出提词界面，直接在屏幕一侧滑出半透明设置面板，实时拖动滑块调整**字号、行高、边距、分光镜镜像（X/Y 轴）、颜色与滚动模式**，一边调一边直接看提词画面变化。
  * 面板支持一键左右换边，计时与状态小标签自动避让到对立侧；所有参数自动持久化保存。

* **高颜值稿件库 & 自动保存编辑器**
  * 深色光影卡片式稿件列表，支持搜索筛选、创建时间与正文预览、卡片一键直达提词、二次确认防误删。
  * 点击稿件即可编辑并**全程自动保存**，告别手动保存烦恼；支持直接导入本地 `.txt` / `.md` 文稿。

* **灵活的离线模型管理**
  * 自动根据本机性能推荐合适的离线模型，同时支持自由切换下载不同规格模型或直接从本地导入模型包。

---

## 支持的语言

MuseCue 目前已完整支持 **6 种界面语言**（词条 100% 补全）：

- **简体中文**（`zh-CN`）
- **English / 英语**（`en-US`）
- **Deutsch / 德语**（`de-DE`）
- **Русский / 俄语**（`ru`）
- **العربية / 阿拉伯语**（`ar`，支持从右到左 RTL 排版）
- **Pirate English / 海盗英语**（`en@pirate`）

---

## 下载安装

目前优先提供 **Android（`arm64-v8a`）** 安装包（适配绝大多数现代安卓手机）：

1. 前往 [**GitHub Releases**](https://github.com/Turnmuse/MuseCue/releases/latest) 页面；
2. 下载最新的 `MuseCue-v1.0.0-android-arm64-v8a.apk` 安装即可使用。

---

## 致谢与开源协议

本项目基于 MIT 开源项目 [TiefPrompt](https://github.com/Tiefseetauchner/tiefprompt) 二次开发。

遵循 [MIT License](LICENSE) 开源协议发布。
