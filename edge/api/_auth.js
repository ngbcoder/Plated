const { jwtVerify, createRemoteJWKSet } = require('jose');

// Neon Managed Better Auth for this deployment. JWT_JWKS_URL / JWT_ISSUER /
// JWT_AUDIENCE env vars (set in Vercel) override these defaults. Neon Auth
// signs EdDSA tokens whose iss and aud are both the auth URL origin.
const NEON_AUTH_ORIGIN =
  'https://ep-ancient-darkness-aqmgruiy.neonauth.c-8.us-east-1.aws.neon.tech';
const JWKS_URL =
  process.env.JWT_JWKS_URL ||
  `${NEON_AUTH_ORIGIN}/neondb/auth/.well-known/jwks.json`;
const EXPECTED_ISSUER = process.env.JWT_ISSUER || NEON_AUTH_ORIGIN;
const EXPECTED_AUDIENCE = process.env.JWT_AUDIENCE || NEON_AUTH_ORIGIN;
const JWKS = createRemoteJWKSet(new URL(JWKS_URL));

/**
 * Verifies the Bearer JWT on a request.
 * Returns { userId } on success, or { status, body } describing the
 * 401 response to send. The dev-secret-token bypass only applies
 * outside production (local development).
 */
async function authenticate(req) {
  const authHeader = req.headers.authorization;
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    return {
      status: 401,
      body: { error: 'Missing or invalid Authorization Bearer token' },
    };
  }
  const token = authHeader.split(' ')[1];

  try {
    const { payload } = await jwtVerify(token, JWKS, {
      algorithms: ['EdDSA'],
      issuer: EXPECTED_ISSUER,
      audience: EXPECTED_AUDIENCE,
    });
    return { userId: payload.sub || 'anonymous' };
  } catch (authErr) {
    if (process.env.NODE_ENV !== 'production' && token === 'dev-secret-token') {
      return { userId: 'dev-user' };
    }
    return {
      status: 401,
      body: {
        error: 'Invalid or expired JWT token',
        details: String(authErr),
      },
    };
  }
}

module.exports = { authenticate };
