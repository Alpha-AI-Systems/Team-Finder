/**
 * The origin users actually reach the app on, for building redirect URLs.
 *
 * `new URL(req.url).origin` is wrong when Next runs as a standalone server
 * (Docker): it reflects the bind address (e.g. http://0.0.0.0:7860), not the
 * public domain. Order of preference:
 *   1. NEXT_PUBLIC_APP_URL, the configured public URL (cannot be spoofed)
 *   2. X-Forwarded-Host / X-Forwarded-Proto set by the platform's proxy
 *   3. Host header
 *   4. req.url (correct on Vercel and in `next dev`)
 */
export function getPublicOrigin(req: Request): string {
  const configured = process.env.NEXT_PUBLIC_APP_URL;
  if (configured) return configured.replace(/\/+$/, '');

  const url = new URL(req.url);
  const host = firstValue(req.headers.get('x-forwarded-host')) ?? req.headers.get('host');
  if (host) {
    const proto =
      firstValue(req.headers.get('x-forwarded-proto')) ?? url.protocol.replace(/:$/, '');
    return `${proto}://${host}`;
  }
  return url.origin;
}

/** Proxies may send a comma-separated list; the first entry is the client-facing one. */
function firstValue(header: string | null): string | null {
  const value = header?.split(',')[0]?.trim();
  return value ? value : null;
}
