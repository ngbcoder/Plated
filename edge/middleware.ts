import { auth } from '@/lib/auth';

/**
 * Route protection: unauthenticated requests to app routes (everything
 * except the login page and auth endpoints) redirect to `/login`, and
 * active sessions are refreshed. The matcher keeps Next's static
 * assets and the auth handler itself out of the redirect loop.
 */
export default auth.middleware({ loginUrl: '/login' });

export const config = {
  matcher: [
    '/((?!_next/static|_next/image|favicon.ico|api/auth|login|branding).*)',
  ],
};
