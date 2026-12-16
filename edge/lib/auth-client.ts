'use client';

import { createAuthClient } from '@neondatabase/auth/next';

/**
 * Neon Auth browser client. Proxies through the same-origin
 * `/api/auth/[...path]` route handler, which forwards to Neon Auth and
 * manages session cookies for this origin.
 */
export const authClient = createAuthClient();

export const { signIn, signUp, signOut, useSession } = authClient;
