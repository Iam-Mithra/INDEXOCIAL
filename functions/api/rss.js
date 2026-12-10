// First-party Cloudflare Pages Function for INDEXOCIAL Web/PWA RSS feeds.
// Replaces untrusted third-party CORS proxies with a strict domain allowlist.

const ALLOWED_RSS_HOSTS = new Set([
  'educaloi.qc.ca',
  'www.educaloi.qc.ca',
  'banquesalimentaires.org',
  'www.banquesalimentaires.org',
  'opc.gouv.qc.ca',
  'www.opc.gouv.qc.ca',
  'gazette.gc.ca',
  'www.gazette.gc.ca',
  'frapru.qc.ca',
  'www.frapru.qc.ca',
  'rclalq.qc.ca',
  'www.rclalq.qc.ca',
  'pauvrete.qc.ca',
  'www.pauvrete.qc.ca',
  'centraide-mtl.org',
  'www.centraide-mtl.org',
  'fadoq.ca',
  'www.fadoq.ca',
  'opq.org',
  'www.opq.org',
  'aubasdelechelle.ca',
  'www.aubasdelechelle.ca',
  'aqps.info',
  'www.aqps.info',
  // Old domains kept so cached feed lists redirect to the new ones
  'fede.qc.ca',
  'www.fede.qc.ca',
  'fmhf.ca',
  'www.fmhf.ca',
  'rcaaq.info',
  'www.rcaaq.info',
  'rcaaq.ca',
  'www.rcaaq.ca',
  'aqdr.org',
  'www.aqdr.org',
  'tcri.qc.ca',
  'www.tcri.qc.ca',
  'cophan.org',
  'www.cophan.org',
  'liguedesdroits.ca',
  'www.liguedesdroits.ca',
  'fondationjeunesentete.org',
  'www.fondationjeunesentete.org',
  // Replacement sources (Dec 2026) for discontinued feeds
  'api.io.canada.ca',
  'acsmmontreal.qc.ca',
  'www.acsmmontreal.qc.ca',
  'procheaidance.quebec',
  'www.procheaidance.quebec',
  'aqpsud.org',
  'www.aqpsud.org',
]);

const MAX_RESPONSE_BYTES = 5 * 1024 * 1024; // 5 MB cap (liguedesdroits.ca feed is ~3.4 MB)
const UPSTREAM_TIMEOUT_MS = 8000;

export async function onRequestGet(context) {
  const requestUrl = new URL(context.request.url);
  const rawTarget = requestUrl.searchParams.get('url');

  if (!rawTarget) {
    return new Response('Missing url parameter', { status: 400 });
  }

  let targetUrl;
  try {
    targetUrl = new URL(rawTarget);
  } catch {
    return new Response('Invalid target URL', { status: 400 });
  }

  if (targetUrl.protocol !== 'https:' || !ALLOWED_RSS_HOSTS.has(targetUrl.hostname.toLowerCase())) {
    return new Response('Feed domain not allowed', { status: 403 });
  }

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), UPSTREAM_TIMEOUT_MS);

  try {
    const upstream = await fetch(targetUrl.toString(), {
      method: 'GET',
      redirect: 'follow',
      signal: controller.signal,
      headers: {
        'User-Agent': 'INDEXOCIAL-QC-RSS/2.3 (+https://indexocial.pages.dev)',
        Accept: 'application/rss+xml, application/atom+xml, application/xml, text/xml;q=0.9, */*;q=0.1',
      },
    });

    if (!upstream.ok) {
      return new Response(`Upstream error ${upstream.status}`, { status: 502 });
    }

    // Re-validate final URL after any HTTP redirect
    const finalUrl = new URL(upstream.url || targetUrl.toString());
    if (finalUrl.protocol !== 'https:' || !ALLOWED_RSS_HOSTS.has(finalUrl.hostname.toLowerCase())) {
      return new Response('Redirected domain not allowed', { status: 403 });
    }

    const buffer = await upstream.arrayBuffer();
    if (buffer.byteLength > MAX_RESPONSE_BYTES) {
      return new Response('Upstream feed too large', { status: 413 });
    }

    return new Response(buffer, {
      status: 200,
      headers: {
        'Content-Type': 'application/xml; charset=utf-8',
        'Cache-Control': 'public, max-age=300',
        'X-Content-Type-Options': 'nosniff',
      },
    });
  } catch {
    return new Response('Upstream RSS fetch failed', { status: 504 });
  } finally {
    clearTimeout(timer);
  }
}
