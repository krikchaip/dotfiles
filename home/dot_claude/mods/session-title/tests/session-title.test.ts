import type { SessionInfo } from 'claude-code'
import { describe, expect, test } from 'claude-code/testing'

const TRANSCRIPT = '/sessions/current.jsonl'
const customTitle = (title: string) => JSON.stringify({ type: 'custom-title', customTitle: title })

const cases = [
  {
    name: 'the current name stays with the old session',
    rows: [customTitle('Sourdough basics')],
    typed: '',
    expected: 'Sourdough basics',
  },
  {
    name: 'the latest name is used after a rename',
    rows: [customTitle('Sourdough basics'), customTitle('my-work')],
    typed: '',
    expected: 'my-work',
  },
  {
    name: 'an unnamed session is left alone',
    rows: [],
    typed: '',
    expected: '',
  },
  {
    name: 'a typed name wins',
    rows: [customTitle('Sourdough basics')],
    typed: 'release-prep',
    expected: 'release-prep',
  },
]

describe('/clear', () => {
  for (const { name, rows, typed, expected } of cases) {
    test(name, async ($, on) => {
      const received: string[] = []
      on('session.info', () => ({ value: { transcriptPath: TRANSCRIPT } as SessionInfo }))
      on('process.run', () => ({
        value: {
          exitCode: rows.length ? 0 : 1,
          stdout: rows.map(row => `${row}\n`).join(''),
          stderr: '',
          isStdoutTruncated: false,
          isStderrTruncated: false,
        },
      }))
      on('command.run', { command: 'clear' }, (_, e) => {
        received.push(e.args)
        return { text: '' }
      })

      await $.command.run({
        command: 'clear',
        args: typed,
        origin: { kind: 'composer' },
        presentation: { isFullscreen: true, columns: 140 },
      })

      expect(received).toEqual([expected])
    })
  }
})
