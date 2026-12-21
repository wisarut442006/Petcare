import "server-only";
import { after } from "next/server";

/**
 * Best-effort work the response does not wait for (e-mail, push). On a serverless host the process may
 * be frozen as soon as the response is sent; after() keeps it alive until the work is done. Outside a
 * request (the in-process timer of instrumentation.ts) after() throws, and the work simply runs.
 */
export function inBackground(work: Promise<unknown>, label: string) {
  const safe = work.catch((e) => console.error(`[${label}] failed`, e));
  try {
    after(safe);
  } catch {
    // no request scope: a long-running server, nothing to keep alive
  }
}
