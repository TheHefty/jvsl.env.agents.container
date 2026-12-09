# Fluxo de trabalho

Como um projeto construído sobre este template vai de "a gente devia construir X" até código
mergeado. É uma cadeia — termo de abertura, SRS, convenções, épico, estória, task, código — e cada elo é um
documento acordado com o usuário antes de o próximo ser escrito. A cadeia é o ponto: cada elo é
barato de mudar e caro de pular, e uma decisão tomada no elo errado é uma decisão que ninguém
acha depois.

Este é o procedimento herdado. Ele vem do template e é lido por link e não por import — ele governa
a forma do trabalho, não cada turno dele. Os documentos que ele produz moram no `docs/` do próprio
projeto, que começa com as pastas `PLANNING/` e `DEBTS/` vazias e ainda sem termo de abertura nem
SRS.

Caminhos fora desta pasta são escritos como código e não como link, pelo motivo dado em
[Regras](RULES.md).

## A cadeia

| Elo | Produzido por | Mora em | Acordado antes de |
|---|---|---|---|
| **Termo de abertura** | um grilling na inicialização | `docs/CHARTER.md` | a SRS ser escrita |
| **SRS** | um grilling na inicialização | `docs/SRS.md` | as convenções serem propostas |
| **Convenções** | uma proposta a partir da stack da SRS e do código, na inicialização | `docs/CONVENTIONS.md` | qualquer épico ser escrito |
| **Estória** | um grilling, um por estória | `docs/PLANNING/<epico>/<estoria>/OVERVIEW.md` e `<estoria>.feature` | as tasks dela serem escritas |
| **Task** | um grilling, um por task | `docs/PLANNING/<epico>/<estoria>/tasks/<slug>.md` | o código dela ser escrito |

Cinco documentos, cinco gates. "Acordado com o usuário" não é uma assinatura — é o grilling
conduzido até o ponto em que toda questão em aberto tem resposta e a redação é do usuário para
aprovar. Cada documento é seu próprio pull request, então cada gate é um merge e cada camada tem um
diff revisável grudado na discussão que o produziu.

**Um projeto com rastreador percorre esta cadeia num calendário.** As quatro cerimônias de
[O dia de trabalho](WORKING-DAY.md) são quando os seus gates acontecem: o refinement propõe e acorda
stories e tasks no fim de um dia, e o planning seguinte só pega o que foi acordado. Elas mudam quando um
elo é acordado, nunca se ele é.

A tabela é onde um projeto sem rastreador guarda o seu planejamento. Um projeto que tem rastreador
mantém os mesmos elos e os mesmos gates, mas cada estória e cada task é um item em vez de um
arquivo: veja
[Planejamento num projeto que tem rastreador](#planejamento-num-projeto-que-tem-rastreador).

### Termo de abertura

Os termos de referência do projeto: para que ele serve, para quem, o que está no escopo e o que
explicitamente não está, quem são os stakeholders, e as decisões que sobrevivem a todo documento
posterior — a licença, se o projeto mantém memória de longo prazo, o modo de trabalho. As sete
perguntas em [Inicialização](INITIALIZATION.md) são a matéria-prima dele; as respostas que são
sobre *propósito* caem aqui. Escrito a partir do [modelo de termo de abertura](CHARTER-TEMPLATE.md).
É curto e raramente muda, e quando muda a mudança é um grilling próprio, porque tudo a jusante foi
construído contra ele.

Uma dessas sete perguntas é se isto é um projeto novo ou um engajamento de sustentação sobre um
código legado. Para um engajamento de sustentação o termo de abertura encolhe para os termos do
engajamento — o grilling de propósito greenfield é pulado, porque o propósito é fixado por quem é
dono do sistema — mas ele continua sendo o primeiro elo e continua sendo um gate, e a SRS que vem a
seguir então é híbrida: uma linha de base de uma linha para o sistema todo, detalhe só onde o
trabalho alcança.

### SRS

A especificação de requisitos de software, a partir do [modelo de SRS](SRS-TEMPLATE.md): o que o
sistema precisa fazer, enunciado como requisitos a que uma pessoa poderia prender o sistema e não
como funcionalidades que um programador construiria. Ela também carrega as partes da inicialização
que são *restrições* e não propósito — o mapa de dados, a base legal e a retenção de cada uso de
dado pessoal, o piso de acessibilidade e internacionalização. E é onde o trabalho é decomposto: uma
seção que nomeia os **épicos**, e sob cada épico as **estórias** em que ele se quebra. A SRS é a
fonte da verdade dessa decomposição — `docs/PLANNING/` a espelha, e quando a árvore e a SRS
discordam, a SRS está certa e a árvore está velha.

### Convenções

Como o código deste projeto é escrito, a partir do [modelo de convenções](CONVENTIONS-TEMPLATE.md):
uma entrada por convenção, cada uma com a sua regra, o seu motivo, um arquivo real que a segue e o
que a garante — um comando, ou só revisão. Diferente dos elos anteriores, ele não passa por um
grilling a partir do nada: quando a SRS está acordada o agente o propõe a partir da stack que a SRS
escolheu e do código que já existe, e o desenvolvedor o acorda no seu próprio gate antes de qualquer
épico ser escrito. Depois ele é mudado no refinement, como uma estória, e nunca pelo agente sozinho.
Como ele é proposto está em [Inicialização](INITIALIZATION.md).

### Épico

Não é um documento próprio — um heading na SRS e uma pasta sob `docs/PLANNING/`. Um épico é a
unidade sobre a qual uma release é: uma frase, terminável, aquilo que você poderia dizer que uma
release *serviu* para. "Trabalho tem um tema" em [Regras](RULES.md) é a regra e o épico é o tema; se
a frase precisa de um "e", são dois épicos.

### Estória

Uma unidade de comportamento que interessa a uma pessoa. Seu `OVERVIEW.md`, a partir do
[modelo de estória](STORY-TEMPLATE.md), carrega o resumo de uma frase — a frase do tema para a
release, quando esta estória fecha um épico — o épico a que pertence, um ponteiro para o arquivo
`.feature` dela, e o índice ordenado de suas tasks com o status de cada. Seu `<estoria>.feature` são
os critérios de aceite em Gherkin — veja [Cenários](SCENARIOS.md) — acordados no gate da estória,
antes de qualquer task sob ela ser escrita.

**O gate da estória pergunta se o modelo de ameaças muda.** A estória acrescenta uma nova superfície
(uma interface, uma porta, um comando, um arquivo lido de fora), um novo dado, ou um novo papel
(alguém que pode fazer algo que ninguém podia antes)? Se acrescenta, a seção Segurança do SRS é
emendada — o modelo de ameaças, os controles escolhidos contra ele, os riscos aceitos — no mesmo
pull request da estória, antes de qualquer task sob ela ser escrita. Num caso ou no outro, a estória
diz qual, numa linha própria, escrita literalmente e em inglês em toda língua para que um script
possa lê-la:

- `Threat model: unchanged`, com o porquê: o que a estória toca e por que nada disso é uma nova
  superfície, um novo dado ou um novo papel;
- `Threat model: amended in <ref>`, nomeando o pull request ou o commit que a emendou.

**Um projeto cujo SRS não tem seção Segurança** — inicializado antes de a seção existir — não ganha
uma por suposição. No próximo gate de estória, o agente para e pede ao usuário que escreva o
modelo de ameaças antes, como o [modelo de SRS](SRS-TEMPLATE.md) o dispõe, e a estória espera por
ele.

### Task

O que era um RFC: o desenho detalhado de uma fatia de uma estória, escrito quando a estória está
acordada e a fatia é a próxima. Carrega o problema, a proposta, as alternativas rejeitadas e as três
piores formas de quebrar — veja [o processo de task](TASKS.md) e
[o modelo de task](TASK-TEMPLATE.md). Ela **não** carrega cenários de aceite; esses são da estória.
Uma task é nomeada por um slug, nunca por um número: duas tasks começadas em paralelo em duas
branches não podem colidir, porque não há contador compartilhado para elas colidirem. A ordem que um
número costumava implicar mora no índice de tasks da estória e no `depends-on` de cada task.

### Planejamento num projeto que tem rastreador

Isto vale só para um projeto que tem rastreador. Nele, o épico, a estória e a task são itens, não
arquivos, e `docs/PLANNING/` não é usado. Os elos e os seus gates não mudam: cada um continua
acordado com o usuário antes do próximo ser escrito, e fica como proposta no rastreador até ser,
como diz "O rastreador de trabalho", em [Regras](RULES.md).

- **Um épico** é `bd create --type epic`, com a sua frase única como descrição.
- **Uma estória** é `bd create --type feature --parent <epico>`. O que o `OVERVIEW.md` dela
  carregaria é a sua descrição; o índice de tasks são os seus filhos.
- **Os cenários de uma estória são os seus critérios de aceite**, em Gherkin, escritos com
  `bd update <id> --acceptance "…"` e acordados no gate da estória como o arquivo que substituem.
- **Uma task** é `bd create --type task --parent <estoria>`, e o seu desenho — o problema, a
  proposta, as alternativas rejeitadas, as três piores formas de quebrar — é a sua descrição.
- **As checagens de "Depois do código" de uma task são registradas nela quando o código existe**,
  com `bd update <id> --append-notes "…"`, antes de ela ser fechada. `--append-notes` e não
  `--notes`: o segundo substitui o que o item já carrega.
- **Uma task que muda a forma do sistema atualiza o `docs/ARCHITECTURE.md` no mesmo pull
  request** — suas partes, o que cada uma governa, como se alcançam, onde quebram. A task diz por
  que a forma mudou; o arquivo de arquitetura diz o que ela é agora. Veja
  [Arquitetura](ARCHITECTURE.md).
- **Um `.feature` que um runner executa mora ao lado da suíte que o executa**, não numa pasta de
  planejamento: a configuração do runner é onde os arquivos dele são achados, e uma pasta de
  documentos não é lugar onde um build deva ir buscar coisas. A estória aponta para ele com
  `bd update <id> --spec-id <caminho>`, e os critérios de aceite dela e o arquivo mudam juntos, no
  mesmo pull request, pelo motivo que "Os cenários de uma estória e seu `OVERVIEW.md` mudam
  juntos" dá em [Regras](RULES.md).

### Os projetos de um monorepo

Um monorepo com vários projetos que resolvem problemas diferentes mantém uma cadeia para o todo e
uma para cada projeto. Onde cada documento fica é isto:

- **Um projeto é declarado, nunca adivinhado.** O `projects` do manifesto lista cada um por nome e
  caminho, e o Configure pergunta por eles. Uma pasta não é um projeto por causa do nome, nem
  porque por acaso tem um `docs/`.
- **Cada projeto declarado carrega a própria cadeia em `<caminho dele>/docs/`**: seu termo de
  abertura, seu SRS, suas convenções e seu planejamento, dispostos como os da raiz. O Configure os
  escreve a partir dos templates, no idioma que o manifesto registra, e nunca sobrescreve um que
  exista. O termo de abertura de um projeto diz para que esse projeto serve; o SRS dele guarda os
  requisitos e o modelo de ameaças dele.
- **A raiz guarda o termo de abertura do todo**, que diz o que os projetos são juntos e o que
  nenhum deles faz, **e as convenções que todos os projetos compartilham**. Uma convenção que vale
  só para um projeto vai nas convenções desse projeto.
- **Um rastreador, na raiz, com tags.** Cada épico leva o nome do seu projeto como label; um épico
  sobre o monorepo inteiro não leva nenhum.
- **O que isto deixa de fora, dito:** as cerimônias e seus scripts continuam lendo os da raiz.
  O `refine-propose` confere a seção de Segurança no SRS da raiz, então uma estória sob o épico de
  um projeto é conferida contra o modelo de ameaças da raiz; o planejamento e o refinamento não
  filtram pela label de um projeto; e a skill de convenções rascunha só as convenções da raiz.

## Os gates, e a regra de autonomia

Quatro gates parecem quatro vezes o atrito dos dois antigos. Não são, porque cada grilling é
dimensionado à sua camada: o termo de abertura de uma ferramenta de uma pessoa é uma rodada de
quatro perguntas, não quarenta. O que os gates compram é que uma decisão errada é pega na camada em
que foi tomada — um erro de escopo no termo de abertura antes de virar uma arquitetura na SRS, um
requisito mal lido na SRS antes de virar cinco estórias.

Esperar nesses gates é o processo funcionando, não a ida e volta que o "Modo Pair Programming" em
[Modos](MODES.md) existe para remover. Um agente que pula um gate citando a regra de autonomia leu
ela ao contrário: a regra dissolve *parar para perguntar o óbvio*, e um gate de um pipeline definido
é nomeado lá como uma das coisas que ela explicitamente não dissolve.

## Depois da inicialização

A cadeia não é só um ritual de inicialização. O termo de abertura e a SRS são escritos uma vez e
emendados raramente; estórias e tasks são a unidade contínua de trabalho.

**Uma rodada de trabalho é planejada inteira antes de qualquer parte dela ser construída.** Quando
o usuário traz trabalho — um conjunto de issues, um pedido — todo épico que ele gera, e toda
estória de cada um com seus cenários, é escrito e acordado antes da primeira task de qualquer um
deles. Só então vêm tasks e código, estória por estória, cada task ainda acordada no seu próprio
gate. Planejado uma estória por vez, o código da primeira estória é escrito antes de os cenários da
última existirem, e as estórias seguintes acabam ajustadas ao que já foi construído em vez de ao
que era querido. Trabalho encontrado no caminho — um defeito, uma dívida, uma estória que ninguém
viu — é planejado inteiro do mesmo jeito antes do próprio código, e não desfaz o planejamento do
que já foi acordado.

- **Uma estória nova** num épico existente: um grilling de estória, seu `OVERVIEW.md` e `.feature`,
  seu próprio pull request, o gate da estória. A seção de épicos da SRS ganha uma linha para ela; o
  resto da SRS não é re-grilado.
- **Um épico novo**: um grilling que emenda a seção de épicos da SRS, seu próprio pull request,
  acordado antes da primeira estória dele. É a coisa mais próxima de reabrir a SRS, e é
  deliberadamente o mesmo procedimento de escrevê-la a primeira vez. A emenda diz o que o épico faz
  com o prazo do termo de abertura e com as horas do desenvolvedor, antes do gate da SRS, numa linha
  literal: `Deadline and hours: <effect>`, ou `Deadline and hours: none — <why>`. Ausente ou vazia não
  é none: o silêncio não se distingue do esquecimento. Um épico cuja emenda levaria o projeto além do
  prazo ou das horas do termo de abertura espera o termo de abertura: o termo de abertura é emendado
  antes, no seu próprio gate, e o épico é acordado depois.
- **Uma task nova** numa estória acordada, depois de todas as estórias da rodada acordadas: um
  grilling de task, o documento da task, seu pull
  request, o gate da task — depois o código, test-first a partir dos cenários de falha e do
  `.feature` da estória.

## Releases

O release-please só roda quando o desenvolvedor o dispara em `master`; merges comuns não o iniciam.
O primeiro disparo abre ou atualiza o PR de release; depois que esse PR é mesclado, dispare-o outra
vez para publicar a tag e a release do GitHub. Veja "Versionamento e releases" no panorama do
próprio template para a mecânica.

**O épico é o gate de merge para `master`.** O branch de uma task é cortado do
`story/<epic>/<story>` da sua estória, o de uma estória do `epic/<epic>` do seu épico, e o do épico
de `master`; cada um chega ao seguinte por um pull request, e a CI é gate de todos eles. Uma task
entra por squash na sua estória, e uma estória no seu épico com o próprio título convencional. O
épico é mesclado em `master` uma vez, quando toda task sob ele foi aceita — um merge, não um squash,
com o corpo vazio e um título que não é convencional, para que o release-please conte cada estória
uma vez. Num projeto com tracker, `epic-merge <epic-id>` faz esse merge com a palavra do
desenvolvedor, pelo pull request do épico, e recusa, nomeando-as, enquanto alguma task sob o épico
não foi aceita.

Um fix não espera um épico: o branch de uma dívida ou de um hotfix vai direto para `master`, e os
branches de épico abertos incorporam `master`. `epic/*` e `story/*` precisam da proteção que
`master` tem — pull request, CI como o `ci-green` a reporta, sem force-push, sem exclusão — e o
desenvolvedor configura; a extensão não configura nenhuma. Na CI da própria extensão a imagem só é
construída num pull request para `master`: para uma estória ou um épico os jobs dela são pulados de
propósito, e o `ci-green` os conta como verdes, porque o pull request para `master` a constrói antes
que algo chegue lá. O porquê, e o que acontece com um épico já mesclado pela metade
quando um projeto adota isto, está em "Trabalho tem um tema" em [Regras](RULES.md).

A release que leva o merge de um épico é a que vale nomear: é o ponto em que a frase do épico virou
verdade.

## Dívidas

`docs/DEBTS/<slug>/OVERVIEW.md`, no formato problema → causa raiz → correção → cenário de regressão —
veja [o modelo de dívida](DEBT-TEMPLATE.md). Uma dívida é uma correção feita *fora* da cadeia: um
hotfix de produção que não podia esperar uma estória, ou um atalho tomado conscientemente com a
intenção de pagar depois. Um `fix` trivial dentro de uma task é só um commit; uma dívida é o
registro de uma decisão de contornar o processo, guardado para que a decisão fique visível e o
pagamento fique achável.

### Dívidas num projeto que tem rastreador

Isto vale só para um projeto que tem rastreador. Nele, uma dívida não é um arquivo: é um item do tipo
`bug` no rastreador, com as seções do modelo — problema, causa raiz, correção, cenário de regressão,
pagamento — e exatamente um rótulo para a sua espécie, e `docs/DEBTS/` não é usado.

| rótulo | o que registra |
|---|---|
| `hotfix` | uma correção de produção que não podia esperar uma estória |
| `shortcut` | um atalho tomado conscientemente, com a intenção de pagar depois |
| `defect` | um problema encontrado durante outro trabalho e ainda não corrigido |

**Um `defect` só é registrado depois que o usuário diz sim**, e registrá-lo não começa a correção.
Como o agente pergunta está em "O rastreador de trabalho", em [Regras](RULES.md).
