import { body, route } from "@/lib/api";
import { dismissMatch } from "@/lib/services/ownerPets";

/** POST /api/portal/pet-links/dismiss { a, b } — pet owner: a same-name suggestion is NOT the same animal; not suggested again */
export const POST = route(
  ["OWNER"],
  async ({ req, user }) => {
    const b = await body(req);
    return dismissMatch(user.userId, b.a as string, b.b as string);
  },
  { noClinic: true },
);
