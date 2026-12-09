'use client';

import { type ReactNode, useRef, useState } from 'react';
import { CheckOutlined, DownOutlined, LoadingOutlined } from '@ant-design/icons';

type PullState = 'idle' | 'pulling' | 'ready' | 'refreshing' | 'done';

interface PullToRefreshProps {
  children: ReactNode;
  onRefresh: () => Promise<unknown> | unknown;
  disabled?: boolean;
  className?: string;
}

const TRIGGER_DISTANCE = 82;
const MAX_DISTANCE = 118;

function getMainScrollTop() {
  const main = document.querySelector('main');
  const listScroller = document.querySelector('[data-scroll-container="list"]');
  return Math.max(main?.scrollTop ?? 0, listScroller?.scrollTop ?? 0, window.scrollY);
}

export function PullToRefresh({ children, onRefresh, disabled = false, className }: PullToRefreshProps) {
  const startYRef = useRef<number | null>(null);
  const trackingRef = useRef(false);
  const refreshingRef = useRef(false);
  const distanceRef = useRef(0);
  const stateRef = useRef<PullState>('idle');
  const containerRef = useRef<HTMLDivElement>(null);
  const indicatorRef = useRef<HTMLDivElement>(null);
  const [state, setState] = useState<PullState>('idle');

  // 拖拽期间直接写 DOM，不触发 React 重渲染；仅状态文案切换时才 setState
  const applyDistance = (distance: number) => {
    distanceRef.current = distance;
    const container = containerRef.current;
    const indicator = indicatorRef.current;
    const current = stateRef.current;
    if (container) {
      container.style.transform = distance ? `translateY(${distance}px)` : '';
      container.style.transition = current === 'pulling' || current === 'ready' ? 'none' : 'transform 220ms ease';
      container.style.willChange = distance ? 'transform' : 'auto';
    }
    if (indicator) {
      indicator.style.opacity = distance > 0 || current === 'refreshing' || current === 'done' ? '1' : '0';
      indicator.style.transform = `translate(-50%, ${Math.max(-42, distance * -1 - 6)}px)`;
    }
  };

  const updateState = (next: PullState) => {
    if (stateRef.current === next) return;
    stateRef.current = next;
    setState(next);
  };

  const reset = (delay = 0) => {
    window.setTimeout(() => {
      trackingRef.current = false;
      startYRef.current = null;
      updateState('idle');
      applyDistance(0);
    }, delay);
  };

  const handleTouchStart = (event: React.TouchEvent<HTMLDivElement>) => {
    if (disabled || refreshingRef.current || getMainScrollTop() > 0) return;
    startYRef.current = event.touches[0]?.clientY ?? null;
    trackingRef.current = true;
  };

  const handleTouchMove = (event: React.TouchEvent<HTMLDivElement>) => {
    if (!trackingRef.current || startYRef.current === null || disabled || refreshingRef.current) return;

    const currentY = event.touches[0]?.clientY ?? startYRef.current;
    const delta = currentY - startYRef.current;
    if (delta <= 0) {
      updateState('idle');
      applyDistance(0);
      return;
    }

    if (getMainScrollTop() > 0) {
      trackingRef.current = false;
      updateState('idle');
      applyDistance(0);
      return;
    }

    if (event.cancelable) event.preventDefault();

    const easedDistance = Math.min(MAX_DISTANCE, Math.round(delta * 0.48));
    updateState(easedDistance >= TRIGGER_DISTANCE ? 'ready' : 'pulling');
    applyDistance(easedDistance);
  };

  const handleTouchEnd = async () => {
    if (!trackingRef.current || disabled || refreshingRef.current) {
      reset();
      return;
    }

    if (distanceRef.current < TRIGGER_DISTANCE) {
      reset();
      return;
    }

    refreshingRef.current = true;
    updateState('refreshing');
    applyDistance(64);

    try {
      await onRefresh();
      updateState('done');
      applyDistance(64);
      reset(520);
    } catch {
      // 刷新失败也必须复位，避免永久停在“刷新中”
      trackingRef.current = false;
      startYRef.current = null;
      updateState('idle');
      applyDistance(0);
    } finally {
      refreshingRef.current = false;
    }
  };

  const label = state === 'ready'
    ? '松开刷新'
    : state === 'refreshing'
      ? '刷新中'
      : state === 'done'
        ? '已刷新'
        : '下拉刷新';

  const icon = state === 'refreshing'
    ? <LoadingOutlined />
    : state === 'done'
      ? <CheckOutlined />
      : <DownOutlined />;

  return (
    <div
      ref={containerRef}
      className={className}
      onTouchStart={handleTouchStart}
      onTouchMove={handleTouchMove}
      onTouchCancel={() => reset()}
      onTouchEnd={handleTouchEnd}
      style={{
        position: 'relative',
        // transform 会在祖先链上创建新的包含块，破坏内部 position:sticky 的
        // 视口吸附参照——仅在下拉时才设置，避免常驻 transform 阻断吸附。
        transform: undefined,
      }}
    >
      <div
        ref={indicatorRef}
        className={`pull-refresh-indicator ${state}`}
        aria-hidden={state === 'idle'}
        style={{ opacity: 0, transform: 'translate(-50%, -6px)' }}
      >
        <span className="pull-refresh-status-icon">{icon}</span>
        <span>{label}</span>
      </div>
      {children}
    </div>
  );
}
