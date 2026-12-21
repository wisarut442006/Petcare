import "server-only";
import type { ObjectStorage } from "./index";

/**
 * Supabase Storage driver (private bucket, plain REST, no SDK).
 * SUPABASE_SECRET_KEY can read everything in the project: server only, never NEXT_PUBLIC_.
 */
export function supabaseDriver(cfg: { url: string; key: string; bucket: string }): ObjectStorage {
  const base = `${cfg.url.replace(/\/+$/, "")}/storage/v1`;
  const auth = { apikey: cfg.key, Authorization: `Bearer ${cfg.key}` };
  const json = { ...auth, "Content-Type": "application/json" };

  async function fail(what: string, res: Response): Promise<never> {
    const text = await res.text().catch(() => "");
    throw new Error(`supabase storage ${what}: HTTP ${res.status} ${text.slice(0, 200)}`);
  }

  async function removeMany(keys: string[]) {
    if (!keys.length) return;
    const res = await fetch(`${base}/object/${cfg.bucket}`, { method: "DELETE", headers: json, body: JSON.stringify({ prefixes: keys }) });
    if (!res.ok) await fail("delete", res); // keys that do not exist are not an error
  }

  return {
    async put(key, data, contentType) {
      const res = await fetch(`${base}/object/${cfg.bucket}/${key}`, {
        method: "POST", // create only: keys are immutable
        headers: { ...auth, "Content-Type": contentType, "Cache-Control": "max-age=3600" },
        body: new Uint8Array(data),
      });
      if (!res.ok) await fail("put", res);
    },
    async get(key) {
      const res = await fetch(`${base}/object/${cfg.bucket}/${key}`, { headers: auth, cache: "no-store" });
      if (res.ok) return Buffer.from(await res.arrayBuffer());
      // a missing object is HTTP 400 with statusCode "404" in the body
      const text = await res.text().catch(() => "");
      if (res.status === 404 || /"statusCode"\s*:\s*"?404/.test(text)) return null;
      throw new Error(`supabase storage get: HTTP ${res.status} ${text.slice(0, 200)}`);
    },
    delete: (key) => removeMany([key]),
    async uploadUrl(key) {
      const res = await fetch(`${base}/object/upload/sign/${cfg.bucket}/${key}`, { method: "POST", headers: auth });
      if (!res.ok) await fail("sign", res);
      return base + ((await res.json()) as { url: string }).url;
    },
    async purge(folder, olderThanMs) {
      const res = await fetch(`${base}/object/list/${cfg.bucket}`, {
        method: "POST",
        headers: json,
        body: JSON.stringify({ prefix: folder, limit: 1000, sortBy: { column: "created_at", order: "asc" } }),
      });
      if (!res.ok) await fail("list", res);
      const rows = (await res.json()) as { name: string; id: string | null; created_at: string | null }[];
      const limit = Date.now() - olderThanMs;
      const old = rows.filter((r) => r.id && r.created_at && Date.parse(r.created_at) < limit).map((r) => `${folder}/${r.name}`);
      await removeMany(old);
      return old.length;
    },
  };
}
