import { test } from 'node:test'
import assert from 'node:assert/strict'

import { createHash } from 'node:crypto'

import { buildConfiguration, CONFIG_GENERATION, GENERATED_BY, isOurs, projectNames } from './devcontainer.ts'

const input = {
  projectRoot: '/home/me/code/myrepo',
  homeDir: '/home/me',
  extensionVersion: '0.1.0',
  limits: { memory: '6g', memorySwap: '8g', cpus: 4, usedDefaults: false },
  facts: { cpuCount: 16, devicesPresent: ['/dev/fuse', '/dev/kvm'], devicesAbsent: ['/dev/net/tun'] },
}

test('the names follow the launcher, so both do not have to be configured twice', () => {
  const names = projectNames('/home/me/code/myrepo')
  assert.deepEqual(names, {
    repo: 'myrepo',
    image: 'myrepo-dev',
    volume: 'myrepo-code-server-data',
    launcherContainer: 'myrepo-app',
  })
})

test('the image is referenced by name and never built', () => {
  const config = buildConfiguration(input)
  assert.equal(config.image, 'myrepo-dev')
  assert.ok(!('build' in config), 'image-declared metadata is only resolved for a prebuilt image')
  assert.ok(!('dockerFile' in config))
})

test('remoteUser is not written, because the image declares it', () => {
  // Both declaring it means the configuration wins and the image can lie with
  // nothing erroring. That source is image-declares-its-user's decision.
  const config = buildConfiguration(input)
  assert.ok(!('remoteUser' in config), JSON.stringify(config))
  assert.ok(!('containerUser' in config))
})

test('what the specification expresses natively is not hidden in runArgs', () => {
  const config = buildConfiguration(input)
  assert.deepEqual(config.capAdd, ['SYS_ADMIN'])
  assert.deepEqual(config.securityOpt, ['seccomp=unconfined', 'systempaths=unconfined'])
  assert.deepEqual(config.containerEnv, { PUID: '1000', PGID: '1000' })
  assert.equal(config.workspaceFolder, '/config/workspace')
  assert.ok(config.workspaceMount.includes('/home/me/code/myrepo'))
  assert.ok(config.workspaceMount.includes('target=/config/workspace'))
  const flags = config.runArgs.join(' ')
  for (const native of ['--cap-add', '--security-opt', '-e', '--mount', '-v']) {
    assert.ok(!flags.includes(native), `${native} should not be in runArgs: ${flags}`)
  }
})

test('the three mounts the launcher has are reproduced', () => {
  const config = buildConfiguration(input)
  const mounts = config.mounts.join('\n')
  assert.ok(mounts.includes('source=myrepo-code-server-data'), mounts)
  assert.ok(mounts.includes('target=/config,'), mounts)
  assert.ok(mounts.includes('source=/home/me/.claude'), mounts)
  assert.ok(mounts.includes('target=/config/.claude'), mounts)
})

test('memory, swap and cpuset go to runArgs, which has nowhere else to go', () => {
  const config = buildConfiguration(input)
  const args = config.runArgs
  assert.deepEqual(args.slice(0, 6), [
    '--memory', '6g',
    '--memory-swap', '8g',
    '--cpuset-cpus', '0-3',
  ])
})

test('the cpuset falls back to half the host when the manifest is silent', () => {
  const config = buildConfiguration({ ...input, limits: { ...input.limits, cpus: undefined } })
  assert.ok(config.runArgs.join(' ').includes('--cpuset-cpus 0-7'), config.runArgs.join(' '))
})

test('only devices the host has are passed through', () => {
  const config = buildConfiguration(input)
  const args = config.runArgs.join(' ')
  assert.ok(args.includes('--device /dev/fuse'), args)
  assert.ok(args.includes('--device /dev/kvm'), args)
  // A --device for a path that does not exist is a hard failure, not a no-op.
  assert.ok(!args.includes('/dev/net/tun'), args)
})

test('a host with no devices still produces a usable configuration', () => {
  const config = buildConfiguration({
    ...input,
    facts: { cpuCount: 2, devicesPresent: [], devicesAbsent: ['/dev/kvm'] },
  })
  assert.ok(!config.runArgs.includes('--device'))
  assert.equal(config.image, 'myrepo-dev')
})

test('the port is never published', () => {
  const config = buildConfiguration(input)
  assert.ok(!('appPort' in config), 'code-server has no authentication; publishing is opt-in only')
  assert.ok(!('forwardPorts' in config))
  assert.ok(!config.runArgs.includes('-p'))
})

test('the image\'s own command must run, so the tooling must not replace it', () => {
  // Found by the story's @manual pass, which is what it existed for.
  //
  // For an image-based configuration the tooling replaces the container's
  // command with `while sleep 1000; do :; done` unless told otherwise — and
  // this image's command is s6-overlay. Without it: no nested Docker daemon,
  // no ai-memory server, and not one cont-init script, so the ownership repair
  // that shipped in the template's v2.2.0 never runs either. Nothing fails. The
  // session works, as the wrong kind of environment.
  const config = buildConfiguration(input)
  assert.equal(config.overrideCommand, false)
})

test('the marker says which version wrote the file', () => {
  const config = buildConfiguration(input)
  assert.deepEqual(config[GENERATED_BY], { extension: '0.1.0', generation: CONFIG_GENERATION })
})

test('the marker carries nothing that changes between opens', () => {
  // THE failure this test exists for: the tooling identifies a container by a
  // hash of the configuration, so a file that differs on every open recreates
  // the container on every open — killing whatever was running inside it,
  // unasked, every time. A timestamp is enough to cause it.
  const marker = buildConfiguration(input)[GENERATED_BY] as Record<string, unknown>
  assert.deepEqual(Object.keys(marker), ['extension', 'generation'])
})

test('two generations from the same inputs are byte-identical', () => {
  const a = JSON.stringify(buildConfiguration(input), null, 2)
  const b = JSON.stringify(buildConfiguration(input), null, 2)
  assert.equal(a, b)
})

test('a file we wrote is recognised, and anything else is not', () => {
  const ours = JSON.stringify(buildConfiguration(input))
  assert.equal(isOurs(ours), true)
  assert.equal(isOurs('{"image":"myrepo-dev"}'), false, 'someone else wrote this')
  assert.equal(isOurs('{'), false, 'unparseable is not ours')
  assert.equal(isOurs(''), false)
})

test('no password is declared, because nothing in the image reads one', () => {
  // `PASSWORD: ''` existed so code-server would not demand one. Template 5.0.0
  // removed the editor; the variable is nobody's.
  const config = buildConfiguration(input)
  assert.ok(!('PASSWORD' in config.containerEnv), JSON.stringify(config.containerEnv))
})

test('the user and group ids are still declared, because they are the base image\'s', () => {
  // Three environment variables lived in one object and two of them are
  // obscure, which is how PUID/PGID would leave with PASSWORD. Without them the
  // base's init-adduser applies nothing and the first bind-mounted write lands
  // as uid 911 — read as a host permissions problem rather than as a missing
  // variable. This assertion exists for that, not for coverage.
  const config = buildConfiguration(input)
  assert.equal(config.containerEnv.PUID, '1000')
  assert.equal(config.containerEnv.PGID, '1000')
})

test('the ideas folder is bound read-only over the writable ~/.claude', () => {
  // Story 5kd.3 (gh-364): a project's agent reads the developer's ideas and
  // never edits them; only the Brainstorm container writes there. The bind is
  // inside the writable ~/.claude one, so it has to come after it, or that one
  // wins and the ideas are writable again with nothing saying so.
  const c = buildConfiguration(input).mounts
  const ideas = c.filter((m) => m.includes('/config/.claude/agent-container/ideas'))
  assert.deepEqual(ideas, [
    'source=/home/me/.claude/agent-container/ideas,target=/config/.claude/agent-container/ideas,type=bind,readonly',
  ])
  const bind = c.findIndex((m) => m.includes('target=/config/.claude,'))
  const inner = c.indexOf(ideas[0]!)
  assert.ok(bind < inner, `the bind must be declared before the mount inside it:\n${c.join('\n')}`)
})

test('the verification requests are bound read-only and the reports writable, both over ~/.claude', () => {
  // Story fo3.1 (task fo3.1.1): a request is an instruction another project's
  // agent runs, so no container may write one; a report is what each project's
  // agent writes back. Both sit inside the writable ~/.claude bind, so each has
  // to come after it, or that one wins and the requests are writable with
  // nothing saying so.
  const c = buildConfiguration(input).mounts
  const queue = c.filter((m) => m.includes('/config/.claude/agent-container/verifications'))
  assert.deepEqual(queue, [
    'source=/home/me/.claude/agent-container/verifications/requests,target=/config/.claude/agent-container/verifications/requests,type=bind,readonly',
    'source=/home/me/.claude/agent-container/verifications/reports,target=/config/.claude/agent-container/verifications/reports,type=bind',
  ])
  const bind = c.findIndex((m) => m.includes('target=/config/.claude,'))
  for (const m of queue) {
    assert.ok(bind < c.indexOf(m), `the bind must be declared before the mount inside it:\n${c.join('\n')}`)
  }
})

test('the rules directory is a tmpfs of its own, not part of the host bind', () => {
  const c = buildConfiguration(input).mounts
  const rules = c.filter((m) => m.includes('/config/.claude/rules'))
  assert.equal(rules.length, 1, c.join('\n'))
  // A volume would survive every rebuild, which is where a document from a
  // retired image sits until somebody wonders why a rule they deleted applies.
  assert.match(rules[0] ?? '', /type=tmpfs/)
  // And it must come after the bind it sits inside, or the bind wins.
  const bind = c.findIndex((m) => m.includes('target=/config/.claude,'))
  const inner = c.findIndex((m) => m.includes('/config/.claude/rules'))
  assert.ok(bind < inner, `the bind must be declared before the mount inside it:\n${c.join('\n')}`)
})

/**
 * FR-31 and FR-32, on the half this extension controls.
 *
 * **Both were accepted and neither was asserted.** The generated configuration
 * forwards no ssh-agent, no gpg-agent, no X11 socket, no host credential helper
 * and no host `gitconfig` — which was true by reading the code and by nothing
 * else. The failure is silent: a forwarded helper does not error, it makes a
 * `push` authenticate as somebody else.
 *
 * **It asserts what the configuration may contain, not a list of what it may
 * not.** A blocklist of names passes while `SSH_AUTH_SOCK` arrives under a
 * different spelling, or while a mount with an innocent name points at an agent
 * socket — the same reason `tools/vsix.test.ts` is an allowlist. Reading the
 * serialised whole is also what makes a *new* field fail rather than be ignored.
 *
 * **And it claims only what this extension does.** FR-37 records that the gpg
 * and X11 sockets the editor forwards cannot be prevented by anything here:
 * they are created inside the container by the editor's own server when it
 * attaches, after every boot hook. A test named "no agent socket reaches the
 * container" would be false. This one is about what the configuration adds.
 */
test('the generated configuration forwards nothing of the host but the five paths it must', () => {
  const config = buildConfiguration(input)
  const serialised = JSON.stringify(config)

  // Every host path the configuration is allowed to name. The workspace, so the
  // project is editable; and ~/.claude, so an agent's own credentials and
  // history survive a rebuild — which is the one piece of host state this
  // arrangement deliberately keeps. And the ideas folder inside it, bound again
  // read-only so a project reads the developer's ideas and cannot edit them;
  // and the verification queue (fo3.1.1), requests read-only, reports writable.
  const allowedHostPaths = [
    input.projectRoot,
    `${input.homeDir}/.claude`,
    `${input.homeDir}/.claude/agent-container/ideas`,
    `${input.homeDir}/.claude/agent-container/verifications/requests`,
    `${input.homeDir}/.claude/agent-container/verifications/reports`,
  ]

  const hostPaths = [config.workspaceMount, ...config.mounts]
    .flatMap((m) => m.split(',').filter((part) => part.startsWith('source=')))
    .map((part) => part.slice('source='.length))
    .filter((src) => src.startsWith('/'))
  const unexpected = hostPaths.filter((p) => !allowedHostPaths.includes(p))
  assert.deepEqual(
    unexpected,
    [],
    `these host paths are mounted and nothing asked for them:\n${unexpected.join('\n')}`,
  )

  // Nothing names a socket, an agent, or the host's git configuration — checked
  // over the serialised whole so a field added later is covered too.
  for (const forbidden of [
    'SSH_AUTH_SOCK', 'ssh-agent', 'ssh_auth',
    'GPG_AGENT_INFO', 'gpg-agent', '.gnupg',
    'DISPLAY', 'X11', '.Xauthority', 'wayland',
    'credential.helper', 'GIT_ASKPASS', 'gitconfig',
  ]) {
    assert.ok(
      !serialised.toLowerCase().includes(forbidden.toLowerCase()),
      `the configuration names ${forbidden}:\n${serialised}`,
    )
  }

  // The floor. If the configuration ever stops carrying the five paths it must,
  // every assertion above passes over nothing.
  assert.equal(hostPaths.length, 5, serialised)
})

test('a Gradle version, when there is one, reaches the editor as the import version', () => {
  // Buildship and the Build Server both use a build's own wrapper where it has
  // one; this is what they fall back to where it has none.
  const config = buildConfiguration({ ...input, gradleVersion: '8.14.3' })
  assert.deepEqual(config.customizations, {
    vscode: { settings: { 'java.import.gradle.version': '8.14.3' } },
  })
})

test('with no Gradle version the configuration is what it was before there was one', () => {
  // Byte-identical, because the tooling hashes this file: a key that appeared
  // on every project would recreate every project's container on its next open.
  const before = JSON.stringify(buildConfiguration(input))
  assert.equal(JSON.stringify(buildConfiguration({ ...input, gradleVersion: null })), before)
  assert.ok(!before.includes('customizations'), before)
})

// --- a project on Windows (story with-docker-desktop-a-project-on-windows-opens)

const windows = {
  ...input,
  projectRoot: 'C:\\Users\\João Lima\\code\\kotodori',
  homeDir: 'C:\\Users\\João Lima',
}

test('a Windows project is named after its folder, whatever the separators', () => {
  assert.equal(projectNames('C:\\Users\\a\\code\\kotodori').repo, 'kotodori')
  assert.equal(projectNames('C:/Users/a/code/kotodori/').repo, 'kotodori')
})

test('Windows mount sources use forward slashes, which Docker Desktop accepts, and keep their spaces', () => {
  const config = buildConfiguration(windows)
  assert.equal(config.workspaceMount, 'source=C:/Users/João Lima/code/kotodori,target=/config/workspace,type=bind')
  assert.ok(config.mounts.includes('source=C:/Users/João Lima/.claude,target=/config/.claude,type=bind'), config.mounts.join('\n'))
})

test('Linux paths are untouched', () => {
  const config = buildConfiguration(input)
  assert.equal(config.workspaceMount, 'source=/home/me/code/myrepo,target=/config/workspace,type=bind')
})

// --- names docker accepts (debt an-image-name-with-capitals-is-refused-by-docker)

test('an image name is lower case: docker refuses capitals in a repository name', () => {
  assert.equal(projectNames('/home/a/MyProject').image, 'myproject-dev')
})

test('characters a name may not hold become dashes, in the image and the volume alike', () => {
  const n = projectNames('/home/a/my project (2)')
  assert.match(n.image, /^[a-z0-9][a-z0-9._-]*$/)
  assert.match(n.volume, /^[a-zA-Z0-9][a-zA-Z0-9_.-]*$/)
  assert.equal(n.image, 'my-project-2-dev')
})

test('a volume keeps its capitals: they are allowed, and renaming it would leave its state behind', () => {
  assert.equal(projectNames('/home/a/MyProject').volume, 'MyProject-code-server-data')
})

test('every name that is valid today comes out exactly as before', () => {
  // The volume holds a project's /config. A name that changes is a container
  // that comes up empty, with its state still there under the old name.
  for (const folder of ['kotodori', 'jvsl.ai.agents.kotodori', 'gosnip', 'chip8', 'fahrenheit404', 'my_proj-2', 'trailing-', 'a..b']) {
    const n = projectNames(`/home/a/${folder}`)
    assert.deepEqual(n, { repo: folder, image: `${folder}-dev`, volume: `${folder}-code-server-data`, launcherContainer: `${folder}-app` })
  }
})

// --- the host's timezone (story the-container-and-the-sandbox-use-the-hosts-timezone)

test("the host's timezone reaches the container as TZ", () => {
  const config = buildConfiguration({ ...input, facts: { ...input.facts, timeZone: 'America/Sao_Paulo' } })
  assert.deepEqual(config.containerEnv, { PUID: '1000', PGID: '1000', TZ: 'America/Sao_Paulo' })
})

test('with no timezone there is no TZ at all, not an empty one', () => {
  // An empty TZ is not "unset" to glibc: it is UTC, said differently, and a
  // key that is sometimes there and sometimes empty is a hash that moves.
  assert.ok(!('TZ' in buildConfiguration(input).containerEnv))
})

test('the same host gives the same configuration, byte for byte, so opening again recreates nothing', () => {
  // The tooling identifies a container by a hash of this file; a value that
  // differed between opens would recreate the container, killing what ran in it.
  const facts = { ...input.facts, timeZone: 'Asia/Kolkata' }
  assert.equal(JSON.stringify(buildConfiguration({ ...input, facts })), JSON.stringify(buildConfiguration({ ...input, facts })))
})

// --- the generation (debt a-projects-generated-container-configuration-does-not-follow-an-upgraded-extension)
//
// An existing project's configuration is regenerated only when asked, so an
// upgrade that changes what is generated has to say so: the file carries the
// generator's generation, and opening compares it. The number is only as good as
// the discipline of raising it, so this fingerprint holds it: the generator's
// output for an input that reaches every branch — devices, Gradle, the timezone
// — with the version pinned. Change the output and this fails until the
// generation is raised and the new fingerprint recorded with it.
const RECORDED = { generation: 6, sha256: '71a85dfd757e0308587118bd34c9579773cf776750fc107035858b1f8eb91236' }

test('the generator cannot change its output without raising the generation', () => {
  const everyBranch = buildConfiguration({
    ...input,
    extensionVersion: 'pinned',
    githubApp: { appId: 42, installationId: 17, keyPath: '/keys/app.pem' },
    facts: { cpuCount: 16, devicesPresent: ['/dev/fuse', '/dev/kvm'], devicesAbsent: ['/dev/net/tun'], timeZone: 'America/Sao_Paulo' },
    gradleVersion: '8.10',
  })
  const sha256 = createHash('sha256').update(JSON.stringify(everyBranch, null, 2)).digest('hex')
  assert.equal(
    `${CONFIG_GENERATION} ${sha256}`,
    `${RECORDED.generation} ${RECORDED.sha256}`,
    'the generated configuration changed: raise CONFIG_GENERATION by one in devcontainer.ts, and record ' +
      `{ generation: <it>, sha256: '<the new hash>' } here, so existing projects are told to regenerate`,
  )
})

// --- each project its own names (debt two-projects-with-the-same-folder-name-share-an-image-and-the-config-volume, gh-325)
//
// The image and the /config volume came from the folder's basename alone, so
// ~/work/app and ~/personal/app shared one image and one /config: ai-memory,
// the nested daemon's data, the agents' logins. An id written into the
// manifest at creation tells them apart; a manifest without one keeps today's
// names, because docker has no volume rename and a renamed volume is a
// container that comes up empty with its state under the old name.

import { newProjectId, projectId } from './devcontainer.ts'

test('two projects with the same folder name and different ids get different images and volumes', () => {
  const work = projectNames('/home/a/work/app', '3f9c2a1b')
  const personal = projectNames('/home/a/personal/app', '7d01e4c9')
  assert.notEqual(work.image, personal.image)
  assert.notEqual(work.volume, personal.volume)
  assert.equal(work.image, 'app-3f9c2a1b-dev')
  assert.equal(work.volume, 'app-3f9c2a1b-code-server-data')
})

test('one project keeps its names across a move and between its Windows and WSL forms', () => {
  const id = '3f9c2a1b'
  const linux = projectNames('/home/a/work/app', id)
  for (const root of ['/home/a/elsewhere/app', 'C:\\Users\\a\\code\\app', '/mnt/c/Users/a/code/app']) {
    const n = projectNames(root, id)
    assert.equal(n.image, linux.image, root)
    assert.equal(n.volume, linux.volume, root)
  }
})

test('a project with no id keeps exactly the names it has today', () => {
  // The sticky legacy rule: every existing project has no id, and its state
  // lives in the volume named from its folder.
  assert.deepEqual(projectNames('/home/a/MyProject'), projectNames('/home/a/MyProject', undefined))
  assert.equal(projectNames('/home/a/MyProject').image, 'myproject-dev')
  assert.equal(projectNames('/home/a/MyProject').volume, 'MyProject-code-server-data')
})

test('the id is read from the manifest, and a manifest without one has none', () => {
  assert.deepEqual(projectId('{"id":"3f9c2a1b","java":"21"}'), { ok: true, id: '3f9c2a1b' })
  assert.deepEqual(projectId('{"java":"21"}'), { ok: true, id: undefined })
  assert.deepEqual(projectId(null), { ok: true, id: undefined })
  // Unparseable is not this function's refusal: the readers that refuse an
  // unreadable manifest already do, and this must not turn it into a rename.
  assert.deepEqual(projectId('{not json'), { ok: true, id: undefined })
})

test('an id that is not an id\'s shape is refused, naming the field and the form', () => {
  // It goes into docker's names, so a hand-edit is held to the shape Create writes.
  for (const bad of ['3F9C2A1B', 'abc', '3f9c2a1b0', 'x; rm -rf /', 42, null]) {
    const r = projectId(JSON.stringify({ id: bad }))
    assert.equal(r.ok, false, String(bad))
    if (!r.ok) {
      assert.match(r.message, /"id"/)
      assert.match(r.message, /eight lower-case hex/)
    }
  }
})

test('a new id has the shape the reader accepts, and two are not the same', () => {
  const a = newProjectId()
  const b = newProjectId()
  assert.match(a, /^[0-9a-f]{8}$/)
  assert.notEqual(a, b)
  assert.deepEqual(projectId(JSON.stringify({ id: a })), { ok: true, id: a })
})

test('the configuration mounts the volume and names the image from the id', () => {
  const c = buildConfiguration({
    projectRoot: '/home/a/work/app',
    homeDir: '/home/a',
    extensionVersion: '0.1.0',
    limits: { memory: '6g', memorySwap: '6g', cpus: 4, usedDefaults: false },
    facts: { cpuCount: 8, devicesPresent: [], devicesAbsent: [] },
    id: '3f9c2a1b',
  })
  assert.equal(c.image, 'app-3f9c2a1b-dev')
  assert.ok(c.mounts.includes('source=app-3f9c2a1b-code-server-data,target=/config,type=volume'), c.mounts.join('\n'))
})

test('binds only the configured GitHub App key, read-only', () => {
  const keyPath = '/host/app key.pem'
  const target = 'target=/etc/jvsl/github-app/key.pem'
  assert.deepEqual(buildConfiguration(input).mounts.filter((mount) => mount.includes(target)), [])
  assert.deepEqual(
    buildConfiguration({ ...input, githubApp: { appId: 1, installationId: 2, keyPath } }).mounts.filter((mount) => mount.includes(target)),
    [`source=${keyPath},${target},type=bind,readonly`],
  )
})
