import { NextRequest, NextResponse } from 'next/server';
import type { EmailOtpType } from '@supabase/supabase-js';
import { createClient } from '@/lib/supabaseServer';
import { getPublicOrigin } from '@/lib/publicOrigin';

/**
 * Verifies email links that carry a `token_hash` (Supabase's SSR email flow).
 *
 * Unlike the PKCE `?code=` flow handled by /auth/callback, this works when the
 * link is opened on a different device or browser than the one that requested
 * it, because nothing has to be read from the requesting browser's storage.
 *
 * The Supabase "Reset Password" email template must link here:
 *   {{ .SiteURL }}/auth/confirm?token_hash={{ .TokenHash }}&type=recovery&next=/auth/reset-password
 */
export async function GET(req: NextRequest) {
  const { searchParams } = new URL(req.url);
  const origin = getPublicOrigin(req);
  const tokenHash = searchParams.get('token_hash');
  const type = searchParams.get('type') as EmailOtpType | null;
  const next = safeNextPath(searchParams.get('next'), type);

  if (tokenHash && type) {
    const supabase = createClient();
    const { error } = await supabase.auth.verifyOtp({ type, token_hash: tokenHash });
    if (!error) {
      return NextResponse.redirect(`${origin}${next}`);
    }
    const target = type === 'recovery' ? '/auth/reset-password' : '/auth/login';
    return NextResponse.redirect(
      `${origin}${target}?error=${encodeURIComponent(error.message)}`
    );
  }

  return NextResponse.redirect(
    `${origin}/auth/login?error=${encodeURIComponent('Invalid or incomplete link')}`
  );
}

/** Only allow same-site relative paths, so the link can't redirect off-site. */
function safeNextPath(next: string | null, type: EmailOtpType | null): string {
  if (next && next.startsWith('/') && !next.startsWith('//')) return next;
  return type === 'recovery' ? '/auth/reset-password' : '/dashboard';
}
