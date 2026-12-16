import { auth } from '@/lib/auth';

/**
 * Route protection: unauthenticated requests to app pages redirect to
 * `/login`, and active sessions are refreshed.
 *
 * The matcher must NOT run on:
 * - `api/` — the plain serverless functions (sync, household
 *   invite/join, calendar feed) authenticate via Bearer JWT, not the
 *   Neon session cookie; middleware would 307 mobile sync requests to
 *   /login ("Sync failed with status 307: Redirecting..."). The auth
 *   route handler under api/auth doesn't need middleware either.
 * - `.well-known/` — Android App Link verification fetches
 *   assetlinks.json unauthenticated.
 * - `join` — the public household invite landing page.
 * - Next static assets, favicon, login, and branding files.
 */
export default auth.middleware({ loginUrl: '/login' });

export const config = {
  matcher: [
    '/((?!api/|_next/static|_next/image|favicon.ico|\\.well-known/|join|login|branding).*)',
  ],
};
