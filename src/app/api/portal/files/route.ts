import { optNum, route } from "@/lib/api";
import { ownerFiles, ownerLink } from "@/lib/services/ownerRecords";

/** GET /api/portal/files?pet_id=&clinic_id= — pet owner: images / results the clinic shared (default: current clinic) */
export const GET = route(
  ["OWNER"],
  async ({ user, url }) => {
    const link = await ownerLink(user.userId, optNum(url.searchParams.get("clinic_id")) ?? user.clinicId);
    return ownerFiles(link, optNum(url.searchParams.get("pet_id")));
  },
  { noClinic: true },
);
