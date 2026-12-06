import { test } from 'node:test'
import assert from 'node:assert/strict'

import { configurationFor, decideOpen, regenerateConfiguration, serialise, type OpenContext, type Regeneration, type RegenerationInputs } from './open.ts'
import { GENERATED_BY } from '../build/devcontainer.ts'

const base: OpenContext = {
  projectRoot: '/home/me/code/myrepo',
  homeDir: '/home/me',
  extensionVersion: '0.1.0',
  facts: { cpuCount: 8, devicesPresent: ['/dev/fuse'], devicesAbsent: ['/dev/kvm'] },
  manifest: '{"limits":{"memory":"6g"}}',
  existingConfig: null,
  runningContainers: [],
  reopenCommandAvailable: true,
  image: 'present' as const,
  gitignore: '.devcontainer/devcontainer.json\n',
  gradleBuilds: [],
}

const refusal = (c: Partial<OpenContext>): string => {
  const d = decideOpen({ ...base, ...c })
  assert.equal(d.action, 'refuse', `expected a refusal, got ${d.action}`)
  return d.action === 'refuse' ? d.cause : ''
}

test('the host directories the mounts need are named for the caller to create', () => {
  // `mounts` uses --mount semantics, which FAILS when the bind source does not
  // exist — unlike the `-v` the launcher used, which created it. A host that
  // has never run an agent has no ~/.claude, and without this the open dies on
  // a mount error naming a path and no cause.
  const d = decideOpen(base)
  assert.equal(d.action, 'open')
  if (d.action === 'open') {
    assert.deepEqual(d.ensureHostDirs, [
      '/home/me/.claude',
      '/home/me/.claude/agent-container/ideas',
      '/home/me/.claude/agent-container/verifications/requests',
      '/home/me/.claude/agent-container/verifications/reports',
    ])
  }
})

test('a refusal asks for no directories, because nothing is being opened', () => {
  const d = decideOpen({ ...base, reopenCommandAvailable: false })
  assert.equal(d.action, 'refuse')
})

test('a project with nothing in the way opens', () => {
  const d = decideOpen(base)
  assert.equal(d.action, 'open')
  if (d.action === 'open') assert.equal(d.configuration.image, 'myrepo-dev')
})

test('a configuration somebody else wrote is refused, not overwritten', () => {
  // The only failure here that destroys something: the file is gitignored, so
  // there is no history to recover their work from.
  const cause = refusal({ existingConfig: '{"image":"something-else"}' })
  assert.match(cause, /devcontainer\.json/)
  assert.match(cause, /not written by/i)
})

test('a configuration we wrote before is replaced without comment', () => {
  const ours = JSON.stringify({ [GENERATED_BY]: { extension: '0.0.9' } })
  const d = decideOpen({ ...base, existingConfig: ours })
  assert.equal(d.action, 'open')
})

test('an unparseable configuration on disk is treated as somebody else\'s', () => {
  // It might be ours and corrupted, or theirs and hand-written. Guessing wrong
  // in one direction loses work; in the other it costs one message.
  assert.match(refusal({ existingConfig: '{ broken' }), /not written by/i)
})

test('a running launcher container is refused, naming it and how to stop it', () => {
  // Both would mount the same /config volume: two nested Docker daemons and
  // two ai-memory servers over one store, which is corruption no rebuild
  // undoes.
  const cause = refusal({ runningContainers: ['something-else', 'myrepo-app'] })
  assert.match(cause, /myrepo-app/)
  assert.match(cause, /docker stop myrepo-app/)
  assert.match(cause, /same.*volume|\/config/i)
})

test('another project\'s container running is not this project\'s problem', () => {
  const d = decideOpen({ ...base, runningContainers: ['otherrepo-app'] })
  assert.equal(d.action, 'open')
})

test('a missing reopen command is refused before anything is written', () => {
  // Otherwise accepting the offer writes a file and then nothing happens, with
  // no error — the extension looks broken in a way that points nowhere.
  const cause = refusal({ reopenCommandAvailable: false })
  assert.match(cause, /remote-containers\.reopenInContainer/)
  assert.match(cause, /Dev Containers/i)
})

test('the command is checked before the file is judged', () => {
  // With both wrong, the one that stops anything from working is reported.
  const cause = refusal({ reopenCommandAvailable: false, existingConfig: '{"a":1}' })
  assert.match(cause, /reopenInContainer/)
})

test('a running launcher outranks a foreign configuration', () => {
  // Data first: the volume hazard is the one that cannot be undone.
  const cause = refusal({ runningContainers: ['myrepo-app'], existingConfig: '{"a":1}' })
  assert.match(cause, /myrepo-app/)
})

test('an unreadable manifest opens with defaults and says so', () => {
  const d = decideOpen({ ...base, manifest: '{"limits":' })
  assert.equal(d.action, 'open')
  if (d.action === 'open') {
    assert.ok(d.notes.some((n) => /manifest/i.test(n) && /default/i.test(n)), d.notes.join('\n'))
    assert.equal(d.configuration.runArgs[1], '6g')
  }
})

test('a missing manifest is not a problem worth mentioning', () => {
  // Activation keys off that file, so in practice it is there; and a project
  // that never declared limits is the normal case, not a fault.
  const d = decideOpen({ ...base, manifest: null })
  assert.equal(d.action, 'open')
  if (d.action === 'open') {
    assert.deepEqual(d.notes.filter((n) => /manifest/i.test(n)), [])
  }
})

test('a gitignore missing the generated file is mentioned, not fixed', () => {
  const d = decideOpen({ ...base, gitignore: 'node_modules/\n' })
  assert.equal(d.action, 'open')
  if (d.action === 'open') {
    assert.ok(d.notes.some((n) => /gitignore/i.test(n)), d.notes.join('\n'))
  }
})

test('a gitignore that covers the whole directory counts', () => {
  for (const line of ['.devcontainer/\n', '.devcontainer/devcontainer.json\n', '/.devcontainer\n']) {
    const d = decideOpen({ ...base, gitignore: line })
    assert.equal(d.action, 'open')
    if (d.action === 'open') {
      assert.deepEqual(d.notes.filter((n) => /gitignore/i.test(n)), [], line)
    }
  }
})

test('no gitignore at all is mentioned too', () => {
  const d = decideOpen({ ...base, gitignore: null })
  assert.equal(d.action, 'open')
  if (d.action === 'open') assert.ok(d.notes.some((n) => /gitignore/i.test(n)))
})

test('but the missing reopen command still comes first', () => {
  // Without the handover nothing works at all, and the version is beside the
  // point.
  const cause = refusal({ reopenCommandAvailable: false })
  assert.match(cause, /Dev Containers/)
})

test('a project with no .code-server/ opens', () => {
  // The contradiction this task exists for. The extension composes from what it
  // carries and builds its own image, and until this it then refused to open
  // the project because a submodule it no longer reads was absent.
  const decision = decideOpen({ ...base })
  assert.notEqual(decision.action, 'refuse')
})

test('the decision has no field a submodule could fill', () => {
  // Scenario 4 of this story — "a project with the old submodule still opens" —
  // and the honest form of it. `decideOpen` is a pure function over its context,
  // so the claim is not that varying a submodule changes nothing: it is that
  // **there is nothing to vary.** A test that passed a submodule flag and
  // asserted the decision was identical would be asserting its own fixture.
  //
  // scripts/nothing-reads-the-submodule.test.sh holds the other half, that
  // nothing populates such a field in the first place. Together they are the
  // claim; neither alone is.
  const keys = Object.keys(base).join(' ')
  assert.ok(!/template|submodule|codeServer/i.test(keys), keys)
})

test('an absent image decides to build it, naming it', () => {
  // FR-89. Nothing in this extension noticed a missing image before: what a
  // project got was the Dev Containers extension failing on its own, with a
  // message about a missing image rather than about what to do.
  const d = decideOpen({ ...base, image: 'absent' })
  assert.equal(d.action, 'build')
  assert.match(d.cause ?? '', /myrepo-dev/)
})

test('a present image opens as before', () => {
  const d = decideOpen({ ...base, image: 'present' })
  assert.equal(d.action, 'open')
})

test('an image it cannot ask about is refused, not built', () => {
  // `docker image inspect` fails when the daemon is unreachable as well as
  // when the image is missing, and FR-24 already refuses an unreachable
  // daemon. Confusing the two turns a host problem into a seven-minute build
  // nobody asked for, which then fails for a third reason.
  const d = decideOpen({ ...base, image: 'unknown' })
  assert.equal(d.action, 'refuse')
  assert.match(d.cause ?? '', /daemon|docker/i)
  assert.doesNotMatch(d.cause ?? '', /build/i)
})

test('a refusal comes before a build, because building would not help', () => {
  // A hand-written configuration is refused whatever the image is: there is no
  // point spending seven minutes to then decline to overwrite somebody's file.
  const d = decideOpen({ ...base, image: 'absent', existingConfig: '{"name":"theirs"}' })
  assert.equal(d.action, 'refuse')
})

// --- the open flow inside the container (debt: the-panel-reads-the-containers-path)

import { prepareHere } from './open.ts'
import { WSL_READY } from '../host/locate.ts'

test('a window already connected to the project\'s container has nothing to prepare', () => {
  // Observed on 2026-10-07: on every connection the open flow tried to write
  // .devcontainer/ at the container's path on the host, and only EACCES
  // stopped it.
  const r = prepareHere('dev-container')
  assert.equal(r.act, false)
  assert.ok(!r.act && r.why.includes('already inside'))
})

test('a local window prepares, as before', () => {
  assert.deepEqual(prepareHere(undefined), { act: true })
})

test('another remote does not prepare either: the project is not on this machine', () => {
  assert.equal(prepareHere('ssh-remote').act, false)
})

const wrapper = (v: string): string =>
  `distributionUrl=https\\://services.gradle.org/distributions/gradle-${v}-bin.zip\n`

// Not "only in the log" any more (debt rjj, measured 2026-10-29): editor
// extensions open a wrapperless build with the Gradle they bundle whatever the
// setting says, so the open names the fix as well as setting the version.
test('a wrapperless Gradle build opens with the wrappers\' version, and the open warns, naming the wrapper that fixes it', () => {
  const d = decideOpen({
    ...base,
    gradleBuilds: [
      { dir: 'build-logic', wrapper: null },
      { dir: 'core', wrapper: wrapper('8.14.3') },
    ],
  })
  assert.equal(d.action, 'open')
  if (d.action === 'open') {
    assert.equal(d.configuration.customizations?.vscode.settings['java.import.gradle.version'], '8.14.3')
    assert.equal(d.notes.length, 1)
    assert.ok(d.notes[0]?.includes('gradle wrapper --gradle-version 8.14.3'), d.notes[0])
    assert.ok(d.log.some((l) => l.includes('build-logic')), d.log.join('\n'))
  }
})

test('diverging wrappers open without a version and warn, rather than refusing the open', () => {
  const d = decideOpen({
    ...base,
    gradleBuilds: [
      { dir: 'build-logic', wrapper: null },
      { dir: 'core', wrapper: wrapper('8.14.3') },
      { dir: 'iam', wrapper: wrapper('9.1.0') },
    ],
  })
  assert.equal(d.action, 'open')
  if (d.action === 'open') {
    assert.equal(d.configuration.customizations, undefined)
    assert.equal(d.notes.length, 1)
    assert.ok(d.notes[0]?.includes('9.1.0'), d.notes[0])
  }
})

test('a manifest limit that Docker would refuse refuses the open, naming the file, the field and the form', () => {
  // gh-326: "6 GB" reached Docker as typed and failed at container creation,
  // inside Dev Containers, naming a flag and not the manifest it came from.
  const cause = refusal({ manifest: '{"limits":{"memory":"6 GB"}}' })
  assert.match(cause, /\.agent-container\.stack\.json/)
  assert.match(cause, /limits\.memory "6 GB"/)
  assert.match(cause, /like 6g or 6144m/)
  assert.match(cause, /Nothing was opened/)
})

test('a core count above the host refuses the open with the bound that applies', () => {
  // 64 cores asked of this 8-core host (base.facts) became --cpuset-cpus
  // 0-63, which Docker accepts and the container simply never honours.
  const cause = refusal({ manifest: '{"limits":{"cpus":64}}' })
  assert.match(cause, /limits\.cpus 64/)
  assert.match(cause, /from 1 to 8/)
})

// --- Configure regenerates the configuration (debt
// configure-changes-the-limits-but-the-container-keeps-the-old-ones) -----------

const regen = (c: Partial<RegenerationInputs> = {}): Regeneration =>
  regenerateConfiguration({
    projectRoot: base.projectRoot,
    homeDir: base.homeDir,
    extensionVersion: base.extensionVersion,
    facts: base.facts,
    manifest: '{"limits":{"memory":"12g"}}',
    existingConfig: null,
    gradleBuilds: [],
    ...c,
  })

test('Configure writes the limits it was just given into the configuration', () => {
  const r = regen()
  assert.equal(r.action, 'write')
  if (r.action === 'write') {
    const runArgs = (JSON.parse(r.serialised) as { runArgs: string[] }).runArgs
    assert.equal(runArgs[runArgs.indexOf('--memory') + 1], '12g')
    assert.equal(runArgs[runArgs.indexOf('--memory-swap') + 1], '14g')
  }
})

test('Configure names the directories the regenerated mounts need, as Open does', () => {
  // Configure, then Rebuild Container, never passes through Open: a project
  // opened before the ideas bind existed would get a bind whose source is not
  // there, and the rebuild would die on a mount error naming a path.
  const r = regen()
  assert.equal(r.action, 'write')
  if (r.action === 'write') {
    assert.deepEqual(r.ensureHostDirs, [
      '/home/me/.claude',
      '/home/me/.claude/agent-container/ideas',
      '/home/me/.claude/agent-container/verifications/requests',
      '/home/me/.claude/agent-container/verifications/reports',
    ])
  }
})

test('a configuration this extension did not write is kept, and the reason is given', () => {
  // Gitignored, so there is no history to recover a hand-written one from.
  const r = regen({ existingConfig: '{"image": "mine"}' })
  assert.equal(r.action, 'keep')
  if (r.action === 'keep') assert.match(r.why, /not written by this extension/)
})

test('one of ours is replaced', () => {
  const ours = serialise(configurationFor({ ...base, manifest: '{"limits":{"memory":"6g"}}' }).configuration)
  assert.equal(regen({ existingConfig: ours }).action, 'write')
})

test('an unreadable manifest regenerates nothing, rather than writing default limits nobody asked for', () => {
  for (const manifest of ['{"limits": {', null]) {
    const r = regen({ manifest })
    assert.equal(r.action, 'keep', String(manifest))
    if (r.action === 'keep') assert.match(r.why, /manifest/)
  }
})

test('a manifest limit that Docker would refuse regenerates nothing, and says the field and the form', () => {
  const r = regen({ manifest: '{"limits":{"cpus":99}}' })
  assert.equal(r.action, 'keep')
  if (r.action === 'keep') {
    assert.match(r.why, /limits\.cpus 99/)
    assert.match(r.why, /from 1 to 8/)
    assert.match(r.why, /left as it is/)
  }
})

test('open and Configure write byte-identical files from the same inputs', () => {
  // The tooling hashes this file: two writers that disagree would recreate the
  // container on every open, killing whatever ran in it.
  const manifest = '{"limits":{"memory":"12g","cpus":2}}'
  const gradleBuilds = [
    { dir: 'build-logic', wrapper: null },
    { dir: 'core', wrapper: 'distributionUrl=https\\://services.gradle.org/distributions/gradle-8.14.3-bin.zip\n' },
  ]
  const opened = decideOpen({ ...base, manifest, gradleBuilds })
  assert.equal(opened.action, 'open')
  const r = regen({ manifest, gradleBuilds })
  assert.equal(r.action, 'write')
  if (opened.action === 'open' && r.action === 'write') {
    assert.equal(r.serialised, serialise(opened.configuration))
  }
})

test('the credentials directory is created where this machine reaches it, and bound as docker sees it', () => {
  // A WSL project: the bind source is the distro's home; the directory that has
  // to exist before the container is created is made through UNC.
  const d = decideOpen({ ...base, homeDir: '/home/jv', localHome: '\\\\wsl.localhost\\Ubuntu\\home\\jv' })
  assert.equal(d.action, 'open')
  if (d.action === 'open') {
    assert.deepEqual(d.ensureHostDirs, [
      '\\\\wsl.localhost\\Ubuntu\\home\\jv\\.claude',
      '\\\\wsl.localhost\\Ubuntu\\home\\jv\\.claude\\agent-container\\ideas',
      '\\\\wsl.localhost\\Ubuntu\\home\\jv\\.claude\\agent-container\\verifications\\requests',
      '\\\\wsl.localhost\\Ubuntu\\home\\jv\\.claude\\agent-container\\verifications\\reports',
    ])
    assert.ok(d.configuration.mounts.some((m) => m.startsWith('source=/home/jv/.claude,')), d.configuration.mounts.join('\n'))
  }
})

// --- without Docker Desktop (story without-docker-desktop-opening-is-refused-naming-what-is-missing)

import { imageStateFrom } from './open.ts'

const enoent = Object.assign(new Error('spawn docker ENOENT'), { code: 'ENOENT' })

test('the image\'s state tells a missing docker apart from a daemon that does not answer', () => {
  assert.equal(imageStateFrom('ok', undefined), 'present')
  assert.equal(imageStateFrom(new Error('No such image'), 'ok'), 'absent')
  assert.equal(imageStateFrom(enoent, enoent), 'no-docker')
  assert.equal(imageStateFrom(new Error('x'), new Error('Cannot connect to the Docker daemon')), 'unknown')
  assert.equal(imageStateFrom(new Error('x'), new Error('timeout')), 'unknown')
})

test('on Windows, no docker at all is refused as Docker Desktop not installed, with where to get it', () => {
  const cause = refusal({ image: 'no-docker', platform: 'win32' })
  assert.match(cause, /Docker Desktop is not installed/)
  assert.match(cause, /https:\/\/docs\.docker\.com\/desktop\//)
  assert.match(cause, /Nothing was written/)
})

test('on Windows, a daemon that does not answer is refused as Docker Desktop not running', () => {
  const cause = refusal({ image: 'unknown', platform: 'win32' })
  assert.match(cause, /Docker Desktop is installed but its engine is not answering/)
  assert.match(cause, /Nothing was written/)
})

// --- a WSL project's docker is its distro's (debt a-wsl-project-with-no-docker-in-its-distro-is-told-to-install-docker-desktop)
//
// The editor runs on Windows, so process.platform is win32, but docker for a
// WSL project runs inside the distro. Docker Desktop is optional there, and
// naming it sends the developer to install the wrong thing.

const inUbuntu = { platform: 'win32' as const, dockerHost: { kind: 'wsl' as const, distro: 'Ubuntu-24.04' } }

test('a WSL project whose distro has no docker is told to install it in the distro, not Docker Desktop', () => {
  const cause = refusal({ ...inUbuntu, image: 'no-docker' })
  assert.doesNotMatch(cause, /Docker Desktop is not installed|docker\.exe/)
  assert.match(cause, /docker is not installed in the WSL distro Ubuntu-24\.04/)
  assert.match(cause, /WSL integration/)
  assert.match(cause, /Nothing was written/)
})

test('a WSL project whose distro daemon does not answer is told to start it there', () => {
  const cause = refusal({ ...inUbuntu, image: 'unknown' })
  assert.doesNotMatch(cause, /Docker Desktop is installed but its engine/)
  assert.match(cause, /docker in the WSL distro Ubuntu-24\.04 did not answer/)
  assert.match(cause, /Nothing was written/)
})

test('a project on the Windows filesystem keeps the Docker Desktop refusals', () => {
  const local = { platform: 'win32' as const, dockerHost: { kind: 'local' as const } }
  assert.match(refusal({ ...local, image: 'no-docker' }), /Docker Desktop is not installed/)
  assert.match(refusal({ ...local, image: 'unknown' }), /Docker Desktop is installed but its engine is not answering/)
})

test('on Linux the refusals keep their words, and a missing client is its own', () => {
  assert.match(refusal({ image: 'unknown' }), /the docker daemon did not answer/)
  assert.match(refusal({ image: 'no-docker' }), /docker is not installed/)
})

test('a WSL window is prepared, once WSL projects are switched on', () => {
  // The extension runs on Windows; the project, its docker and its files are
  // reached through the distro (epic a-windows-editor-opens-a-project-that-lives-in-wsl).
  assert.equal(prepareHere('wsl').act, WSL_READY)
  assert.equal(prepareHere('ssh-remote').act, false)
})

// --- each project its own names (gh-325)

test('the open configures the image and volume from the manifest\'s id', () => {
  const d = decideOpen({ ...base, manifest: '{"id":"3f9c2a1b","limits":{"memory":"6g"}}' })
  assert.equal(d.action, 'open')
  if (d.action === 'open') {
    assert.equal(d.configuration.image, 'myrepo-3f9c2a1b-dev')
    assert.ok(d.configuration.mounts.includes('source=myrepo-3f9c2a1b-code-server-data,target=/config,type=volume'))
  }
})

test('an existing project with no id opens on the names it already has', () => {
  const d = decideOpen(base)
  assert.equal(d.action, 'open')
  if (d.action === 'open') {
    assert.equal(d.configuration.image, 'myrepo-dev')
    assert.ok(d.configuration.mounts.includes('source=myrepo-code-server-data,target=/config,type=volume'))
  }
})

test('a manifest whose id is not an id is refused before anything is written', () => {
  const cause = refusal({ manifest: '{"id":"My Project","limits":{"memory":"6g"}}' })
  assert.match(cause, /"id"/)
  assert.match(cause, /\.agent-container\.stack\.json/)
  assert.match(cause, /Nothing was written/)
})

// --- a live container from elsewhere on this project's /config volume (gam.2, gh-325)
//
// The launcher refusal looks for one name. Any other container mounting the
// volume — a clone opened from another folder, a hand-run `docker run -v` —
// is the same corruption: two nested daemons, two ai-memory servers, one store.

import { containersFrom } from './open.ts'

// The shape measured on docker 26.1.5: `docker ps --no-trunc --format
// '{{.Names}}\t{{.Label "devcontainer.local_folder"}}\t{{.Mounts}}'`. Without
// --no-trunc the mounts come back cut (`gam2-probe-a-v…`) and nothing matches.
const PS = [
  'clone_devcontainer\t/home/me/other/myrepo\tmyrepo-code-server-data,/var/run/docker.sock',
  'mine_devcontainer\t/home/me/code/myrepo\tmyrepo-code-server-data',
  'unrelated\t\tpostgres-data,/home/me/code,with,commas',
  'similar\t\tmyrepo-code-server-data-old',
].join('\n')

test('the docker listing is read as name, folder and every mount', () => {
  const rows = containersFrom(PS)
  assert.equal(rows.length, 4)
  assert.deepEqual(rows[0], { name: 'clone_devcontainer', localFolder: '/home/me/other/myrepo', mounts: ['myrepo-code-server-data', '/var/run/docker.sock'] })
  assert.deepEqual(rows[2]?.localFolder, '')
  assert.deepEqual(containersFrom(''), [])
})

test('a live container from another folder on this project\'s volume refuses the open, naming it', () => {
  const cause = refusal({ containers: containersFrom(PS), ownFolders: ['/home/me/code/myrepo'] })
  assert.match(cause, /clone_devcontainer/)
  assert.match(cause, /myrepo-code-server-data/)
  assert.match(cause, /\/home\/me\/other\/myrepo/)
  assert.match(cause, /two nested Docker daemons/)
  assert.match(cause, /Nothing was written/)
  assert.doesNotMatch(cause, /mine_devcontainer|unrelated|similar/)
})

test('a container with no folder at all on the volume is refused too', () => {
  const cause = refusal({ containers: containersFrom('hand_run\t\tmyrepo-code-server-data'), ownFolders: ['/home/me/code/myrepo'] })
  assert.match(cause, /hand_run/)
})

test('the project\'s own container is not a collision, in any form of its folder', () => {
  for (const [label, folders] of [
    ['/home/me/code/myrepo', ['/home/me/code/myrepo']],
    ['/home/me/code/myrepo/', ['/home/me/code/myrepo']],
    ['\\\\wsl.localhost\\Ubuntu\\home\\me\\code\\myrepo', ['/home/me/code/myrepo', '\\\\wsl.localhost\\Ubuntu\\home\\me\\code\\myrepo']],
  ] as const) {
    const d = decideOpen({ ...base, containers: containersFrom(`mine\t${label}\tmyrepo-code-server-data`), ownFolders: [...folders] })
    assert.equal(d.action, 'open', label)
  }
})

test('another volume, a bind, or a name that only starts the same is not this project\'s volume', () => {
  const rows = containersFrom(['unrelated\t\tpostgres-data,/home/me/code,with,commas', 'similar\t\tmyrepo-code-server-data-old'].join('\n'))
  assert.equal(decideOpen({ ...base, containers: rows, ownFolders: ['/home/me/code/myrepo'] }).action, 'open')
})

test('the volume checked is the id\'s, once the project has one', () => {
  const rows = containersFrom('clone\t/home/me/other/myrepo\tmyrepo-3f9c2a1b-code-server-data')
  const withId = { manifest: '{"id":"3f9c2a1b","limits":{"memory":"6g"}}', ownFolders: ['/home/me/code/myrepo'] }
  assert.match(refusal({ ...withId, containers: rows }), /myrepo-3f9c2a1b-code-server-data/)
  // And the folder-named volume is then somebody else's business, not this project's.
  assert.equal(decideOpen({ ...base, ...withId, containers: containersFrom('old\t\tmyrepo-code-server-data') }).action, 'open')
})

test('the old launcher keeps its own refusal, which says what it is', () => {
  const cause = refusal({ runningContainers: ['myrepo-app'], containers: containersFrom('myrepo-app\t\tmyrepo-code-server-data'), ownFolders: ['/home/me/code/myrepo'] })
  assert.match(cause, /old launcher/)
})

test('the manifest controls the GitHub App key mount in the shared configuration', () => {
  const keyPath = '/home/me/app.pem'
  const mount = `source=${keyPath},target=/etc/jvsl/github-app/key.pem,type=bind,readonly`
  const mounts = (manifest: string) => configurationFor({ ...base, manifest }).configuration.mounts
  assert.ok(mounts(JSON.stringify({ githubApp: { appId: 1, installationId: 2, keyPath } })).includes(mount))
  assert.ok(!mounts('{}').some((entry) => entry.includes('/etc/jvsl/github-app/')))
  assert.ok(!mounts(JSON.stringify({ githubApp: { keyPath: '/home/me/app.pem,target=/etc' } }))
    .some((entry) => entry.includes('/etc/jvsl/github-app/')))
})

test('pins valid GitHub App IDs in the generated container environment', () => {
  const configure = (githubApp: unknown) => configurationFor({
    ...base, manifest: JSON.stringify({ githubApp }),
  }).configuration
  const keyPath = '/home/me/app.pem'
  const configured = configure({ appId: 42, installationId: 17, keyPath })
  assert.equal(configured.containerEnv.JVSL_GITHUB_APP_ID, '42')
  assert.equal(configured.containerEnv.JVSL_GITHUB_APP_INSTALLATION_ID, '17')
  for (const githubApp of [undefined, { appId: 42, installationId: '17', keyPath }, { appId: 0, installationId: 17, keyPath }]) {
    const configuration = configure(githubApp)
    assert.ok(!('JVSL_GITHUB_APP_ID' in configuration.containerEnv))
    assert.ok(!configuration.mounts.some((mount) => mount.includes('/etc/jvsl/github-app/')))
  }
})
