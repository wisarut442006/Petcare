import "server-only";
import { randomUUID } from "node:crypto";
import { mkdir, readFile, rename, unlink, writeFile } from "node:fs/promises";
import { dirname, join, resolve, sep } from "node:path";
import { supabaseDriver } from "./supabase";

/**
 * Object storage for medical files. Screens and tables only know a storage *key*
 * (e.g. "medical/2026/12/<uuid>.jpg"), never a path or URL, so switching driver changes nothing else.
 *
 *   STORAGE_DRIVER=local (default) → files under MEDIA_DIR (default <project>/.media, git-ignored)
 *   STORAGE_DRIVER=supabase        → private Supabase Storage bucket: SUPABASE_URL, SUPABASE_SECRET_KEY,
 *                                    SUPABASE_BUCKET (default petcare-media)
 *
 * Keys never contain the clinic: who may read a file is decided by the database row (RLS),
 * so a referral to another clinic can point at the same immutable object without copying it.
 * Files are served only through authenticated API routes — never from /public.
 */
export interface ObjectStorage {
  put(key: string, data: Buffer, contentType: string): Promise<void>;
  get(key: string): Promise<Buffer | null>;
  delete(key: string): Promise<void>;
  /** One-time URL the browser can PUT a new object to, for files too large for a serverless request body. */
  uploadUrl?(key: string): Promise<string>;
  /** Deletes objects directly inside `folder` older than the given age; returns how many. */
  purge?(folder: string, olderThanMs: number): Promise<number>;
}

const KEY_RE = /^[a-z0-9][a-z0-9/_.-]{0,199}$/;
export function assertKey(key: string) {
  if (!KEY_RE.test(key) || key.includes("..") || key.includes("//")) throw new Error(`invalid storage key: ${key}`);
  return key;
}

/** New immutable key: medical/YYYY/MM/<uuid><suffix>.<ext> */
export function newMediaKey(ext: string, suffix = "", id: string = randomUUID()) {
  const d = new Date();
  return assertKey(`medical/${d.getUTCFullYear()}/${String(d.getUTCMonth() + 1).padStart(2, "0")}/${id}${suffix}.${ext}`);
}

// ---- direct uploads: the browser puts the raw file in incoming/, the API then validates and stores it ----
const INCOMING = "incoming";
/** The key names who asked for it, so nobody can submit somebody else's upload. */
const incomingPrefix = (clinicId: number, userId: number) => `${INCOMING}/${clinicId}-${userId}-`;
export const newIncomingKey = (clinicId: number, userId: number) => assertKey(incomingPrefix(clinicId, userId) + randomUUID());
export const isIncomingKey = (key: string, clinicId: number, userId: number) =>
  KEY_RE.test(key) && key.startsWith(incomingPrefix(clinicId, userId)) && !key.slice(INCOMING.length + 1).includes("/");
/** Raw uploads that were never submitted (tab closed halfway): removed after a day. */
export const purgeIncoming = async () => (await storage().purge?.(INCOMING, 24 * 3600 * 1000)) ?? 0;

/** Streamed body: serverless hosts cap a buffered response (Vercel 4.5 MB), not a streamed one. */
export const streamOf = (data: Buffer) => new Blob([new Uint8Array(data)]).stream();

function localDriver(root: string): ObjectStorage {
  const base = resolve(root);
  const pathOf = (key: string) => {
    const p = resolve(base, ...assertKey(key).split("/"));
    if (!p.startsWith(base + sep)) throw new Error("storage key escapes MEDIA_DIR");
    return p;
  };
  return {
    async put(key, data) {
      const p = pathOf(key);
      await mkdir(dirname(p), { recursive: true });
      const tmp = `${p}.${randomUUID()}.tmp`; // write-then-rename: readers never see half a file
      await writeFile(tmp, data, { flag: "wx" });
      await rename(tmp, p);
    },
    async get(key) {
      try {
        return await readFile(pathOf(key));
      } catch (e) {
        if ((e as NodeJS.ErrnoException).code === "ENOENT") return null;
        throw e;
      }
    },
    async delete(key) {
      await unlink(pathOf(key)).catch((e) => {
        if ((e as NodeJS.ErrnoException).code !== "ENOENT") throw e;
      });
    },
  };
}

const g = globalThis as unknown as { objectStorage?: ObjectStorage };

export function storage(): ObjectStorage {
  if (g.objectStorage) return g.objectStorage;
  const driver = process.env.STORAGE_DRIVER ?? "local";
  if (driver === "local") return (g.objectStorage = localDriver(process.env.MEDIA_DIR || join(process.cwd(), ".media")));
  if (driver === "supabase") {
    const url = process.env.SUPABASE_URL;
    const key = process.env.SUPABASE_SECRET_KEY;
    if (!url || !key) throw new Error("STORAGE_DRIVER=supabase needs SUPABASE_URL and SUPABASE_SECRET_KEY");
    return (g.objectStorage = supabaseDriver({ url, key, bucket: process.env.SUPABASE_BUCKET || "petcare-media" }));
  }
  throw new Error(`unknown STORAGE_DRIVER=${driver} (use local or supabase)`);
}
