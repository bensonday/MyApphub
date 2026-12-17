import { describe, expect, it } from 'vitest'
import { hashPassword, verifyPassword } from '../../worker/auth'

describe('share password hashing', () => {
  it('accepts a valid password with a Worker-compatible iteration count', async () => {
    const hash = await hashPassword('etutor123456')
    expect(hash).toMatch(/^pbkdf2-sha256\$100000\$/)
    expect(await verifyPassword('etutor123456', hash)).toBe(true)
    expect(await verifyPassword('wrong-password', hash)).toBe(false)
  })

  it('rejects passwords shorter than eight characters', async () => {
    await expect(hashPassword('1234567')).rejects.toThrow('8 to 256')
  })
})
