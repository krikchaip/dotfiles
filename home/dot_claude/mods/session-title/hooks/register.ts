import type { EngineInterface, Register } from 'claude-code'

const readSavedName = async ($: EngineInterface): Promise<string | undefined> => {
  const { transcriptPath } = await $.session.info()
  if (!transcriptPath) return undefined

  const { stdout } = await $.process.run(['grep', '^{"type":"custom-title"', transcriptPath])
  const latest = stdout.trimEnd().split('\n').at(-1)
  if (!latest) return undefined

  const { customTitle } = JSON.parse(latest) as { customTitle: string }
  return customTitle
}

export const register: Register = on => {
  // Plain `/clear` carries the session name over. `/clear <name>` keeps the name
  // on the old session and starts the new one unnamed.
  on('command.run', { command: 'clear' }, async ($, e, next) => {
    if (e.args.trim()) return next(e)

    const name = await readSavedName($)
    return next(name ? { ...e, args: name } : e)
  }).catch((_, e, next) => next(e))
}
