# Inicialização do projeto

Oito perguntas são resolvidas antes de qualquer coisa ser construída, e nenhuma delas pode ser
respondida a partir de um repositório vazio. Elas são o precursor da cadeia em
[Fluxo de trabalho](WORKFLOW.md): o modo e o idioma da documentação são escritos no `CLAUDE.md`
como fatos aqui e agora, e o resto das respostas é levado para os grillings de termo de abertura e
SRS que vêm a seguir — o termo de abertura pega as que são sobre *propósito*, a SRS pega as que são
*restrições*. Este arquivo não produz um documento próprio.

Ele vem com a imagem em `/opt/jvsl/docs/agent/pt-BR/INITIALIZATION.md`, e o `CLAUDE.md` de um projeto
aponta para ele enquanto a inicialização não terminou; essa linha é removida quando ela termina — veja
"Encerrando a inicialização" no fim. Caminhos fora desta
pasta são escritos como código e não como link, pelo motivo dado em [Regras](RULES.md).

**Em que modo estamos trabalhando.** Pergunte, e deixe o usuário responder:

- **Modo Pair Programming** — o agente dirige, o usuário navega. O padrão quando a resposta é "só
  toca o barco".
- **Modo Navigator** — o usuário dirige, o agente navega. Para trabalho que o usuário quer escrever
  ele mesmo, com um segundo par de olhos em cima.

Os dois estão descritos em [Modos](MODES.md). Pergunte uma vez, na inicialização, e escreva a
resposta no `CLAUDE.md` como um fato; depois disso assuma o modo escolhido por último e não reabra
a cada sessão.

**Projeto novo, ou sustentação de um código legado.** Pergunte, porque isso muda os dois primeiros
elos da cadeia:

- **Projeto novo** — nada existe ainda. O termo de abertura é a entrevista de propósito completa
  abaixo, e a SRS é escrita para frente: o que o sistema vai fazer.
- **Sustentação de um código legado** — o código já está lá e o mandato é mantê-lo rodando e
  evoluí-lo com cuidado. O termo de abertura encolhe para os termos do engajamento: que sistema,
  quem é dono, o que o trabalho cobre e o que ele explicitamente não vai tocar. Continua sendo o
  primeiro elo e continua sendo um gate; só o grilling de propósito greenfield é pulado, porque o
  propósito já está fixado por quem é dono do sistema. A SRS então é híbrida — uma linha de base
  para cada área do sistema existente, e detalhe de verdade só onde o trabalho de sustentação
  alcança.

Registre a resposta no termo de abertura. Ela não muda as perguntas de modo, idioma, memória ou
licença; essas são feitas do mesmo jeito de qualquer forma.

**Para que serve o projeto.** Quando o template é adicionado a um projeto (`git submodule add
https://github.com/TheHefty/jvsl.env.agents.code-server.git .code-server` (template legado)), o domínio, os objetivos
e as restrições já conhecidas não estão visíveis no repositório, e chutar errado desvia tudo que
for construído em cima. Para um engajamento de sustentação isso é mais raso — o propósito é o
mandato, não uma decisão nova — mas a fronteira de escopo ainda precisa ser dita em voz alta.

Não improvise essa entrevista, e não invente um procedimento para ela: o termo de abertura, a SRS e
toda estória e task neste projeto saem do mesmo tipo de grilling, e
[Fluxo de trabalho](WORKFLOW.md) descreve a cadeia. É aqui que ela começa. Não toque em nenhum
arquivo do projeto além do `CLAUDE.md` até as oito perguntas serem respondidas.

**As respostas sobre propósito viram o `docs/CHARTER.md`**, escrito a partir do
[modelo de termo de abertura](CHARTER-TEMPLATE.md) e mergeado como `Aceito` — o primeiro elo da
cadeia, e o único lugar onde um leitor futuro descobre por que o projeto tem essa forma. As
respostas que são restrições — o mapa de dados acima de tudo — viram parte do `docs/SRS.md`, o
segundo elo.

**O grilling do termo de abertura pergunta o prazo e as horas no gate do termo de abertura**: a
duração estimada e a data que ela dá, e as horas estimadas do desenvolvedor — o esforço dele, não
dinheiro — escritas na seção *Prazo e horas* do termo de abertura antes de ele ser acordado. São os
números contra os quais toda emenda posterior da SRS responde, então um termo de abertura acordado
sem eles deixa cada emenda sem nada a dizer. Um termo de abertura escrito antes desta regra fica como
está: o agente não o migra, e a sua próxima emenda acrescenta o prazo e as horas, no gate dessa
emenda.

**Se o projeto mantém memória de longo prazo.** O `ai-memory` fica desligado a menos que o projeto
carregue um marcador `.ai-memory.toml`, então isto é uma decisão e não um padrão — pergunte, e
coloque na frente do usuário o suficiente para ele responder. O que compra: um handoff entre
sessões e entre CLIs de agente, e busca sobre o que já foi decidido, em vez de reexplicar a
arquitetura toda vez. O que custa: prompts e trechos de ferramenta são capturados em disco para
este projeto. A memória é por projeto e nunca atravessa para outro, e nenhum provedor de LLM está
configurado, então nada do que é capturado sai da máquina a menos que alguém adicione um depois. A
mecânica está em `.code-server/docs/overview/` — não repita aqui, isso deriva.

Se sim, crie o marcador e diga que o container precisa ser reiniciado antes de qualquer coisa
subir: o marcador é lido no boot, pelo serviço e pelo hook que se registra na CLI. Se não, não crie
nada — a ausência é o interruptor, e dá para ligar depois sem refazer coisa alguma. De um jeito ou
de outro a resposta pertence ao termo de abertura, já que ela decide se este projeto acumula um
registro de como foi construído.

**Em que idioma a documentação é escrita.** Pergunte, e aplique a resposta a tudo — `README.md`,
`CLAUDE.md`, `docs/`, as tasks, e as mensagens de commit se o usuário quiser lá também. O modo de
falha não é a escolha errada, é a mistura: metade da documentação em inglês e metade em português,
sem regra dizendo qual é qual, então todo arquivo novo reabre a questão e ninguém consegue dar
grep. O idioma da conversa é outra coisa e não precisa ser resolvido aqui — o usuário define
falando.

Os documentos herdados não são traduzidos pelo projeto: a imagem os carrega em cada idioma que
suporta, sob `/opt/jvsl/docs/agent/<idioma>/`. As regras que ela instala em `~/.claude/rules` são as
em inglês; a resposta aqui decide para qual pasta o `CLAUDE.md` do projeto aponta o agente para tudo
o que ele lê sob demanda. Traduzir uma cópia localmente é como um projeto
acaba seguindo uma regra que o template aposentou duas versões atrás, sem nada dizendo isso. Se o
idioma que o projeto quer não estiver lá, ele é adicionado no template — o que é um custo real, e
que vale saber antes de a resposta ser dada: toda mudança normativa passa então a ser escrita em
todos os idiomas que o template carrega.

**Para quem o projeto é.** Não é público versus privado: o que decide o piso legal é de quem é o
dado processado e para qual fim. Três formatos, e eles não são pontos numa escala.

- **Uso pessoal** — uma pessoa construindo para si mesma, sobre os próprios dados, sem finalidade
  econômica. A LGPD coloca isso fora do seu escopo (Lei 13.709/2018, art. 4º, I, *"realizado por
  pessoa natural para fins exclusivamente particulares e não econômicos"*), e não há provedor de
  aplicação servindo terceiros para o Marco Civil alcançar. Registre isso como a resposta, e
  registre **o que encerraria isso**: abrir para outras pessoas, cobrar por isso, ou armazenar dado
  que pertence a mais alguém. Essa transição é a que ninguém percebe acontecendo, e é onde um
  projeto adquire obrigações para as quais nunca foi desenhado. Pergunte se o usuário quer regras
  de privacidade mesmo assim — muito projeto pessoal quer, por razões que nada têm a ver com a lei
  — e se não, registre a decisão **e o motivo dela**, para que o próximo leitor consiga ver que foi
  decidido e não esquecido.
- **Privado mas não pessoal** — interno a um time ou a uma empresa, ou guardando dado sobre
  funcionários, clientes ou usuários. Dentro do escopo. A exclusão acima é sobre pessoa natural
  agindo para si; não é sobre um sistema não estar publicado.
- **Público** — alcançável por gente fora do time: um site, uma API, um app, um repositório aberto
  a contribuição externa. Dentro do escopo, mais as obrigações que vêm de servir uma aplicação pela
  internet.

Para o segundo e o terceiro, resolva na inicialização: se algum dado pessoal é tocado, qual dele é
sensível, a finalidade e a base legal de cada uso, por quanto tempo é retido, como pedidos do
titular são respondidos, e quem é o controlador. **Se nenhum dado pessoal é processado, registre
isso** — é a resposta que mais poupa trabalho depois, e a que ninguém escreve. Para o terceiro, o
**Marco Civil da Internet (Lei 12.965/2014)** acrescenta termos de uso e política de privacidade
que sejam de fato alcançáveis, obrigações em torno da guarda de registros de acesso, e divulgação
apenas sob ordem judicial. Confirme os prazos de retenção vigentes contra a lei em vez de confiar
num número citado num documento como este; essa é a parte que muda.

Seja qual for a resposta, ela vai na SRS como um mapa de dados — que dado pessoal existe, por quê,
onde mora, quanto tempo fica — e as regras permanentes vão no `docs/RULES.md`. Política e termos são
arquivos do projeto, escritos no idioma de documentação escolhido acima.

**Sob qual licença o projeto está.** Pergunte, e aplique a resposta imediatamente em vez de deixar
para depois — `LICENSE` na raiz, o campo de licença de qualquer manifesto que o projeto tenha
(`package.json`, `Cargo.toml`, `pyproject.toml`), e a linha no `README.md` que nomeia ela. Os três,
ou o legível por máquina contradiz o arquivo e a ferramenta a jusante reporta o que encontrar
primeiro.

Três coisas tornam isso barato agora e caro depois.

- **Um repositório sem `LICENSE` não é permissivo por padrão, é fechado.** Na ausência de licença
  vale o direito autoral padrão: ninguém pode usar, copiar ou modificar. Publicar código assim é
  publicar algo que ninguém tem permissão de usar, o que raramente era a intenção. "Todos os
  direitos reservados" é uma resposta legítima — registre como uma, para que se leia como decisão.
- **Uma licença chega herdada, e herdar é uma escolha.** O template entrega `LICENSE` (MIT) e um
  projeto que o adota começa com esse arquivo no lugar. Confirme ou substitua; uma licença que
  ninguém escolheu é uma licença que outra pessoa escolheu.
- **Relicenciar depois precisa da concordância de todo mundo que contribuiu** sob os termos
  antigos. Enquanto o projeto é uma pessoa e um commit, mudar não custa nada.

Verifique o que as dependências permitem antes de prometer uma licença — uma dependência copyleft
restringe sob o que o projeto pode ser distribuído, e descobrir isso depois do lançamento é
descobrir por outra pessoa.

**O Cucumber executará os cenários de aceite Gherkin do projeto em arquivos `.feature`?** Pergunte
e registre a resposta na SRS como uma restrição da estratégia de testes:

- **Sim** — registre na SRS que Cucumber é o runner pretendido para os cenários de aceite Gherkin do
  projeto. Isso registra apenas a estratégia; não instala nem configura um runner. Uma task
  posterior precisa nomear o runner, os bindings de linguagem, as dependências e o job de CI, e ver o
  `.feature` exato falhar pelo comportamento ausente antes de dizer que ele está coberto.
  A task que configura o runner escreve `Cucumber messages command: <command>` na SRS, uma vez,
  nomeando um comando que imprime as mensagens do Cucumber sem executar os passos — no cucumber-js,
  `cucumber-js --dry-run --format message`. O `check-gherkin-steps` lê essa linha para agrupar os passos pela definição
  a que se ligam, que uma expressão regular ou um parâmetro pode esconder do texto deles.
- **Não** — registre na SRS que `.feature` continua documentação; os testes executáveis usam a suíte
  nativa do projeto.

Essa escolha trata da execução de cenários de aceite Gherkin, não de substituir testes unitários ou
de integração.

**Isto é andaime, não aconselhamento jurídico.** O trabalho é tornar as decisões explícitas e
registradas para que alguém qualificado tenha o que revisar. Nunca apresente texto de política
gerado como estando em conformidade, e diga com todas as letras que não foi revisado.

Além das oito perguntas, uma recomendação a fazer em voz alta: **construa para acessibilidade e
internacionalização desde a primeira tela, não como uma passada posterior.** Coloque em termos de
custo e não de virtude, porque é isso que é de fato verdade — as duas são quase de graça enquanto a
estrutura está sendo assentada e caras depois. i18n retroajustado significa caçar toda string
literal do código e achar as que foram montadas por concatenação. Acessibilidade retroajustada
significa refazer markup, ordem de foco e decisões de cor sobre as quais todo o resto já foi
construído.

O que isso significa no primeiro dia, concretamente:

- **Strings saem do código desde o primeiro commit** — um catálogo com chave por identificador, não
  literais para serem extraídas depois. Um único locale está ótimo; o ponto é a costura, não a
  tradução.
- **Datas, números e moeda são formatados por locale**, e fragmentos traduzidos nunca são
  concatenados em frases — ordem de palavras não é constante entre idiomas.
- **Markup semântico e controles reais antes de ARIA**, tudo alcançável por teclado, foco visível.
  ARIA remenda o que o HTML não consegue expressar; não substitui expressar.
- **Contraste e escala de texto moram nos design tokens**, decididos uma vez, em vez de por
  componente, onde derivam.
- **Um check na CI assim que houver o que checar.** A regra de baixo vale aqui também: uma intenção
  declarada sem teste é uma intenção declarada.

Dimensione honestamente. Uma CLI, uma biblioteca ou um serviço sem interface ainda tem mensagens
voltadas ao usuário, então a costura de i18n se aplica; a maior parte da lista de acessibilidade
não. Recomendar a coisa inteira para um projeto que não tem UI é ritual, e ritual é o que ensina as
pessoas a pular as partes que importavam.

É uma recomendação, não um gate. Se o usuário recusar, registre na SRS com o motivo, como todo o
resto aqui — uma omissão com motivo anexado pode ser revisitada; uma sem motivo parece descuido
para sempre.

Uma vez que as oito perguntas estão resolvidas, prossiga no modo escolhido para dentro da cadeia em
[Fluxo de trabalho](WORKFLOW.md): o grilling do termo de abertura primeiro — completo para um
projeto novo, os termos do engajamento para um de sustentação — depois a SRS, depois as convenções, depois as estórias.

**O grilling da SRS inclui a sua seção Segurança**, disposta no
[modelo de SRS](SRS-TEMPLATE.md), e ela passa pelo grilling como o resto em vez de ser preenchida.
Pergunte ao usuário, e anote as respostas nas palavras dele: o que tem valor neste sistema, quem o
quereria, e por qual entrada viria buscá-lo. Depois ofereça controles como uma lista de opções
contra esse modelo de ameaças — a forma que [Modos](MODES.md) dá a todo trade-off: o controle mais
simples que pode funcionar está sempre nela, e cada opção diz o seu custo e o que teria de ser
verdade para ela ser a certa — e o usuário escolhe. Por fim, pergunte o que é aceito: o que os
controles escolhidos deixam aberto, de propósito, e por quê. A SRS não passa pelo seu gate enquanto
faltar qualquer uma das três partes; o agente nomeia a parte que falta e não pede acordo até ela ser
escrita, ou até o usuário dizer numa frase que ela não tem nada.

**O `docs/CONVENTIONS.md` é proposto quando a SRS está acordada**, a partir do [modelo de
convenções](CONVENTIONS-TEMPLATE.md), e o desenvolvedor o acorda no seu próprio gate, como o
`docs/RULES.md`. Ele guarda como o código deste projeto é escrito — nomes e formatação, erros e
mensagens, comentários e testes, logs e dependências — cada convenção com o seu motivo, um arquivo
real que a segue e o que a garante. O agente escreve a proposta a partir da stack que a SRS escolheu
e do código que já existe, nunca de gosto: uma convenção que o código ainda não segue é proposta
como uma, e isso é dito. Nenhum épico é escrito antes de o desenvolvedor acordá-lo. Um épico
planejado antes é construído segundo o que o agente calhou de escolher, e toda estória depois dele
é ajustada a isso e não ao que foi acordado. Um projeto inicializado antes de este gate existir não
recebe o documento por suposição; como ele recebe um é um passo posterior, próprio.

Quando as convenções estão acordadas, o `.githooks/pre-commit` chama `check-conventions` pelo `PATH`,
assim como chama `check-md-size`. Se `check-conventions` estiver ausente, explique que o container dos agentes fornece o comando
e faça o hook falhar. Se a verificação falhar, devolva o código de saída ao Git.

**Quando as convenções estão acordadas, o `CLAUDE.md` do projeto importa `@docs/CONVENTIONS.md`**,
como importa o `docs/RULES.md`, então elas são lidas em toda sessão. É um import e não um link porque
as convenções valem para toda mudança que o agente escreve, não para a ocasional: um link é lido
quando alguém lembra, e uma convenção que o agente não leu é uma que ele não segue. Não antes de
acordadas: importar um rascunho faz ele valer antes de o desenvolvedor dizer sim.

**O `docs/ARCHITECTURE.md` é escrito quando o termo de abertura e a SRS estão acordados**, antes do
primeiro épico, a partir da [instrução de arquitetura](ARCHITECTURE.md). **Ele não é um gate**:
nada espera que ele seja acordado. Começa quase vazio — o que o termo de abertura e a SRS já dizem
sobre as fronteiras, as partes e os dados do sistema — e se mantém verdadeiro pela regra de que uma
task que muda a forma o atualiza no mesmo pull request. Uma seção que descreve uma intenção em vez
do sistema é o único jeito de ele dar errado; vazio é uma boa resposta enquanto algo ainda não
existe.

**O `docs/RULES.md` é escrito ao lado do `docs/CHARTER.md` e da SRS**, acordado nos mesmos gates.
Ele guarda as regras permanentes deste projeto — as que as respostas acima produzem, como a base
legal e como os dados dele são guardados — e nada herdado. Ele começa dizendo isso: as regras
herdadas estão em `~/.claude/rules`, carregadas sem import, e este arquivo guarda só as deste
projeto. O `CLAUDE.md` do projeto o importa, então ele é lido em toda sessão.

Pelo caminho, atualize os outros arquivos que pertencem ao projeto — `README.md`, `CLAUDE.md`,
`docs/OVERVIEW.md`, e a seleção de stacks em `.agent-container.stack.json` na raiz do repo — para
refletir as respostas. Os documentos herdados na imagem não são editados: uma regra que precisa mudar
é mudada onde a imagem é construída, e chega com a próxima.

## Encerrando a inicialização

**Remova a linha do `CLAUDE.md` que aponta para este arquivo.** É andaime para um momento que
acontece uma vez, e um checklist que fica depois de pronto é rerodado, discutido ou silenciosamente
ignorado — e o terceiro é o que se espalha para as seções em volta. Apagar essa linha é a operação
inteira; o arquivo em si pertence à imagem e não é editado.

Duas coisas têm que ser escritas no `CLAUDE.md` antes, porque são respostas permanentes e não
decisões de uma vez só, e o resto daquele arquivo as pressupõe:

- **O modo**, escrito como fato — "o trabalho aqui é Modo Navigator" — para que as descrições dos
  modos tenham contra o que ser lidas. Ele governa toda sessão, não só esta.
- **O idioma da documentação**, pelo mesmo motivo: todo arquivo escrito daqui para frente o herda,
  e uma linha que foi removida não pode ser relida. Ele também decide para qual pasta de idioma o
  `CLAUDE.md` aponta o agente.

Todo o resto já está registrado no termo de abertura, na SRS e no `docs/RULES.md`, que é o que torna
remover a linha seguro: as respostas sobrevivem às perguntas.
