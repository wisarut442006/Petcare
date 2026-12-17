import { body, reqInt, route } from "@/lib/api";
import { recordOutcome } from "@/lib/services/externalClinics";

/**
 * POST /api/portal/external-appointments/:id/outcome — pet owner: did they go?
 * { attended: false } → missed
 * { attended: true, vaccinated_at?, vaccines?: [{ vaccine_name, next_due_date? }] } → done, and the vaccines go to the
 * owner's outside-clinic vaccine history (answering again replaces them).
 */
export const POST = route<{ id: string }>(
  ["OWNER"],
  async ({ req, user, params }) => recordOutcome(user.userId, reqInt(params.id, "ext_appt_id"), await body(req)),
  { noClinic: true },
);
