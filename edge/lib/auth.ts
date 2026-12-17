import { createNeonAuth } from '@neondatabase/auth/next/server';

/**
 * Neon Auth (Managed Better Auth) server instance.
 *
 * `NEON_AUTH_BASE_URL` points at the same Neon Auth deployment the
 * mobile app and edge API use (see `lib/features/sync/auth_service.dart`
 * and `edge/api/_auth.js`). `NEON_AUTH_COOKIE_SECRET` (>= 32 chars)
 * signs session cookies; it must be set on Vercel Production. A
 * throwaway local secret is used off-Vercel so `next build`/`next dev`
 * work without env, but production deployments fail fast instead of
 * silently falling back to a known secret.
 */
export const NEON_AUTH_BASE_URL =
  process.env.NEON_AUTH_BASE_URL ||
  'https://ep-ancient-darkness-aqmgruiy.neonauth.c-8.us-east-1.aws.neon.tech/neondb/auth';

function cookieSecret(): string {
  const secret = process.env.NEON_AUTH_COOKIE_SECRET;
  if (secret) return secret;
  if (process.env.VERCEL || process.env.NODE_ENV === 'production') {
    // Local `next build` also runs with NODE_ENV=production but without
    // VERCEL set; only a real deployment must have the secret.
    if (process.env.VERCEL) {
      throw new Error(
        'NEON_AUTH_COOKIE_SECRET is not set. Generate one (at least 32 ' +
          'characters) and add it to the Vercel project environment.',
      );
    }
  }
  return 'castiron-web-local-dev-secret-not-for-production';
}

export const auth = createNeonAuth({
  baseUrl: NEON_AUTH_BASE_URL,
  cookies: {
    secret: cookieSecret(),
    sessionDataTtl: 300,
  },
});
