import { badRequest, route } from "@/lib/api";
import { MAX_SLIP_BYTES, storeSlip } from "@/lib/services/externalClinics";

/**
 * POST /api/portal/external-slips — pet owner: upload a photo of an outside clinic's appointment slip
 * (multipart: file = JPG, PNG or WebP). Re-encoded without metadata. → { slip_id }
 * Attach it to appointments with slip_id; read it with POST /api/portal/external-slips/:id/scan.
 */
export const POST = route(
  ["OWNER"],
  async ({ req, user }) => {
    let form: FormData;
    try {
      form = await req.formData();
    } catch {
      throw badRequest("ต้องส่งเป็น multipart/form-data");
    }
    const file = form.get("file");
    if (!(file instanceof File) || !file.size) throw badRequest("กรุณาเลือกรูปใบนัด");
    if (file.size > MAX_SLIP_BYTES) throw badRequest("รูปต้องมีขนาดไม่เกิน 10 MB");
    const { slip_id } = await storeSlip(user.userId, Buffer.from(await file.arrayBuffer()));
    return { slip_id };
  },
  { noClinic: true, status: 201 },
);
