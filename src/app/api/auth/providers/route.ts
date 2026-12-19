import { NextResponse } from "next/server";
import { googleConfigured } from "@/lib/services/google";
import { smtpConfigured } from "@/lib/services/mail";

// GET /api/auth/providers — Public: which sign-in options are configured.
// google_client_id: the web OAuth client ID (a public value). The mobile app asks Google for an ID token
// issued to it (serverClientId), which POST /api/auth/google/token and /link accept.
export function GET() {
  return NextResponse.json({
    google: googleConfigured(),
    google_client_id: process.env.GOOGLE_CLIENT_ID || null,
    email_delivery: smtpConfigured(),
  });
}
