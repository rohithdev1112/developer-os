import type { Metadata, Viewport } from 'next';
import { Inter } from 'next/font/google';
import { headers } from 'next/headers';
import type { ReactNode } from 'react';
import './globals.css';

const inter = Inter({
  subsets: ['latin'],
  display: 'swap',
  variable: '--font-inter',
  preload: true,
});

export const metadata: Metadata = {
  title: {
    default: '<APP_NAME>',
    template: '%s | <APP_NAME>',
  },
  description: '<APP_SHORT_DESCRIPTION>',
  applicationName: '<APP_NAME>',
  referrer: 'strict-origin-when-cross-origin',
  robots: {
    index: false,
    follow: false,
  },
  formatDetection: {
    email: false,
    address: false,
    telephone: false,
  },
};

export const viewport: Viewport = {
  width: 'device-width',
  initialScale: 1,
  themeColor: [
    { media: '(prefers-color-scheme: light)', color: '#ffffff' },
    { media: '(prefers-color-scheme: dark)', color: '#09090b' },
  ],
};

interface RootLayoutProps {
  readonly children: ReactNode;
}

/**
 * Hardened Next.js App Router Root Layout:
 * - Reads per-request CSP nonce injected by `middleware.ts`
 * - Zero inline un-nonced scripts
 * - Self-hosted font optimization via `next/font`
 * - Accessible skip-to-content link & semantic landmark structure
 */
export default async function RootLayout({ children }: RootLayoutProps): Promise<ReactNode> {
  const headerStore = await headers();
  const nonce = headerStore.get('x-nonce') ?? undefined;

  return (
    <html lang="en" className={inter.variable} suppressHydrationWarning>
      <body
        className="min-h-dvh bg-background font-sans text-foreground antialiased selection:bg-primary/20"
        data-csp-nonce={nonce}
      >
        <a
          href="#main-content"
          className="sr-only focus:not-sr-only focus:fixed focus:left-4 focus:top-4 focus:z-50 focus:rounded-md focus:bg-primary focus:px-4 focus:py-2 focus:text-sm focus:font-medium focus:text-primary-foreground focus:outline-none focus:ring-2 focus:ring-ring"
        >
          Skip to main content
        </a>

        <main id="main-content" tabIndex={-1} className="outline-none">
          {children}
        </main>
      </body>
    </html>
  );
}
