import { route } from "@/lib/api";
import { newIncomingKey, storage } from "@/lib/storage";

/**
 * POST /api/medical-files/upload-url — nurse / vet / manager: one-time URL to PUT a large file to
 * (serverless hosts refuse request bodies over ~4.5 MB). → { url, upload_key }, then send upload_key to
 * POST /api/medical-files. url is null when the storage has no direct upload (local disk): send the file itself.
 */
export const POST = route(["VET", "NURSE", "MANAGER"], async ({ user }) => {
  const s = storage();
  if (!s.uploadUrl) return { url: null, upload_key: null };
  const key = newIncomingKey(user.clinicId!, user.userId);
  return { url: await s.uploadUrl(key), upload_key: key };
});
