import { describe, expect, it } from 'vitest'
import { appSharePage } from '../../worker/share'
import type { Env } from '../../worker/types'

const template = '<!doctype html><html><head><link rel="icon" type="image/svg+xml" href="/favicon.svg" /><link rel="apple-touch-icon" sizes="180x180" href="/apple-touch-icon.png" /><title>MyApphub</title></head><body><div id="app"></div></body></html>'

function envFor(name: string | null, releaseNotes: string | null = null, protectedApp = false): Env {
  return {
    APPHUB_PROJECT_NAME: 'MyApphub',
    APPHUB_CANONICAL_ORIGIN: 'https://apphub.bensonday.cc',
    ASSETS: { fetch: async () => new Response(template, { headers: { 'Content-Type': 'text/html; charset=utf-8' } }) },
    DB: {
      prepare: (query: string) => ({
        bind: () => ({
          first: async () => query.includes('versions')
            ? { version_name: '1.3.0', build_number: '222', release_notes: releaseNotes }
            : name ? { slug: 'sample', name, password_hash: protectedApp ? 'hash' : null } : null,
          all: async () => ({ results: query.includes('variants') ? [{ platform: 'ios', current_version_id: 'v1', icon_key: 'icons/sample.png' }] : [] }),
        }),
      }),
    },
  } as unknown as Env
}

describe('app share page', () => {
  it('returns app-specific crawlable metadata and an absolute icon URL', async () => {
    const response = await appSharePage(new Request('https://apphub.bensonday.cc/app/sample'), envFor('A&B <Beta>'), 'sample')
    const html = await response.text()
    expect(html).toContain('<title>A&amp;B &lt;Beta&gt;（1.3.0.222）</title>')
    expect(html).toContain('property="og:title" content="A&amp;B &lt;Beta&gt;（1.3.0.222）"')
    expect(html).toContain('name="twitter:title" content="A&amp;B &lt;Beta&gt;（1.3.0.222）"')
    expect(html).toContain('property="og:description" content="iOS 应用安装页面')
    expect(html).toContain('property="og:image" content="https://apphub.bensonday.cc/assets/sample/ios/icon-sample.png"')
    expect(html).toContain('<link rel="icon" type="image/png" href="https://apphub.bensonday.cc/assets/sample/ios/icon-sample.png" />')
    expect(html).toContain('<link rel="apple-touch-icon" href="https://apphub.bensonday.cc/assets/sample/ios/icon-sample.png" />')
    expect(html).toContain('<div id="app"></div>')
  })

  it('uses current release notes as the description without exposing markup', async () => {
    const html = await (await appSharePage(new Request('https://apphub.bensonday.cc/app/sample'), envFor('Sample', '修复 <登录> & 优化体验\n新增功能'), 'sample')).text()
    expect(html).toContain('property="og:description" content="修复 &lt;登录&gt; &amp; 优化体验 新增功能"')
    expect(html).toContain('name="description" content="修复 &lt;登录&gt; &amp; 优化体验 新增功能"')
  })

  it('does not reveal release notes for password-protected apps', async () => {
    const html = await (await appSharePage(new Request('https://apphub.bensonday.cc/app/sample'), envFor('Sample', 'private notes', true), 'sample')).text()
    expect(html).not.toContain('private notes')
    expect(html).toContain('property="og:description" content="iOS 应用安装页面')
  })

  it('keeps the generic page for an unknown app', async () => {
    const html = await (await appSharePage(new Request('https://apphub.bensonday.cc/app/unknown'), envFor(null), 'unknown')).text()
    expect(html).toBe(template)
  })
})
