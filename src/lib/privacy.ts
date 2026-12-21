// Privacy notice (PDPA) — shared by the server (consent records) and the pages.
// Changing the notice in a way users must agree to again: bump PRIVACY_VERSION. Everyone is then
// asked to accept the new version at their next visit (AuthProvider gate).

export const PRIVACY_VERSION = "2026-12-18";
export const PRIVACY_UPDATED_TH = "18 ธันวาคม 2569";
/** the data controller named in the notice */
export const CONTROLLER = "ทีมผู้พัฒนา Pawbean";
/** contact for data-subject requests (NEXT_PUBLIC_PRIVACY_EMAIL); null until it is set */
export const PRIVACY_EMAIL: string | null = process.env.NEXT_PUBLIC_PRIVACY_EMAIL?.trim() || null;
