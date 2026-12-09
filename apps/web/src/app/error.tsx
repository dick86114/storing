'use client';

import { useEffect } from 'react';

export default function AppError({ error, reset }: { error: Error & { digest?: string }; reset: () => void }) {
  useEffect(() => {
    console.error('Route error boundary caught:', error);
  }, [error]);

  return (
    <div style={{ minHeight: '60vh', display: 'grid', placeItems: 'center', padding: 24 }}>
      <div style={{ textAlign: 'center', maxWidth: 420 }}>
        <h1 style={{ fontSize: 20, marginBottom: 8, color: 'var(--text)' }}>这个页面没能加载出来</h1>
        <p style={{ color: 'var(--text-muted)', marginBottom: 20 }}>你可以重试，或返回首页继续使用。</p>
        <div style={{ display: 'flex', gap: 12, justifyContent: 'center' }}>
          <button type="button" onClick={() => reset()} style={buttonStyle}>重试</button>
          <button type="button" onClick={() => { window.location.href = '/'; }} style={{ ...buttonStyle, background: 'transparent', color: 'var(--text)', border: '1px solid var(--border)' }}>回到首页</button>
        </div>
      </div>
    </div>
  );
}

const buttonStyle = {
  minHeight: 40,
  padding: '0 20px',
  borderRadius: 8,
  border: 'none',
  background: 'var(--accent)',
  color: '#fff',
  cursor: 'pointer',
  fontSize: 14,
} as const;
