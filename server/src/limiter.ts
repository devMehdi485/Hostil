/** Seau à jetons par clé, en mémoire. */
export class Limiter {
  private buckets = new Map<string, { left: number; at: number }>();

  constructor(private burst: number, private perMinute: number) {}

  ok(key: string): boolean {
    const now = Date.now();
    if (this.buckets.size > 5000) {
      for (const [k, b] of this.buckets) if (now - b.at > 10 * 60_000) this.buckets.delete(k);
    }
    const b = this.buckets.get(key) ?? { left: this.burst, at: now };
    b.left = Math.min(this.burst, b.left + ((now - b.at) / 60_000) * this.perMinute);
    b.at = now;
    this.buckets.set(key, b);
    if (b.left < 1) return false;
    b.left--;
    return true;
  }
}
