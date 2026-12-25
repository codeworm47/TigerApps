export const CACHE_MAX_ITEMS = 1_000;

export class LruCache<V> {
	private readonly items = new Map<string, V>();

	constructor(readonly maxItems: number = CACHE_MAX_ITEMS) {}

	get size(): number {
		return this.items.size;
	}

	peek(key: string): V | undefined {
		return this.items.get(key);
	}

	get(key: string): V | undefined {
		const value = this.items.get(key);
		if (value === undefined) return undefined;
		this.items.delete(key);
		this.items.set(key, value);
		return value;
	}

	set(key: string, value: V): void {
		this.items.delete(key);
		this.items.set(key, value);
		while (this.items.size > this.maxItems) this.items.delete(this.items.keys().next().value as string);
	}

	delete(key: string): void {
		this.items.delete(key);
	}
}

export async function cacheKey(value: unknown): Promise<string> {
	const digest = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(JSON.stringify(value)));
	return [...new Uint8Array(digest)].map((b) => b.toString(16).padStart(2, "0")).join("");
}
