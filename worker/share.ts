import { appBySlug, variants, versionById } from './data'
import type { Env } from './types'

const escapeHTML = (value: string) => value.replace(/[&<>"']/g, char => ({
  '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;',
})[char]!)

export async function appSharePage(request: Request, env: Env, slug: string): Promise<Response> {
  const page = await env.ASSETS.fetch(request)
  if (!page.ok || !page.headers.get('content-type')?.includes('text/html')) return page

  const app = await appBySlug(env, slug)
  if (!app) return page
  const variantRows = await variants(env, slug)
  const available = variantRows.filter(variant => variant.current_version_id)
  let version = null
  for (const variant of available) {
    version = await versionById(env, slug, variant.platform, variant.current_version_id!)
    if (version) break
  }
  const platforms = available.map(variant => variant.platform === 'ios' ? 'iOS' : 'Android')
  const fallbackDescription = platforms.length
    ? `${platforms.join(' / ')} 应用安装页面 · 通过 ${env.APPHUB_PROJECT_NAME || 'MyApphub'} 安全分发`
    : `${env.APPHUB_PROJECT_NAME || 'MyApphub'} 应用页面`
  const description = !app.password_hash && version?.release_notes?.trim()
    ? version.release_notes.trim().replace(/\s+/g, ' ') : fallbackDescription
  const origin = (env.APPHUB_CANONICAL_ORIGIN || new URL(request.url).origin).replace(/\/$/, '')
  const url = `${origin}/app/${encodeURIComponent(slug)}`
  const imageVariant = available.find(variant => variant.icon_key) || variantRows.find(variant => variant.icon_key)
  const image = imageVariant?.icon_key
    ? `${origin}/assets/${encodeURIComponent(slug)}/${imageVariant.platform}/icon-${encodeURIComponent(imageVariant.icon_key.split('/').at(-1) || '')}`
    : `${origin}/apple-touch-icon.png`
  const iconType = imageVariant?.icon_key?.endsWith('.webp') ? 'image/webp'
    : imageVariant?.icon_key?.endsWith('.jpg') || imageVariant?.icon_key?.endsWith('.jpeg') ? 'image/jpeg' : 'image/png'
  const versionLabel = version && version.build_number && !version.version_name.endsWith(`.${version.build_number}`)
    ? `${version.version_name}.${version.build_number}` : version?.version_name
  const title = versionLabel ? `${app.name}（${versionLabel}）` : app.name
  const meta = [
    ['name', 'description', description],
    ['property', 'og:type', 'website'],
    ['property', 'og:site_name', env.APPHUB_PROJECT_NAME || 'MyApphub'],
    ['property', 'og:title', title],
    ['property', 'og:description', description],
    ['property', 'og:url', url],
    ['property', 'og:image', image],
    ['name', 'twitter:card', 'summary'],
    ['name', 'twitter:title', title],
    ['name', 'twitter:description', description],
    ['name', 'twitter:image', image],
  ].map(([kind, name, content]) => `<meta ${kind}="${name}" content="${escapeHTML(content)}" />`).join('\n    ')
  const html = (await page.text())
    .replace(/<title>[^<]*<\/title>/i, `<title>${escapeHTML(title)}</title>`)
    .replace(/<link rel="icon"[^>]*>/i, `<link rel="icon" type="${iconType}" href="${escapeHTML(image)}" />`)
    .replace(/<link rel="apple-touch-icon"[^>]*>/i, `<link rel="apple-touch-icon" href="${escapeHTML(image)}" />`)
    .replace(/<\/head>/i, `    <link rel="canonical" href="${escapeHTML(url)}" />\n    ${meta}\n  </head>`)
  const headers = new Headers(page.headers)
  headers.delete('content-length')
  headers.delete('etag')
  headers.set('Cache-Control', 'public, max-age=300')
  return new Response(request.method === 'HEAD' ? null : html, { status: page.status, headers })
}
