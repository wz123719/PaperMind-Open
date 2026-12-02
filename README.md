# PaperMind

PaperMind 是面向科研工作者的 **Windows 本地优先论文精读与知识沉淀桌面工作台**，采用 **Apple Liquid Glass（液态玻璃）** 界面美学设计。支持本地 PDF / arXiv 一键导入、高精度结构与公式还原、双语对照（上下 / 左右切换）、划句多色持久高亮、AI 深度精读与跨语言问答，以及 **Obsidian 同名 Markdown 笔记一键原地同步**。

> **本地优先 · 隐私安全**：所有 PDF、解析缓存、高亮摘录与知识笔记均保存在本机 `storage/` 目录；大模型 API 密钥通过 **Windows DPAPI** 绑定当前用户加密存储，不写入明文配置文件；服务默认仅监听 `127.0.0.1`。

![PaperMind 工作台界面](docs/images/reading-workspace.png)

---

## 核心特性

- **无黑框独立桌面窗口**：安装后直接双击 `PaperMind.vbs`（或运行 `.\start-desktop.ps1`），自动拉起 API 与多通道后台 Worker，并以独立 Edge WebView 窗口运行，关闭窗口自动退出后台进程。
- **统一「⚙ 全局偏好设置」中心**：解析策略、全局大模型 API（内置 DeepSeek / 硅基流动 / Kimi / OpenAI 兼容 / 本地 Ollama 预设 + 连通性测试）、翻译/术语专用模型覆盖、系统代理开关与 Obsidian Vault 路径集中管理，一次配置永久生效。
- **高精度学术结构解析**：支持 **Docling + CodeFormulaV2** 深度解析（章节树、表格、多行数学公式、三线表 `Algorithm` 伪代码框自动识别与防误报复核）以及秒级 **快速原生提取**；支持对齐 arXiv 官方 LaTeX 源码。
- **多模式精读与双语排版**：支持 **英文原文（PDF） / 双语对照 / 中文译文** 三模式切换；双语模式默认 **上下逐段对照**，顶部一键切换 **左右并排对照**，内置论文术语锁定表与 KaTeX 高清公式渲染。
- **划句 4 色持久高亮 & 一键加入笔记**：在 PDF 原文、双语对照、中文译文三种视图下均可划句添加黄 / 绿 / 蓝 / 粉持久高亮与批注；点击任意高亮可即时换色、加入知识笔记或取消高亮；右侧「高亮摘录」面板支持原文定位、单条/批量写入笔记或一键清空。
- **AI 综合精读与跨语言问答**：多阶段生成前置知识、架构算法、实验分析与综合结论，每条论断均可一键定位回 PDF 原文；支持基于整篇论文或划选段落的跨语言流式问答。
- **Obsidian 原生同名同步**：知识笔记自动按标准 `$$...$$` / `$...$` 公式与 `> [!quote]` 高亮引用块排版，支持一键同步为 `<论文标题>.md` 原地更新（不破坏双链，兼容 OneDrive / iCloud 同步盘）。

---

## 快速上手（Windows）

### 1. 环境准备
- **Windows 10 / 11**（已自带 Microsoft Edge）
- **Python 3.12**
- **Node.js 20+（推荐 24）**（安装脚本会自动检查并安装 `pnpm`）

### 2. 获取源码
在 GitHub 页面点击 **Code → Download ZIP** 解压，或使用 Git 克隆：

```powershell
git clone https://github.com/wz123719/PaperMind-Open.git
cd PaperMind-Open
```

### 3. 一键安装依赖与构建界面（仅首次需要联网）
在项目根目录打开 PowerShell，执行：

```powershell
# 完整安装（推荐：包含 Docling、PyTorch 与公式识别依赖，首次下载耗时较长）
.\setup.ps1

# 轻量安装（仅基础 PDF 阅读、快速原生提取、AI 精读/翻译与笔记功能，数分钟完成）
.\setup.ps1 -CoreOnly
```

> 若选择完整安装，首次使用 **Docling 深度解析** 前需下载一次本地模型权重：
> ```powershell
> .\.venv\Scripts\python.exe setup-models.py
> ```
> 若下载中断，可改用断点续传脚本：`.\.venv\Scripts\python.exe setup-models-resumable.py`。

### 4. 启动 PaperMind 桌面端
- **推荐方式**：直接**双击项目根目录的 `PaperMind.vbs`**（无黑框，自动弹出独立桌面窗口）。
- **命令行方式**：在 PowerShell 中执行 `.\start-desktop.ps1`（可选参数 `-Port 8766`、`-NoWindow`、`-CheckOnly`）。

### 5. 首次一次性配置偏好
启动后，点击主界面左侧或右上角的 **「⚙ 全局偏好设置」**：
1. **解析与阅读偏好**：选择默认解析引擎（Docling 深度解析 / 快速原生提取）、公式识别、默认阅读视图与默认高亮色。
2. **全局 LLM 模型**：点击厂商预设并填入你的 API Key（Windows DPAPI 本机加密保存），如需走本地代理请勾选 **「跟随 Windows 系统代理」**，点击 **「⚡ 测试全局模型连通性」** 验证。
3. **翻译与术语模型（可选）**：默认沿用全局模型，也可单独为学术翻译或术语提取指定模型。
4. **Obsidian 知识库（可选）**：填写本地 Obsidian Vault 根目录与子目录（默认 `PaperMind`），点击 **「✓ 检验目录可写性」**。
5. 点击右下角 **「💾 保存全部设置」** 即可开始使用。

---

## 日常使用指南

| 场景 | 操作方式 |
| --- | --- |
| **导入论文** | 在论文库直接**拖拽本地 PDF**，或粘贴 arXiv 编号 / 链接（如 `2401.01234`、`arXiv:2401.01234`、`https://arxiv.org/abs/...`）。当 arXiv Atom API 限流或返回 403 时，自动降级至官方 `/abs/` 页面获取元数据并下载 PDF。 |
| **结构解析与双语阅读** | 进入论文后点击 **「立即启动解析」**；解析完成后可在顶部切换 `英文原文 / 双语对照 / 中文译文`，双语模式下支持一键切换 `上下对照 / 左右并排`。 |
| **划句持久高亮与取消** | 用鼠标划选任意句子，在顶部浮层选择颜色并点 **「🖍 保持高亮」** 或 **「✨ 高亮并加入笔记」**；单击已高亮文字或重新划选即可弹出 **「✕ 取消高亮」**，也可在右侧「高亮摘录」栏统一管理或清空。 |
| **AI 精读与问答** | 右侧切换 **「AI 综合精读」** 生成结构化报告，或切到 **「论文问答」** 提问；所有引文均可点击一键定位到 PDF 原文。 |
| **沉淀到 Obsidian** | 点击右上角 **「✎ 知识笔记 / Obsidian」**，可从精读报告、问答或高亮摘录一键汇总为结构化笔记，实时预览 Markdown 与公式，并点击 **「同步同名笔记到 Obsidian」** 原地更新。 |

---

## 常见问题与排错

- **访问海外大模型或 arXiv 失败 / 超时**：请在 **「⚙ 全局偏好设置 → 全局 LLM 模型」** 中勾选 **「跟随 Windows 系统代理」** 并保存（arXiv 导入与 TeX 源码下载会自动同步生效）。
- **页面加载不到最新改动**：桌面端已内置 `index.html` 禁缓存与启动版本号防缓存机制；若曾手动在普通浏览器打开，可按 `Ctrl + Shift + R` 强制刷新。
- **端口 8765 被占用**：关闭之前的 PaperMind 窗口，或执行 `.\start-desktop.ps1 -Port 8766`。
- **更新已有安装**：先关闭 PaperMind，保留 `storage/`（包含论文库、数据库、高亮、笔记与加密凭据）后拉取最新代码，再按需重新运行 `.\setup.ps1` 构建前端；首次启动会自动平滑迁移本地数据库。
- **数据与成本提示**：使用外部 LLM API 执行精读、问答或翻译时，所需论文片段会发送至你配置的模型服务并按服务商计费；分享源码时切勿分享本地 `storage/` 或 `.env`。

---

## 开发与测试

```powershell
# 后端自动化测试
.\.venv\Scripts\python.exe -m pytest -q

# 前端类型检查与生产构建
cd frontend
pnpm run build

# 桌面端启动自检（验证 API、前端静态产物与 Worker 后自动退出）
.\start-desktop.ps1 -CheckOnly

# 如需热重载开发模式（Vite 5173 + FastAPI 8765）
.\start.ps1
```

更多设计与契约文档可参见：[结构解析](STRUCTURE-CONTRACT-R4.md)、[综合精读](ACCEPTANCE-KNOWLEDGE-READING.md)、[翻译](TRANSLATION-CONTRACT.md)、[笔记](NOTES-CONTRACT-R1.md)。

欢迎在 [GitHub Issues](https://github.com/wz123719/PaperMind-Open/issues) 提交反馈（请勿附带 API 密钥、私人论文或本地数据库）。

PaperMind 源码采用 [GNU AGPL-3.0](LICENSE) 许可协议。第三方依赖与模型说明见 [THIRD_PARTY.md](THIRD_PARTY.md)，参与贡献见 [CONTRIBUTING.md](CONTRIBUTING.md)。
