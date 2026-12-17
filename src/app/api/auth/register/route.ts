import bcrypt from "bcryptjs";
import { ApiError, badRequest, body, conflict, publicRoute, reqPassword, reqPhone, reqStr } from "@/lib/api";
import { EMAIL_TICKET_COOKIE, readCookie, verifyEmailTicket } from "@/lib/auth";
import { withTransaction } from "@/lib/db";
import { acceptPrivacyTx, requirePrivacyAccepted } from "@/lib/services/consent";
import { createOwnerAccount, issueSession, loadAuthUser } from "@/lib/services/session";

// POST /api/auth/register — Public: sign-up step 3. Needs the ticket from /register/verify-otp;
// the e-mail comes from the ticket, not from the form. Creates the OWNER account (no clinic: clinics
// link it at their counter, or automatically when they already recorded this e-mail) and signs in.
// accept_privacy: true is required (the privacy-notice checkbox); the accepted version is recorded.
export const POST = publicRoute(async ({ req }) => {
  const b = await body(req);
  const token = typeof b.verification_token === "string" ? b.verification_token : readCookie(req, EMAIL_TICKET_COOKIE);
  const email = await verifyEmailTicket(token);
  if (!email) throw new ApiError(401, "กรุณายืนยันอีเมลด้วยรหัส OTP ก่อนสมัครสมาชิก (หรือการยืนยันหมดอายุแล้ว)");

  const fullName = reqStr(b.full_name, "ชื่อ-นามสกุล");
  if (fullName.length > 150) throw badRequest("ชื่อยาวเกินไป");
  const phone = reqPhone(b.phone);
  const passwordHash = await bcrypt.hash(reqPassword(b.password), 10);
  requirePrivacyAccepted(b);

  const userId = await withTransaction(async (c) => {
    const taken = await c.query(`SELECT 1 FROM users WHERE lower(email) = $1`, [email]);
    if (taken.rowCount) throw conflict("อีเมลนี้มีบัญชีอยู่แล้ว กรุณาเข้าสู่ระบบ");
    const id = await createOwnerAccount(c, { email, fullName, phone, passwordHash });
    await acceptPrivacyTx(c, id);
    return id;
  });

  const res = await issueSession((await loadAuthUser(userId))!);
  res.cookies.set(EMAIL_TICKET_COOKIE, "", { path: "/api/auth/register", maxAge: 0 });
  return res;
});
