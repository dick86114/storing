import assert from 'node:assert/strict';
import { test } from 'node:test';
import { JSDOM } from 'jsdom';

const dom = new JSDOM('<!doctype html><html><body></body></html>', { url: 'http://localhost:1050' });
globalThis.DOMParser = dom.window.DOMParser;

const { sanitizeArticleHtml } = await import('../src/lib/articleHtml.ts');

test('无危险内容的正文原样返回，不做任何重排（无损）', () => {
  const html = '<div class="rich_media_content"><pre><code>const a = 1 &lt; 2;\n  return a;</code></pre><p style="text-align:center">正文</p></div>';
  assert.equal(sanitizeArticleHtml(html), html);
});

test('保留代码块/公众号样式结构，同时剥离 script、on* 与 javascript:', () => {
  const html = [
    '<style>.wechat-chat{color:#333}</style>',
    '<div class="wechat-chat">',
    '<pre><code>if (x &lt; 1) { return "a" }</code></pre>',
    '<p>公众号正文</p>',
    '<img src="https://example.com/a.png" onerror="alert(1)" alt="图">',
    '<a href="javascript:alert(1)">点我</a>',
    '<script>alert(1)</script>',
    '</div>',
  ].join('');

  const output = sanitizeArticleHtml(html);

  // 结构与样式、代码块完整保留
  assert.match(output, /<style>/);
  assert.match(output, /class="wechat-chat"/);
  assert.match(output, /<pre><code>if \(x &lt; 1\)/);
  assert.match(output, /公众号正文/);
  assert.match(output, /src="https:\/\/example.com\/a.png"/);

  // 可执行载体被移除
  assert.doesNotMatch(output, /onerror=/i);
  assert.doesNotMatch(output, /javascript:/i);
  assert.doesNotMatch(output, /<script/i);
});
