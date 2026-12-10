/**
 * 有界 LRU Map：防止进程内缓存/防抖表在长时间运行后无限增长。
 * 读取会刷新最近使用顺序，超出容量时淘汰最久未使用的条目。
 */
export class BoundedLruMap<K, V> {
  private readonly map = new Map<K, V>();

  constructor(private readonly maxEntries: number) {}

  get(key: K): V | undefined {
    const value = this.map.get(key);
    if (value === undefined) return undefined;
    this.map.delete(key);
    this.map.set(key, value);
    return value;
  }

  has(key: K): boolean {
    return this.map.has(key);
  }

  set(key: K, value: V): this {
    if (this.map.has(key)) this.map.delete(key);
    this.map.set(key, value);
    while (this.map.size > this.maxEntries) {
      const oldest = this.map.keys().next().value;
      if (oldest === undefined) break;
      this.map.delete(oldest);
    }
    return this;
  }

  delete(key: K): boolean {
    return this.map.delete(key);
  }

  clear(): void {
    this.map.clear();
  }

  get size(): number {
    return this.map.size;
  }

  [Symbol.iterator](): IterableIterator<[K, V]> {
    return this.map.entries();
  }
}

type ByteEntry<V> = { value: V; bytes: number };

/**
 * 按字节预算淘汰的 LRU：用于缓存经过安全过滤的 HTML，
 * 避免几 MB 的正文缓存把进程内存无限撑大。
 */
export class ByteBoundedLruCache<K> {
  private readonly map = new Map<K, ByteEntry<string>>();
  private totalBytes = 0;

  constructor(private readonly maxBytes: number) {}

  get(key: K): string | undefined {
    const entry = this.map.get(key);
    if (!entry) return undefined;
    this.map.delete(key);
    this.map.set(key, entry);
    return entry.value;
  }

  set(key: K, value: string): void {
    const bytes = value.length * 2;
    const existing = this.map.get(key);
    if (existing) {
      this.totalBytes -= existing.bytes;
      this.map.delete(key);
    }
    this.map.set(key, { value, bytes });
    this.totalBytes += bytes;
    while (this.totalBytes > this.maxBytes && this.map.size > 1) {
      const oldest = this.map.keys().next().value;
      if (oldest === undefined) break;
      const entry = this.map.get(oldest);
      if (entry) this.totalBytes -= entry.bytes;
      this.map.delete(oldest);
    }
  }

  clear(): void {
    this.map.clear();
    this.totalBytes = 0;
  }

  get size(): number {
    return this.map.size;
  }
}
