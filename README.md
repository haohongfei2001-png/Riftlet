# Riftlet 1.0.12

[官方网站 · Official website](https://riftlet.com/)

Riftlet 把 Mac 上刚截的图放在桌面边缘。在普通 Google Chrome 或 Microsoft Edge 打开要使用的 ChatGPT 对话，点一下缩略图，图片就会出现在草稿里。原有文字和附件会保留，消息由你发送。

[下载 Riftlet 1.0.12](https://github.com/haohongfei2001-png/Riftlet/releases/download/v1.0.12/Riftlet-1.0.12.dmg) · [版本说明](https://github.com/haohongfei2001-png/Riftlet/releases/tag/v1.0.12) · [English quick start](docs/consumer/QUICK-START.en.md)

支持 macOS 13 及以上的 Apple 芯片和 Intel Mac。首次打开时，确认截图文件夹，便可去试一张截图。需要附加时，再按提示连接当前浏览器。一键附加需要 macOS 自动化权限，并须在所选浏览器中开启「允许 Apple 事件中的 JavaScript」。Chrome 的开关位于「显示 → 开发者」。只用本地截图和历史时可稍后设置。

- **截图与找回。** 可在截图托盘、风铃和微缝之间切换。闲置的缩略图默认两分钟后归档，点过的截图可在托盘上向上滑动查看，点选即可再次附加。也可以在「设置 → 截图托盘」调整收起时间。[第一次截图与附加](docs/consumer/QUICK-START.zh-CN.md)
- **安装与更新。** 同一份安装包适用于两种芯片。下载并打开 DMG，将 Riftlet.app 拖入「应用程序」。升级时先退出旧版，再替换原位置的 App。[安装与权限](docs/consumer/INSTALL-AND-PERMISSIONS.md) · [更新与恢复](docs/consumer/RECOVERY-AND-FAQ.md)
- **浏览器与隐私。** 一键附加支持普通 Chrome 和 Edge 中可编辑的 ChatGPT 网页。上传进度在草稿中查看；截图原件和本地历史保留。[支持范围](docs/consumer/SUPPORT-MATRIX.md) · [隐私政策](docs/consumer/PRIVACY.md)
- **联系。** 在「设置 → 帮助」点「反馈与建议…」可私下反馈。隐私请求可发送至 [privacy@riftlet.com](mailto:privacy@riftlet.com)。

## 开发

使用带 XCTest 的 Xcode 运行测试。以下命令会构建本地开发版本：

```sh
swift test --parallel
bash scripts/build-macos.sh
build/Riftlet.app/Contents/MacOS/Riftlet --self-check
```

[正式发行流程](docs/release/AFTER_DEVELOPER_APPROVAL.md) · [源码审查与合并](docs/MAINLINE_GOVERNANCE.md) · [离线备份与恢复](docs/STORAGE_RECOVERY.md)

## 知识产权声明 | Intellectual Property Notice

**Copyright © 2026 Hongfei Hao. All Rights Reserved.**

本仓库公开用于作品展示、技术交流与学术研究，未采用开源许可证。公开展示不授予额外的使用权。

作者依法保留对其原创源代码、界面设计、视觉资产、交互设计的具体表达、技术文档及其他原创成果的全部相关权利。

除法律另有规定、GitHub 服务条款允许或已有有效授权外，未经作者事先书面许可，任何个人、团队、组织或企业，无论规模大小、是否营利，均不得：

- 复制、修改、移植、分发或重新包装上述受保护的成果。
- 通过人工或人工智能等方式，对上述成果进行实质性复制或复刻。
- 将上述成果全部或部分整合到其他产品、服务或商业项目中。
- 通过更换品牌、修改外观或重构代码等方式掩盖未经授权的复制和使用。

第三方内容的权利归原权利人所有，适用其各自的许可条款。作者欢迎交流与授权合作，并保留依法追究侵权责任的权利。

*我愿意公开自己的创造，也希望每一位创造者都能尊重他人为原创所付出的时间、思考与劳动。*

<details>
<summary>English · Public repository, no open-source license</summary>

This repository is public for demonstration, technical discussion and academic research. Publication grants no additional rights. Hongfei Hao reserves all rights to his original source code, interface designs, visual assets, creative expression of interactive features, technical documentation and other protected works.

Except as permitted by law, the GitHub Terms of Service or an existing valid license, individuals and organizations of any size, whether commercial or nonprofit, need the author’s prior written permission to copy, modify, port, distribute, repackage or substantially reproduce this work, including with AI tools, or to incorporate any part of it into another product, service or commercial project. Rebranding, visual changes or code refactoring do not excuse unauthorized copying or use.

Third-party materials remain subject to their respective licenses. The author welcomes inquiries about licensing and collaboration and reserves the right to pursue legal remedies for infringement.

</details>
