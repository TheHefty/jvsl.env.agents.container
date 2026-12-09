# Changelog

## [2.7.0](https://github.com/TheHefty/jvsl.env.agents.container/compare/v2.6.0...v2.7.0) (2026-12-09)


### Features

* Configure declares a monorepo's projects in the manifest ([#521](https://github.com/TheHefty/jvsl.env.agents.container/issues/521)) ([#524](https://github.com/TheHefty/jvsl.env.agents.container/issues/524)) ([ebc6006](https://github.com/TheHefty/jvsl.env.agents.container/commit/ebc6006b69c0153b385ab8e35250a072dcc5d919))
* each declared project gets its own chain of documents ([38d6182](https://github.com/TheHefty/jvsl.env.agents.container/commit/38d6182572a75dd48c30d4c3577977d301e53d71))
* the All items view has an Awaiting verification column ([b81617f](https://github.com/TheHefty/jvsl.env.agents.container/commit/b81617f7ea3809eb9c7ca3257ab90f2ee4741403))
* the rules say where each document of a monorepo lives ([#525](https://github.com/TheHefty/jvsl.env.agents.container/issues/525)) ([ff97ed3](https://github.com/TheHefty/jvsl.env.agents.container/commit/ff97ed3c52a25d0e528f8040cfbf5a5c6eb2d17a))


### Bug Fixes

* a verification verdict says whether its evidence is the project or a fixture, and only project evidence closes an item ([#518](https://github.com/TheHefty/jvsl.env.agents.container/issues/518)) ([ac8f966](https://github.com/TheHefty/jvsl.env.agents.container/commit/ac8f966307dff1adb391f34708cb45fa9dfa6f93))
* codex reaches ai-memory through the stdio bridge, and no variable carries its token ([#520](https://github.com/TheHefty/jvsl.env.agents.container/issues/520)) ([36b48cc](https://github.com/TheHefty/jvsl.env.agents.container/commit/36b48ccb7bf9fd9d3b8bdd1b6a04686ac898e9af))
* Configure can remove a project's GitHub App, leaving its key on the host ([#519](https://github.com/TheHefty/jvsl.env.agents.container/issues/519)) ([59b8807](https://github.com/TheHefty/jvsl.env.agents.container/commit/59b8807e5504cffe588eeda287d287b28151b7c7))
* the extension's icon is an agent inside a container, rendered from a committed SVG ([#517](https://github.com/TheHefty/jvsl.env.agents.container/issues/517)) ([8cfaef6](https://github.com/TheHefty/jvsl.env.agents.container/commit/8cfaef6eda17e1dd6990ff0a76f11b2f84289936))

## [2.6.0](https://github.com/TheHefty/jvsl.env.agents.container/compare/v2.5.0...v2.6.0) (2026-12-06)


### Features

* ai-jail 3.7.1, and the wrappers onboard a project before launching ([#479](https://github.com/TheHefty/jvsl.env.agents.container/issues/479)) ([#486](https://github.com/TheHefty/jvsl.env.agents.container/issues/486)) ([4a9430c](https://github.com/TheHefty/jvsl.env.agents.container/commit/4a9430c2b5a39df9e9f06d4faf81b8fce0c712e3))
* ai-memory 3.7.2, and the store backed up before a newer binary serves it ([#481](https://github.com/TheHefty/jvsl.env.agents.container/issues/481)) ([#485](https://github.com/TheHefty/jvsl.env.agents.container/issues/485)) ([161e639](https://github.com/TheHefty/jvsl.env.agents.container/commit/161e6395929990bdd688a90c38613cf436b17111))
* announce migration of legacy AI Jail project policy ([#491](https://github.com/TheHefty/jvsl.env.agents.container/issues/491)) ([ea9e938](https://github.com/TheHefty/jvsl.env.agents.container/commit/ea9e938141506895c04e2fbdcd4407ce3e0b4b89))
* Configure names the project's GitHub App in the manifest ([#480](https://github.com/TheHefty/jvsl.env.agents.container/issues/480)) ([#483](https://github.com/TheHefty/jvsl.env.agents.container/issues/483)) ([bcd4b0f](https://github.com/TheHefty/jvsl.env.agents.container/commit/bcd4b0fbba8f9f1a4e9f93063a5d7dde27aa0ce2))
* mount the configured GitHub App key for root ([#498](https://github.com/TheHefty/jvsl.env.agents.container/issues/498)) ([68c13bb](https://github.com/TheHefty/jvsl.env.agents.container/commit/68c13bbfc84904674603e9c6c3518c7b38a46ca0))
* report GitHub identity and App token failures ([#504](https://github.com/TheHefty/jvsl.env.agents.container/issues/504)) ([#505](https://github.com/TheHefty/jvsl.env.agents.container/issues/505)) ([84f4b2f](https://github.com/TheHefty/jvsl.env.agents.container/commit/84f4b2f5793fe39fe7ca06da02f71ff0c01206b3))
* require bearer authentication for ai-memory stores ([#508](https://github.com/TheHefty/jvsl.env.agents.container/issues/508)) ([#510](https://github.com/TheHefty/jvsl.env.agents.container/issues/510)) ([44f8fa0](https://github.com/TheHefty/jvsl.env.agents.container/commit/44f8fa0b8c2c5761c32a7b4fc853def3cdf08c0b))
* run Antigravity CLI in the jail with persistent state ([#496](https://github.com/TheHefty/jvsl.env.agents.container/issues/496)) ([a5e5cb1](https://github.com/TheHefty/jvsl.env.agents.container/commit/a5e5cb1b9ba465aecb2513932db318d24bcfdd07))
* the image installs agy from Google's manifest, checking its sha512 ([#482](https://github.com/TheHefty/jvsl.env.agents.container/issues/482)) ([#484](https://github.com/TheHefty/jvsl.env.agents.container/issues/484)) ([d6d9545](https://github.com/TheHefty/jvsl.env.agents.container/commit/d6d9545b2c03576c04f2c8c00065a84f7fa43722))
* use renewable GitHub App credentials in the jail ([#503](https://github.com/TheHefty/jvsl.env.agents.container/issues/503)) ([d1b0030](https://github.com/TheHefty/jvsl.env.agents.container/commit/d1b0030c92a68e5122e73756ab462c4de18ef11e))


### Bug Fixes

* **ci:** limit concurrent image builds ([#468](https://github.com/TheHefty/jvsl.env.agents.container/issues/468)) ([da32502](https://github.com/TheHefty/jvsl.env.agents.container/commit/da32502bd0e614009511bb70baf1a13326f6ca7e))
* include the conventions gate in every documented chain ([#476](https://github.com/TheHefty/jvsl.env.agents.container/issues/476)) ([f90a2b3](https://github.com/TheHefty/jvsl.env.agents.container/commit/f90a2b3a00170b7dc7d1e34a8884756b4d770fd1))
* refine-propose recognises pt scenarios and the templates' Security headings ([#478](https://github.com/TheHefty/jvsl.env.agents.container/issues/478)) ([71591ab](https://github.com/TheHefty/jvsl.env.agents.container/commit/71591abd78534c4bbd592ba9bf75fbc9398cc73f))
* review-bypassed lists every close past a rule the wrapper enforces ([#477](https://github.com/TheHefty/jvsl.env.agents.container/issues/477)) ([3f9a817](https://github.com/TheHefty/jvsl.env.agents.container/commit/3f9a8175a97d8ee131d70e42fb59ae330fe558e6))

## [2.5.0](https://github.com/TheHefty/jvsl.env.agents.container/compare/v2.4.0...v2.5.0) (2026-12-04)


### Features

* check-gherkin-steps finds a step text used in more than one role ([#443](https://github.com/TheHefty/jvsl.env.agents.container/issues/443)) ([#446](https://github.com/TheHefty/jvsl.env.agents.container/issues/446)) ([1e7399b](https://github.com/TheHefty/jvsl.env.agents.container/commit/1e7399bb3f1886ddcc28b34742ba567b165c1607))
* check-gherkin-steps groups steps by the definition the project's runner binds them to ([#453](https://github.com/TheHefty/jvsl.env.agents.container/issues/453)) ([#457](https://github.com/TheHefty/jvsl.env.agents.container/issues/457)) ([c9d759b](https://github.com/TheHefty/jvsl.env.agents.container/commit/c9d759b464534239d169a880e67a532764f449a1))
* offer conventions to existing projects ([#462](https://github.com/TheHefty/jvsl.env.agents.container/issues/462)) ([955bd2d](https://github.com/TheHefty/jvsl.env.agents.container/commit/955bd2d61a46dff48fee393d38ec5149b898cd48))
* refinement closes what passed in every project it was requested for ([#427](https://github.com/TheHefty/jvsl.env.agents.container/issues/427)) ([#430](https://github.com/TheHefty/jvsl.env.agents.container/issues/430)) ([d46b5f2](https://github.com/TheHefty/jvsl.env.agents.container/commit/d46b5f2c11bc29ab01c10b42cc943125382da4b2))
* refinement refuses a story whose steps conflict with the project's ([#452](https://github.com/TheHefty/jvsl.env.agents.container/issues/452)) ([#456](https://github.com/TheHefty/jvsl.env.agents.container/issues/456)) ([2161c17](https://github.com/TheHefty/jvsl.env.agents.container/commit/2161c17035e4407fed611682519f88a75a3b2eef))
* run the guard named by each project convention ([#463](https://github.com/TheHefty/jvsl.env.agents.container/issues/463)) ([4723f9e](https://github.com/TheHefty/jvsl.env.agents.container/commit/4723f9e8e4480f648442022b6ae00600605eff76))
* the agent works by the projects conventions ([#458](https://github.com/TheHefty/jvsl.env.agents.container/issues/458)) ([ff8185e](https://github.com/TheHefty/jvsl.env.agents.container/commit/ff8185ea3d0e70dea9244b1fc9bfed521d2fd80c))
* the conventions template and its gate at initialization ([#445](https://github.com/TheHefty/jvsl.env.agents.container/issues/445)) ([ca8117e](https://github.com/TheHefty/jvsl.env.agents.container/commit/ca8117e31e378baef515f9e979d3dd39d54a4eea))


### Bug Fixes

* a task accepted with no pull request closes at the review ([#431](https://github.com/TheHefty/jvsl.env.agents.container/issues/431)) ([054aa0a](https://github.com/TheHefty/jvsl.env.agents.container/commit/054aa0aa488f495d43c33262a3edcb8b2220234b))
* CI fails a run on a high or critical npm advisory ([#448](https://github.com/TheHefty/jvsl.env.agents.container/issues/448)) ([d32f67b](https://github.com/TheHefty/jvsl.env.agents.container/commit/d32f67bf73530becc1d1340ac2b6bfcf0c517e6c))
* minimatch under vsce is an accepted risk, in the SRS ([#449](https://github.com/TheHefty/jvsl.env.agents.container/issues/449)) ([7080ce5](https://github.com/TheHefty/jvsl.env.agents.container/commit/7080ce598ada5ac2eeffc959c8207ba585960195))
* npm audit fix resolves cross-spawn, qs, msal-node and typescript-estree's minimatch ([#442](https://github.com/TheHefty/jvsl.env.agents.container/issues/442)) ([49fc786](https://github.com/TheHefty/jvsl.env.agents.container/commit/49fc786e81dcd487a914ffebb3519fe6d118adcf))
* planning-branches cuts a story from origin's epic when the local one is behind ([#433](https://github.com/TheHefty/jvsl.env.agents.container/issues/433)) ([8b3ad3e](https://github.com/TheHefty/jvsl.env.agents.container/commit/8b3ad3ecd8728f99f44ab9e2960b6737908b78c1))
* the bd wrapper covers every other verb that closes an item ([#444](https://github.com/TheHefty/jvsl.env.agents.container/issues/444)) ([23d2021](https://github.com/TheHefty/jvsl.env.agents.container/commit/23d2021a161eba6dac213fe2fc461998cacf1eff))
* the bd wrapper refuses duplicate and supersede on close's terms ([#436](https://github.com/TheHefty/jvsl.env.agents.container/issues/436)) ([e210316](https://github.com/TheHefty/jvsl.env.agents.container/commit/e210316d3483f637a220d6e027758f820bde121e))
* the image half of CI runs only on the way into master ([#428](https://github.com/TheHefty/jvsl.env.agents.container/issues/428)) ([c1ab239](https://github.com/TheHefty/jvsl.env.agents.container/commit/c1ab239c91a365e5aaabfc30fd07c08229226e07))
* the jail checks that run no Bun run in CI ([#432](https://github.com/TheHefty/jvsl.env.agents.container/issues/432)) ([168bc61](https://github.com/TheHefty/jvsl.env.agents.container/commit/168bc61f450bde7c7cb6360c8938a337ea7a84d0))
* the jail refuses to start from / or from an ancestor of HOME ([#435](https://github.com/TheHefty/jvsl.env.agents.container/issues/435)) ([a257b01](https://github.com/TheHefty/jvsl.env.agents.container/commit/a257b015bcd423f0d6b99b4939541df9d92d7f7b))
* the review offers a story to its epic only when its branch exists ([#429](https://github.com/TheHefty/jvsl.env.agents.container/issues/429)) ([e7ec6a3](https://github.com/TheHefty/jvsl.env.agents.container/commit/e7ec6a308119a43ddba71dea8223f2199bac460e))

## [2.4.0](https://github.com/TheHefty/jvsl.env.agents.container/compare/v2.3.0...v2.4.0) (2026-12-02)


### Features

* a new project's charter records its deadline and the developer's hours ([#407](https://github.com/TheHefty/jvsl.env.agents.container/issues/407)) ([d31b068](https://github.com/TheHefty/jvsl.env.agents.container/commit/d31b0683d88d3f3e74c8995d2f123805874a258a))
* a service outside the jail publishes the editor's measures ([#401](https://github.com/TheHefty/jvsl.env.agents.container/issues/401)) ([ae1f8cc](https://github.com/TheHefty/jvsl.env.agents.container/commit/ae1f8cc8b24514e3954d0f153e8a6743bf3a96de))
* an epic's SRS amendment says what it does to the charter's deadline and hours ([#408](https://github.com/TheHefty/jvsl.env.agents.container/issues/408)) ([5220518](https://github.com/TheHefty/jvsl.env.agents.container/commit/52205187bbf6e3421cefbfee1b53e1ca0a28c2a1))
* CI reads a pull request's scope against its own base, epic and story included ([#403](https://github.com/TheHefty/jvsl.env.agents.container/issues/403)) ([a236a82](https://github.com/TheHefty/jvsl.env.agents.container/commit/a236a82d251bac3e298b35f9d74ec031cd3059a5))
* epic-merge merges a whole epic into master once ([#414](https://github.com/TheHefty/jvsl.env.agents.container/issues/414)) ([#418](https://github.com/TheHefty/jvsl.env.agents.container/issues/418)) ([de00fda](https://github.com/TheHefty/jvsl.env.agents.container/commit/de00fda952e9789f741e4e7b38fbb3ffd7193dc7))
* every container binds the verification requests read-only and the reports writable ([#399](https://github.com/TheHefty/jvsl.env.agents.container/issues/399)) ([08421d0](https://github.com/TheHefty/jvsl.env.agents.container/commit/08421d08ca6f263861eaee1dcbbce4e7e71ecc2f))
* jvsl-decisions shows what the container decided, by boot ([#415](https://github.com/TheHefty/jvsl.env.agents.container/issues/415)) ([#419](https://github.com/TheHefty/jvsl.env.agents.container/issues/419)) ([e549223](https://github.com/TheHefty/jvsl.env.agents.container/commit/e54922322fc2f31633eaf2062f7f6eaaf15171d4))
* refine-propose refuses a story whose epic does not answer deadline and hours ([#409](https://github.com/TheHefty/jvsl.env.agents.container/issues/409)) ([280ac46](https://github.com/TheHefty/jvsl.env.agents.container/commit/280ac468526d0170d2c17155fee42f821c55ad52))
* Request Verification writes a request for each project named ([#406](https://github.com/TheHefty/jvsl.env.agents.container/issues/406)) ([137f9f6](https://github.com/TheHefty/jvsl.env.agents.container/commit/137f9f66cc69469a81301204bb557d9fb13739f5))
* the boot hooks and the reaper write their decisions to one log ([#400](https://github.com/TheHefty/jvsl.env.agents.container/issues/400)) ([7c124a2](https://github.com/TheHefty/jvsl.env.agents.container/commit/7c124a2ea12238384b05c55118ab1aa8d199ad1a))
* the image records the release that built it ([#410](https://github.com/TheHefty/jvsl.env.agents.container/issues/410)) ([3b5d64a](https://github.com/TheHefty/jvsl.env.agents.container/commit/3b5d64a6a093990cdba04026d75eb0c5648c39d8))
* the jail maps the editor's measures read-only ([#416](https://github.com/TheHefty/jvsl.env.agents.container/issues/416)) ([#420](https://github.com/TheHefty/jvsl.env.agents.container/issues/420)) ([65ef734](https://github.com/TheHefty/jvsl.env.agents.container/commit/65ef73437199f68328c28004950b4e77fc9f7e66))
* the planning names and makes the branches a task under an epic is cut from ([#411](https://github.com/TheHefty/jvsl.env.agents.container/issues/411)) ([856da57](https://github.com/TheHefty/jvsl.env.agents.container/commit/856da57834288221f69847cb3e254dc75fe7bd77))
* the review follows a task into its story and offers a finished story to its epic ([#412](https://github.com/TheHefty/jvsl.env.agents.container/issues/412)) ([#417](https://github.com/TheHefty/jvsl.env.agents.container/issues/417)) ([fbf656f](https://github.com/TheHefty/jvsl.env.agents.container/commit/fbf656fd0063bd28720f3b645040353c66533feb))
* the rules make the epic the merge gate for master ([#398](https://github.com/TheHefty/jvsl.env.agents.container/issues/398)) ([a6a7b4b](https://github.com/TheHefty/jvsl.env.agents.container/commit/a6a7b4bd8dcd9d9714f793931540b48834a5cb40))


### Bug Fixes

* report-guard start and end use one allowed set ([#402](https://github.com/TheHefty/jvsl.env.agents.container/issues/402)) ([051365f](https://github.com/TheHefty/jvsl.env.agents.container/commit/051365f0cc2dab260c71e9f06f570dd42bfcea2e))

## [2.3.0](https://github.com/TheHefty/jvsl.env.agents.container/compare/v2.2.1...v2.3.0) (2026-11-25)


### Features

* a project created from an idea carries it as docs/IDEA.md and marks the original ([#386](https://github.com/TheHefty/jvsl.env.agents.container/issues/386)) ([97fcdcf](https://github.com/TheHefty/jvsl.env.agents.container/commit/97fcdcff9e7a06be5d321f1e8a3504175f37c5ab))
* an idea is consolidated into IDEA.md before it is marked ready ([#390](https://github.com/TheHefty/jvsl.env.agents.container/issues/390)) ([3d5e001](https://github.com/TheHefty/jvsl.env.agents.container/commit/3d5e0019cb10dd4192450614cf28e1b558f2f0d1))
* Brainstorm on Windows opens in the default WSL distro ([#388](https://github.com/TheHefty/jvsl.env.agents.container/issues/388)) ([52474cc](https://github.com/TheHefty/jvsl.env.agents.container/commit/52474ccda4ec0e7420fbc5e1c76f9e56e81e4a28))
* Create offers to start from a ready idea, its stacks pre-selected ([#382](https://github.com/TheHefty/jvsl.env.agents.container/issues/382)) ([0389a78](https://github.com/TheHefty/jvsl.env.agents.container/commit/0389a789346d7ece822625b5a17411be45e29575))
* development containers mount the ideas read-only ([#389](https://github.com/TheHefty/jvsl.env.agents.container/issues/389)) ([7807a1a](https://github.com/TheHefty/jvsl.env.agents.container/commit/7807a1ab933aae44aaf131832f1a486795076589))
* refine-propose refuses a story that does not answer the threat-model question ([#394](https://github.com/TheHefty/jvsl.env.agents.container/issues/394)) ([bb1b51f](https://github.com/TheHefty/jvsl.env.agents.container/commit/bb1b51f47d3dec3fc2915090af4a5e63784436e2))
* the After the code checks answer against the SRS's threat model ([#384](https://github.com/TheHefty/jvsl.env.agents.container/issues/384)) ([63de7ac](https://github.com/TheHefty/jvsl.env.agents.container/commit/63de7ac92a78a192967ce043543ae8640f87cde4))
* the boot writes the ideation rules, and only them, in ideation mode ([#381](https://github.com/TheHefty/jvsl.env.agents.container/issues/381)) ([ecdeffb](https://github.com/TheHefty/jvsl.env.agents.container/commit/ecdeffb5f973cd3f54e2ec583a1e6f081342fd38))
* the Brainstorm command opens the ideation container on the ideas folder ([#385](https://github.com/TheHefty/jvsl.env.agents.container/issues/385)) ([9bc1a67](https://github.com/TheHefty/jvsl.env.agents.container/commit/9bc1a671dccfd51fdcdb209c4732a1897a7d0261))
* the idea contract is held on the host, with examples the plugin reads too ([#377](https://github.com/TheHefty/jvsl.env.agents.container/issues/377)) ([85f3610](https://github.com/TheHefty/jvsl.env.agents.container/commit/85f36108264167264aac19b57f0842c7c26dd167))
* the ideation container's rules are written, in both languages ([#378](https://github.com/TheHefty/jvsl.env.agents.container/issues/378)) ([d1fe0bd](https://github.com/TheHefty/jvsl.env.agents.container/commit/d1fe0bdd820605f85e01e57355a518f0fde4ba1e))
* the initialization grills the threat model with the SRS ([#383](https://github.com/TheHefty/jvsl.env.agents.container/issues/383)) ([5f72ab8](https://github.com/TheHefty/jvsl.env.agents.container/commit/5f72ab82d0d354050c25e84af1a08ee8cb265349))
* the plugin checks an idea against the same contract the extension holds ([#380](https://github.com/TheHefty/jvsl.env.agents.container/issues/380)) ([767dfa6](https://github.com/TheHefty/jvsl.env.agents.container/commit/767dfa65cfb57853009f60429fe9df2c0ce343bc))
* the SRS template requires a Security section, the threat model the user's own ([#375](https://github.com/TheHefty/jvsl.env.agents.container/issues/375)) ([f4bcfd5](https://github.com/TheHefty/jvsl.env.agents.container/commit/f4bcfd53c7104087a548df462bd5a86e3fc6467b))
* the story gate asks whether the threat model changes, and amends it before any task ([#379](https://github.com/TheHefty/jvsl.env.agents.container/issues/379)) ([0db07f0](https://github.com/TheHefty/jvsl.env.agents.container/commit/0db07f020209b1d4a50ccbad3b599df6260e479e))


### Bug Fixes

* a docker store the old recursive chown damaged is pruned once at boot, keeping its volumes ([#373](https://github.com/TheHefty/jvsl.env.agents.container/issues/373)) ([07ad406](https://github.com/TheHefty/jvsl.env.agents.container/commit/07ad40673e39e785b1ec43b414112e7535145881))
* a malformed manifest is refused by the build, naming the file ([#368](https://github.com/TheHefty/jvsl.env.agents.container/issues/368)) ([af35558](https://github.com/TheHefty/jvsl.env.agents.container/commit/af35558078f6f5ca0beda13faea361d275107163))
* a retro held before 04:00 is dated the day before ([#369](https://github.com/TheHefty/jvsl.env.agents.container/issues/369)) ([a68ddaf](https://github.com/TheHefty/jvsl.env.agents.container/commit/a68ddafb0f9c00c00e36b84d5e14adfd3b64e07a))
* a story or a debt closes only once verified, and an epic only with no child open ([#374](https://github.com/TheHefty/jvsl.env.agents.container/issues/374)) ([6418e18](https://github.com/TheHefty/jvsl.env.agents.container/commit/6418e18fc8649b7ccce72b871f4e07f00da0689a))
* an acceptance after the close says so ([#371](https://github.com/TheHefty/jvsl.env.agents.container/issues/371)) ([c35ebbe](https://github.com/TheHefty/jvsl.env.agents.container/commit/c35ebbee32219970b5e8759f7b8c279ef4ae3ce1))
* bd closes a task only through the review ([#366](https://github.com/TheHefty/jvsl.env.agents.container/issues/366)) ([63897b7](https://github.com/TheHefty/jvsl.env.agents.container/commit/63897b7d74c87a40edfcecc916aeed0d78e17bfe))
* every fetch in the image retries ([#395](https://github.com/TheHefty/jvsl.env.agents.container/issues/395)) ([66e4ef2](https://github.com/TheHefty/jvsl.env.agents.container/commit/66e4ef2c0607aaaacec5a33284a4b9e4f57221df))
* the boot no longer rewrites the owners of images in the nested Docker store ([#365](https://github.com/TheHefty/jvsl.env.agents.container/issues/365)) ([c38ce22](https://github.com/TheHefty/jvsl.env.agents.container/commit/c38ce22aef7a0d8008b6648a8e000fc118e20746))
* the dotnet stack names a feed failure for what it is, and only a 404 is an unsupported distribution ([#376](https://github.com/TheHefty/jvsl.env.agents.container/issues/376)) ([d93bd56](https://github.com/TheHefty/jvsl.env.agents.container/commit/d93bd56f58bb9c0d5efe5d328dd1f44b8868f453))
* the review names each task closed past it since the last review ([#370](https://github.com/TheHefty/jvsl.env.agents.container/issues/370)) ([8510c5a](https://github.com/TheHefty/jvsl.env.agents.container/commit/8510c5a505133243e3df785fdb487b6bf0c331b6))

## [2.2.1](https://github.com/TheHefty/jvsl.env.agents.container/compare/v2.2.0...v2.2.1) (2026-11-04)


### Bug Fixes

* the journal outbox survives every agent's sandbox, and an outbox that would not is refused ([#350](https://github.com/TheHefty/jvsl.env.agents.container/issues/350)) ([e3335e0](https://github.com/TheHefty/jvsl.env.agents.container/commit/e3335e0a2dc2d10f91359bdd9d0fe5c189ee34c5))

## [2.2.0](https://github.com/TheHefty/jvsl.env.agents.container/compare/v2.1.0...v2.2.0) (2026-11-04)


### Features

* a split-markdown skill splits a file that grew past the limit by its subjects ([#354](https://github.com/TheHefty/jvsl.env.agents.container/issues/354)) ([947983d](https://github.com/TheHefty/jvsl.env.agents.container/commit/947983d7b97b613ecff629e587f7cd73b669e1e1))
* the journal entry keeps the agent's elaboration beside the developer's line ([#357](https://github.com/TheHefty/jvsl.env.agents.container/issues/357)) ([5b83add](https://github.com/TheHefty/jvsl.env.agents.container/commit/5b83add85689c2fc6ab54a9e8a743a8f166690dd))
* the Markdown size check runs on every commit in a project built with the extension ([#355](https://github.com/TheHefty/jvsl.env.agents.container/issues/355)) ([880cda5](https://github.com/TheHefty/jvsl.env.agents.container/commit/880cda5139ab2951dad56ea7999bd8cac83665b4))
* the retro elaborates on what the developer wants to learn ([#356](https://github.com/TheHefty/jvsl.env.agents.container/issues/356)) ([7630011](https://github.com/TheHefty/jvsl.env.agents.container/commit/7630011bdfb1ddfb543be3e85fa9565e24ad5230))
* the retro offers to turn what the developer wants to learn into a study topic ([#358](https://github.com/TheHefty/jvsl.env.agents.container/issues/358)) ([b2e601c](https://github.com/TheHefty/jvsl.env.agents.container/commit/b2e601c9be2af8ec72a0569e77b65c625815a475))


### Bug Fixes

* a docker call that times out ends its process ([#352](https://github.com/TheHefty/jvsl.env.agents.container/issues/352)) ([1c139df](https://github.com/TheHefty/jvsl.env.agents.container/commit/1c139dfc732c29401e5bd8797f959808702f7e94))
* a fifth amendment brings Codex and OpenCode into the charter's scope ([#341](https://github.com/TheHefty/jvsl.env.agents.container/issues/341)) ([ec5559b](https://github.com/TheHefty/jvsl.env.agents.container/commit/ec5559bddb281385d5fc6008cbdbe5244b78cef6))
* a fourth amendment brings Windows and WSL into the charter's scope, with what they cost ([#339](https://github.com/TheHefty/jvsl.env.agents.container/issues/339)) ([92c08c9](https://github.com/TheHefty/jvsl.env.agents.container/commit/92c08c937347b3fd8af30e0ef2834d93e470c752))
* a stack version is checked against a version's shape before it reaches the dockerfile ([#337](https://github.com/TheHefty/jvsl.env.agents.container/issues/337)) ([c9ae062](https://github.com/TheHefty/jvsl.env.agents.container/commit/c9ae0624949325f1bd7dfd3b66a581adfea861eb))
* a WSL project's docker refusals name its distro, not Docker Desktop ([#343](https://github.com/TheHefty/jvsl.env.agents.container/issues/343)) ([1ac49f2](https://github.com/TheHefty/jvsl.env.agents.container/commit/1ac49f2478d2e655145872c8077436d9b7b2b29f))
* an id written at creation gives each project its own image and config volume ([#344](https://github.com/TheHefty/jvsl.env.agents.container/issues/344)) ([a0d49bd](https://github.com/TheHefty/jvsl.env.agents.container/commit/a0d49bd0c7816245b5bbb228542eb51991d14b95))
* CI image builds log in to ghcr.io before they pull the base image ([#359](https://github.com/TheHefty/jvsl.env.agents.container/issues/359)) ([9873ad0](https://github.com/TheHefty/jvsl.env.agents.container/commit/9873ad00a343bc58c4a315bf212d247da2308d90))
* data-and-legal names every flow of the system the repository ships, not only the extension's own ([#338](https://github.com/TheHefty/jvsl.env.agents.container/issues/338)) ([d6c49bf](https://github.com/TheHefty/jvsl.env.agents.container/commit/d6c49bff564ecf3e5675955f0990c117443105de))
* dead code goes, and comments point at what exists rather than at the template ([#347](https://github.com/TheHefty/jvsl.env.agents.container/issues/347)) ([3b43f73](https://github.com/TheHefty/jvsl.env.agents.container/commit/3b43f73a3bf59297c336b413d486613c8774dc4c))
* limits are refused where they are typed and where they are read ([#336](https://github.com/TheHefty/jvsl.env.agents.container/issues/336)) ([ca5e0ec](https://github.com/TheHefty/jvsl.env.agents.container/commit/ca5e0ec3ecc7e53a4b143a18c8526350907a7162))
* opening refuses a live container from elsewhere that mounts the project's config volume ([#345](https://github.com/TheHefty/jvsl.env.agents.container/issues/345)) ([22c64ee](https://github.com/TheHefty/jvsl.env.agents.container/commit/22c64eeabf66cc3892fe54b125fabfaa8bc4423c))
* raw HTML in an item's text is escaped before the Work board renders it ([#351](https://github.com/TheHefty/jvsl.env.agents.container/issues/351)) ([a4ddc3d](https://github.com/TheHefty/jvsl.env.agents.container/commit/a4ddc3deb8f728653019a28c061f84ab8b2683da))
* the fallback line says what was measured, not what was feared ([#333](https://github.com/TheHefty/jvsl.env.agents.container/issues/333)) ([ff6fc02](https://github.com/TheHefty/jvsl.env.agents.container/commit/ff6fc029c1942cbea878d4412eb0d0730bd71646))
* the GitHub CLI keyring is carried in the repository, not fetched unverified ([#346](https://github.com/TheHefty/jvsl.env.agents.container/issues/346)) ([1055b0b](https://github.com/TheHefty/jvsl.env.agents.container/commit/1055b0be7110c1aba503f72b142154c543c4af05))
* the initialization writes docs/ARCHITECTURE.md, and a change of shape keeps it true ([#353](https://github.com/TheHefty/jvsl.env.agents.container/issues/353)) ([a24c983](https://github.com/TheHefty/jvsl.env.agents.container/commit/a24c983c779af835da999274114e9d912e561c19))
* the legacy manifest and the Migrate command are removed ([#349](https://github.com/TheHefty/jvsl.env.agents.container/issues/349)) ([72b78c6](https://github.com/TheHefty/jvsl.env.agents.container/commit/72b78c61e5d12472b6f3f9effd41bf24a3f5ac40))
* the README names the hosts the charter now supports ([#340](https://github.com/TheHefty/jvsl.env.agents.container/issues/340)) ([ecc77a4](https://github.com/TheHefty/jvsl.env.agents.container/commit/ecc77a43d08d73287fed6bcb76d02002a3b2d6b6))
* the README names the three agents and where each one's login lives ([#342](https://github.com/TheHefty/jvsl.env.agents.container/issues/342)) ([7da9be9](https://github.com/TheHefty/jvsl.env.agents.container/commit/7da9be99a89a95f2bc720bb3e19ba81e6cac200d))
* the rules shipped to projects, and this repository's own, describe this repository ([#348](https://github.com/TheHefty/jvsl.env.agents.container/issues/348)) ([fac944c](https://github.com/TheHefty/jvsl.env.agents.container/commit/fac944c7fe6eddebd1823dbe66bdcb3248d6c817))
* the vscode protection is stated with the socket as its recorded limit ([#334](https://github.com/TheHefty/jvsl.env.agents.container/issues/334)) ([19a9b7c](https://github.com/TheHefty/jvsl.env.agents.container/commit/19a9b7c67f67cf3bc3006fef627bc025a25a0a06))

## [2.1.0](https://github.com/TheHefty/jvsl.env.agents.container/compare/v2.0.0...v2.1.0) (2026-11-02)


### Features

* **board:** Group by lists Epics where Tasks was, the epics themselves as cards ([8a8067e](https://github.com/TheHefty/jvsl.env.agents.container/commit/8a8067e910c9104f9f8b8ee6201090884553bc7a))
* **board:** Group by lists Epics where Tasks was, the epics themselves as cards ([6fb4b6a](https://github.com/TheHefty/jvsl.env.agents.container/commit/6fb4b6a0e3394cba95aa6fcbbe6ddd734fda01da))
* options are triggered by the categories, not by the agent's confidence ([8c56090](https://github.com/TheHefty/jvsl.env.agents.container/commit/8c560907d6bdb3475d92f92a124347722dc94642))
* options are triggered by the categories, not by the agent's confidence ([dfcba90](https://github.com/TheHefty/jvsl.env.agents.container/commit/dfcba90a6d5970a7abb790e4a0cd037a8d4618d0))
* the retro asks what the developer wants to learn, not what they learned ([5f197fc](https://github.com/TheHefty/jvsl.env.agents.container/commit/5f197fcfe8364a0d17fe221d84cac6ca6941d77b))
* the retro asks what the developer wants to learn, not what they learned ([42c1636](https://github.com/TheHefty/jvsl.env.agents.container/commit/42c1636dbb6f9b1024adcac197db50d87df3394b))
* the review accepts on the developer's word, with no explanation demanded ([1a65e0e](https://github.com/TheHefty/jvsl.env.agents.container/commit/1a65e0eed5a36785de9351d87c8bf26452cfff8e))
* the review accepts on the developer's word, with no explanation demanded ([6227b5a](https://github.com/TheHefty/jvsl.env.agents.container/commit/6227b5a6d0cf3083efb22c4377fa7158e2250ad7))


### Bug Fixes

* a duplicate name= field an image check prints is refused, on the host and at the read ([1997cf7](https://github.com/TheHefty/jvsl.env.agents.container/commit/1997cf7734fcda07cd34ea4f615af6187b023a40))
* a duplicate name= field an image check prints is refused, on the host and at the read ([faf9051](https://github.com/TheHefty/jvsl.env.agents.container/commit/faf9051c11c793a7dbf9a491fed030e59912c81c))
* ci-green counts the image-fields guard in its needs ([f18da85](https://github.com/TheHefty/jvsl.env.agents.container/commit/f18da857083beeb7fe574569267ce4dd54cce567))
* report-check reads list items and names paths, not any slashed code ([7e698b4](https://github.com/TheHefty/jvsl.env.agents.container/commit/7e698b413ae7b1ed98cc8a55104cc19dbab0baf1))
* report-check reads list items and names paths, not any slashed code ([4f20160](https://github.com/TheHefty/jvsl.env.agents.container/commit/4f20160fa499a5eae307d45bd13e2702a0ed62ef))
* retro-gather also lists the day's commits that are only on the remote ([c58e706](https://github.com/TheHefty/jvsl.env.agents.container/commit/c58e706d48d0273a06db6eb3882765a0d9ef5bc9))
* retro-gather also lists the day's commits that are only on the remote ([3089d8c](https://github.com/TheHefty/jvsl.env.agents.container/commit/3089d8c34759bc4918add24ecad99b690ced8fe9))
* the docker daemon's test owns its chown, like ai-memory's does ([3d2d85b](https://github.com/TheHefty/jvsl.env.agents.container/commit/3d2d85b4e6b0899e6a83e51fdca172ca482268ff))
* the nested daemon runs overlay2 where the kernel allows it, and says which driver it runs ([b5e5022](https://github.com/TheHefty/jvsl.env.agents.container/commit/b5e5022b9a3081250d8637a492121a1b8af6cccc))
* the nested daemon runs overlay2 where the kernel allows it, and says which driver it runs ([c2524a0](https://github.com/TheHefty/jvsl.env.agents.container/commit/c2524a0c4ab5435ca2cd379c7a85b5438340e13a))
* the working-day checker reads the want-to-learn heading the way journal-write does ([9767afb](https://github.com/TheHefty/jvsl.env.agents.container/commit/9767afb6ab84a4306684d46e075e88063ae88d31))

## [1.17.1](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.17.0...v1.17.1) (2026-10-31)


### Bug Fixes

* the scaffold's standing answers are defaults until initialization ends, and the agent asks ([3016218](https://github.com/TheHefty/jvsl.env.agents.container/commit/3016218c8e6eae9f8fb0222b1a0668e1cb712fb3))

## [1.17.0](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.16.0...v1.17.0) (2026-10-31)


### Features

* make release cuts manual and configure the private journal ([afc1feb](https://github.com/TheHefty/jvsl.env.agents.container/commit/afc1feb7292aed95741d7f3a125ec59e2bbda04f))
* make releases explicit and journal settings developer-global ([5e6490a](https://github.com/TheHefty/jvsl.env.agents.container/commit/5e6490a246200f8e19b8dedd5964250cf2bf705b))


### Bug Fixes

* include the agent-skills job in ci-green ([3c47bd8](https://github.com/TheHefty/jvsl.env.agents.container/commit/3c47bd82baa396a0c72840a765b3dbd9e29cc377))
* the image skills reach Codex and OpenCode ([41f20c6](https://github.com/TheHefty/jvsl.env.agents.container/commit/41f20c6434c804d2de8e866722e60a3b71a82162))
* the image skills reach Codex and OpenCode ([111cf06](https://github.com/TheHefty/jvsl.env.agents.container/commit/111cf06f31a0f51bbd1457eeccd1b0c63f236368))

## [1.16.0](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.15.0...v1.16.0) (2026-10-30)


### Features

* OpenCode runs in the container, sandboxed like Claude and Codex ([49c317a](https://github.com/TheHefty/jvsl.env.agents.container/commit/49c317aba07dbfb8ec1b932cb7e1053f3b35a1a0))

## [1.15.0](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.14.1...v1.15.0) (2026-10-30)


### Features

* Open and Create ask whether the project uses beads and ai-memory ([6f2b216](https://github.com/TheHefty/jvsl.env.agents.container/commit/6f2b216a09e204de9795daf36056844d005690f8))


### Bug Fixes

* Open on the window's own folder asks for its manifest instead of preparing without one ([d5b3a06](https://github.com/TheHefty/jvsl.env.agents.container/commit/d5b3a06f018ffa1d23e49ce11bb90cb1da9345da))

## [1.14.1](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.14.0...v1.14.1) (2026-10-30)


### Bug Fixes

* Create, from a WSL window, writes the new project inside its distro and opens it there ([75ff3d1](https://github.com/TheHefty/jvsl.env.agents.container/commit/75ff3d117151f37e16ef38a8256bf94915b021ea))
* on Windows, the extension turns off Dev Containers' Wayland mount so a project there opens ([068f68b](https://github.com/TheHefty/jvsl.env.agents.container/commit/068f68b83f10d33c333361899a8c6f0d350cd926))
* Open, from a WSL window, keeps the chosen folder in its distro ([e8bed38](https://github.com/TheHefty/jvsl.env.agents.container/commit/e8bed387f1928f3fd335f38cc13b7ea69c285fe3))

## [1.14.0](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.13.0...v1.14.0) (2026-10-30)


### Features

* the Work board gains a Tasks by story view ([266b5fa](https://github.com/TheHefty/jvsl.env.agents.container/commit/266b5fab0d7aaddbb884713a00024e2e05026595))

## [1.13.0](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.12.4...v1.13.0) (2026-10-30)


### Features

* the Work board switches between Tasks, Stories by epic and All items, and remembers the choice ([539f237](https://github.com/TheHefty/jvsl.env.agents.container/commit/539f237f4f907494c51bd08210bf17640c3ec0cf))
* the Work view hides closed items by default, says how many, and shows them on request ([afd86b1](https://github.com/TheHefty/jvsl.env.agents.container/commit/afd86b19316e4cde32f32e11f365dad22c7ee636))
* the Work view shows each item's place in the chain: awaiting verification, ready, its PR, its priority ([ffae3ed](https://github.com/TheHefty/jvsl.env.agents.container/commit/ffae3ed1fc32e4ab0be99a13f7100f99c537b78c))
* the Work view's filters include, exclude and combine, on the board and the backlog alike ([3f6dd0c](https://github.com/TheHefty/jvsl.env.agents.container/commit/3f6dd0c4d503db5f1f5a8786ba78f55546c236e8))


### Bug Fixes

* the Java stack tells the editor not to import what is under .claude ([c8fee20](https://github.com/TheHefty/jvsl.env.agents.container/commit/c8fee206824b0f9ee2be9733c926a02204f15d29))

## [1.12.4](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.12.3...v1.12.4) (2026-10-30)


### Bug Fixes

* the wrapperless Gradle warning gives the one-time cleanup that following it needs ([016b8b5](https://github.com/TheHefty/jvsl.env.agents.container/commit/016b8b5498a16c2359594ee685584e3c3b45d04a))

## [1.12.3](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.12.2...v1.12.3) (2026-10-30)


### Bug Fixes

* the wrapperless Gradle warning reaches a project that is only opened ([2806873](https://github.com/TheHefty/jvsl.env.agents.container/commit/280687326b3fc9eaa90f9dd36cb093c3ed4bbd0c))

## [1.12.2](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.12.1...v1.12.2) (2026-10-29)


### Bug Fixes

* a Gradle build with no wrapper is warned about at open, naming the wrapper that fixes it ([866016e](https://github.com/TheHefty/jvsl.env.agents.container/commit/866016e82a4289e4bbfd1148d7d1f55fb31b1b33))
* the image's editor settings reach an editor that already exists, keeping the developer's own ([57e72ce](https://github.com/TheHefty/jvsl.env.agents.container/commit/57e72ce75433ffe68e94e055c2aa962acff93caa))

## [1.12.1](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.12.0...v1.12.1) (2026-10-29)


### Bug Fixes

* refinement's agenda lists what awaits verification apart from what needs a task ([d1c8b41](https://github.com/TheHefty/jvsl.env.agents.container/commit/d1c8b41d270d7110b81ed8da7c6fc96305e2b2f2))
* Regenerate asks to recreate an existing container instead of reattaching to it ([7cb288e](https://github.com/TheHefty/jvsl.env.agents.container/commit/7cb288e9c9cc934b2509792d1ab5c780b6f01f83))

## [1.12.0](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.11.1...v1.12.0) (2026-10-29)


### Features

* journal-move takes a tracker's journal entries to the private repository ([afbb067](https://github.com/TheHefty/jvsl.env.agents.container/commit/afbb067deed9d81e4c77f6f858523ce765a15f55))
* the working agreement says the journal is the developer's, in a private repository of theirs ([20a4c7b](https://github.com/TheHefty/jvsl.env.agents.container/commit/20a4c7bf76148a836626a91ac422fadc7b479bd6))

## [1.11.1](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.11.0...v1.11.1) (2026-10-29)


### Bug Fixes

* the build from Windows shows docker's output again: the terminal is detached only off Windows ([0749844](https://github.com/TheHefty/jvsl.env.agents.container/commit/07498440644056c5df3e75db5d2c2d7d2fd66939))

## [1.11.0](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.10.0...v1.11.0) (2026-10-29)


### Features

* a debt is like a story, and refinement plans its fix as tasks under it ([00b56c6](https://github.com/TheHefty/jvsl.env.agents.container/commit/00b56c6c43aae80149ab090d57751468f7dfec4f))
* the planning and study-sources read the journal from the private repository ([ebd03f7](https://github.com/TheHefty/jvsl.env.agents.container/commit/ebd03f7fc93c9abbdcf50cebc831eb882d7a926f))
* the retro's journal goes to the developer's private repository, never the tracker ([aeb8650](https://github.com/TheHefty/jvsl.env.agents.container/commit/aeb86509887a81fe677674a2fc6d63b7c22bae05))

## [1.10.0](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.9.0...v1.10.0) (2026-10-29)


### Features

* the practice leaves the study, and a topic is its guide ([04999fe](https://github.com/TheHefty/jvsl.env.agents.container/commit/04999fef5c9728ce30d964c21cf356b9d9043a6d))


### Bug Fixes

* the planning brief's test passes in any timezone ([faac36c](https://github.com/TheHefty/jvsl.env.agents.container/commit/faac36c5df7ad17f1916a93802bf5252c8ad94b9))

## [1.9.0](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.8.0...v1.9.0) (2026-10-28)


### Features

* the project report ([58af7af](https://github.com/TheHefty/jvsl.env.agents.container/commit/58af7af30352745e0af904457cf6e0faadb4a134))
* the study skill builds a topic, keeps its answers out of the guide, and tracks it once ([9e923a2](https://github.com/TheHefty/jvsl.env.agents.container/commit/9e923a219f7bf3775d6098358b0100c6e1b60f7f))
* the Study view ([198ca62](https://github.com/TheHefty/jvsl.env.agents.container/commit/198ca62c6dd8e675c12521b471c1ccbf69236505))
* the Study view moves a topic through the tracker ([0ed33a2](https://github.com/TheHefty/jvsl.env.agents.container/commit/0ed33a2adf61c5777f65afc9e2b084374cacd026))


### Bug Fixes

* a configuration an older extension generated is said, with Regenerate, and written only if chosen ([30da107](https://github.com/TheHefty/jvsl.env.agents.container/commit/30da1077d80e6cfffc947e7ba4400df2ca1f19b7))

## [1.8.0](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.7.0...v1.8.0) (2026-10-28)


### Features

* refinement ([b187940](https://github.com/TheHefty/jvsl.env.agents.container/commit/b187940d9f9e4b67a1e1f27808ddd03f6bc28828))
* the container and the agent's sandbox keep the host's timezone ([04344d2](https://github.com/TheHefty/jvsl.env.agents.container/commit/04344d2089a365e5d0f8005627286f30990768eb))
* the daily ([b5f5784](https://github.com/TheHefty/jvsl.env.agents.container/commit/b5f57844a431f5c9235bbb76ef341ff569c9b052))
* the daily is called planning ([caf45e7](https://github.com/TheHefty/jvsl.env.agents.container/commit/caf45e75d7841292befcf3bcff3afdb8585ffe54))
* the image carries an agent-container plugin, and claude loads it ([6a73549](https://github.com/TheHefty/jvsl.env.agents.container/commit/6a73549d6c86c601f9618980d54d2ca735c63e40))
* the retro and its journal ([7dfae96](https://github.com/TheHefty/jvsl.env.agents.container/commit/7dfae96b243d4b42911ef6bcbd4a59cd3183878f))
* the review ([69b6390](https://github.com/TheHefty/jvsl.env.agents.container/commit/69b6390538f6f2760d3cf02661528648dd40c44e))
* the study material has a contract, checked by one validator both sides share ([bb9afb2](https://github.com/TheHefty/jvsl.env.agents.container/commit/bb9afb205e16a3f8f80ece85169b8e29f5e0cabc))
* the working day is in the normative documents ([a533823](https://github.com/TheHefty/jvsl.env.agents.container/commit/a533823d76ddf41540d227691a7c35d8b1300ceb))


### Bug Fixes

* the image draws Chinese, Japanese and Korean text, and Latin text keeps DejaVu ([877b3d3](https://github.com/TheHefty/jvsl.env.agents.container/commit/877b3d377b60640e14bc57eb8ab4b15a15874b0f)), closes [#219](https://github.com/TheHefty/jvsl.env.agents.container/issues/219)
* the working day's tracker commands say they are for a project that has one ([bb8fbd1](https://github.com/TheHefty/jvsl.env.agents.container/commit/bb8fbd1838cb13d52a40ed6e18e7888975e6246b))

## [1.7.0](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.6.4...v1.7.0) (2026-10-28)


### Features

* the reaper sweeps each sandbox's /tmp of what nobody touched for a day and nobody holds ([40445c1](https://github.com/TheHefty/jvsl.env.agents.container/commit/40445c1cdf68cf27f71f4ad26f91290c4c49e438))
* the reaper sweeps each sandbox's /tmp of what nobody touched for a day and nobody holds ([4c77a9d](https://github.com/TheHefty/jvsl.env.agents.container/commit/4c77a9df1de5fc4f6f4684ecba7e92befc33ac4e)), closes [#220](https://github.com/TheHefty/jvsl.env.agents.container/issues/220)

## [1.6.4](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.6.3...v1.6.4) (2026-10-22)


### Bug Fixes

* **java:** the reaper no longer kills a live editor's Java language server ([7e9af91](https://github.com/TheHefty/jvsl.env.agents.container/commit/7e9af91a277d9ef235a90e3a37098b1cd95d583d))
* **java:** the reaper no longer kills a live editor's Java language server ([8aac258](https://github.com/TheHefty/jvsl.env.agents.container/commit/8aac258282d1d6c45149a2cedd17fe4d950fbfe2))

## [1.6.3](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.6.2...v1.6.3) (2026-10-22)


### Bug Fixes

* of several containers claiming a project, the one running is its own ([ac6e43d](https://github.com/TheHefty/jvsl.env.agents.container/commit/ac6e43df4c4740d8552908b9e1a673a95dfc3ca2))
* of several containers claiming a project, the one running is its own ([260be5d](https://github.com/TheHefty/jvsl.env.agents.container/commit/260be5d47c0f2dd4776bbb2e180eaa345de9d383))

## [1.6.2](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.6.1...v1.6.2) (2026-10-22)


### Bug Fixes

* a WSL project's files go through the distro, not through \\wsl.localhost ([0f4d411](https://github.com/TheHefty/jvsl.env.agents.container/commit/0f4d4119876f3701c672309bfcb461814d386112))
* a WSL project's files go through the distro, not through \\wsl.localhost ([37e6f32](https://github.com/TheHefty/jvsl.env.agents.container/commit/37e6f32356e15e93f37cad83d7957e7747133142))

## [1.6.1](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.6.0...v1.6.1) (2026-10-22)


### Bug Fixes

* a project's image and volume names are ones docker accepts, and valid ones never change ([3f412c6](https://github.com/TheHefty/jvsl.env.agents.container/commit/3f412c6a2e81fda3fbdb6df04312a892d2ea124a))
* a project's image and volume names are ones docker accepts, and valid ones never change ([dd1132f](https://github.com/TheHefty/jvsl.env.agents.container/commit/dd1132f7573d41ada39f3b6ef5b0a52321fcbda7))

## [1.6.0](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.5.0...v1.6.0) (2026-10-22)


### Features

* a container window opened from WSL or Windows is recognised as its project's ([f90024b](https://github.com/TheHefty/jvsl.env.agents.container/commit/f90024bd2796f7f42dd8143ab1d6ddef22eedf06))
* a container window opened from WSL or Windows is recognised as its project's ([b60e374](https://github.com/TheHefty/jvsl.env.agents.container/commit/b60e3740a97ceeddc86f0c77522e5b6831be19d0))

## [1.5.0](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.4.0...v1.5.0) (2026-10-22)


### Features

* a project on Windows gets mount sources Docker Desktop accepts, and its container is found ([858a049](https://github.com/TheHefty/jvsl.env.agents.container/commit/858a04986790f80f0b1ec35dfab5f88657a56dae))
* a project on Windows gets mount sources Docker Desktop accepts, and its container is found ([fb69234](https://github.com/TheHefty/jvsl.env.agents.container/commit/fb69234c1900c461655841e6eab573006d477aa9))
* a round of work is planned whole, every epic and story with its scenarios, before any of it is built ([0bcfc3a](https://github.com/TheHefty/jvsl.env.agents.container/commit/0bcfc3a026231de6bf54b70a30f8a06837cf4836))
* a round of work is planned whole, every epic and story with its scenarios, before any of it is built ([5817a23](https://github.com/TheHefty/jvsl.env.agents.container/commit/5817a23347dfdfacf1692bf2e4f276294a9c1055))
* a WSL project's container gets the distro user's .claude ([3df6a69](https://github.com/TheHefty/jvsl.env.agents.container/commit/3df6a697780945b00212b43c592bd8b91cff19f2))
* a WSL project's container gets the distro user's .claude ([3f93d7a](https://github.com/TheHefty/jvsl.env.agents.container/commit/3f93d7a58192b2c98b1f363d61769578fd04ca69))
* a WSL project's files are read and written where this machine reaches them ([ae80446](https://github.com/TheHefty/jvsl.env.agents.container/commit/ae80446088290dc12654eecb4e4cab5ded3dae2f))
* a WSL project's files are read and written where this machine reaches them ([f81061a](https://github.com/TheHefty/jvsl.env.agents.container/commit/f81061af61d3646d0a048be9bb28338be724fe32))
* a WSL project's image is built by the distro's docker, and the build works from Windows ([f8b7734](https://github.com/TheHefty/jvsl.env.agents.container/commit/f8b7734a60d530fb748002f075fe6067172a0f52))
* a WSL project's image is built by the distro's docker, and the build works from Windows ([99bf2bf](https://github.com/TheHefty/jvsl.env.agents.container/commit/99bf2bf6d108e0e81876211b6a7865fb971fcf7c))
* a WSL window's project is located as its distro and Linux path ([cfb9315](https://github.com/TheHefty/jvsl.env.agents.container/commit/cfb931502a3ebd75f229de195b6054a426a46194))
* a WSL window's project is located as its distro and Linux path ([9f47114](https://github.com/TheHefty/jvsl.env.agents.container/commit/9f47114e0c8bc4e07c34d222ec8da313af22f473))
* docker and the machine's facts are asked of where the project's containers run ([8d97a02](https://github.com/TheHefty/jvsl.env.agents.container/commit/8d97a02c7560f8cff92d8ad8d2574ba0f6011e7e))
* docker and the machine's facts are asked of where the project's containers run ([714f13e](https://github.com/TheHefty/jvsl.env.agents.container/commit/714f13e4c4782d0dc8bca138feae878ef8b2b68d))
* projects in WSL open from a Windows editor ([d0664de](https://github.com/TheHefty/jvsl.env.agents.container/commit/d0664de4aef6b260846922cfd73ea4a8e1d7ac97))
* projects in WSL open from a Windows editor ([96c32ea](https://github.com/TheHefty/jvsl.env.agents.container/commit/96c32ea97cbf577be80332632b0de6a0b826c537))
* the composer is TypeScript, and a build needs neither bash nor jq ([6bdb231](https://github.com/TheHefty/jvsl.env.agents.container/commit/6bdb2317e433ab60e9d11d3839c341f04e510965))
* the composer is TypeScript, and a build needs neither bash nor jq ([5550d9b](https://github.com/TheHefty/jvsl.env.agents.container/commit/5550d9bf817a302c20f0f8bff86540cfc222c08b))
* without Docker Desktop, opening and building are refused by cause, naming what to install or start ([8898594](https://github.com/TheHefty/jvsl.env.agents.container/commit/8898594bba5fa83663f051d34ffe169043547061))
* without Docker Desktop, opening and building are refused by cause, naming what to install or start ([2b9ceea](https://github.com/TheHefty/jvsl.env.agents.container/commit/2b9ceeaf40d976f2e431831ecb6c397c35456392))


### Bug Fixes

* Configure brings the container configuration in line with the limits it writes ([2c214be](https://github.com/TheHefty/jvsl.env.agents.container/commit/2c214be3a975e101868dfe9dd971d54120387ad6))
* Configure brings the container configuration in line with the limits it writes ([b35f8a3](https://github.com/TheHefty/jvsl.env.agents.container/commit/b35f8a3e95b07fb43c84ba74cf14fac7fcafc2e2))
* the java stack names its JDK as the project's runtime, not as the language server's ([43acdb4](https://github.com/TheHefty/jvsl.env.agents.container/commit/43acdb46b12ed8ef2f0a3ee769b43bd7c10ffd82))
* the java stack names its JDK as the project's runtime, not as the language server's ([9450658](https://github.com/TheHefty/jvsl.env.agents.container/commit/9450658533e0f7ffc96fcd103b5c07f50aaa6ff8))

## [1.4.0](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.3.2...v1.4.0) (2026-10-22)


### Features

* a reaper service runs every five minutes, says what it reaped, and a project can switch it off ([81c57b7](https://github.com/TheHefty/jvsl.env.agents.container/commit/81c57b769bd219b4cef86386e5c281e0cfcf3390)), closes [#186](https://github.com/TheHefty/jvsl.env.agents.container/issues/186)
* a task records five checks against the diff once its code exists ([706974e](https://github.com/TheHefty/jvsl.env.agents.container/commit/706974e6185c1bd2b67309cbea286ef5b3e47c8e))
* a task records five checks against the diff once its code exists ([cc1b6bd](https://github.com/TheHefty/jvsl.env.agents.container/commit/cc1b6bd130fbb8037be5554e4cdca8f871f5d58b)), closes [#184](https://github.com/TheHefty/jvsl.env.agents.container/issues/184)
* before writing code, the agent states the implementation's shape, then the failures that follow from it ([47a0c79](https://github.com/TheHefty/jvsl.env.agents.container/commit/47a0c79209fc3bcb908213eb84f29f579c28ebaf))
* before writing code, the agent states the implementation's shape, then the failures that follow from it ([36aec44](https://github.com/TheHefty/jvsl.env.agents.container/commit/36aec44d870ddd204bbe9df4baf12fd0cb4bf074)), closes [#185](https://github.com/TheHefty/jvsl.env.agents.container/issues/185)
* the container reaps what dead runs leave behind ([527650c](https://github.com/TheHefty/jvsl.env.agents.container/commit/527650c27c84a89efc123b23a3f6eb99b55b6d41))
* the reaper removes Testcontainers containers that no live JVM could own ([1ab1d97](https://github.com/TheHefty/jvsl.env.agents.container/commit/1ab1d970c5c3f2197460c59914fb906af773bf3c)), closes [#186](https://github.com/TheHefty/jvsl.env.agents.container/issues/186)
* the reaper stops Kotlin daemons with no Gradle left and language servers with no editor ([bc1ae0b](https://github.com/TheHefty/jvsl.env.agents.container/commit/bc1ae0bcc188d6a714fa8d53c90c0121eecdcbcd)), closes [#187](https://github.com/TheHefty/jvsl.env.agents.container/issues/187)
* the reaper stops what a dead browser-test run left running, and removes unused Chrome profiles ([0a74c49](https://github.com/TheHefty/jvsl.env.agents.container/commit/0a74c498c2f51409cb4c0a8a417ac8c53822c56a)), closes [#186](https://github.com/TheHefty/jvsl.env.agents.container/issues/186)


### Bug Fixes

* idle Gradle and Kotlin daemons live ten minutes, in the editor, a terminal and the sandbox ([c04da24](https://github.com/TheHefty/jvsl.env.agents.container/commit/c04da24ff513e10574ec5cb442d40390264b8dd3))
* idle Gradle and Kotlin daemons live ten minutes, in the editor, a terminal and the sandbox ([8aad896](https://github.com/TheHefty/jvsl.env.agents.container/commit/8aad896b888a3a3d1a335d3f9897d60167afe2f7)), closes [#187](https://github.com/TheHefty/jvsl.env.agents.container/issues/187)
* the editor imports a wrapperless Gradle build with the version its wrappers name ([6b5c90c](https://github.com/TheHefty/jvsl.env.agents.container/commit/6b5c90c7989a1d60bfde75aef868873566860d40))
* the editor imports a wrapperless Gradle build with the version its wrappers name ([dd62327](https://github.com/TheHefty/jvsl.env.agents.container/commit/dd62327b1731a42f8a3dd1c516dd48dec82c7995)), closes [#183](https://github.com/TheHefty/jvsl.env.agents.container/issues/183)
* the git hooks no longer let tests write into the real repository from a worktree ([f1e7e0a](https://github.com/TheHefty/jvsl.env.agents.container/commit/f1e7e0af17bf2b7a32d89cf29bbf03b7a063c2e8))
* the git hooks no longer let tests write into the real repository from a worktree ([aba638d](https://github.com/TheHefty/jvsl.env.agents.container/commit/aba638dcbb115c737af5249d953c68dbf0038f6e))
* the Java stack starts one language server, with a 1.5 GB heap ([363c95b](https://github.com/TheHefty/jvsl.env.agents.container/commit/363c95b30c150b44d09da500e1991daf562b1f8b))
* the Java stack starts one language server, with a 1.5 GB heap ([f0800c1](https://github.com/TheHefty/jvsl.env.agents.container/commit/f0800c1a1cd520bfa093798df287cabe6580f691)), closes [#187](https://github.com/TheHefty/jvsl.env.agents.container/issues/187)

## [1.3.2](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.3.1...v1.3.2) (2026-10-15)


### Bug Fixes

* the java stack tells the editor which JDK to import Gradle with ([eb9db7a](https://github.com/TheHefty/jvsl.env.agents.container/commit/eb9db7a9bf62574b8a0129814a744260c8d5b765))
* the java stack tells the editor which JDK to import Gradle with ([5a49752](https://github.com/TheHefty/jvsl.env.agents.container/commit/5a4975248885e9c71f51253362dc0e6ad5f352fc))

## [1.3.1](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.3.0...v1.3.1) (2026-10-15)


### Bug Fixes

* the installed rules link where the documents they name are ([2e1b4a9](https://github.com/TheHefty/jvsl.env.agents.container/commit/2e1b4a93a0e20b8e566d3c2c486a36a5d364e374))
* the installed rules link where the documents they name are ([adfbb60](https://github.com/TheHefty/jvsl.env.agents.container/commit/adfbb60f6f6100280499696bf85a55d855b66c72))

## [1.3.0](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.2.0...v1.3.0) (2026-10-15)


### Features

* a folder opened is not written to, and a project's own rules live in docs/RULES.md ([bb9d9e5](https://github.com/TheHefty/jvsl.env.agents.container/commit/bb9d9e55dc94ee4057fd4ca93204c85de9a480c1))
* a project lists the Debian packages it needs, and every build installs them ([4dd8b55](https://github.com/TheHefty/jvsl.env.agents.container/commit/4dd8b55cb0a941f114839dd455a6e2f57e392e2c))
* a project lists the Debian packages it needs, and every build installs them ([a90fb9b](https://github.com/TheHefty/jvsl.env.agents.container/commit/a90fb9b1586f9654c910b22f6fad8d5374cd78e2))
* a project's own rules live in docs/RULES.md, and nothing ships pointing at the import that is gone ([e68acb5](https://github.com/TheHefty/jvsl.env.agents.container/commit/e68acb5e7f8ff9ce69f8eea3660455f2de6b648d))
* opening a folder writes nothing; only Open, Create or Open in container prepare a project ([06af48f](https://github.com/TheHefty/jvsl.env.agents.container/commit/06af48f0699ad3fbb4d2c57cb801e50135c1930f))


### Bug Fixes

* the image carries the docker client, so the nested daemon is reachable by name ([6ca053e](https://github.com/TheHefty/jvsl.env.agents.container/commit/6ca053ed563515308e476e9ff08d7acd5e3baf77))
* the image carries the docker client, so the nested daemon is reachable by name ([ef0b589](https://github.com/TheHefty/jvsl.env.agents.container/commit/ef0b589f1e57ddcde7e358bdfe8156da2f7a1a66))

## [1.2.0](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.1.0...v1.2.0) (2026-10-15)


### Features

* every image carries the MDX extension ([8d7c0ed](https://github.com/TheHefty/jvsl.env.agents.container/commit/8d7c0ed231ceee64feebd5ea5375275ed6140ae4))
* Microsoft's own extensions for cpp, java and dotnet, and MDX in every image ([a52dfb2](https://github.com/TheHefty/jvsl.env.agents.container/commit/a52dfb2135a10512a95210d97d79cc3e3243cd7c))
* the cpp, java and dotnet stacks declare Microsoft's own extensions ([3cc2573](https://github.com/TheHefty/jvsl.env.agents.container/commit/3cc2573c1b522f3d4028b7dba7594ae0d61b6603))


### Bug Fixes

* a stack added to an existing project brings its extension ([795eb04](https://github.com/TheHefty/jvsl.env.agents.container/commit/795eb04427218c0b3d219246004fe5c66d307979))
* a stack added to an existing project brings its extension ([6c93757](https://github.com/TheHefty/jvsl.env.agents.container/commit/6c93757c16e4147bc3e39fe8e8b0e0e3d93dbce1))

## [1.1.0](https://github.com/TheHefty/jvsl.env.agents.container/compare/v1.0.0...v1.1.0) (2026-10-09)


### Features

* every release carries its own package, checked against its tag ([a8856ff](https://github.com/TheHefty/jvsl.env.agents.container/commit/a8856ffd9c483814b27ce55c9bffad5e3d38d379))
* every release carries its own package, checked against its tag ([838f87e](https://github.com/TheHefty/jvsl.env.agents.container/commit/838f87e15cebfe99a7238db6fa0a520db26d73d8))

## [1.0.0](https://github.com/TheHefty/jvsl.env.agents.container/compare/v0.3.0...v1.0.0) (2026-10-09)


### ⚠ BREAKING CHANGES

* every command id changes from jvsl.devContainer.* to jvsl.agentContainer.*, and the package name from jvsl-env-agents-vscode to jvsl-env-agents-container. A keybinding naming an old id stops working. Done now because the charter puts publishing to a marketplace out of scope — the rename is free before there are installs and is not after.
* this repository no longer vendors jvsl.env.agents.code-server. `git submodule status` is empty, .gitmodules is gone, and the marketplace description stops naming a template a project does not need.
* `templateMinVersion` is gone from package.json and the extension no longer reads a project's `.code-server/` at all. FR-22's machinery — readTemplateVersion, the three refusals, the OpenContext fields, the diagnostics line and the manifest assertion — is deleted.
* opening a project now refuses a template below 5.0.0. `templateMinVersion` said 2.2.0 and had been wrong since 2.3.0 — nothing read it, so a project on an older template opened, succeeded, and delivered an editor with no extensions at all. `PASSWORD` also leaves `containerEnv`: it existed so code-server would not demand a password, and template 5.0.0 removed the editor.
* the java stack no longer offers 17 and the cpp stack no longer offers 11. Debian trixie does not package either — `openjdk-17-jdk`, `gcc-11` and `g++-11` are absent from it. A project pinned to Java 17 or GCC 11 has to provide it itself.
* the image is built on `ghcr.io/linuxserver/baseimage-debian:trixie` instead of `lscr.io/linuxserver/code-server`. There is no editor in the container, no unauthenticated HTTP server and no published port. The distribution changes from Ubuntu noble to Debian trixie. `setup` must be rerun: a bumped pointer with a stale image describes a different system.
* the python stack no longer installs Debian or Ubuntu python packages. CPython comes from astral-sh/python-build-standalone, unpacked under `/opt/python/<version>`, pinned by release, version and SHA-256. Packages now land in that prefix's `site-packages` rather than in Debian's `dist-packages`, which a project assuming the distribution's layout will notice.
* the php stack installs from `packages.sury.org/php` instead of the `ondrej/php` Launchpad PPA. Same maintainer and the same package names; an image rebuild is required, and a project pinning the PPA by hand no longer matches what the fragment configures.
* the image no longer seeds editor settings and no longer re-applies them on every boot. Six settings stop being written; a bumped template leaves them to whoever opens the project. `workbench.iconTheme` moves into the `devcontainer.metadata` label, because the `file-icons` extension the label declares is installed and invisible without it.
* the Gherkin extension a project's editor installs changes from `alexkrechik.cucumberautocomplete` to `CucumberOpen.cucumber-official`. A project that pinned the old one by hand keeps it; one that relied on the image's list gets the other.

### Features

* a boot hook removes the previous editor's leftover state ([141c9ee](https://github.com/TheHefty/jvsl.env.agents.container/commit/141c9ee8a7b49620b9bb330087d20d7a50074ffc))
* a check keeps the planning out of docs/ ([c9cf821](https://github.com/TheHefty/jvsl.env.agents.container/commit/c9cf821d8eeb3dc61dd8e619cd433b874582094a))
* a check keeps the planning out of docs/ ([a08b63b](https://github.com/TheHefty/jvsl.env.agents.container/commit/a08b63bd0f299786a16f7877a3a3093fa53ae6b6))
* a command creates a project and opens it ([1fe5f8f](https://github.com/TheHefty/jvsl.env.agents.container/commit/1fe5f8fe0e672f4e085ae57d941daebbbc536c1b))
* a command picks a folder and opens it ([8ce33ad](https://github.com/TheHefty/jvsl.env.agents.container/commit/8ce33ade8f68bf0e7a2c3fde90e5a85f99225167))
* a folder with no manifest is asked about rather than refused ([d9c5520](https://github.com/TheHefty/jvsl.env.agents.container/commit/d9c5520200064011cfe2a2deb8c39a12fd5171c1))
* a linter, git hooks that run it and the tests, and a CI job that holds the line ([fc53724](https://github.com/TheHefty/jvsl.env.agents.container/commit/fc53724f7cfde5b1937dd42a715c6fe0b61806de))
* a linter, git hooks that run it and the tests, and a CI job that holds the line ([86e200c](https://github.com/TheHefty/jvsl.env.agents.container/commit/86e200cfba60ec7e1627930a13a84c1d017cb560))
* a migration plan for a code-server project's files ([fb12032](https://github.com/TheHefty/jvsl.env.agents.container/commit/fb1203284346b55daee219b9be135dfd5c2fdd7e))
* a planning migration that stopped part-way carries on from where it stopped ([63ef444](https://github.com/TheHefty/jvsl.env.agents.container/commit/63ef4444eaea8170d089c847c66e6cfa58409351))
* a planning migration that stopped part-way carries on from where it stopped ([a6fba4f](https://github.com/TheHefty/jvsl.env.agents.container/commit/a6fba4fb4fcdfb2817d2f17bb4492902ff067b99))
* a project gets its instruction files when it opens ([7c777be](https://github.com/TheHefty/jvsl.env.agents.container/commit/7c777be712ec4a6551c8a4bf9a14ee547d14d2c8))
* a project whose image is absent is built, then opened ([739df65](https://github.com/TheHefty/jvsl.env.agents.container/commit/739df65e0ef76a7034d63d2484b949c4b9fb77a1))
* Agent Container: Migrate from code-server takes a project across, one step at a time ([5ccbaa6](https://github.com/TheHefty/jvsl.env.agents.container/commit/5ccbaa67981c0dbdb73c8cdb8230a9ebea5aeaf6))
* Agent Container: Migrate from code-server takes a project across, one step at a time ([9ad1a70](https://github.com/TheHefty/jvsl.env.agents.container/commit/9ad1a70760abdac00e082b8605c7529b64c67aeb))
* an older copy of this extension is found and said ([608496a](https://github.com/TheHefty/jvsl.env.agents.container/commit/608496afe6674af4b4deaac9f90d4448a930f92a))
* an older copy of this extension is found and said ([8e276f6](https://github.com/TheHefty/jvsl.env.agents.container/commit/8e276f6e466cd8ccbd95668cf9084e2b347c064d))
* creating a project decides what to write before writing any of it ([0df928f](https://github.com/TheHefty/jvsl.env.agents.container/commit/0df928fab3f7d0e225c14583efacb9407fa655a0))
* drafts are proposed in the tracker, and agreement makes them work ([97aa565](https://github.com/TheHefty/jvsl.env.agents.container/commit/97aa5655863c9f95b68f5406a04aae4ae4316c2b))
* drafts are proposed in the tracker, and agreement makes them work ([3558272](https://github.com/TheHefty/jvsl.env.agents.container/commit/3558272ec56f0320d7e07d13ec005d6b3e2dde91))
* FR-8x, the epic, and the template repository is absorbed ([1847bea](https://github.com/TheHefty/jvsl.env.agents.container/commit/1847bea131aa75bb3bfd1d67a4c246f77479e42f))
* Gherkin support comes from Cucumber, and the registry was measured ([15493ed](https://github.com/TheHefty/jvsl.env.agents.container/commit/15493edf7e719b875124a0f18ef6105d553993cc))
* java offers 21 and 25, cpp offers 12, 13 and 14 ([527f2d9](https://github.com/TheHefty/jvsl.env.agents.container/commit/527f2d9d9cd38dd303326f90f781269bce490c32))
* nothing wakes up on a submodule, and the floor that allows it is asserted ([6bf5baf](https://github.com/TheHefty/jvsl.env.agents.container/commit/6bf5bafb717ef345ad8139b5f0e1aadcecb3bea0))
* one editor setting survives and the machinery goes ([440cd58](https://github.com/TheHefty/jvsl.env.agents.container/commit/440cd58023b3839b8d6f78d3d18a3f2697f34950))
* opening stops requiring a submodule ([7ae9bee](https://github.com/TheHefty/jvsl.env.agents.container/commit/7ae9bee834ba616401babbd7a4b707b765a19982))
* php takes its packages from sury ([e91c2a2](https://github.com/TheHefty/jvsl.env.agents.container/commit/e91c2a24b42a5971bd3bf78c370def0bb651d0ce))
* python installs CPython from pinned standalone builds ([ed1a3a1](https://github.com/TheHefty/jvsl.env.agents.container/commit/ed1a3a1664a673fa96282cf12be0918ef7961ade))
* the agent CLIs float, and ai-jail carries the fix we reported ([907d428](https://github.com/TheHefty/jvsl.env.agents.container/commit/907d428db8d7fc278f6883a98b0bef683e4c308f))
* the agent CLIs float, and ai-jail carries the fix we reported ([b7669e4](https://github.com/TheHefty/jvsl.env.agents.container/commit/b7669e4beea2823a92870d6fed73b9b0f23d00dc))
* the backlog filters and sorts, and an item opens as a dialog ([56c9129](https://github.com/TheHefty/jvsl.env.agents.container/commit/56c9129c641a2d4632d596c722f8f0097b8ea37d))
* the backlog filters and sorts, and an item opens as a dialog ([52dd6cd](https://github.com/TheHefty/jvsl.env.agents.container/commit/52dd6cd078b59542eb64126cdb668167d1462813))
* the base carries no editor ([ad2e9ee](https://github.com/TheHefty/jvsl.env.agents.container/commit/ad2e9ee858100c82b72d2f46852ce04d695fc27e))
* the board shows the work, read through the project's container ([4e2baf0](https://github.com/TheHefty/jvsl.env.agents.container/commit/4e2baf0a15314614a54163a881b0f5d4aec42dde))
* the board shows the work, read through the project's container ([dd42726](https://github.com/TheHefty/jvsl.env.agents.container/commit/dd4272657b9f1864ef237e4298a73237e05cec9b))
* the board takes Azure DevOps's shape ([cd0045a](https://github.com/TheHefty/jvsl.env.agents.container/commit/cd0045a4dd1a4d443bafdac0f88bb68d0113c37e))
* the board takes Azure DevOps's shape ([0b5e9fc](https://github.com/TheHefty/jvsl.env.agents.container/commit/0b5e9fcc7c7a6597ad74c69d8b821150c8a8463b))
* the build composes from what the extension carries ([2ad91a3](https://github.com/TheHefty/jvsl.env.agents.container/commit/2ad91a3cb8a6bd95493e5555af485174412137ca))
* the commands are Agent Container, and the project is named for what it is ([a6f293a](https://github.com/TheHefty/jvsl.env.agents.container/commit/a6f293af7cc2dba328731d7e0f5b48f10ee4c391))
* the declared extensions are checked when they change ([2e42588](https://github.com/TheHefty/jvsl.env.agents.container/commit/2e425880c30123e3ab9a2e3dc3d0b51187771740))
* the extension carries the image, and the template stops being consumed ([56d9a25](https://github.com/TheHefty/jvsl.env.agents.container/commit/56d9a256107472246a1e00dc15334f287af90b82))
* the extension carries the instruction files a project gets ([fd65138](https://github.com/TheHefty/jvsl.env.agents.container/commit/fd65138daf209d739dda72707ff3c78f2ac8dea6))
* the extension knows what it carries ([2ca4be6](https://github.com/TheHefty/jvsl.env.agents.container/commit/2ca4be6b4adaa983dfa0ca844dfb7ae2c2ccb00d))
* the extension says when this host will stop the agents' sandbox ([beba432](https://github.com/TheHefty/jvsl.env.agents.container/commit/beba4321b067a9afca0f0175da8313936fe7bf45))
* the extension says when this host will stop the agents' sandbox ([ee0c971](https://github.com/TheHefty/jvsl.env.agents.container/commit/ee0c971b4b9c8e21547284d20c041f6822d6357d))
* the flow merges three epics, and FR-88 through FR-92 ([a3607a3](https://github.com/TheHefty/jvsl.env.agents.container/commit/a3607a3a3d1aa282b410907b68e6cf9997268251))
* the image carries bd, and a project that asks gets a tracker ([4ff1665](https://github.com/TheHefty/jvsl.env.agents.container/commit/4ff1665c9b53a4cd976a34f8718de0d7a6ec22ee))
* the image carries bd, and a project that asks gets a tracker ([4a4eb29](https://github.com/TheHefty/jvsl.env.agents.container/commit/4a4eb297c2daa286ea13bf7f9782f265e51678b6))
* the image carries the documents and a boot hook writes two of them ([0d3dd5f](https://github.com/TheHefty/jvsl.env.agents.container/commit/0d3dd5fe249c40d074bdfb4d880916cc8332990b))
* the image's content arrives, with the 86 commits that explain it ([58a8e42](https://github.com/TheHefty/jvsl.env.agents.container/commit/58a8e4215fb3492811a39ea61e8303090b7ff0c8))
* the manifest is named for the product that reads it ([3c4b3fe](https://github.com/TheHefty/jvsl.env.agents.container/commit/3c4b3fecbf86c80c7e79aef78c0e149ce72d55f3))
* the manifest is named for the product that reads it ([25bfdf2](https://github.com/TheHefty/jvsl.env.agents.container/commit/25bfdf2d42d1d40268d0828f2bbf36c47a2ab4b3))
* the Markdown size check ships in the image ([7437d42](https://github.com/TheHefty/jvsl.env.agents.container/commit/7437d4271e9e92d145824befc0c0d41362ae2be7))
* the migration carries the prose, and refuses to delete what did not ([a600f25](https://github.com/TheHefty/jvsl.env.agents.container/commit/a600f25ddc14cf9fb3622c9d737070a4c6c7971e))
* the migration carries the prose, and refuses to delete what did not ([77f5bf4](https://github.com/TheHefty/jvsl.env.agents.container/commit/77f5bf49ef4f9c096282a1068e8a96aad4429382))
* the migration closes finished work, carries the debts, and plans first ([8ac7aa8](https://github.com/TheHefty/jvsl.env.agents.container/commit/8ac7aa84d81b6f592d1ccc75d33da5f92cbf7aea))
* the migration closes finished work, carries the debts, and plans first ([6bdc63f](https://github.com/TheHefty/jvsl.env.agents.container/commit/6bdc63fab29a0d8f651dc2affae5fcb2a7a48713))
* the minimum template version is true and enforced ([09228be](https://github.com/TheHefty/jvsl.env.agents.container/commit/09228be1e97698e0bdae80c1bb399804b38e033c))
* the normative documents move here, with their parity check ([33f89df](https://github.com/TheHefty/jvsl.env.agents.container/commit/33f89dfe157a5870786fc0490040d69c0d01354b))
* the package carries the image's content ([4ef9543](https://github.com/TheHefty/jvsl.env.agents.container/commit/4ef95438cbb675b0b49c6869b61c9044a191d82e))
* the panel is there with no folder open ([cc55cb3](https://github.com/TheHefty/jvsl.env.agents.container/commit/cc55cb3c27f6a2daeef37d7bf38168695943b593))
* the planning migration reads any template layout, and ships in the image ([d822fb3](https://github.com/TheHefty/jvsl.env.agents.container/commit/d822fb33c5c8a746c453cffcd3578da3506c4636))
* the planning migration reads any template layout, and ships in the image ([5002d7b](https://github.com/TheHefty/jvsl.env.agents.container/commit/5002d7b238ce4854b34bb43b317fa4c0fb641371))
* the process documents load as user-level rules, outside the workspace ([2f19f49](https://github.com/TheHefty/jvsl.env.agents.container/commit/2f19f4957ba0a68f977c8873d619d4e9f11cbcb2))
* the questions can ask where a project goes, and whether it remembers ([a10ea1a](https://github.com/TheHefty/jvsl.env.agents.container/commit/a10ea1a728837fe3f1d3106402c4f9d5ecb7a48e))
* the rules say how to work from the tracker ([a17c994](https://github.com/TheHefty/jvsl.env.agents.container/commit/a17c994e4f8932cbb41226b921b44f18fedf3965))
* the rules say how to work from the tracker ([74b9d60](https://github.com/TheHefty/jvsl.env.agents.container/commit/74b9d603651624bb263f40eb0c2ff36db080a467))
* the rules say the tracker travels with the code's push ([afd744a](https://github.com/TheHefty/jvsl.env.agents.container/commit/afd744a7e1efe89c8300381ed40489d48f5b586c))
* the shipped rules say where planning lives in a project that has a tracker ([224a4f1](https://github.com/TheHefty/jvsl.env.agents.container/commit/224a4f11e2d311766518c8338e7e05e53b6b758a))
* the shipped rules say where planning lives in a project that has a tracker ([0e97d7a](https://github.com/TheHefty/jvsl.env.agents.container/commit/0e97d7a286acefb35e5892401cbd857fa78ba697))
* the size check ships in the image, and a code-server project's files have a migration plan ([ca53b20](https://github.com/TheHefty/jvsl.env.agents.container/commit/ca53b2011916fffdfcd06bb4fcf4494062af7872))
* the submodule goes ([98568b4](https://github.com/TheHefty/jvsl.env.agents.container/commit/98568b4a3b1d447bc1104cbc272fc93d2aa21001))


### Bug Fixes

* a failed planning step names its cause, not the command that ran ([d127546](https://github.com/TheHefty/jvsl.env.agents.container/commit/d1275466f163781893782af390eb8c9a607f958b))
* a failed planning step names its cause, not the command that ran ([c739d94](https://github.com/TheHefty/jvsl.env.agents.container/commit/c739d94f6167a04a1a480cbb41cabb674ef75cea))
* a limit written as an object no longer reads [object Object] ([d4b7081](https://github.com/TheHefty/jvsl.env.agents.container/commit/d4b70818e1a30a13c1736e59c96399af49ad91f9))
* a Markdown change asks for nine runners, not twenty-seven ([83a58ec](https://github.com/TheHefty/jvsl.env.agents.container/commit/83a58ec7c196c773554a29764d0eddb3cd96a542))
* a Markdown change asks for nine runners, not twenty-seven ([8cd5c81](https://github.com/TheHefty/jvsl.env.agents.container/commit/8cd5c81901f93b3468a4b6d65dce2fe2274a60fd))
* a refusal stays on screen, comes first, and offers no Apply ([3f0fa4c](https://github.com/TheHefty/jvsl.env.agents.container/commit/3f0fa4c387ae945f0b3e238c234f1cf93a7bb4b7))
* a refusal stays on screen, comes first, and offers no Apply ([aa53de6](https://github.com/TheHefty/jvsl.env.agents.container/commit/aa53de6aa374bbb30e2c916f8bb6ba836e4ad3c6))
* activation does not wait for the open flow ([9152330](https://github.com/TheHefty/jvsl.env.agents.container/commit/91523306e9ef97eb54c4e4d7e522c04738f6fe10))
* activation does not wait for the open flow ([b95d622](https://github.com/TheHefty/jvsl.env.agents.container/commit/b95d622e494ed2127a275c736d4ce1717f761c84))
* after a build, a container on the previous image is named and its recreation offered ([11c7276](https://github.com/TheHefty/jvsl.env.agents.container/commit/11c72768e651e9249c040352c5c5cbccf88d9b6c))
* after a build, a container on the previous image is named and its recreation offered ([b02d422](https://github.com/TheHefty/jvsl.env.agents.container/commit/b02d4220add5c281526020510a43be10e3a0c93f))
* agent-rules gates, and it took three attempts to put it in the right list ([1a79295](https://github.com/TheHefty/jvsl.env.agents.container/commit/1a792951dfff2590400ba64d4755b5ee273360e0))
* bd reports nothing about how it is used ([cca3ca0](https://github.com/TheHefty/jvsl.env.agents.container/commit/cca3ca073adc0252a9d6c008ad60edf7671b6e7b))
* bd reports nothing about how it is used ([cf78672](https://github.com/TheHefty/jvsl.env.agents.container/commit/cf7867297763d0902965eec7e28cbb4f49a147fd))
* bd's -C is not git's, and the stand-in now knows it ([644a8ae](https://github.com/TheHefty/jvsl.env.agents.container/commit/644a8aef70b53d1c03697feea8b18c6775412b41))
* Codex authenticates from its own file, and no secret crosses as a variable ([0da8cfd](https://github.com/TheHefty/jvsl.env.agents.container/commit/0da8cfdf4e83450ad5ccd90f873c7072a9ad2ff5))
* Codex authenticates from its own file, and no secret crosses as a variable ([987f47f](https://github.com/TheHefty/jvsl.env.agents.container/commit/987f47f09b16d9cc7e65e7404621f5bb427d8dcb))
* docker-compose is what the package is called on Debian ([e449944](https://github.com/TheHefty/jvsl.env.agents.container/commit/e449944f324cab5aabef2f7ba0b5f0633a351da4))
* every command finds the project on the host, not at the container's path ([39ffca4](https://github.com/TheHefty/jvsl.env.agents.container/commit/39ffca4f3f73fe315af2eba5e855a11e5ddbb9ee))
* every command finds the project on the host, not at the container's path ([1dbf81d](https://github.com/TheHefty/jvsl.env.agents.container/commit/1dbf81d0bf545f4a89f9de5061839a77fc24f301))
* every command name in the source is one the manifest contributes ([7ed3f7f](https://github.com/TheHefty/jvsl.env.agents.container/commit/7ed3f7f66a45082dc06626e750820f51e2579707))
* every command name in the source is one the manifest contributes ([12bb477](https://github.com/TheHefty/jvsl.env.agents.container/commit/12bb477566bfa123c068e94a8e4a8c6dd0c282b9))
* initialising the tracker leaves the person's repository alone ([bed26fd](https://github.com/TheHefty/jvsl.env.agents.container/commit/bed26fda1204534f1e9172292f1005ab5d69967e))
* initialising the tracker no longer commits into the person's repository ([0b5e951](https://github.com/TheHefty/jvsl.env.agents.container/commit/0b5e951837cd16457e7b626f9b70f4cabe7ce280))
* no build-time script runs unverified ([d96320f](https://github.com/TheHefty/jvsl.env.agents.container/commit/d96320f3b4987ea161ed65ff232e305abcada16c))
* no build-time script runs unverified ([a4b8473](https://github.com/TheHefty/jvsl.env.agents.container/commit/a4b847347446881d1644f0d09d1b21382730b9f6))
* no call to docker runs without a time limit ([da3759d](https://github.com/TheHefty/jvsl.env.agents.container/commit/da3759d82fc67175e6975236b251b1a044a636fa))
* no call to docker runs without a time limit ([8838b0c](https://github.com/TheHefty/jvsl.env.agents.container/commit/8838b0c17a6fe42fdd25c56d13d4bc282bb7122b))
* no stack hardcodes one distribution's package source ([06a5394](https://github.com/TheHefty/jvsl.env.agents.container/commit/06a53948dccb2463411a35011a7d5cef7fa656bb))
* no two commands share an id, so activation registers them all ([9c8319b](https://github.com/TheHefty/jvsl.env.agents.container/commit/9c8319b14018760e88f4e64865d80ba07bcad5be))
* nothing optional runs before the commands are registered ([75403c5](https://github.com/TheHefty/jvsl.env.agents.container/commit/75403c50c0b8219cfce92018336e8071fac7542f))
* nothing optional runs before the commands are registered ([5e52bbd](https://github.com/TheHefty/jvsl.env.agents.container/commit/5e52bbd5e688a8393965f918b99d4b719c181531))
* put back the manual-page directory the base image deletes ([8913a48](https://github.com/TheHefty/jvsl.env.agents.container/commit/8913a48e84b203e72a95f3f3602a397e31c75af5))
* the agent sandbox opens with ai-jail v2.6.4 ([1b24699](https://github.com/TheHefty/jvsl.env.agents.container/commit/1b2469950721a9741d6dae00a27b1d83eb0d919b))
* the agent state directories survive a /config that shadows the image ([39486ba](https://github.com/TheHefty/jvsl.env.agents.container/commit/39486ba739ed4fb22e3b85b8228a5951b3413587))
* the agent state directories survive a /config that shadows the image ([f83e751](https://github.com/TheHefty/jvsl.env.agents.container/commit/f83e75190e80ea60f7334618f6800527d7bac566))
* the beads fetch retries, because a 500 killed two builds ([398747b](https://github.com/TheHefty/jvsl.env.agents.container/commit/398747be82d1748e0f16aee41b9d189b5f35c03a))
* the boot dump keeps the line that says why ([8203e6e](https://github.com/TheHefty/jvsl.env.agents.container/commit/8203e6e9c05d45240f5881bbda2fded714792f2c))
* the boot says when the tracker is broken, and changes nothing ([8bdf4c5](https://github.com/TheHefty/jvsl.env.agents.container/commit/8bdf4c504d0f6510975a46e139891fe9b762d922))
* the boot says when the tracker is broken, and changes nothing ([aa81183](https://github.com/TheHefty/jvsl.env.agents.container/commit/aa81183bb7a5f2dc8d9894ec7de495be8120d2fd))
* the boot test captures output before searching it ([6f60ca4](https://github.com/TheHefty/jvsl.env.agents.container/commit/6f60ca40e0bfdc7ac9a49722baf71753884701a6))
* the build composes the stacks the manifest selects ([e4ec2a0](https://github.com/TheHefty/jvsl.env.agents.container/commit/e4ec2a0e6552314b719ff74ab76c3a96d96a5ef7))
* the build composes the stacks the manifest selects ([d47dd21](https://github.com/TheHefty/jvsl.env.agents.container/commit/d47dd21ba2c8762a0f025554a851c90404aeac07))
* the documents the image copies ship in the package ([5514ef8](https://github.com/TheHefty/jvsl.env.agents.container/commit/5514ef8bc81cb70cd9df2bd75a3abb48e34f4dd8))
* the duplicate key that made the workflow unreadable ([f2feb62](https://github.com/TheHefty/jvsl.env.agents.container/commit/f2feb62827ef98978725ea6f69e6467ceed5bf3d))
* the extension activates, and its image builds from the installed package ([bfff388](https://github.com/TheHefty/jvsl.env.agents.container/commit/bfff3885ed287cd100d42ecfd48d49623841c36a))
* the Go and Android archives are checked before they are unpacked ([4a481b9](https://github.com/TheHefty/jvsl.env.agents.container/commit/4a481b9478f9014846597fa0a012526bf953a082))
* the Go and Android archives are checked before they are unpacked ([860f63b](https://github.com/TheHefty/jvsl.env.agents.container/commit/860f63b9297d422e7bb6ce84e72a743f12b69dda))
* the hook, the image and CI run one shellcheck, the pinned one ([5769d13](https://github.com/TheHefty/jvsl.env.agents.container/commit/5769d13acdf510f47909c42d6a75de256f20ee48))
* the image carries ps, which Codex needs to start ([df68998](https://github.com/TheHefty/jvsl.env.agents.container/commit/df68998a118e0737ba06dd0a205682c07a19c237))
* the image carries ps, which Codex needs to start ([433eb52](https://github.com/TheHefty/jvsl.env.agents.container/commit/433eb529064a2eb9abae6a909098563ef0ce737c))
* the image carries the libraries a downloaded browser loads ([d1a9b8e](https://github.com/TheHefty/jvsl.env.agents.container/commit/d1a9b8e8096e076ac13f3e13c200e02410a08630))
* the image carries the libraries a downloaded browser loads ([204df61](https://github.com/TheHefty/jvsl.env.agents.container/commit/204df618292cf7c8172ce37df22c2151e58e6e2b))
* the image creates the mount points ai-jail's toolchain caches need ([8ab45b9](https://github.com/TheHefty/jvsl.env.agents.container/commit/8ab45b90a78c2e5a3eaa1cb5a67988facf0df333))
* the image declares a HOME, so connecting as abc means being at home ([fcbecf6](https://github.com/TheHefty/jvsl.env.agents.container/commit/fcbecf601f2ada2b270f40746216de60645fca15))
* the image declares a HOME, so connecting as abc means being at home ([93305b8](https://github.com/TheHefty/jvsl.env.agents.container/commit/93305b8d712e7998740a7259c15935c8c6800428))
* the integration fixture declares the image state ([402fa58](https://github.com/TheHefty/jvsl.env.agents.container/commit/402fa58ca36f66341de207af2bb7c317a86c4f03))
* the manifest test typechecks ([51a8e2f](https://github.com/TheHefty/jvsl.env.agents.container/commit/51a8e2f3f9c84e9559a252509be468afae9d87af))
* the migration ignores the generated devcontainer, and the debts index ([418eca5](https://github.com/TheHefty/jvsl.env.agents.container/commit/418eca5218628764425447da22d494b684f84cae))
* the migration ignores the generated devcontainer, and the debts index ([4293c23](https://github.com/TheHefty/jvsl.env.agents.container/commit/4293c23866f7babb0fe28ef55e7126f0e753d809))
* the migration runs against the real bd, not only its stand-in ([224d041](https://github.com/TheHefty/jvsl.env.agents.container/commit/224d0417a5a611a9eec1088a2ca74d35949cd8c7))
* the migration runs against the real bd, not only its stand-in ([6624226](https://github.com/TheHefty/jvsl.env.agents.container/commit/6624226806e6f0abfb5523b236553b6981f670fe))
* the migration's and the build's terminals run on the host, in either kind of window ([9794595](https://github.com/TheHefty/jvsl.env.agents.container/commit/9794595891bc38769ca41b60195b8897f54ef01e))
* the migration's and the build's terminals run on the host, in either kind of window ([a64f534](https://github.com/TheHefty/jvsl.env.agents.container/commit/a64f53435b1b3964ff8d27ed0b554794df569286))
* the node image test asks dpkg where nodejs came from ([cf84bf2](https://github.com/TheHefty/jvsl.env.agents.container/commit/cf84bf2cca46df2b63d5b7dde5a74a7f0dab4ac7))
* the package stops carrying what nothing reads ([7bf3fc7](https://github.com/TheHefty/jvsl.env.agents.container/commit/7bf3fc7ba9b2bc245c49a45523b81cf3519ccde6))
* the packaging test builds the artifact it inspects ([5434fd1](https://github.com/TheHefty/jvsl.env.agents.container/commit/5434fd15c5fa249aae5326e9e9316280e96f847c))
* the planning migration refuses a tracker whose configuration is missing ([1b39d34](https://github.com/TheHefty/jvsl.env.agents.container/commit/1b39d3470e3a55210a0fab2e5a70f53935d50e21))
* the planning migration refuses a tracker whose configuration is missing ([cb35703](https://github.com/TheHefty/jvsl.env.agents.container/commit/cb35703b06062ddef4a58d2f478966d733b43801))
* the planning migration refuses while another tool still reads the folders ([4ed6beb](https://github.com/TheHefty/jvsl.env.agents.container/commit/4ed6bebb9b7ea17d25d7b8e0c62fda78e03b0e84))
* the planning migration refuses while another tool still reads the folders ([ffed80f](https://github.com/TheHefty/jvsl.env.agents.container/commit/ffed80fbe330999489f7d7ac6e50e46acfe8cc9b))
* the planning migration runs only when asked for with --apply ([7c88e2c](https://github.com/TheHefty/jvsl.env.agents.container/commit/7c88e2cedd678de90060cef81dc58df7b63b9134))
* the planning migration runs only when asked for with --apply ([9f51ff7](https://github.com/TheHefty/jvsl.env.agents.container/commit/9f51ff7c8af36460cc98e117b038d50e7072f1ae))
* the size check's test builds its embedded repository in place ([9666910](https://github.com/TheHefty/jvsl.env.agents.container/commit/9666910f51a7f7beb8f40c29310323408edcb525))
* the size check's test builds its embedded repository in place ([40bc3c4](https://github.com/TheHefty/jvsl.env.agents.container/commit/40bc3c49dbe758a5a6e983b3bf9f0dac2110eb2b))
* the stand-in can drop privileges, and the failure says why it could not ([bbcf6bf](https://github.com/TheHefty/jvsl.env.agents.container/commit/bbcf6bf1dbf79f62b91ee853681385b90b364910))
* the test's workspace belongs to abc, as production's does ([ffbd9d1](https://github.com/TheHefty/jvsl.env.agents.container/commit/ffbd9d1509e9ab58ccf73f33a18c3aba05691108))
* the tracker hook survives a second boot ([418608e](https://github.com/TheHefty/jvsl.env.agents.container/commit/418608e65afb297df640f07d42038bcabf59ce24))
* the tracker hook survives a second boot ([a5584db](https://github.com/TheHefty/jvsl.env.agents.container/commit/a5584dba05566094d38bbd6201efb08f1427ef0f))

## [0.3.0](https://github.com/TheHefty/jvsl.env.agents.vscode/compare/v0.2.1...v0.3.0) (2026-10-02)


### Features

* a view in the Explorer shows what is selected ([2ef58a1](https://github.com/TheHefty/jvsl.env.agents.vscode/commit/2ef58a148c6cdf0469caad921eda8064e1da2f6e))
* the build runs in a terminal whose process is setup ([1d7eab0](https://github.com/TheHefty/jvsl.env.agents.vscode/commit/1d7eab051e34269fa5428f7bffa5bc716bc47f46))
* the defaults are a tested function, not a literal in two repositories ([29e92c6](https://github.com/TheHefty/jvsl.env.agents.vscode/commit/29e92c662ba459891257a20c2410356faa3d85d3))
* the editor asks the five questions and writes the manifest ([f7dc4cf](https://github.com/TheHefty/jvsl.env.agents.vscode/commit/f7dc4cf4150760e19fd38deb0474b70110702e65))
* Workspace Trust is never written by the extension ([#14](https://github.com/TheHefty/jvsl.env.agents.vscode/issues/14)) ([6c8ef12](https://github.com/TheHefty/jvsl.env.agents.vscode/commit/6c8ef123ff7fb01d8e7aab2602f9e7b06334e92f))


### Bug Fixes

* confirming the questions builds, as the story asked from the start ([0d1f6f1](https://github.com/TheHefty/jvsl.env.agents.vscode/commit/0d1f6f1d0bfb3e20de405fefe3c1ed1457ce21aa))
* packaging builds what it packages ([22f6a43](https://github.com/TheHefty/jvsl.env.agents.vscode/commit/22f6a43ea327af7d626983be54e5079385f34a0a))
* the release PR gets a CI run, so it can be merged at all ([1e8b2db](https://github.com/TheHefty/jvsl.env.agents.vscode/commit/1e8b2db513aca6cc8dd8e235416273d853acc9d2))

## [0.2.1](https://github.com/TheHefty/jvsl.env.agents.vscode/compare/v0.2.0...v0.2.1) (2026-10-01)


### Bug Fixes

* let the image's own command run ([ebbde9e](https://github.com/TheHefty/jvsl.env.agents.vscode/commit/ebbde9e9b2278fb686c717e97c5c490b4d2f3c30))

## [0.2.0](https://github.com/TheHefty/jvsl.env.agents.vscode/compare/v0.1.0...v0.2.0) (2026-10-01)


### Features

* generate the dev container configuration and hand over ([647df52](https://github.com/TheHefty/jvsl.env.agents.vscode/commit/647df52e2d0570da06a4d8dd6b6ab3230dc9cd71))

## 0.1.0 (2026-10-01)


### Features

* the extension exists and wakes up on a template project ([abf4922](https://github.com/TheHefty/jvsl.env.agents.vscode/commit/abf492216e09e57fc434a35946d78048a3138c08))
