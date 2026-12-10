/**
 * 阅读器正文安全处理：只剥离可执行载体（script / on* / javascript:），
 * 绝不触碰任何内容排版标签、内联样式、代码块或公众号结构。
 */

export function hasExecutableContent(html: string) {
  return /<script\b|\son\w+\s*=|javascript:/i.test(html);
}

export function stripExecutableContent(root: ParentNode) {
  root.querySelectorAll('script').forEach((node) => node.remove());
  root.querySelectorAll('*').forEach((element) => {
    for (const attribute of Array.from(element.attributes)) {
      const name = attribute.name.toLowerCase();
      if (name.startsWith('on')) {
        element.removeAttribute(attribute.name);
        continue;
      }
      if ((name === 'href' || name === 'src' || name === 'xlink:href' || name === 'formaction')
        && /^\s*javascript:/i.test(attribute.value)) {
        element.removeAttribute(attribute.name);
      }
    }
  });
}

/**
 * 返回可安全插入的正文 HTML：
 * - 无可执行内容时原样返回，保证零改动；
 * - 存在可执行内容时用 DOMParser 解析后仅剥离危险载体，结构/样式/代码块不变。
 */
export function sanitizeArticleHtml(html: string) {
  if (!hasExecutableContent(html)) return html;
  const doc = new DOMParser().parseFromString(html, 'text/html');
  stripExecutableContent(doc);
  // DOMParser 会把顶层 <style> 移入 head，公众号内嵌样式必须显式带回，避免丢样式
  const headStyles = Array.from(doc.head.querySelectorAll('style'))
    .map((style) => style.outerHTML)
    .join('');
  return `${headStyles}${doc.body.innerHTML}`;
}
