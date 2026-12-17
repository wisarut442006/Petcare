import { route } from "@/lib/api";
import { unlinkPet } from "@/lib/services/ownerPets";

/** DELETE /api/portal/pet-links/:key — pet owner: this record is not the same animal as the rest of its group */
export const DELETE = route<{ key: string }>(["OWNER"], async ({ user, params }) => unlinkPet(user.userId, params.key), { noClinic: true });
