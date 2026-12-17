'use client';

import { Suspense, useState } from 'react';
import { useRouter, useSearchParams } from 'next/navigation';
import { signIn, signUp } from '@/lib/auth-client';
import { clearAccessTokenCache } from '@/lib/sync';

/** Only same-origin absolute paths are honoured as post-login targets. */
function safeNextPath(raw: string | null): string {
  if (raw && raw.startsWith('/') && !raw.startsWith('//')) return raw;
  return '/recipes';
}

function LoginForm() {
  const router = useRouter();
  const searchParams = useSearchParams();
  const nextPath = safeNextPath(
    searchParams.get('next') || searchParams.get('callbackURL'),
  );

  const [isSignUp, setIsSignUp] = useState(false);
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [name, setName] = useState('');
  const [error, setError] = useState<string | null>(null);
  const [message, setMessage] = useState<string | null>(null);
  const [loading, setLoading] = useState(false);

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    setLoading(true);
    setError(null);
    setMessage(null);

    try {
      if (isSignUp) {
        const { error } = await signUp.email({
          name: name.trim(),
          email: email.trim(),
          password,
        });
        if (error) {
          setError(error.message || 'Sign-up failed');
          return;
        }
        setMessage(
          'Account created! Check your email if verification is ' +
            'required, then sign in.',
        );
        setIsSignUp(false);
      } else {
        const { error } = await signIn.email({
          email: email.trim(),
          password,
        });
        if (error) {
          setError(error.message || 'Sign-in failed');
          return;
        }
        clearAccessTokenCache();
        router.push(nextPath);
        router.refresh();
      }
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Network error');
    } finally {
      setLoading(false);
    }
  }

  async function handleSocialLogin(provider: 'google' | 'discord') {
    setError(null);
    setMessage(null);
    const { error } = await signIn.social({
      provider,
      callbackURL: `${window.location.origin}${nextPath}`,
    });
    // On success the browser navigates to the provider; only an
    // immediate error reaches this point.
    if (error) {
      setError(error.message || 'Social sign-in failed');
    }
  }

  return (
    <div className="max-w-md mx-auto py-12">
      <div className="bg-white rounded-3xl p-8 border border-[#E8E2D9] shadow-sm">
        <h1 className="text-2xl font-serif font-bold text-[#1E1B18] mb-2 text-center">
          {isSignUp ? 'Create Castiron Account' : 'Welcome Back'}
        </h1>
        <p className="text-sm text-[#78716C] mb-6 text-center">
          {isSignUp
            ? 'Sign up to sync recipes across all your devices'
            : 'Sign in to access your family recipe box'}
        </p>

        {error && (
          <div className="mb-4 p-3 rounded-xl bg-red-50 text-red-700 text-sm font-medium border border-red-200">
            {error}
          </div>
        )}

        {message && (
          <div className="mb-4 p-3 rounded-xl bg-emerald-50 text-emerald-700 text-sm font-medium border border-emerald-200">
            {message}
          </div>
        )}

        <form onSubmit={handleSubmit} className="space-y-4">
          {isSignUp && (
            <div>
              <label className="block text-xs font-semibold text-[#78716C] mb-1 uppercase tracking-wider">
                Name
              </label>
              <input
                type="text"
                required
                value={name}
                onChange={(e) => setName(e.target.value)}
                placeholder="Chef Jane"
                className="w-full px-4 py-2.5 rounded-xl border border-[#E8E2D9] focus:outline-none focus:ring-2 focus:ring-[#C85A32] bg-[#FAF7F2]"
              />
            </div>
          )}

          <div>
            <label className="block text-xs font-semibold text-[#78716C] mb-1 uppercase tracking-wider">
              Email Address
            </label>
            <input
              type="email"
              required
              value={email}
              onChange={(e) => setEmail(e.target.value)}
              placeholder="jane@example.com"
              className="w-full px-4 py-2.5 rounded-xl border border-[#E8E2D9] focus:outline-none focus:ring-2 focus:ring-[#C85A32] bg-[#FAF7F2]"
            />
          </div>

          <div>
            <label className="block text-xs font-semibold text-[#78716C] mb-1 uppercase tracking-wider">
              Password
            </label>
            <input
              type="password"
              required
              minLength={8}
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              placeholder="••••••••"
              className="w-full px-4 py-2.5 rounded-xl border border-[#E8E2D9] focus:outline-none focus:ring-2 focus:ring-[#C85A32] bg-[#FAF7F2]"
            />
          </div>

          <button
            type="submit"
            disabled={loading}
            className="w-full py-3 rounded-xl bg-[#C85A32] text-white font-semibold hover:bg-[#b04d27] transition-colors disabled:opacity-50 shadow-sm cursor-pointer"
          >
            {loading ? 'Processing...' : isSignUp ? 'Sign Up' : 'Sign In'}
          </button>
        </form>

        <div className="my-6 relative flex items-center justify-center">
          <div className="border-t border-[#E8E2D9] w-full" />
          <span className="bg-white px-3 text-xs text-[#78716C] uppercase font-semibold absolute">
            or continue with
          </span>
        </div>

        <div className="grid grid-cols-2 gap-3">
          <button
            type="button"
            onClick={() => handleSocialLogin('google')}
            className="py-2.5 px-4 rounded-xl border border-[#E8E2D9] hover:bg-[#FAF7F2] font-medium text-sm flex items-center justify-center gap-2 transition-colors cursor-pointer"
          >
            Google
          </button>
          <button
            type="button"
            onClick={() => handleSocialLogin('discord')}
            className="py-2.5 px-4 rounded-xl border border-[#E8E2D9] hover:bg-[#FAF7F2] font-medium text-sm flex items-center justify-center gap-2 transition-colors cursor-pointer"
          >
            Discord
          </button>
        </div>

        <div className="mt-6 text-center text-sm text-[#78716C]">
          {isSignUp ? 'Already have an account?' : "Don't have an account?"}{' '}
          <button
            type="button"
            onClick={() => {
              setIsSignUp(!isSignUp);
              setError(null);
              setMessage(null);
            }}
            className="text-[#C85A32] font-semibold hover:underline cursor-pointer"
          >
            {isSignUp ? 'Sign In' : 'Sign Up'}
          </button>
        </div>
      </div>
    </div>
  );
}

export default function LoginPage() {
  return (
    <Suspense>
      <LoginForm />
    </Suspense>
  );
}
