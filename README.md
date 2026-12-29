# Smart Attendance (inside Academia Pro)
## Folder structure (GitHub Pages root)
index.html (main app) · attend.html (UI, IndexedDB, sync, scan, thermal, CSV) · sw.js (offline + push) · attend.webmanifest · icon-*.png · schema.sql (already applied to Supabase)
## Security checklist
- [x] Supabase Auth; roles and ownership enforced by RLS and RPCs, never by the browser
- [x] Attendance written only by sync_attendance(); identity comes from auth.uid()
- [x] Signed QR, duplicate block per student and per device per day, idempotent client_uuid, 30/hour limit
- [x] Parameterized calls, HTML escaping, CSV formula protection
- [x] Temperature can only be set by staff
- [ ] A permanent QR can be photographed and used from elsewhere; use the rotating QR (▦ → حضور QR) when presence matters
- [ ] Offline scan time and device_id come from the phone and can be faked (48h window limits it)
- [ ] Test on real Android and iPhone before relying on it
## Limits
An HTTPS page cannot call an http:// terminal; the terminal needs HTTPS and CORS. Docker is not included: hosting is static files plus Supabase.
