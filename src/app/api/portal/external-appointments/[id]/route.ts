import { body, notFound, reqInt, route } from "@/lib/api";
import { deleteExternalAppointment, getExternalAppointment, parseExternal, updateExternalAppointment } from "@/lib/services/externalClinics";

type P = { id: string };

/** GET /api/portal/external-appointments/:id — pet owner: one of their outside-clinic appointments */
export const GET = route<P>(
  ["OWNER"],
  async ({ user, params }) => {
    const row = await getExternalAppointment(user.userId, reqInt(params.id, "ext_appt_id"));
    if (!row) throw notFound("ไม่พบนัดหมาย");
    return row;
  },
  { noClinic: true },
);

/** PUT /api/portal/external-appointments/:id — same body as POST (+ status?: scheduled|done|missed|cancelled) */
export const PUT = route<P>(
  ["OWNER"],
  async ({ req, user, params }) => {
    const b = await body(req);
    return updateExternalAppointment(user.userId, reqInt(params.id, "ext_appt_id"), { ...parseExternal(b), status: b.status as string | undefined });
  },
  { noClinic: true },
);

/** DELETE /api/portal/external-appointments/:id */
export const DELETE = route<P>(["OWNER"], async ({ user, params }) => deleteExternalAppointment(user.userId, reqInt(params.id, "ext_appt_id")), { noClinic: true });
