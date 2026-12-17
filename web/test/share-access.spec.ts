import { describe, expect, it } from 'vitest'
import { shareAccess } from '../../worker/data'
import { access } from '../../worker/public'
import type { Env } from '../../worker/types'

function envFor(passwordVersion = 2): Env {
  const app = { slug: 'sample', name: 'Sample', password_hash: 'protected', password_version: passwordVersion, deleted_at: null }
  const variant = { slug: 'sample', platform: 'android', current_version_id: 'v1', identifier: 'com.example.sample', icon_key: null }
  const version = { id: 'v1', slug: 'sample', platform: 'android', version_name: '1.0', release_notes: 'Update notes', file_size: 10 }
  return {
    APPHUB_HMAC_SECRET: 'a-secret-longer-than-thirty-two-characters',
    APPHUB_CANONICAL_ORIGIN: 'https://apphub.bensonday.cc',
    DB: { prepare: (sql: string) => ({ bind: () => ({
      first: async () => sql.includes('FROM apps') ? app : sql.includes('FROM versions') ? version : null,
      all: async () => ({ results: sql.includes('FROM variants') ? [variant] : [] }),
    }) }) },
  } as unknown as Env
}

describe('protected share links', () => {
  it('unlocks with an admin-issued token and revokes it when the password changes', async () => {
    const issued = await shareAccess(envFor(), 'sample')
    expect(issued.status).toBe(200)
    const { token } = await issued.json() as { token: string }
    const request = () => new Request('https://apphub.bensonday.cc/api/public/apps/sample/access', {
      method: 'POST', body: JSON.stringify({ platform: 'android', shareToken: token }),
    })
    const opened = await access(request(), envFor(), 'sample')
    expect(opened.status).toBe(200)
    expect((await opened.json() as { releaseNotes: string }).releaseNotes).toBe('Update notes')
    const revoked = await access(request(), envFor(3), 'sample')
    expect(revoked.status).toBe(401)
    expect((await revoked.json() as { code: string }).code).toBe('invalid_share_link')
  })
})
