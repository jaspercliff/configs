/*
 * Markdown 中的 ```plantuml / ```puml 代码块 -> <img>
 * 由 live-preview.lua 内联注入到预览页面（不走静态资源目录，插件升级不丢失）。
 * 服务地址由注入的 window.LIVEPREVIEW_PLANTUML_SERVER 提供。
 * 编码格式与 plantuml.nvim 的 encoder.lua 保持一致：zlib deflate + PlantUML base64。
 */
(function () {
  'use strict';

  const BLOCK_LANGS = ['plantuml', 'puml'];
  const RENDERED_ATTR = 'data-plantuml-rendered';
  const RENDERED_VALUE = '1';
  const SELECTOR = BLOCK_LANGS
    .map(function (lang) {
      return 'pre > code.language-' + lang + ':not([' + RENDERED_ATTR + '])';
    })
    .join(', ');
  const ROOT_SELECTOR = '.markdown-body';
  const IMG_CLASS = 'livepreview-plantuml';
  const ERROR_CLASS = 'livepreview-plantuml-error';
  const ALPHABET = '0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-_';
  const FALLBACK_SERVER = 'http://127.0.0.1:18080';
  const PNG_PATH = '/png/';
  const DEFLATE_PREFIX = '~1';
  const HEX_PREFIX = '~h';
  const DEFLATE_FORMAT = 'deflate';
  const ERROR_MESSAGE =
    'PlantUML 渲染失败：请确认本地 plantuml-server 已启动（按 <leader>mp 会自动拉起 Docker 容器）';

  const server = window.LIVEPREVIEW_PLANTUML_SERVER || FALLBACK_SERVER;

  // PlantUML 自定义 base64：与 Lua encoder.lua 的 encode64 逐位等价
  function encode64(bytes) {
    let out = '';
    for (let i = 0; i < bytes.length; i += 3) {
      const c1 = bytes[i];
      const c2 = bytes[i + 1];
      const c3 = bytes[i + 2];
      const b1 = c1 >> 2;
      if (c2 === undefined) {
        const b2 = (c1 << 4) & 0x3f;
        out += ALPHABET[b1] + ALPHABET[b2];
        break;
      }
      const b2 = (((c1 & 0x3) << 4) | (c2 >> 4)) & 0x3f;
      if (c3 === undefined) {
        const b3 = ((c2 & 0xf) << 2) & 0x3f;
        out += ALPHABET[b1] + ALPHABET[b2] + ALPHABET[b3];
        break;
      }
      const b3 = (((c2 & 0xf) << 2) | (c3 >> 6)) & 0x3f;
      const b4 = c3 & 0x3f;
      out += ALPHABET[b1] + ALPHABET[b2] + ALPHABET[b3] + ALPHABET[b4];
    }
    return out;
  }

  function toHex(bytes) {
    let hex = '';
    for (let i = 0; i < bytes.length; i += 1) {
      hex += bytes[i].toString(16).padStart(2, '0');
    }
    return hex;
  }

  async function buildUrl(text) {
    const encoded = new TextEncoder().encode(text);
    // CompressionStream('deflate') 输出 zlib 包装，与 LibDeflate:CompressZlib 一致
    if (typeof CompressionStream !== 'undefined') {
      try {
        const stream = new Blob([encoded])
          .stream()
          .pipeThrough(new CompressionStream(DEFLATE_FORMAT));
        const compressed = new Uint8Array(await new Response(stream).arrayBuffer());
        return server + PNG_PATH + DEFLATE_PREFIX + encode64(compressed);
      } catch (err) {
        // 不支持则降级为无压缩 HEX 明文（URL 会变长，但一定能渲染）
      }
    }
    return server + PNG_PATH + HEX_PREFIX + toHex(encoded);
  }

  let rendering = false;

  async function render() {
    if (rendering) return;
    const blocks = document.querySelectorAll(SELECTOR);
    if (!blocks.length) return;
    rendering = true;
    // 先打标记，避免 await 期间被 MutationObserver 重复抓取
    blocks.forEach(function (code) {
      code.setAttribute(RENDERED_ATTR, RENDERED_VALUE);
    });
    try {
      for (const code of blocks) {
        const img = document.createElement('img');
        img.className = IMG_CLASS;
        img.alt = 'PlantUML diagram';
        img.style.maxWidth = '100%';
        img.onerror = function () {
          const hint = document.createElement('div');
          hint.className = ERROR_CLASS;
          hint.textContent = ERROR_MESSAGE;
          img.replaceWith(hint);
        };
        img.src = await buildUrl(code.textContent);
        const pre = code.parentElement;
        if (pre) pre.replaceWith(img);
      }
    } finally {
      rendering = false;
    }
  }

  // live-preview 每次文本变化都会重设 innerHTML，用 MutationObserver 兜住所有更新
  const root = document.querySelector(ROOT_SELECTOR);
  if (!root) return;
  new MutationObserver(function () {
    render();
  }).observe(root, { childList: true, subtree: true });
  render();
})();
