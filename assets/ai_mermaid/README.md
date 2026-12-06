# assets/ai_mermaid

AI 回答里的 Mermaid 图示在本机离线渲染所需的全部运行时资产。宿主逻辑在
`lib/views/ai/ai_mermaid_view.dart`，两者协议严格对称，改动时必须同步。

| 文件 | 说明 |
|---|---|
| `mermaid.min.js` | Mermaid 官方发行版独立 bundle（未修改） |
| `mermaid_host.html` | 离线宿主页面：CSP、布局、状态与错误面板 |
| `mermaid_host.js` | 宿主脚本：`window.hatuMermaid.start(...)` / `.state()` |
| `LICENSE.mermaid.txt` | Mermaid 上游 MIT 许可原文 |
| `THIRD_PARTY_NOTICES.mermaid.txt` | bundle 内第三方代码（Pele）许可原文 |

## 版本与来源

- 版本固定为 **mermaid 12.4.0**，取官方 npm 包的 `dist/mermaid.min.js`（UMD 独立 bundle，不依赖任何外部 chunk）。
- 下载与校验（在临时目录执行，勿把临时产物提交进仓库）：

  ```bash
  curl -sSL -o mermaid-12.4.0.tgz https://registry.npmjs.org/mermaid/-/mermaid-12.4.0.tgz
  # npm 元数据 dist.integrity：
  # sha512-j2gvsGUFeS/53WdYLl9H5G2YtMZX9G/PlCvV3E5Pf4j5XSnK19DwazU6wki7OTcKeYKed7+qujRDLhy8NV2zBg==
  openssl dgst -sha512 -binary mermaid-12.4.0.tgz | base64 -w0
  tar -xzf mermaid-12.4.0.tgz
  ```

- 覆盖 `mermaid.min.js`、`LICENSE.mermaid.txt`、`THIRD_PARTY_NOTICES.mermaid.txt` 后，必须重跑本文末尾的自查用例，
  并在 `THIRD_PARTY_NOTICES.md` 中更新版本号。
- 升级版本时先确认 bundle 仍支持 `mindmap`、`classDiagram`、`sequenceDiagram`（bundle 内含全部图示解析器），
  且 `dist/mermaid.min.js` 仍是自包含 IIFE（`grep -c 'import(' mermaid.min.js` 应为 0）。

## 宿主协议

- `window.hatuMermaid.start(base64Source, dark, backgroundHex)`
  - `base64Source`：Dart 侧 `Utf8 → Base64` 的图示源码文本，页面用 `TextDecoder` 严格解码；页面不做任何 HTML/JS 字符串拼接。
  - `dark`：`true` 时用 Mermaid `dark` 主题并加 `.is-dark`。
  - `backgroundHex`：`#rrggbb` 形式的面板底色（校验不通过则忽略）。
- `window.hatuMermaid.state()`：返回 `{"status":"idle|rendering|done|error","kind":"...","error":"..."}` 的 JSON 文本，仅供自查与自动化测试；
  渲染结果不通过任何回调上报 Dart（无 JS→Dart 桥）。

宿主的 PNG 保存通过 Android 文件选择器，分享走系统分享入口。实现见 [AI Mermaid 视图](../../lib/views/ai/ai_mermaid_view.dart)，原生文件保存约定见[架构手册](../../docs/foundation/architecture-and-native.md)。

## 安全边界

- `Content-Security-Policy`：`default-src 'none'`，脚本只允许 `file:` 本机资产，禁止 `connect-src`、`frame-src`、`object-src`、
  `media-src`、`worker-src`、`form-action`、`base-uri`；样式仅 `'unsafe-inline'`（Mermaid 自身要注入 SVG 作用域样式）。
- WebView 侧：`blockNetworkLoads`、`blockNetworkImage`、`javaScriptBridgeEnabled: false`、`allowFileAccessFromFileURLs: false`、
  `allowUniversalAccessFromFileURLs: false`，导航白名单只放行宿主页面自身。
- Mermaid 以 `securityLevel: 'strict'` 运行，`flowchart`/`class` 关闭 HTML 标签；渲染结果插入 DOM 前再按白名单清洗：
  移除 `script`、`iframe`、`object`、`embed`、`image`、`video`、`audio` 等节点，并剥离所有 `href`/`xlink:href`/`src`
  与 `style` 中的 `url(...)`、`expression`、`javascript:`。思维导图的 foreignObject 保留受限排版标签与节点文字。
- 源码限流（页面内执行并就地报错）：≤ 20000 字符、≤ 400 行；拒绝 `%%{` init 指令与 frontmatter 配置（可改写 Mermaid 配置）；
  渲染超时 12 秒；渲染结果 SVG 元素数 ≤ 3000。Dart 侧仅兜底平台通道体积（≤ 120000 字符）。

## 本地自查（不启动 Flutter）

把本目录复制到临时目录，再加一个只有用例脚本的页面（`script-src file:` 允许同目录脚本）：

```html
<script src="run_case.js"></script>
<!-- run_case.js: window.hatuMermaid.start('<base64>', false, '#ffffff'); -->
```

```bash
chrome --headless=new --disable-gpu --virtual-time-budget=20000 \
  --dump-dom "file:///<临时目录>/case.html"
```

四种目标图示（`mindmap`、`classDiagram`、`sequenceDiagram`、`flowchart`）应出现 `<svg>` 且 `<title>` 为 `Mermaid <kind>`；
语法错误应出现 `#error` 面板且错误文本可见；含 `<img onerror=...>`、`javascript:` 链接的标签渲染后不得留下
`<img>`/`href` 属性。
