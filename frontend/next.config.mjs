import { withSentryConfig } from '@sentry/nextjs';

// Docker builds set NEXT_OUTPUT_STANDALONE=1 to get a self-contained server
// (.next/standalone/server.js). Vercel builds leave it unset and are unchanged.
const standalone = process.env.NEXT_OUTPUT_STANDALONE === '1';

// When set (Docker), the browser calls the backend on the same origin at
// /backend/*, and Next proxies to this URL. Rewrites are resolved at build time,
// so this must be present during `next build`.
const backendInternalUrl = process.env.BACKEND_INTERNAL_URL;

/** @type {import('next').NextConfig} */
const nextConfig = {
  eslint: {
    ignoreDuringBuilds: true,
  },
  ...(standalone ? { output: 'standalone' } : {}),
  experimental: {
    // Agent replies can take longer than the 30s default proxy timeout.
    proxyTimeout: 180_000,
  },
  async rewrites() {
    if (!backendInternalUrl) return [];
    return [{ source: '/backend/:path*', destination: `${backendInternalUrl}/:path*` }];
  },
};

export default withSentryConfig(nextConfig, {
  silent: true,
  disableLogger: true,
  sourcemaps: {
    disable: !process.env.SENTRY_AUTH_TOKEN,
  },
});
