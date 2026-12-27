// Runs after the build. A content security policy tells the browser which
// scripts may run and which servers may be called. Next.js puts small scripts
// into every page, so each page lists the fingerprints of its own.
import { createHash } from 'node:crypto';
import { readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { join } from 'node:path';

const PROJECT = 'kaammitra-c4b5f';
const GOOGLE = ['identitytoolkit', 'securetoken', 'firestore', 'content-firebaseappcheck'];
// Razorpay's window loads its parts from several of these servers. Nothing else
// from outside may run on the page where people pay.
const RAZORPAY = 'https://*.razorpay.com';
const isLocal = process.env.NEXT_PUBLIC_EMULATOR === '1';

export function policyFor(html, local = isLocal) {
  const inline = [...html.matchAll(/<script(?![^>]*\ssrc=)[^>]*>([\s\S]*?)<\/script>/g)].map(
    ([, code]) => `'sha256-${createHash('sha256').update(code).digest('base64')}'`,
  );
  const connect = [
    "'self'",
    ...GOOGLE.map((name) => `https://${name}.googleapis.com`),
    `https://asia-south1-${PROJECT}.cloudfunctions.net`,
    'https://www.google.com/recaptcha/',
    RAZORPAY,
    ...(local ? ['http://127.0.0.1:9099', 'http://127.0.0.1:8080', 'http://127.0.0.1:5001'] : []),
  ];
  return [
    "default-src 'self'",
    `script-src 'self' ${[...new Set(inline)].join(' ')} https://www.google.com/recaptcha/ https://www.gstatic.com/recaptcha/ https://checkout.razorpay.com`,
    "style-src 'self' 'unsafe-inline'",
    `img-src 'self' data: ${RAZORPAY}`,
    `connect-src ${connect.join(' ')}`,
    `frame-src https://www.google.com/recaptcha/ ${RAZORPAY}`,
    "object-src 'none'",
    "base-uri 'none'",
    `form-action 'self' ${RAZORPAY}`,
  ].join('; ');
}

function main() {
  const folder = join(import.meta.dirname, '../out');
  const pages = readdirSync(folder, { recursive: true }).filter((name) => name.endsWith('.html'));
  for (const page of pages) {
    const path = join(folder, page);
    const html = readFileSync(path, 'utf8');
    const meta = `<meta http-equiv="Content-Security-Policy" content="${policyFor(html)}"/>`;
    if (!html.includes('<head>')) throw new Error(`${page} has no <head>.`);
    writeFileSync(path, html.replace('<head>', () => `<head>${meta}`));
  }
  console.log(`Security policy added to ${pages.length} pages.`);
}

if (process.argv[1] === import.meta.filename) main();
