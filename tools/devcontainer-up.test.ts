import { test } from 'node:test'
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { chmodSync, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs'
import { homedir } from 'node:os'
import { join } from 'node:path'

import { decideOpen, regenerateConfiguration } from '../src/open/open.ts'

/**
 * Brings a container up from a configuration this extension generated, using
 * the reference implementation of the same specification, and asserts what the
 * **running container** got.
 *
 * Asserting the generated file instead was rejected at the story gate: it
 * proves only that we wrote what we meant to write, which is the tautology that
 * misses a field whose name is wrong and which the tooling therefore ignores in
 * silence. The spike found exactly that class of problem once already.
 *
 * The image is an `alpine` with the metadata label, so this costs seconds
 * rather than the minutes a real project image would — the same reason the
 * template's booted harness grew a stand-in.
 */

/**
 * Runs a command and, when it fails, says what it printed. `execFileSync`
 * throws an error whose message is only the command line, so the reason ends up
 * nowhere — which is the failure shape this whole project exists to avoid.
 */
const sh = (cmd: string, args: string[], cwd?: string): string => {
  try {
    return execFileSync(cmd, args, { encoding: 'utf8', cwd, stdio: ['ignore', 'pipe', 'pipe'] })
  } catch (error) {
    const e = error as { stdout?: string; stderr?: string; message?: string }
    throw new Error(
      `${cmd} ${args.join(' ')} failed\n--- stdout\n${e.stdout ?? ''}\n--- stderr\n${e.stderr ?? ''}`,
    )
  }
}

/**
 * The fixture lives inside the repository, under a gitignored `.tmp/`, rather
 * than in the system temp directory — and not for tidiness.
 *
 * Inside this project's own dev container the Docker daemon is a nested
 * rootless one, and the only path it can use as a bind source is the host bind
 * mount at the workspace root: a source under the system temp directory, or
 * anywhere else on the named volume, fails with `bind source path does not
 * exist` for a path that plainly does. Measured. Using the workspace works in
 * both places, so there is no environment variable to remember.
 */
const TMP_ROOT = join(import.meta.dirname, '..', '.tmp')

// The image name is derived from the folder's basename, so the folder has to
// be named for the image we are about to build.
const PROJECT = 'devcfix'
/** Written by the fixture image's own CMD, and by nothing else. */
const MARKER = '/tmp/image-command-ran'
const IMAGE = `${PROJECT}-dev`
const VOLUME = `${PROJECT}-code-server-data`

test('a container brought up from our configuration got the machine the manifest asked for', () => {
  mkdirSync(TMP_ROOT, { recursive: true })
  const parent = mkdtempSync(join(TMP_ROOT, 'devc-'))
  const root = join(parent, PROJECT)
  mkdirSync(root)

  let containerId = ''
  try {
    // Carries the label so the configuration can reference it by name without
    // building, which is what FR-19 requires and what the spike showed is the
    // only way image metadata is resolved at all.
    const dockerfile = join(parent, 'Dockerfile')
    //
    // Its CMD leaves a trace, which is the regression test for the defect the
    // story's first @manual pass found: for an image-based configuration the
    // tooling replaces the container's command with a sleep loop unless
    // `overrideCommand` says otherwise, and the real image's command is
    // s6-overlay. Nothing fails when it is replaced — there is simply no
    // nested Docker daemon, no ai-memory server and no cont-init, which is a
    // far worse outcome than an error.
    writeFileSync(
      dockerfile,
      'FROM alpine:3.21\n' +
        'RUN adduser -D -s /bin/sh abc\n' +
        `LABEL devcontainer.metadata='[{"remoteUser":"abc"}]'\n` +
        `CMD ["/bin/sh","-c","touch ${MARKER}; while sleep 1000; do :; done"]\n`,
    )
    sh('docker', ['build', '-q', '-f', dockerfile, '-t', IMAGE, parent])

    writeFileSync(
      join(root, '.agent-container.stack.json'),
      JSON.stringify({ limits: { memory: '512m', cpus: 1 } }),
    )

    const decision = decideOpen({
      projectRoot: root,
      homeDir: homedir(),
      extensionVersion: '0.0.0-test',
      facts: { cpuCount: 8, devicesPresent: ['/dev/fuse'], devicesAbsent: ['/dev/kvm'] },
      manifest: JSON.stringify({ limits: { memory: '512m', cpus: 1 } }),
      existingConfig: null,
      runningContainers: [],
      reopenCommandAvailable: true,
  image: 'present' as const,
      // This fixture is not a real project with a submodule, so the version is
      // supplied rather than read. It is the minimum, because what this test
      // exercises is the container the configuration produces and not the
      // refusals around it — those are open.test.ts's.
      gitignore: '.devcontainer/\n',
      gradleBuilds: [],
    })
    assert.equal(decision.action, 'open')
    if (decision.action !== 'open') return

    for (const dir of decision.ensureHostDirs) mkdirSync(dir, { recursive: true })
    mkdirSync(join(root, '.devcontainer'))
    writeFileSync(
      join(root, '.devcontainer', 'devcontainer.json'),
      `${JSON.stringify(decision.configuration, null, 2)}\n`,
    )

    const up = sh('npx', ['--no-install', 'devcontainer', 'up', '--workspace-folder', root])
    const result = JSON.parse(up.trim().split('\n').at(-1) ?? '{}') as {
      outcome?: string
      containerId?: string
    }
    assert.equal(result.outcome, 'success', up)
    containerId = result.containerId ?? ''
    assert.notEqual(containerId, '', 'no container id came back')

    const inspected = JSON.parse(
      sh('docker', ['inspect', containerId]),
    ) as Array<{ HostConfig: Record<string, unknown> }>
    const host = inspected[0]?.HostConfig ?? {}

    // The limit that matters, and the reason it is affinity rather than a
    // quota: a quota is invisible to `nproc` inside the container, so anything
    // self-tuning from the CPU count oversubscribes and gets OOM-killed.
    assert.equal(host['CpusetCpus'], '0-0', JSON.stringify(host))
    assert.equal(host['Memory'], 512 * 1024 * 1024)
    assert.equal(host['MemorySwap'], 2560 * 1024 * 1024)

    const devices = (host['Devices'] as Array<{ PathOnHost?: string }> | undefined) ?? []
    assert.deepEqual(devices.map((d) => d.PathOnHost), ['/dev/fuse'])

    // Dockers disagree on how they echo the name they were given: CI's comes
    // back with `CAP_SYS_ADMIN`, Debian's 26.1.5 in the jail with `SYS_ADMIN`
    // as sent. Pinning either spelling fails against a container that is in
    // fact correct on the other, so the prefix is stripped before comparing —
    // what is asserted is the capability, not the daemon's spelling of it.
    const capAdd = host['CapAdd'] as string[] | null
    assert.deepEqual(capAdd?.map((cap) => cap.replace(/^CAP_/, '')), ['SYS_ADMIN'])
    // Only seccomp is echoed back. `systempaths=unconfined` is not recorded as a
    // security option at all — Docker consumes it and empties MaskedPaths and
    // ReadonlyPaths instead, which is where its effect is visible. Measured:
    // with the flag both are empty, without it they hold 28 and 5 entries.
    //
    // This is the whole argument for asserting the running container rather
    // than the file we wrote. Asserting the file would have passed and proven
    // nothing; asserting the flag we sent would have failed against a container
    // that is in fact configured correctly.
    assert.deepEqual(host['SecurityOpt'], ['seccomp=unconfined'])
    assert.deepEqual(host['MaskedPaths'], [], 'systempaths=unconfined did not take effect')
    assert.deepEqual(host['ReadonlyPaths'], [])

    // Not published: code-server runs unauthenticated in the real image, which
    // was measured, so the port is opt-in and the opt-in does not exist yet.
    assert.deepEqual(host['PortBindings'], {})

    // The image's command ran, rather than being replaced by the tooling's
    // sleep loop. In the real image that command is s6-overlay; without it the
    // container comes up with none of its services and nothing says so.
    sh('docker', ['exec', containerId, 'test', '-f', MARKER])

    // **Configure, then Rebuild Container** — the flow the operator reported on
    // 2026-10-22 (debt configure-changes-the-limits-but-the-container-keeps-the-
    // old-ones): the memory was raised, the container rebuilt, and it still had
    // the old limit, because only opening wrote this file. What Configure does
    // after writing the manifest is regenerateConfiguration; a rebuild is
    // `up --remove-existing-container`. Asserted on the running container, for
    // the reason this whole test exists.
    const raised = JSON.stringify({ limits: { memory: '768m', cpus: 1 } })
    writeFileSync(join(root, '.agent-container.stack.json'), raised)
    const configPath = join(root, '.devcontainer', 'devcontainer.json')
    const regenerated = regenerateConfiguration({
      projectRoot: root,
      homeDir: homedir(),
      extensionVersion: '0.0.0-test',
      facts: { cpuCount: 8, devicesPresent: ['/dev/fuse'], devicesAbsent: ['/dev/kvm'] },
      manifest: raised,
      existingConfig: readFileSync(configPath, 'utf8'),
      gradleBuilds: [],
    })
    assert.equal(regenerated.action, 'write', JSON.stringify(regenerated))
    if (regenerated.action !== 'write') return
    writeFileSync(configPath, regenerated.serialised)

    const rebuilt = sh('npx', [
      '--no-install', 'devcontainer', 'up', '--workspace-folder', root, '--remove-existing-container',
    ])
    const again = JSON.parse(rebuilt.trim().split('\n').at(-1) ?? '{}') as { containerId?: string }
    assert.notEqual(again.containerId ?? '', '', rebuilt)
    containerId = again.containerId ?? ''
    const reinspected = JSON.parse(sh('docker', ['inspect', containerId])) as Array<{
      HostConfig: Record<string, unknown>
    }>
    assert.equal(reinspected[0]?.HostConfig['Memory'], 768 * 1024 * 1024, 'the rebuilt container kept the old memory')
  } finally {
    if (containerId !== '') {
      try { sh('docker', ['rm', '-f', containerId]) } catch { /* already gone */ }
    }
    try { sh('docker', ['volume', 'rm', '-f', VOLUME]) } catch { /* never created */ }
    try { sh('docker', ['rmi', '-f', IMAGE]) } catch { /* never built */ }
    rmSync(parent, { recursive: true, force: true })
  }
})

/**
 * The Brainstorm container, brought up from the configuration Brainstorm
 * writes (task 5kd.2.3, gh-364): its own names, the ideas folder as the
 * workspace, the ideation mode — and a second run that reuses the same
 * container rather than recreating it, which is what keeps the agent's session
 * between days. Whether the real core image then installs IDEATION.md is
 * core/booted-ideation-rules.test.sh's, on the image core-booted builds: split
 * on 2026-11-19 so this stays seconds.
 *
 * **The names are fixed, so this would take a developer's real Brainstorm
 * container and volume.** It refuses to run where either already exists, and
 * removes only what it created.
 */
/**
 * **A project's container reads the ideas and cannot change them** (story
 * development-containers-mount-the-ideas-read-only, gh-364; task 5kd.3.1). The
 * ideas folder is under the writable ~/.claude bind, so only a read-only bind
 * over it, declared after that one, keeps a project's agent from editing them;
 * asserted on the running container, because a mount option the tooling
 * ignores reads the same in the file. The home is a fixture with no ideas
 * folder, as on a machine that never ran Brainstorm: the folder exists only
 * because the open named it, or the bind fails.
 */
test("a project's container reads the ideas folder and cannot write to it", () => {
  const project = 'ideasro'
  const image = `${project}-dev`
  mkdirSync(TMP_ROOT, { recursive: true })
  const parent = mkdtempSync(join(TMP_ROOT, 'ideas-'))
  const root = join(parent, project)
  const home = join(parent, 'home')
  mkdirSync(root)
  mkdirSync(home)
  let containerId = ''
  try {
    const dockerfile = join(parent, 'Dockerfile')
    writeFileSync(dockerfile, 'FROM alpine:3.21\nRUN adduser -D -s /bin/sh abc\n' +
      `LABEL devcontainer.metadata='[{"remoteUser":"abc"}]'\nCMD ["/bin/sh","-c","while sleep 1000; do :; done"]\n`)
    sh('docker', ['build', '-q', '-f', dockerfile, '-t', image, parent])

    const manifest = JSON.stringify({ limits: { memory: '512m', cpus: 1 } })
    writeFileSync(join(root, '.agent-container.stack.json'), manifest)
    const decision = decideOpen({
      projectRoot: root,
      homeDir: home,
      extensionVersion: '0.0.0-test',
      facts: { cpuCount: 8, devicesPresent: [], devicesAbsent: ['/dev/fuse', '/dev/kvm'] },
      manifest,
      existingConfig: null,
      runningContainers: [],
      reopenCommandAvailable: true,
      image: 'present' as const,
      gitignore: '.devcontainer/\n',
      gradleBuilds: [],
    })
    assert.equal(decision.action, 'open')
    if (decision.action !== 'open') return
    for (const dir of decision.ensureHostDirs) mkdirSync(dir, { recursive: true })
    // Open to everyone, so that only the read-only bind can be what refuses a
    // write: the fixture's owner is not the container's user.
    const ideasHost = join(home, '.claude', 'agent-container', 'ideas')
    writeFileSync(join(ideasHost, 'IDEA.md'), 'an idea\n')
    chmodSync(ideasHost, 0o777)
    chmodSync(join(home, '.claude'), 0o777)
    chmodSync(join(ideasHost, 'IDEA.md'), 0o666)
    mkdirSync(join(root, '.devcontainer'))
    writeFileSync(join(root, '.devcontainer', 'devcontainer.json'), `${JSON.stringify(decision.configuration, null, 2)}\n`)

    const up = sh('npx', ['--no-install', 'devcontainer', 'up', '--workspace-folder', root])
    const result = JSON.parse(up.trim().split('\n').at(-1) ?? '{}') as { outcome?: string; containerId?: string }
    assert.equal(result.outcome, 'success', up)
    containerId = result.containerId ?? ''

    const ideas = '/config/.claude/agent-container/ideas'
    assert.equal(sh('docker', ['exec', '-u', 'abc', containerId, 'cat', `${ideas}/IDEA.md`]), 'an idea\n')
    for (const attempt of [`touch ${ideas}/new.md`, `echo x >> ${ideas}/IDEA.md`, `rm ${ideas}/IDEA.md`]) {
      assert.throws(() => sh('docker', ['exec', '-u', 'abc', containerId, 'sh', '-c', attempt]), /Read-only file system/, attempt)
    }
    // The rest of ~/.claude stays writable: the agent's own state lives there.
    sh('docker', ['exec', '-u', 'abc', containerId, 'sh', '-c', 'touch /config/.claude/still-writable'])
  } finally {
    if (containerId !== '') { try { sh('docker', ['rm', '-f', containerId]) } catch { /* already gone */ } }
    try { sh('docker', ['volume', 'rm', '-f', `${project}-code-server-data`]) } catch { /* never created */ }
    try { sh('docker', ['rmi', '-f', image]) } catch { /* never built */ }
    rmSync(parent, { recursive: true, force: true })
  }
})

/**
 * **A project's container cannot write a verification request, and can write a
 * report** (story fo3.1, scenario "no container can write a request"; task
 * fo3.1.1). A request is an instruction another project's agent runs; both
 * folders are under the writable ~/.claude bind, so only a read-only bind over
 * requests, declared after that one, refuses the write. Asserted on the running
 * container, as the ideas are. The home has no verifications folder, as on any
 * machine before this: both exist only because the open named them.
 */
test("a project's container cannot write a verification request, and can write a report", () => {
  const project = 'verifyq'
  const image = `${project}-dev`
  mkdirSync(TMP_ROOT, { recursive: true })
  const parent = mkdtempSync(join(TMP_ROOT, 'verify-'))
  const root = join(parent, project)
  const home = join(parent, 'home')
  mkdirSync(root)
  mkdirSync(home)
  let containerId = ''
  try {
    const dockerfile = join(parent, 'Dockerfile')
    writeFileSync(dockerfile, 'FROM alpine:3.21\nRUN adduser -D -s /bin/sh abc\n' +
      `LABEL devcontainer.metadata='[{"remoteUser":"abc"}]'\nCMD ["/bin/sh","-c","while sleep 1000; do :; done"]\n`)
    sh('docker', ['build', '-q', '-f', dockerfile, '-t', image, parent])

    const manifest = JSON.stringify({ limits: { memory: '512m', cpus: 1 } })
    writeFileSync(join(root, '.agent-container.stack.json'), manifest)
    const decision = decideOpen({
      projectRoot: root,
      homeDir: home,
      extensionVersion: '0.0.0-test',
      facts: { cpuCount: 8, devicesPresent: [], devicesAbsent: ['/dev/fuse', '/dev/kvm'] },
      manifest,
      existingConfig: null,
      runningContainers: [],
      reopenCommandAvailable: true,
      image: 'present' as const,
      gitignore: '.devcontainer/\n',
      gradleBuilds: [],
    })
    assert.equal(decision.action, 'open')
    if (decision.action !== 'open') return
    for (const dir of decision.ensureHostDirs) mkdirSync(dir, { recursive: true })
    // Open to everyone, so that only the read-only bind can be what refuses a
    // write: the fixture's owner is not the container's user.
    const queue = join(home, '.claude', 'agent-container', 'verifications')
    writeFileSync(join(queue, 'requests', 'REQUEST.md'), 'a request\n')
    for (const dir of [join(home, '.claude'), join(queue, 'requests'), join(queue, 'reports')]) chmodSync(dir, 0o777)
    chmodSync(join(queue, 'requests', 'REQUEST.md'), 0o666)
    mkdirSync(join(root, '.devcontainer'))
    writeFileSync(join(root, '.devcontainer', 'devcontainer.json'), `${JSON.stringify(decision.configuration, null, 2)}\n`)

    const up = sh('npx', ['--no-install', 'devcontainer', 'up', '--workspace-folder', root])
    const result = JSON.parse(up.trim().split('\n').at(-1) ?? '{}') as { outcome?: string; containerId?: string }
    assert.equal(result.outcome, 'success', up)
    containerId = result.containerId ?? ''

    const requests = '/config/.claude/agent-container/verifications/requests'
    assert.equal(sh('docker', ['exec', '-u', 'abc', containerId, 'cat', `${requests}/REQUEST.md`]), 'a request\n')
    for (const attempt of [`touch ${requests}/forged.md`, `echo x >> ${requests}/REQUEST.md`, `rm ${requests}/REQUEST.md`]) {
      assert.throws(() => sh('docker', ['exec', '-u', 'abc', containerId, 'sh', '-c', attempt]), /Read-only file system/, attempt)
    }
    // The report the agent writes reaches the host, where refinement reads it.
    sh('docker', ['exec', '-u', 'abc', containerId, 'sh', '-c', 'echo passed > /config/.claude/agent-container/verifications/reports/REPORT.md'])
    assert.equal(readFileSync(join(queue, 'reports', 'REPORT.md'), 'utf8'), 'passed\n')
  } finally {
    if (containerId !== '') { try { sh('docker', ['rm', '-f', containerId]) } catch { /* already gone */ } }
    try { sh('docker', ['volume', 'rm', '-f', `${project}-code-server-data`]) } catch { /* never created */ }
    try { sh('docker', ['rmi', '-f', image]) } catch { /* never built */ }
    rmSync(parent, { recursive: true, force: true })
  }
})

test('the Brainstorm container comes up on the ideas folder, in ideation mode, and a second run reuses it', async () => {
  const { BRAINSTORM, BRAINSTORM_IMAGE, BRAINSTORM_VOLUME, brainstormConfiguration } = await import('../src/brainstorm/brainstorm.ts')
  const { readLimits } = await import('../src/build/limits.ts')
  const { serialise } = await import('../src/open/open.ts')
  const exists = (args: string[]): boolean => { try { sh('docker', args); return true } catch { return false } }
  if (exists(['container', 'inspect', BRAINSTORM]) || exists(['volume', 'inspect', BRAINSTORM_VOLUME])) {
    assert.fail(`a Brainstorm container or volume already exists on this machine (${BRAINSTORM}, ${BRAINSTORM_VOLUME}); ` +
      'this test would take it, and its session. It runs in CI, where there is none.')
  }
  const imageExisted = exists(['image', 'inspect', BRAINSTORM_IMAGE])
  if (imageExisted) assert.fail(`an image ${BRAINSTORM_IMAGE} already exists here; this test builds a stand-in under that name and would replace it.`)

  mkdirSync(TMP_ROOT, { recursive: true })
  const parent = mkdtempSync(join(TMP_ROOT, 'brainstorm-'))
  const ideas = join(parent, 'ideas')
  mkdirSync(join(ideas, '.devcontainer'), { recursive: true })
  let containerId = ''
  try {
    const dockerfile = join(parent, 'Dockerfile')
    writeFileSync(dockerfile, 'FROM alpine:3.21\nRUN adduser -D -s /bin/sh abc\n' +
      `LABEL devcontainer.metadata='[{"remoteUser":"abc"}]'\nCMD ["/bin/sh","-c","while sleep 1000; do :; done"]\n`)
    sh('docker', ['build', '-q', '-f', dockerfile, '-t', BRAINSTORM_IMAGE, parent])

    const configuration = brainstormConfiguration({
      ideasDir: ideas,
      homeDir: homedir(),
      extensionVersion: '0.0.0-test',
      limits: readLimits('{}', 8).limits,
      facts: { cpuCount: 8, devicesPresent: [], devicesAbsent: ['/dev/fuse', '/dev/kvm'] },
    })
    writeFileSync(join(ideas, '.devcontainer', 'devcontainer.json'), serialise(configuration))

    const up = (): string => {
      const out = sh('npx', ['--no-install', 'devcontainer', 'up', '--workspace-folder', ideas])
      const r = JSON.parse(out.trim().split('\n').at(-1) ?? '{}') as { outcome?: string; containerId?: string }
      assert.equal(r.outcome, 'success', out)
      return r.containerId ?? ''
    }
    containerId = up()
    assert.notEqual(containerId, '')

    const inspected = JSON.parse(sh('docker', ['inspect', containerId])) as Array<{
      Name: string
      Config: { Env: string[]; Image: string }
      Mounts: Array<{ Type: string; Name?: string; Source: string; Destination: string }>
    }>
    const c = inspected[0]!
    assert.equal(c.Name, `/${BRAINSTORM}`)
    // Dev Containers may layer the remote user's uid over the configured image
    // (`vsc-<folder>-<hash>-uid`); either way it is built from BRAINSTORM_IMAGE.
    assert.ok(c.Config.Image === BRAINSTORM_IMAGE || /^vsc-.*-uid$/.test(c.Config.Image), c.Config.Image)
    assert.ok(c.Config.Env.includes('AGENT_CONTAINER_MODE=ideation'), c.Config.Env.join('\n'))
    assert.ok(c.Mounts.some((m) => m.Type === 'volume' && m.Name === BRAINSTORM_VOLUME && m.Destination === '/config'), JSON.stringify(c.Mounts))
    assert.ok(c.Mounts.some((m) => m.Type === 'bind' && m.Source === ideas && m.Destination === '/config/workspace'), JSON.stringify(c.Mounts))

    // The next day: the same container and volume. **This does not catch a
    // configuration that moves between runs**: the CLI finds the container by
    // its folder and reuses it even then (measured with a timestamp in the
    // environment), where the editor would offer to recreate it. That is held
    // by src/brainstorm/brainstorm.test.ts, which requires the same bytes.
    assert.equal(up(), containerId, 'a second Brainstorm run recreated the container, and the session with it')
  } finally {
    if (containerId !== '') { try { sh('docker', ['rm', '-f', containerId]) } catch { /* already gone */ } }
    try { sh('docker', ['volume', 'rm', '-f', BRAINSTORM_VOLUME]) } catch { /* never created */ }
    try { sh('docker', ['rmi', '-f', BRAINSTORM_IMAGE]) } catch { /* never built */ }
    rmSync(parent, { recursive: true, force: true })
  }
})
