import { NextRequest, NextResponse } from 'next/server';
import { createClient } from '@/lib/supabaseServer';
import { getUniversityFromEmail } from '@/data/universities';
import { logger } from '@/lib/logger';
import { getPublicOrigin } from '@/lib/publicOrigin';

export async function GET(req: NextRequest) {
  const requestUrl = new URL(req.url);
  const origin = getPublicOrigin(req);
  const code = requestUrl.searchParams.get('code');
  const nextParam = requestUrl.searchParams.get('next');
  // Only same-site relative paths, so the link can't redirect off-site.
  const next = nextParam && nextParam.startsWith('/') && !nextParam.startsWith('//') ? nextParam : '/dashboard';

  if (code) {
    const supabase = createClient();  

    // Exchange the code for a session
    const { error } = await supabase.auth.exchangeCodeForSession(code);

    if (error) {
      // Recovery links go back to the reset page so the user sees why it failed
      const errorTarget = next === '/auth/reset-password' ? '/auth/reset-password' : '/auth/login';
      return NextResponse.redirect(
        `${origin}${errorTarget}?error=${encodeURIComponent(error.message)}`
      );
    }

    // Get the authenticated user
    const { data: { user } } = await supabase.auth.getUser();

    if (user) {
      // Create profile entry if it doesn't exist
      const { data: existingProfile } = await supabase
        .from('profiles')
        .select('id')
        .eq('id', user.id)
        .single();

      if (!existingProfile) {
        const university = getUniversityFromEmail(user.email!);
        if (!university) {
          return NextResponse.redirect(
            `${origin}/auth/login?error=${encodeURIComponent('Unrecognized university email')}`
          );
        }

        const { error: insertError } = await supabase.from('profiles').insert({
          id: user.id,
          email: user.email!,
          name: user.user_metadata?.name || 'Student',
          username: user.email?.split('@')[0] || `user_${user.id.slice(0, 8)}`,
          university,
          verification_method: 'email_domain',
        });

        if (insertError) {
          logger.error('[callback] Profile creation error:', insertError);
          return NextResponse.redirect(
            `${origin}/auth/login?error=${encodeURIComponent('Failed to create profile')}`
          );
        }
      }
    }

    // Redirect after successful verification (dashboard unless ?next= was given)
    return NextResponse.redirect(`${origin}${next}`);
  }

  // No code provided, redirect to login
  return NextResponse.redirect(`${origin}/auth/login`);
}
