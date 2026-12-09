'use client';

import { useEffect } from 'react';

export default function GlobalError({ error, reset }: { error: Error & { digest?: string }; reset: () => void }) {
  useEffect(() => {
    console.error('Global error boundary caught:', error);
  }, [error]);

  return (
    <html lang="zh-CN">
      <body style={{ margin: 0, background: '#0b0b0c', color: '#f5f5f5', fontFamily: 'system-ui, -apple-system, sans-serif' }}>
        <main style={{ minHeight: '100vh', display: 'grid', placeItems: 'center', padding: 24 }}>
          <div style={{ textAlign: 'center', maxWidth: 420 }}>
            <h1 style={{ fontSize: 20, marginBottom: 8 }}>页面遇到了一点问题</h1>
            <p style={{ color: '#a1a1aa', marginBottom: 20 }}>应用遇到未预期的错误，你的数据没有丢失。</p>
            <div style={{ display: 'flex', gap: 12, justifyContent: 'center' }}>
              <button type="button" onClick={() => reset()} style={buttonStyle}>重试</button>
              <button type="button" onClick={() => { window.location.href = '/'; }} style={{ ...buttonStyle, background: 'transparent', color: '#f5f5f5', border: '1px solid #3f3f46' }}>回到首页</button>
            </div>
          </div>
        </main>
      </body>
    </html>
  );
}

const buttonStyle = {
  minHeight: 40,
  padding: '0 20px',
  borderRadius: 8,
  border: 'none',
  background: '#7c3aed',
  color: '#fff',
  cursor: 'pointer',
  fontSize: 14,
} as const;
