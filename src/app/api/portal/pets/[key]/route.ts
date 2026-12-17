import { badRequest, body, route } from "@/lib/api";
import { deleteHomePet, parsePetKey, petOverview, updateHomePet } from "@/lib/services/ownerPets";

type P = { key: string };
const homeId = (key: string) => {
  if (!parsePetKey(key).startsWith("h")) throw badRequest("แก้ไขได้เฉพาะสัตว์เลี้ยงที่คุณเพิ่มเอง — ข้อมูลของคลินิกแก้ที่คลินิก");
  return Number(key.slice(1));
};

/**
 * GET /api/portal/pets/:key — pet owner: one animal from every record linked to it — visits, vaccines,
 * appointments (each clinic's + outside-clinic ones tied to it) and weights, each tagged with where it is from.
 */
export const GET = route<P>(["OWNER"], async ({ user, params }) => petOverview(user.userId, params.key), { noClinic: true });

/** PUT /api/portal/pets/h<id> — edit a pet the owner added (same body as POST /api/portal/pets) */
export const PUT = route<P>(["OWNER"], async ({ req, user, params }) => updateHomePet(user.userId, homeId(params.key), await body(req)), { noClinic: true });

/** DELETE /api/portal/pets/h<id> — remove a pet the owner added, with its home weights and links */
export const DELETE = route<P>(["OWNER"], async ({ user, params }) => deleteHomePet(user.userId, homeId(params.key)), { noClinic: true });
