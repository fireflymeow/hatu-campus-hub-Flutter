/*
 * 湖应通 Mermaid 图示宿主脚本。
 *
 * 约定（与 lib/views/ai/ai_mermaid_view.dart 严格对称）：
 * - 只接收 Mermaid 源码文本，Dart 侧以 UTF-8 文本做 Base64 安全编码后传入，
 *   页面自身不拼接任何模型输出的 HTML/JS，只用 textContent 与 DOM 解析。
 * - 无网络、无外部资源、无 JS→Dart 桥：Dart 只单向调用 window.hatuMermaid，
 *   状态通过 window.hatuMermaid.state() 同步读取，不上报任何事件。
 * - 渲染后只保留图形和受限的 HTML 节点标签，再插入 DOM。
 */

(function () {
  'use strict';

  if (globalThis.hatuMermaid) {
    return;
  }

  // 与 Dart 侧限流保持一致：源码字符数、渲染超时、SVG 元素数。
  var MAX_SOURCE_CHARS = 20000;
  var MAX_LINES = 400;
  var MAX_SVG_ELEMENTS = 3000;
  var RENDER_TIMEOUT_MS = 12000;

  var stage = document.getElementById('stage');
  var canvas = document.getElementById('diagram');
  var statusBox = document.getElementById('status');
  var errorBox = document.getElementById('error');
  var errorDetail = document.getElementById('error-detail');

  var sequence = 0;
  var current = { status: 'idle', kind: '', error: '' };
  var lastSource = '';

  function setDark(dark, background) {
    document.documentElement.classList.toggle('is-dark', dark === true);
    // 页面自己铺底色：不依赖 WebView 的透明合成，深色主题下也保证对比度。
    if (/^#[0-9a-fA-F]{6}$/.test(background)) {
      document.documentElement.style.backgroundColor = background;
    }
  }

  function showError(message) {
    current = { status: 'error', kind: current.kind, error: message };
    canvas.textContent = '';
    statusBox.hidden = true;
    errorDetail.textContent = message;
    errorBox.hidden = false;
    document.title = 'Mermaid 渲染失败';
  }

  function showRendering() {
    canvas.textContent = '';
    errorBox.hidden = true;
    statusBox.hidden = false;
    document.title = 'Mermaid';
  }

  function finish(kind) {
    current = { status: 'done', kind: kind, error: '' };
    statusBox.hidden = true;
    errorBox.hidden = true;
    document.title = 'Mermaid ' + kind;
  }

  var KIND_RULES = [
    [/^(mindmap)\b/, 'mindmap'],
    [/^(classDiagram|classDiagram-v2)\b/, 'classDiagram'],
    [/^(sequenceDiagram)\b/, 'sequenceDiagram'],
    [/^(flowchart)\b/, 'flowchart'],
    [/^(graph)\b/, 'flowchart'],
    [/^(stateDiagram|stateDiagram-v2)\b/, 'stateDiagram'],
    [/^(erDiagram)\b/, 'erDiagram'],
    [/^(journey)\b/, 'journey'],
    [/^(gantt)\b/, 'gantt'],
    [/^(pie)\b/, 'pie'],
    [/^(quadrantChart)\b/, 'quadrantChart'],
    [/^(requirementDiagram)\b/, 'requirementDiagram'],
    [/^(gitGraph)\b/, 'gitGraph'],
    [/^(timeline)\b/, 'timeline'],
    [/^(sankey-beta|sankey)\b/, 'sankey'],
    [/^(xychart-beta|xychart)\b/, 'xychart'],
    [/^(block-beta|block)\b/, 'block'],
    [/^(packet-beta|packet)\b/, 'packet'],
    [/^(architecture-beta|architecture)\b/, 'architecture'],
    [/^(radar-beta|radar)\b/, 'radar'],
    [/^(treemap-beta|treemap)\b/, 'treemap'],
    [/^(kanban)\b/, 'kanban'],
    [/^(C4Context|C4Container|C4Component|C4Dynamic|C4Deployment)\b/, 'c4']
  ];

  function detectKind(source) {
    var lines = source.split(/\r?\n/);
    for (var i = 0; i < lines.length; i += 1) {
      var line = lines[i].trim();
      if (line === '' || line.indexOf('%%') === 0) {
        continue;
      }
      for (var j = 0; j < KIND_RULES.length; j += 1) {
        if (KIND_RULES[j][0].test(line)) {
          return KIND_RULES[j][1];
        }
      }
      return '';
    }
    return '';
  }

  function decodeBase64(base64) {
    var binary = atob(base64);
    var bytes = new Uint8Array(binary.length);
    for (var i = 0; i < binary.length; i += 1) {
      bytes[i] = binary.charCodeAt(i);
    }
    return new TextDecoder('utf-8', { fatal: true }).decode(bytes);
  }

  function validate(source) {
    if (source.trim() === '') {
      return '图示源码是空的。';
    }
    if (source.length > MAX_SOURCE_CHARS) {
      return (
        '图示源码过长（' +
        source.length +
        ' 字符，上限 ' +
        MAX_SOURCE_CHARS +
        '）。'
      );
    }
    if (source.split(/\r?\n/).length > MAX_LINES) {
      return '图示行数过多（上限 ' + MAX_LINES + ' 行）。';
    }
    if (source.indexOf('%%{') !== -1) {
      return '图示源码里包含 init 指令，已拒绝渲染。';
    }
    if (/^\s*---/.test(source)) {
      return '图示源码里包含 frontmatter 配置，已拒绝渲染。';
    }
    return '';
  }

  function mermaidConfig(dark, background) {
    return {
      startOnLoad: false,
      securityLevel: 'strict',
      theme: dark ? 'dark' : 'default',
      fontFamily:
        'system-ui, -apple-system, "Segoe UI", Roboto, "Helvetica Neue", Arial, sans-serif',
      maxTextSize: MAX_SOURCE_CHARS,
      maxEdges: 320,
      suppressErrorRendering: true,
      flowchart: { htmlLabels: false, useMaxWidth: true },
      class: { htmlLabels: false, useMaxWidth: true },
      state: { useMaxWidth: true },
      sequence: { useMaxWidth: true },
      gantt: { useMaxWidth: true },
      journey: { useMaxWidth: true },
      timeline: { useMaxWidth: true },
      themeVariables: {
        background: /^#[0-9a-fA-F]{6}$/.test(background) ? background : 'transparent'
      }
    };
  }

  // 白名单清洗：去掉可执行/可外联节点与外链属性，只保留纯几何与文本。
  var DROP_SELECTOR =
    'script, iframe, frame, frameset, object, embed, image, ' +
    'video, audio, source, track, canvas, form, input, button, textarea';

  function sanitize(root) {
    var dropped = root.querySelectorAll(DROP_SELECTOR);
    for (var i = 0; i < dropped.length; i += 1) {
      dropped[i].remove();
    }
    // Mindmap 的节点文字在 foreignObject 内，保留其中的排版元素。
    for (var label of root.querySelectorAll('foreignObject *')) {
      if (!/^(div|span|p|br|b|strong|i|em|code|small|sub|sup)$/.test(label.localName)) {
        label.replaceWith(document.createTextNode(label.textContent));
        continue;
      }
      for (var attr of Array.from(label.attributes)) {
        if (attr.name !== 'class' && attr.name !== 'style') label.removeAttribute(attr.name);
      }
    }
    for (var element of [root].concat(Array.from(root.querySelectorAll('*')))) {
      for (var attribute of Array.from(element.attributes)) {
        if (/^on/i.test(attribute.name)) element.removeAttribute(attribute.name);
      }
    }
    var linked = root.querySelectorAll('[href], [xlink\\:href], [src]');
    for (var j = 0; j < linked.length; j += 1) {
      linked[j].removeAttribute('href');
      linked[j].removeAttribute('xlink:href');
      linked[j].removeAttribute('src');
    }
    var foreignAttrs = root.querySelectorAll('[style]');
    for (var k = 0; k < foreignAttrs.length; k += 1) {
      var style = foreignAttrs[k].getAttribute('style') || '';
      if (/url\s*\(|expression|javascript:/i.test(style)) {
        foreignAttrs[k].removeAttribute('style');
      }
    }
    return root;
  }

  function insertSvg(svgText) {
    // 用 HTML 解析器宽松解析渲染结果（不挂载、不执行脚本），再按白名单清洗。
    var parsed = new DOMParser().parseFromString(svgText, 'text/html');
    var root = parsed.querySelector('svg');
    if (!root) {
      showError('渲染结果里没有可显示的 SVG 图形。');
      return;
    }
    sanitize(root);
    if (root.querySelectorAll('*').length > MAX_SVG_ELEMENTS) {
      showError(
        '图示过于复杂（元素数超过 ' + MAX_SVG_ELEMENTS + '），已放弃显示。'
      );
      return;
    }
    canvas.appendChild(document.importNode(root, true));
    attachViewport();
    finish(detectKind(lastSource));
  }

  function attachViewport() {
    var pointers = new Map();
    var x = 0, y = 0, scale = 1;
    function update() {
      canvas.style.transform = 'translate(' + x + 'px,' + y + 'px) scale(' + scale + ')';
    }
    stage.classList.add('has-diagram');
    update();
    stage.onpointerdown = function (event) {
      if (event.button !== 0 || pointers.size >= 2) return;
      stage.setPointerCapture(event.pointerId);
      pointers.set(event.pointerId, [event.clientX, event.clientY]);
    };
    stage.onpointermove = function (event) {
      var previous = pointers.get(event.pointerId);
      if (!previous) return;
      var next = [event.clientX, event.clientY];
      var other = Array.from(pointers.entries()).find(function (item) {
        return item[0] !== event.pointerId;
      });
      if (other) {
        var point = other[1];
        var distance = Math.hypot(previous[0] - point[0], previous[1] - point[1]);
        if (distance > 0) {
          var ratio = Math.min(5, Math.max(0.5, scale *
            Math.hypot(next[0] - point[0], next[1] - point[1]) / distance)) / scale;
          var origin = stage.getBoundingClientRect();
          x = (next[0] + point[0]) / 2 - origin.left -
            ((previous[0] + point[0]) / 2 - origin.left - x) * ratio;
          y = (next[1] + point[1]) / 2 - origin.top -
            ((previous[1] + point[1]) / 2 - origin.top - y) * ratio;
          scale *= ratio;
        }
      } else {
        x += next[0] - previous[0];
        y += next[1] - previous[1];
      }
      pointers.set(event.pointerId, next);
      update();
    };
    stage.onlostpointercapture = function (event) {
      pointers.delete(event.pointerId);
    };
  }

  function start(base64, dark, background) {
    var mine = (sequence += 1);
    setDark(dark, background);
    showRendering();
    current = { status: 'rendering', kind: '', error: '' };

    var source;
    try {
      source = decodeBase64(base64);
    } catch (error) {
      showError('图示源码不是有效的 UTF-8 文本。');
      return;
    }
    lastSource = source;

    var invalid = validate(source);
    if (invalid !== '') {
      showError(invalid);
      return;
    }
    if (!globalThis.mermaid || typeof globalThis.mermaid.render !== 'function') {
      showError('Mermaid 组件没有加载成功，无法渲染图示。');
      return;
    }

    var timer = setTimeout(function () {
      if (mine === sequence && current.status === 'rendering') {
        showError('图示渲染超时（超过 ' + RENDER_TIMEOUT_MS / 1000 + ' 秒）。');
      }
    }, RENDER_TIMEOUT_MS);

    try {
      globalThis.mermaid.initialize(mermaidConfig(dark === true, background));
      globalThis.mermaid
        .render('hatu-ai-mermaid-' + mine, source)
        .then(function (result) {
          if (mine !== sequence) {
            return;
          }
          clearTimeout(timer);
          insertSvg(result && result.svg ? result.svg : '');
        })
        .catch(function (error) {
          if (mine !== sequence) {
            return;
          }
          clearTimeout(timer);
          var message =
            error && error.message
              ? String(error.message)
              : '图示解析或排版失败。';
          showError(message.slice(0, 1500));
        });
    } catch (error) {
      clearTimeout(timer);
      showError(
        error && error.message ? String(error.message) : '图示渲染出现异常。'
      );
    }
  }

  globalThis.hatuMermaid = {
    start: start,
    state: function () {
      return JSON.stringify(current);
    }
  };

  // 首屏就绪标记：仅供宿主页面自查与自动化测试使用。
  stage.setAttribute('data-host-ready', 'true');
})();
