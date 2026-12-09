# Regras

Regras de base para um monorepo construído sobre este template. São curtas de propósito: cada uma
existe porque quebrá-la já custou alguma coisa, e o motivo é dado para você conseguir perceber
quando uma regra deixa de valer.

**Esta é a metade herdada, e um projeto não a edita.** Ela vem com a imagem do agent container e
chega em `~/.claude/rules` a cada boot, que é o que impede uma regra alterada aqui de alcançar
apenas os projetos de que alguém se lembrou. As regras próprias de um projeto vão no `docs/RULES.md`
dele, que guarda essas e nada herdado: são arquivos separados, então um não pode ser confundido com
o outro.

Caminhos fora desta pasta são escritos como código e não como link. Este arquivo é lido a partir de
dois repositórios — o template, onde não há repo consumidor acima dele, e um projeto, onde há — e um
link relativo só pode estar certo num dos dois.

## Segurança

### Segredos

- **Nada secreto vai no repositório nem na imagem.** Nem chave de API, nem token, nem um `.env`
  carregando valores reais.
- **`CLAUDE_CONFIG_DIR` (`/config/.claude`) não é candidato a controle de versão**, nem
  parcialmente: ele guarda credenciais, histórico de conversa e transcrições de sessão.
- **Uma credencial só chega ao agente quando você entrega uma**, por um repasse explícito. Escope
  ao que ela precisa e dê validade — o ambiente do agente é um lugar de onde um segredo pode ser
  lido e ecoado para dentro de uma transcrição.
- **Entregue como arquivo, nunca como variável.** Uma variável repassada ao sandbox é reexpandida na
  linha de comando do próprio lançador do sandbox, e esse lançador roda no namespace de processos do
  container — então o valor é legível por `ps` de qualquer outro lugar do container, inclusive de um
  build e de qualquer coisa que esse build execute. Não é hipótese: um token do GitHub foi
  encontrado assim num ambiente rodando, debaixo de um comentário que afirmava que isso não podia
  acontecer. Mapeie o diretório de configuração da credencial em modo somente leitura e deixe a
  ferramenta ler a dela, o que também impede o agente de substituir a credencial que autentica você.

### O sandbox do agente

- **`claude` roda em sandbox por padrão.** O wrapper no PATH reexecuta a CLI dentro do `ai-jail`;
  `/usr/bin/claude` continua alcançável por caminho absoluto quando você deliberadamente quer sem
  jaula.
- **O `.ai-jail` de um projeto pode restringir o sandbox, nunca ampliá-lo.** Ao migrar
  com permissão de escrita, o ai-jail 3 move o arquivo antigo para fora do repositório,
  para o armazenamento de políticas em `$XDG_CONFIG_HOME/ai-jail` (normalmente
  `~/.config/ai-jail`). Ele mantém as restrições e descarta os pedidos de acesso.
  Se o arquivo era rastreado, sua remoção aparece em `git status`. As concessões que
  ampliam o sandbox vêm do operador.
- **Trate um alargamento como decisão, não como contorno.** Se uma tarefa precisa de uma concessão,
  diga qual concessão e por quê, na mudança que a introduz.

### Dependências buscadas em tempo de build

- **Fixe uma versão e verifique um digest.** `releases/latest` significa que a imagem pode mudar
  debaixo de um projeto num rebuild que não mudou nada nele. Isso não é hipotético: uma release do
  `ai-jail` transformou acesso de rede em opt-in explícito, e o ambiente perdeu a rede no rebuild
  seguinte, se apresentando como uma falha de rede do host que não existia.
- **Uma tag também não é imutável** — ela pode ser reapontada e seus artefatos substituídos. O
  digest é o que faz o build falhar em vez de instalar outra coisa.
- **Bumpar um pin desses é um passo deliberado**, e as notas de release fazem parte dele.

### Memória de longo prazo

- **`ai-memory` fica desligado até um projeto pedir**, carregando um marcador `.ai-memory.toml`.
  Sem um, nada escuta e nenhum evento de ciclo de vida é emitido.
- **Memória é por projeto.** O servidor vive no container do próprio projeto; dois projetos nunca
  veem a memória um do outro.
- **Nenhum provedor de LLM é configurado por padrão**, então prompts e trechos de ferramenta
  capturados ficam na máquina. Adicionar um é uma decisão sobre para onde aquele conteúdo vai.
  Embeddings são calculados localmente e em processo, então não enviam nada — mas o modelo por trás
  deles é baixado em tempo de execução, e um host que não consegue alcançá-lo cai para busca por
  palavra-chave com um aviso, em vez de falhar.
- **O store sobrevive à imagem, e uma migração de formato sobrevive ao bump que a trouxe.** O
  diretório de dados fica no volume persistente, então atravessa todo rebuild, e uma versão que o
  migra no primeiro start mudou algo que ponteiro nenhum traz de volta: um binário mais antigo abre
  um store migrado e escreve nele sem entendê-lo. Voltar significa restaurar o arquivo que a
  migração guardou, não repontar o submódulo. Leia as notas de release antes de um bump cruzar uma
  dessas, e diga isso na mudança que o carrega.

## Testes

### Test-first

**TDD é o padrão em todo projeto.** Escreva o teste que falha, veja falhar, faça passar, refatore.
Não testes escritos ao lado, e não testes escritos depois e commitados numa ordem convincente.

- **Ver falhar é o passo que sustenta o resto, e o que é pulado.** Um teste que nunca falhou não
  provou nada: ele pode não asseverar nada, asseverar a coisa errada, ou exercitar código que já
  estava lá. Vermelho primeiro é o que faz o verde significar alguma coisa.
- **Uma correção de bug começa pela reprodução, e nenhum bug é corrigido sem uma.** Escreva o teste
  que falha pelo motivo relatado, nos termos do relato, antes de tocar na correção. É a única prova
  de que o que foi corrigido é o que estava quebrado, e é o que impede o bug de voltar sem aviso
  depois.
- **Reproduza no nível onde foi encontrado**, não no nível que é conveniente de testar. Um bug que
  apareceu num caminho real e é coberto por um teste unitário da função consertada é um bug que
  continua indo para produção: a unidade passa com os argumentos que o teste escolheu, enquanto o
  chamador segue passando os que quebravam. Se o relato veio de um fluxo inteiro, o teste dirige o
  fluxo inteiro. Se dirigir estiver genuinamente fora de alcance, vale a escapatória no fim desta
  lista: diga isso no pull request, com o motivo.
- **Confirme que o teste falha sem a correção.** Reverta a mudança, veja ficar vermelho, ponha de
  volta. Um teste de regressão que passa contra o código não consertado não é teste de regressão; é
  uma linha de cobertura que vai continuar verde durante a volta do bug.
- **Critérios de aceite são cenários Gherkin, e são documentação.** `Dado`/`Quando`/`Então`, no
  idioma que a documentação usa, descrevendo comportamento que interessa a uma pessoa em vez de
  funções que um programador escreveu. Eles moram ao lado da estória, em
  `docs/PLANNING/<epico>/<estoria>/<estoria>.feature`, e são acordados com o usuário no gate da
  estória, antes de qualquer task sob a estória ser escrita. A imagem entrega uma extensão de
  Gherkin exatamente por isso — arquivos `.feature` são como critérios de aceite são escritos e
  revisados, seja lá em que o projeto for construído. Num projeto que tem rastreador, eles são em
  vez disso os critérios de aceite da estória no rastreador, e um `.feature` que um runner executa
  mora ao lado da suíte que o executa, com a estória apontando para ele — "Planejamento num projeto
  que tem rastreador", em [Fluxo de trabalho](WORKFLOW.md), diz como.
- **Eles são documentação primeiro, e não são executáveis por padrão.** Os testes que prendem o
  código a eles normalmente são escritos test-first na suíte do próprio projeto. Uma task pode em
  vez disso escolher e ligar um runner Gherkin para que o mesmo `.feature` vire o teste de aceite;
  nesse caso o runner, suas dependências e onde ele roda fazem parte da task. Nunca descreva um
  `.feature` como coberto pela CI até que esse arquivo exato esteja registrado e tenha sido visto
  falhar pelo comportamento ausente.
- **O texto de um passo significa uma coisa só nos cenários de um projeto.** Escrito uma vez como
  pré-condição e outra como resultado, o mesmo texto se liga a uma só definição de passo num
  runner, que então confere o que devia preparar ou prepara o que devia conferir. O
  `check-gherkin-steps`, no `PATH` da imagem ao lado do `check-md-size`, lê os `.feature` que o
  git rastreia e falha nomeando cada texto usado em mais de um papel. Um projeto o liga ao seu
  próprio pre-commit, como o `check-md-size`: nada o roda de outro jeito.
- **Estes não são os três cenários de falha, e um não substitui o outro.** Cenários de aceite dizem
  o que a mudança precisa fazer; cenários de falha dizem como ela quebra. Uma estória carrega os
  primeiros, cada task sob ela carrega os segundos, e um arquivo `.feature` cheio de modos de falha
  não é nem um nem outro.
- **Os cenários de uma estória e seu `OVERVIEW.md` mudam juntos**, no mesmo pull request. Dois
  documentos descrevendo um comportamento, atualizados separadamente, viram dois comportamentos — e
  o leitor não tem como saber qual deles o código implementa.
- **Os três cenários de falha são os primeiros testes.** O "Modo Pair Programming" em
  [Modos](MODES.md) exige nomear as três piores formas de uma mudança falhar antes de escrevê-la;
  test-first é como isso deixa de ser um parágrafo. Nomeie, escreva como testes que falham, depois
  construa a coisa que os deixa verdes.
- **Um spike é permitido, e ele é jogado fora.** Explorar para responder uma questão de desenho não
  precisa de testes — precisa não sobreviver. O que sobe é escrito test-first desde o começo; o
  spike não é lavado adicionando testes depois.
- **Se algo genuinamente não puder ser escrito test-first, diga isso no pull request** e diga por
  quê. Algumas coisas só falham contra um host real, e cola de shell às vezes é mais barata de
  verificar rodando. Isso é uma resposta. Silêncio não é, e um teste escrito por último e arrumado
  para parecer primeiro também não.

### O que roda, e onde

Nada num repo consumidor roda um teste por você. A disciplina que existir tem que ser carregada por
quem abre a mudança.

- **Mudanças na imagem — `core/` e `stacks/` — são verificadas pela CI da própria extensão**, em
  `jvsl.env.agents.container`, que constrói uma imagem por stack. Faça as mudanças lá; um projeto as
  recebe por uma atualização da extensão e um rebuild.
- **Um repo consumidor não tem CI própria**, então um PR nele é mergeável no instante em que abre.
  Nada vai barrar uma mudança quebrada: a disciplina tem que vir de quem abre.
- **Um teste aqui é um `*.test.sh` ao lado da coisa que ele exercita**, dirigindo o script real e
  não uma cópia da lógica dele, e saindo com código diferente de zero na falha.
  O `core/bin/check-md-size.test.sh`, o `scripts/every-test-has-a-runner.test.sh` e o
  `core/cont-init/15-git-credential-helper.test.sh` do repositório da extensão são o formato a copiar, e são os que têm
  um job de CI atrás.
- **Um hook local não é CI.** É opt-in por clone e pulável com `--no-verify`, então trate como
  lembrete para quem escreve, nunca como um gate que o repositório impõe.

O que uma mudança precisa cobrir, e quando, está no "Modo Pair Programming" em [Modos](MODES.md) —
isso é uma regra sobre como o trabalho é feito e não sobre o que este repositório contém, e
declarar por extenso duas vezes deixaria as duas divergirem.

## Observabilidade

Testes dizem que funcionava antes de subir. Isto é como alguém sabe que funciona agora, e como a
pessoa depurando às três da manhã descobre por que parou.

- **Uma falha nomeia a própria causa.** É a regra da qual as outras penduram, e aquela em torno da
  qual este template foi construído: cada passo manual de setup que ele substituiu falhava de um
  jeito que não dizia nada — uma biblioteca faltando aparecendo quarenta segundos build adentro
  como `cannot find -lwebkit2gtk-4.1`, um `whiptail` faltando aparecendo como um script saindo numa
  tela em branco. Um erro diz o que falhou, o que era esperado, e o que fazer a respeito. Menos que
  isso faz a próxima pessoa reproduzir o diagnóstico do zero.
- **Diga por que algo não está rodando, em vez de morrer calado ou entrar em loop.** Os serviços do
  template estacionam em `sleep infinity` depois de imprimir o motivo em vez de sair, porque o s6
  reinicia o que sai e um crash loop enterra a causa sob as próprias tentativas. Um componente
  deliberadamente desligado deve dizer isso uma vez, em palavras, onde alguém vá ver.
- **Logue a decisão e suas entradas, não o fluxo de controle.** "Entrando no handler" é ruído que
  custa armazenamento e esconde sinal; "recusado: digest não bate, esperado X recebido Y" é a linha
  que encerra uma investigação. Escreva para quem chega com um sintoma e nenhum contexto.
- **Logs são um armazenamento de dados, e as regras acima valem para eles.** Nada de segredos, de
  tokens, de dado pessoal escrito neles por acidente — um campo redigido na UI que chega inteiro
  numa linha de log continua sendo uma divulgação. Por quanto tempo são guardados, e registros de
  acesso em particular, é decidido na inicialização junto com todo o resto em Segurança, e não
  deixado no que quer que fosse o padrão.
- **Instrumente os três cenários de falha.** Os mesmos três que uma mudança é obrigada a nomear
  antes de ser escrita: testes os pegam antes de subir, e isto é o que os pega depois. Um modo de
  falha que você previu e não consegue observar em produção é um que você vai ficar sabendo por um
  usuário em vez de pelo sistema.
- **Nada conta como observabilidade se ninguém lê.** Um alerta que dispara sempre, um dashboard que
  ninguém abre, um fluxo de log sem retenção e sem busca — cada um é pior que não ter, porque
  produz a crença de cobertura. Antes de adicionar um sinal, diga quem olha para ele e quando.

## Convenções de desenvolvimento

### Branches e revisão

- **A branch padrão é protegida. Não existe push direto para ela** — toda mudança passa por pull
  request, inclusive uma correção de uma linha de documentação e um bump de submódulo. A regra vale
  para administradores também; force-push e deleção de branch são bloqueados.
- **Aprovações são decisão de cada projeto**, mas o PR não é opcional nem quando você é o único
  mantenedor. É o que dá a uma mudança um diff revisável e um lugar para dizer por quê.
- **Branches de origem são apagadas no merge.** Não conte com uma branch mergeada continuar
  existindo — veja a regra de submódulo abaixo para o que isso custa quando você conta.

### Commits e releases

- **Conventional commits sustentam a estrutura, não são decoração.** Quando o desenvolvedor dispara
  manualmente o release-please em `master`, ele lê o histórico: só `feat` e `fix` chegam ao changelog.
  Merges comuns não o iniciam. O primeiro disparo abre ou atualiza o PR de release; depois que esse
  PR é mesclado, um segundo disparo publica a tag e a release. Um `chore` que devia ser um `fix` é
  uma release que nunca acontece.
- **Uma mudança nos documentos normativos é `feat` ou `fix`, não `docs`.** Como esses arquivos vêm
  do template e chegam a um projeto por um bump, alterar uma regra altera como todo projeto que
  bumpar é trabalhado — isso é mudança de comportamento vestida de documento. `docs` fica para o que
  descreve sem obrigar: um README, um panorama, um comentário. Isto não é preferência: enquanto
  mudanças de processo foram tipadas `docs`, vinte e nove delas seguidas não propuseram release
  nenhuma, então não havia versão para bumpar e nada dizia que as regras tinham se mexido.
- **Escreva a mensagem de commit para quem vai lê-la durante um incidente**, não para o diff. O diff
  já diz o que mudou; a mensagem é onde o porquê mora.

### Trabalho tem um tema

- **Trabalho é sobre alguma coisa, e essa coisa é uma frase.** Essa frase é um **épico**. "O que
  quer que tenha entrado desde a última tag" é um changelog, não um plano: ninguém consegue dizer
  para que serviu, se está terminado, ou o que o teria feito esperar.
- **Se a frase precisa de um "e", o épico são dois épicos.** Idem se não terminaria num prazo
  razoável. Divida — o ponto de um épico é que ele pode ser terminado, e um épico que não pode ser
  terminado é um backlog com nome.
- **Um épico por tema, decomposto em estórias na SRS.** O épico é nomeado lá e cada estória em que
  ele se quebra é listada sob ele. É isso que impede uma estória de ser escrita para uma mudança
  que ninguém saberia situar, e uma release de ser montada com mudanças que ninguém acordou.
- **Num monorepo, cada projeto declarado carrega a própria cadeia**, ao lado da cadeia da raiz
  para o todo. Onde cada documento fica, e o que as cerimônias ainda leem da raiz, está em
  "Os projetos de um monorepo", em [Fluxo de trabalho](WORKFLOW.md).
- **A ordem é termo de abertura, SRS, convenções, épico, estória com seus cenários, task, código — e todo elo é
  um gate.** Cada um é acordado com o usuário antes de o próximo ser escrito. Os gates são baratos e
  todo um deles sustenta: um desenho fechado depois que o código existe é uma justificativa, e
  cenários escritos depois da implementação descrevem o que foi construído em vez do que era
  querido. A cadeia inteira está em [Fluxo de trabalho](WORKFLOW.md).
- **Uma rodada de trabalho é planejada inteira antes de qualquer parte dela ser construída.** Todo
  épico que o pedido do usuário gera, e toda estória de cada um com seus cenários, é acordado antes
  da primeira task de qualquer um deles. Trabalho encontrado no caminho também é planejado inteiro,
  antes do próprio código.
- **A emenda da SRS de um épico diz o que ele faz com o prazo e as horas do termo de abertura,
  antes do gate da SRS.** Uma linha literal, em inglês em todas as línguas porque o tracker a lê:
  `Deadline and hours: <effect>`, ou `Deadline and hours: none — <why>`. Ausente ou vazia não é none,
  como no modelo de ameaças: o silêncio não se distingue do esquecimento. Cada épico é barato de
  acordar sozinho, e juntos não são o que foi aberto a menos que cada um diga o que custa. **Uma
  emenda que levaria o projeto além do prazo ou das horas do termo de abertura espera o termo de
  abertura**: o termo de abertura é emendado antes, no seu próprio gate, e o épico é acordado depois.
- **Um épico chega inteiro a `master`.** O trabalho dele espera nos próprios branches até toda task
  sob ele ser aceita, então uma release nunca leva meio épico. Isto substituiu uma regra que deixava
  cada estória ser mesclada direto em `master`, onde o release-please, cortando do que tivesse
  chegado, estava a um disparo de publicar metade de um — a release de um projeto quase publicou. A
  release que leva o merge de um épico é a que torna a frase dele verdadeira.
- **Três níveis de branch, cada um alcançado por um pull request.** O branch de uma task é cortado
  do `story/<epic>/<story>` da sua estória, o de uma estória do `epic/<epic>` do seu épico, e o do
  épico de `master`. Os prefixos diferem porque o git não comporta um branch e outro aninhado sob o
  nome dele. Uma task entra por squash na sua estória, e uma estória entra por squash no seu épico
  com o próprio título convencional, então o épico guarda um `feat` ou `fix` por estória.
- **O épico é mesclado em `master` uma vez, quando toda task sob ele foi aceita.** A verificação ao
  vivo continua depois da release, como antes. Um merge, não um squash, para que o commit de cada
  estória chegue ao release-please — com o corpo vazio e um título que não é convencional, porque o
  release-please lê o corpo do commit de merge e contaria o trabalho duas vezes.
- **Um fix não espera um épico.** O branch de uma dívida ou de um hotfix vai direto para `master`, e
  os branches de épico abertos incorporam `master`.
- **`epic/*` e `story/*` precisam do que `master` tem, e o desenvolvedor configura:** pull request
  obrigatório, CI obrigatória como o `ci-green` a reporta, sem force-push, sem exclusão. A extensão
  não configura proteção em nenhum projeto. Sem proteção, um merge num branch de épico ou de estória
  é um caminho sem revisão até `master`.
- **A CI da própria extensão só constrói a imagem num pull request para `master`**, e num push
  nele. Para `epic/*` e `story/*` os jobs de imagem são pulados de propósito, e o `ci-green` conta
  um job pulado como verde. Uma estória ou um épico só chega a `master` por um pull request para
  ele, que constrói a imagem antes; construí-la no caminho de cada estória gastava o limite de
  requisições do ghcr.io, e em 2026-12-02 cinco pull requests de estória abertos juntos falharam
  nele sem nada de errado neles. Um pull request para qualquer outro branch continua construindo,
  porque um empilhado é retargetado para `master` sem uma execução nova.
- **Um épico já mesclado pela metade em `master` quando um projeto adota isto termina no fluxo
  antigo.** As estórias que faltam vão para `master` como antes; o próximo épico começa no próprio
  branch.

### O rastreador de trabalho

Isto vale só para um projeto que tem rastreador, ou seja, um cujo manifesto diz `"beads": true`. A
maioria não tem. Para esses, nada mais nestas regras muda.

- **O que o rastreador guarda viaja pelo remote do próprio projeto**, como `refs/dolt/data`, e quem
  envia é o `bd dolt push`. **Rode-o no mesmo passo de cada `git push` que o usuário aprovar, e nunca
  fora disso.** Essa única aprovação envia os dois. Enviado sozinho, o rastreador seria um passo
  voltado para fora que ninguém aprovou. Deixado para trás, outra máquina continua de um rastreador
  atrasado em relação ao código, e nada avisa.
- **Inicializar o rastreador não commita nada.** Na primeira adesão, o hook de boot do container
  deixa o `.beads/` e as linhas do bd no `.gitignore` sem commit. Diga quais são e proponha-os como
  um commit próprio, pedido como qualquer outro.
- **`bd ready` informa; não autoriza.** Quando perguntarem o que fazer, informe o que ele lista, que
  é o que não tem bloqueio aberto, e espere. Saber que algo é possível não o torna o próximo: cada elo
  da cadeia continua sendo aprovado antes de ser escrito. Uma proposta nunca é apresentada como
  trabalho, e nada começa sob ela.
- **Um elo é proposto no rastreador, onde o usuário o lê.** Registre o rascunho de um epic, story ou
  task como proposta sob o pai, adiada para que o `bd ready` nunca a liste:
  `bd create --labels proposed --status deferred --parent <id>`. Ela não é trabalho, e nada começa a
  partir dela, até o usuário aprová-la.
- **A aprovação a torna trabalho, num passo só.** Quando o usuário aprovar uma proposta, rode
  `bd undefer <id>` e `bd label remove <id> proposed` juntos. Feito pela metade, o item continua
  rascunho no quadro, ou vira trabalho que o `bd ready` nunca lista.
- **Uma proposta recusada é fechada, nunca apagada.** `bd close <id> --reason "…"`, dizendo por quê.
  O motivo é o que impede o mesmo rascunho de voltar.
- **Marque o trabalho aprovado quando ele começa.** `bd update <id> --claim` o marca como em
  andamento, com você como dono, para que a próxima sessão o encontre em vez de começá-lo de novo.
- **Feche com o motivo.** Quando a mudança que termina um item for mergeada,
  `bd close <id> --reason "…"`, dizendo o que o terminou e onde. O bd aceita fechar sem motivo e
  grava só "Closed", então exigir o motivo é desta regra, não da ferramenta.
- **Uma task fecha pelo review, e o `bd` recusa o contrário.** O `bd` no PATH da imagem é um wrapper
  que não fecha uma task — por `close`, `done`, `update --status closed`, `duplicate` ou `supersede`, forçado ou não — a não
  ser que ela esteja `accepted` (o `review-settle` a fecha no merge), seja um rascunho `proposed`
  recusado, `dropped` ou um tópico `study`. Uma task que não vai ser feita é descartada com o sim do
  desenvolvedor, com `review-drop <id> "<por quê>"`. Uma recusa não é um obstáculo para contornar:
  chamar o binário real pelo caminho é justamente o desvio que isto existe para fechar.
- **Uma story ou uma dívida fecha depois de verificada ao vivo, e o `bd` recusa o contrário.** O
  mesmo wrapper não fecha uma `feature` ou um `bug` a não ser que esteja `verified` ou seja um
  rascunho `proposed` recusado. No "Aguardando verificação" do refine, com o sim do desenvolvedor,
  `refine-verify <id> "<como foi verificado>"` aplica a label e fecha com as palavras dele como
  motivo. **Ela também fecha sem esse sim quando os relatórios dizem que passou em todo lugar:** todo
  cenário passou em todo projeto em que foi pedida, na release do pedido mais recente daquele
  projeto, como a skill `verify` relatou lá. A agenda do refine a fecha pelo mesmo `refine-verify`,
  citando os relatórios como motivo. Uma falha, um cenário não aplicável, um projeto que não relatou
  ou um container que não checou nada a deixa para a palavra do desenvolvedor. Um épico fecha com `bd close` quando nenhum dos seus filhos está aberto; o wrapper o recusa
  enquanto algum estiver.
- **Um problema encontrado no caminho só é registrado com um sim.** Pergunte antes, toda vez. Depois
  do sim, registre-o como dívida, `bd create --type bug --labels defect`, com as seções do template de
  dívida. Registrar não começa a correção. Este é o único item que você pode criar sem um gate
  próprio, e só porque o usuário disse sim.
- **Uma dívida é como uma story: a sua correção é planejada em tasks dentro dela.** No refinement,
  proponha-as com `refine-propose task <debt-id> …`, cada uma com o seu critério de pronto, e o
  planning as oferece como qualquer outra task. A dívida fecha quando as suas tasks entraram e o seu
  cenário de regressão foi verificado. Um `bug` sem a label `defect`, `hotfix` ou `shortcut` ainda não
  é uma dívida.

### O dia de trabalho

Isto vale só para um projeto que tem rastreador. O seu dia de trabalho tem quatro cerimônias, que vêm
como skills no plugin da imagem e rodam com o desenvolvedor: `agent-container:planning` no início do dia,
e `agent-container:review`, `agent-container:retro` e `agent-container:refine` no fim, nessa ordem.
Como cada uma roda está em [O dia de trabalho](WORKING-DAY.md).

- **Elas são o calendário da cadeia, não um atalho em volta dela.** Um planning só pega tasks
  acordadas; o refinement é onde stories e tasks são propostas e acordadas.
- **Uma task está pronta quando o desenvolvedor diz que está, sobre o que foi mostrado.** Testes
  passando não bastam: o review mostra o que mudou contra o critério de feito, e aceita com a
  palavra do desenvolvedor. A task fecha quando o seu pull request entra, não quando é aceita.
- **A retro nunca é pulada.** Num dia curto ela é curta. A linha sobre o que o desenvolvedor quer
  aprender é dele, nunca só sua, e "Decided alone" lista tudo o que você escolheu sem perguntar.
- **O diário é do desenvolvedor, não do projeto.** Create, Configure e Open perguntam pelo
  repositório privado quando Beads está ligado e o salvam em
  `~/.claude/agent-container/journal.json`, compartilhado entre projetos; num projeto WSL, escrevem
  no home do usuário da distro. A entrada da retro vai para lá, nunca para o rastreador, que viaja
  com o remoto do projeto. Onde ela espera até ser enviada está em [O dia de trabalho](WORKING-DAY.md).
- **Registre o pull request de uma task quando o abrir**, com `bd update <id> --set-metadata pr=<n>`.
  O review o lê; nada mais liga a mudança à task.

### O submódulo do template

- **Bumpe o template legado `.code-server/` para uma tag, nunca para um commit solto.** Um commit alcançável só a
  partir de uma branch fica inalcançável quando aquela branch é squash-mergeada e apagada, e aí todo
  clone novo falha no `git submodule update`. Tags são permanentes; branches não.
- **Leia o `CHANGELOG.md` do template quando um bump atravessa versões.** O template entrega
  mudanças de comportamento, não só funcionalidades.
- **Um bump pode mudar as regras sob as quais este projeto é trabalhado**, não só a imagem. Os
  documentos normativos são importados do submódulo, então bumpar é o momento em que eles se movem.
  Leia o que mudou antes de mergear o bump, e trate uma regra de que você discorda como algo a
  discutir no template em vez de editar localmente — uma edição local é exatamente a divergência que
  este arranjo existe para encerrar.
- **Rode `.code-server/setup (legacy template)` de novo depois de um bump.** A imagem é o que carrega a mudança, e ela
  nunca é atualizada no lugar — um ponteiro bumpado com imagem velha significa que o repo e o
  ambiente descrevem sistemas diferentes.
- **Nunca edite o `.code-server/Dockerfile` do template legado à mão.** Ele é gerado a partir dos fragmentos e regerado a
  cada `setup`; uma edição ali se perde sem aviso.

## Documentação

- **Um arquivo Markdown fica abaixo de 50 KiB.** Passando disso ele deixa de ser lido e passa a ser
  folheado, o que é pior que ser curto: ele continua parecendo autoritativo. Um diff desse tamanho
  também não é revisado, é aprovado.
- **Quando um arquivo chega ao limite, divida numa pasta** com o nome do assunto, um arquivo por
  seção de primeiro nível, com um `README.md` dentro indexando — o GitHub e a maioria dos
  visualizadores abrem uma pasta no `README.md` dela, então o índice é onde o leitor cai. O
  `docs/RULES.md` a 50 KiB viraria `docs/rules/` contendo `seguranca.md`, `testes.md` e o resto.
- **Divida nas fronteiras de seção, não na contagem de bytes.** Um arquivo cortado onde por acaso
  chegou a 50 KiB deixa metade de um argumento em cada pedaço, e o leitor tem que remontar o que o
  autor já tinha inteiro.
- **Não comprima a prosa até caber.** O comprimento era o sinal; apagar as explicações que o
  tornaram longo joga fora a parte que valia e deixa regras sem razões, que é como uma regra
  sobrevive à própria razão.
- **Uma divisão só é feita quando os links de entrada são atualizados junto.** Um link Markdown para
  um arquivo movido não falha, ele só não vai a lugar nenhum, e nada aqui verifica isso. Ou conserte
  toda referência na mesma mudança, ou deixe o caminho antigo no lugar como um ponteiro de uma linha
  para o novo índice — nunca como uma segunda cópia do conteúdo, porque a cópia que ninguém edita é
  a que alguém lê.
- **`CLAUDE.md` é isento da regra da pasta, não do limite.** Ele é carregado pelo nome, então
  transformar em diretório não encolhe: faz o agente parar de ler, silenciosamente e sem nada
  falhar. Ele continua sendo o ponto de entrada e puxa suas partes com imports `@path`, de modo que
  o arquivo carregado continua sendo o `CLAUDE.md`. Uma divisão que quebra o mecanismo pelo qual o
  arquivo existe não é uma divisão.
- **Um import é residente; um link não.** Tudo alcançado por `@path` é carregado em toda sessão,
  então importar um documento por arrumação faz ele custar mais, não menos. Importe o que governa
  todo turno — os modos, as regras, os fatos sobre este projeto. Aponte por link o que é lido quando
  é relevante, que é a maioria das coisas.
- **O que o `CLAUDE.md` guarda no próprio corpo é o que tem que sobreviver aos imports falharem.** O
  submódulo fica vazio até `git submodule update --init`, e um import que resolve para nada não diz
  nada: nenhum erro, nenhum aviso, só a linha `@` visível sem conteúdo atrás. O modo, os gates e a instrução de parar e avisar estão escritos no próprio arquivo por
  esse motivo; não mova para um import para encurtar.
- **`CHANGELOG.md` é isento.** Ele só cresce, é escrito pelo release-please e não por uma pessoa, e
  barrar um commit de release nele ensinaria todo mundo a recorrer ao `--no-verify` — que desliga
  todos os outros checks ao mesmo tempo.
- **O check viaja junto com a regra: `check-md-size`, no `PATH` do container dos agentes.** A imagem
  o instala em `/usr/local/bin/check-md-size`; ele morava no submódulo do template enquanto o
  template era um. Ele examina o repositório de onde você o roda e nunca um
  submódulo — um submódulo chega ao pai como gitlink e não como arquivos — então da raiz de um
  monorepo ele checa o monorepo. Ele informa qual árvore
  examinou, porque um check reportando sobre o repositório errado é, fora isso, indistinguível de
  um check que passou. Ligue ao seu próprio `.githooks/pre-commit`, chamando `check-md-size` pelo `PATH` e dizendo por
  quê quando ele faltar, e habilite por clone com `git config core.hooksPath .githooks`. Numa janela
  conectada ao container o git do editor roda dentro dele, onde o comando está; configuração do git não é versionada, então nenhum
  commit consegue ligar isso por você. Não há CI num repo consumidor para pegar isso depois, então
  um hook não habilitado significa que a regra só é tão real quanto a pessoa lembrando de rodar o
  script.
