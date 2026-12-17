import "server-only";
import { ApiError, conflict, notFound } from "../api";
import { query, queryOne, runOutsideClinic } from "../db";
import { notifyPetMatches } from "./ownerPets";
import { findOwnerAccount, type OwnerAccount } from "./session";

// Linking a clinic's owners record to a pet-owner app account (accounts belong to no clinic).
// Runs inside the staff member's clinic context: the owners record is always this clinic's own.

/** The app account linked to an owners record (read outside the clinic context, by id). */
export async function linkedAccount(userId: number | null): Promise<Pick<OwnerAccount, "email" | "full_name"> | null> {
  if (userId == null) return null;
  return runOutsideClinic(() => queryOne<{ email: string; full_name: string }>(`SELECT email, full_name FROM users WHERE user_id = $1`, [userId]));
}

async function link(ownerId: number, acc: OwnerAccount) {
  const owner = await queryOne<{ user_id: number | null }>(`SELECT user_id FROM owners WHERE owner_id = $1`, [ownerId]);
  if (!owner) throw notFound("ไม่พบเจ้าของสัตว์");
  if (owner.user_id === acc.user_id) return;
  if (owner.user_id != null) throw conflict("ทะเบียนนี้ผูกกับบัญชีอื่นอยู่แล้ว — ยกเลิกการผูกเดิมก่อน");
  const other = await queryOne<{ hn: string }>(`SELECT hn FROM owners WHERE user_id = $1`, [acc.user_id]);
  if (other) throw conflict(`บัญชีนี้ผูกกับทะเบียน ${other.hn} ของคลินิกนี้อยู่แล้ว`);
  await queryOne(`UPDATE owners SET user_id = $2 WHERE owner_id = $1`, [ownerId, acc.user_id]);
  // the owner (never the clinic) is asked whether same-name pets they already have are the same animal
  const pets = await query<{ pet_id: number }>(`SELECT pet_id FROM pets WHERE owner_id = $1`, [ownerId]);
  if (pets.length) await notifyPetMatches(acc.user_id, pets.map((p) => `p${p.pet_id}`));
}

/**
 * Counter confirmation: the owner gives the e-mail (or phone) they signed up with, staff link it.
 * A phone must match exactly one account.
 */
export async function linkAtCounter(ownerId: number, by: { email: string | null; phone: string | null }) {
  if (!by.email && !by.phone) throw new ApiError(400, "กรุณาระบุอีเมลหรือเบอร์โทรที่เจ้าของใช้สมัคร");
  const found = await findOwnerAccount(by.email ? { email: by.email } : { phone: by.phone });
  if (!found.length) throw notFound("ไม่พบบัญชีที่สมัครด้วยข้อมูลนี้ — ให้เจ้าของสมัครในแอปก่อน แล้วลองใหม่");
  if (found.length > 1) throw conflict("เบอร์นี้มีหลายบัญชี — กรุณาใช้อีเมลแทน");
  await link(ownerId, found[0]);
  return { email: found[0].email, full_name: found[0].full_name };
}

/**
 * When staff save an owners record whose e-mail is an existing (verified) account's e-mail, link it.
 * Silent when there is no such account or either side is already linked.
 */
export async function autoLinkByEmail(ownerId: number, email: string | null) {
  if (!email) return;
  const [acc] = await findOwnerAccount({ email });
  if (!acc) return;
  try {
    await link(ownerId, acc);
  } catch (e) {
    if (!(e instanceof ApiError)) throw e;
  }
}
