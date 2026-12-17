import { body, route } from "@/lib/api";
import { createHomePet, ownerPets } from "@/lib/services/ownerPets";

/**
 * GET /api/portal/pets — pet owner: every record of their pets (each linked clinic's + ones they added
 * themselves), grouped into animals by the owner's links, plus same-name records to confirm.
 * { refs: PetRef[], groups: { key, keys, name, species, members }[], suggestions: { a, b }[] } — keys are p<pet_id> | h<home_pet_id>
 */
export const GET = route(["OWNER"], async ({ user }) => ownerPets(user.userId), { noClinic: true });

/**
 * POST /api/portal/pets — pet owner: add a pet themselves (no clinic needed)
 * { name*, species* (dog|cat|rabbit|bird|other), breed?, sex?, neutered?, birth_date?, color?, note? }
 * → { pet, suggestions } (same name + species records the owner may link right away). No clinic sees it.
 */
export const POST = route(["OWNER"], async ({ req, user }) => createHomePet(user.userId, await body(req)), { noClinic: true, status: 201 });
