import { api } from "./client";

/** Serverless hosts refuse request bodies over ~4.5 MB (Vercel); stay under it with room for the form fields. */
export const MAX_BODY = 4 * 1024 * 1024;

/** Scales a photo to ≤ `side` px in the browser. Returns the original when the browser cannot decode it. */
export async function shrinkImage(file: File, side: number, type: "image/jpeg" | "image/png" = "image/jpeg"): Promise<Blob> {
  try {
    const bmp = await createImageBitmap(file, { imageOrientation: "from-image" });
    const k = Math.min(1, side / Math.max(bmp.width, bmp.height));
    const c = document.createElement("canvas");
    c.width = Math.round(bmp.width * k);
    c.height = Math.round(bmp.height * k);
    c.getContext("2d")!.drawImage(bmp, 0, 0, c.width, c.height);
    bmp.close();
    return await new Promise<Blob>((ok, no) => c.toBlob((b) => (b ? ok(b) : no(new Error("encode"))), type, 0.88));
  } catch {
    return file; // the server re-encodes and validates anyway
  }
}

/** The file as it is when small enough to send, otherwise a scaled-down copy. */
export const fitImage = async (file: File, side: number, type?: "image/jpeg" | "image/png"): Promise<Blob> =>
  file.size > MAX_BODY && file.type.startsWith("image/") ? shrinkImage(file, side, type) : file;

/**
 * Adds a medical file to the form. Large files (X-ray, PDF, DICOM) are never scaled down: they go
 * straight to the storage with a one-time URL, and the form carries only their key.
 */
export async function attachMedicalFile(fd: FormData, file: File) {
  if (file.size > 20 * 1024 * 1024) throw new Error("ไฟล์ต้องมีขนาดไม่เกิน 20 MB");
  if (file.size > MAX_BODY) {
    const { url, upload_key } = await api<{ url: string | null; upload_key: string | null }>("/medical-files/upload-url", { method: "POST" });
    if (url && upload_key) {
      const res = await fetch(url, { method: "PUT", headers: { "Content-Type": file.type || "application/octet-stream" }, body: file });
      if (!res.ok) throw new Error(`อัปโหลดไม่สำเร็จ (HTTP ${res.status}) กรุณาลองใหม่`);
      fd.set("upload_key", upload_key);
      fd.set("file_name", file.name);
      return;
    }
  }
  fd.set("file", file);
}
