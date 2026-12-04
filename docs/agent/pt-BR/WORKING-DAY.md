# O dia de trabalho

Como corre um dia de trabalho com o agente, num projeto que tem rastreador. Agentes escrevem a maior
parte do código; as decisões ficam com o desenvolvedor, e o que o agente descobre no caminho precisa
voltar para ele em vez de ficar em commits e documentos. Quatro cerimônias são esse caminho de volta.

Elas vêm no plugin `agent-container` da imagem, que o wrapper do `claude` carrega, então todo projeto
as tem sem instalar nada. O que vale em todo turno também está nas [Regras](RULES.md), em *O dia de
trabalho*; isto é o resto, lido quando é o assunto.

Caminhos fora desta pasta são escritos como código, não como links, pelo motivo dado nas
[Regras](RULES.md).

## O dia

| Cerimônia | Skill | Quando | O que deixa |
|---|---|---|---|
| Planning | `agent-container:planning` | início do dia | as tasks acordadas do dia, cada uma com seu critério de pronto, reivindicadas em nome do desenvolvedor |
| Review | `agent-container:review` | fim do dia, primeiro | cada task aceita nas palavras do próprio desenvolvedor, ou reaberta com o que falta |
| Retro | `agent-container:retro` | fim do dia, segundo | a entrada do dia no diário |
| Refinement | `agent-container:refine` | fim do dia, por último | as próximas stories e tasks, propostas e acordadas |

**As cerimônias são o calendário da cadeia, não um atalho em volta dela.** Todo elo da cadeia do
[Workflow](WORKFLOW.md) continua acordado antes de ser escrito. O refinement é onde stories e tasks
são propostas e acordadas, e o planning só pega o que foi acordado. Um item que chega cru num planning
volta para o refinement em vez de ser construído naquele dia. Uma dívida é planejada do mesmo jeito: a sua correção
vira tasks dentro dela no refinement, e o planning oferece essas.

**Uma story cujo texto de passo significa outra coisa em outro lugar não é proposta nem acordada.**
O refinement confere os cenários de cada story contra os de todas as stories do rastreador, as
fechadas incluídas, e um texto usado como pré-condição numa e como resultado noutra é recusado,
nomeando as duas. Resolve-se reescrevendo o passo; nada o deixa passar.

Cada cerimônia roda `needs-tracker` primeiro e para, numa linha dizendo como ligar o rastreador, num
projeto cujo manifest não diz `"beads": true`.

## O planning

Num projeto que tem rastreador, o planning o lê com `planning-brief`, que mostra o que está em andamento, o que está bloqueado e
pelo quê, o que está pronto, e o que a entrada de ontem no diário deixou em aberto. Ela propõe uma
lista curta. **O desenvolvedor escolhe**, e nada fica em andamento antes de ele confirmar.

`planning-check` fica entre a escolha e a reivindicação. Ele só deixa passar uma task acordada, aberta,
sem bloqueio aberto e com critério de pronto. **O critério de pronto de uma task é o seu
`acceptance_criteria`.** Quando falta, o planning pergunta ao desenvolvedor e grava a resposta dele com
`bd update <id> --acceptance`. Ela nunca escreve um por conta própria. A reivindicação é
`bd update <id> --claim --actor "<name>"`, em nome do desenvolvedor, tirado de `git config user.name`.
Dentro do sandbox o bd gravaria `unknown`.

**Uma task sob uma story sob um epic sai da branch da sua story.** O brief a nomeia,
`story/<epic>/<story>`, a partir dos títulos do tracker transformados em slug, e depois do claim o
`planning-branches` cria `epic/<epic>` a partir da branch padrão e a da story a partir dela, só quando
não existem nem localmente nem no remoto, sem trocar a branch do desenvolvedor. Uma branch de epic que existe aqui e no origin dá à story a
mais nova das duas: a do origin quando a local está atrás, a local quando está à frente, cada uma
dita; divergentes, nada é criado e os dois commits são nomeados. Ele só as envia com
`--push`, com a palavra do desenvolvedor. Uma task fora de um epic sai da branch padrão, como antes.

O planning não escreve código.

## O bloco do fim do dia

Review, retro e refinement rodam juntos no fim do dia, nessa ordem, em trinta a quarenta e cinco
minutos. O review fecha o que foi feito, a retro transforma isso no que o desenvolvedor quer
aprender, e o
refinement prepara o que vem depois.

## Pronto é mostrado

**Testes passando são necessários e não bastam: uma task está pronta quando o desenvolvedor diz
que está, sobre o que foi mostrado.** O review mostra cada task contra o seu critério — os
arquivos, os testes, o comportamento — e diz claramente onde ela fica aquém. O desenvolvedor
decide: a aceitação vai na palavra dele, com um comentário só se ele der, e o `review-accept` guarda
esse comentário literalmente nas notas da task. Quando pedir, o agente percorre a mudança com ele.

**Aceitar não é fazer merge.** Uma task aceita fecha quando o seu pull request entra, o que o
`review-settle` confere com o `gh`. Um pull request aberto, fechado sem merge, ou ausente deixa a task
aberta, e o motivo é dito. Um `gh` que não consegue responder nunca é lido como merge. Uma task que
não faz merge de nada por natureza — um spike, um diagnóstico — é aceita com
`review-accept --no-pr`, com a palavra do desenvolvedor de que ela não tem pull request; ganha o
rótulo `no-pr`, e o `review-settle` a fecha na hora, com um motivo dizendo que foi aceita sem pull
request. Sem essa palavra, um pull request ausente continua lido como esquecido, e a task espera. Uma task sob
um epic faz merge na branch da sua story, e fecha com esse merge; o fechamento diz em qual branch.
Quando todas as tasks de uma story estão aceitas e a branch dela existe, aqui ou no origin, o
`review-list` diz que a branch da story está pronta para o merge na do seu epic, por um pull request
aberto com a palavra do desenvolvedor. Uma story com todas as tasks aceitas mas sem branch — o
trabalho dela foi para a branch padrão — é nomeada numa linha própria, como aguardando verificação,
e não é oferecida ao seu epic. O
Quando o projeto tem `docs/CONVENTIONS.md`, a review roda `check-conventions` uma vez a partir
da raiz do projeto e mostra o resultado junto das tasks. Se o comando estiver ausente ou a
verificação falhar, a review informa o resultado e continua. O desenvolvedor decide se reabre
uma task.

**A review mostra cada task contra as convenções do projeto** além do critério dela, quando o
projeto tem `docs/CONVENTIONS.md`. Ela nomeia cada convenção da qual a mudança se afasta, e onde. O
desenvolvedor decide: aceita mesmo assim, com a exceção nas palavras dele na nota de aceite, ou
reabre com a convenção como o que falta. O agente não bloqueia nada; nomear o afastamento é toda a
parte dele. Um projeto sem `docs/CONVENTIONS.md` é revisado como antes, e a review diz uma vez que
não há convenções contra as quais conferir.

**Uma convenção só muda por uma task acordada no refinement**, proposta sob uma estória ou um
débito como qualquer outra mudança. O critério dela nomeia a convenção e o que ela vira, e o
`docs/CONVENTIONS.md` muda no pull request dessa task, depois de o desenvolvedor acordá-la.

`review-reopen` guarda o que falta. Uma task que não vai ser feita é descartada com o sim do
desenvolvedor pelo `review-drop`, que diz por quê; o próprio `bd` recusa fechar uma task que o
review não deixou passar.

**Uma story ou uma dívida é verificada ao vivo, e os relatórios podem dizer isso.** No refinamento,
aquela cujo cenário passou, todos eles, em todo projeto em que foi pedida, na release do pedido mais
recente daquele projeto, como a skill `verify` relatou lá, é fechada pela agenda via `refine-verify`,
com os relatórios citados como motivo. Qualquer coisa aquém disso — uma falha, um cenário não
aplicável, um projeto que não relatou — é listada com o que falta, e só fecha com o sim do
desenvolvedor.

## O diário

A retro **nunca é pulada**. Num dia curto ela é curta, mas roda. O agente relata quatro coisas: o
que descobriu, com como achou cada uma e por que importa; o que o surpreendeu; o que deu errado; e
tudo o que decidiu sozinho. O desenvolvedor escreve ou aprova a linha sobre o que quer aprender — ela
olha para o futuro, e o planning seguinte a traz de volta. O agente
nunca escreve essa linha por conta própria.

**O diário é do desenvolvedor, não do projeto.** O rastreador viaja com o remoto do projeto, que pode
ser público, então a entrada do dia nunca vai para lá. Ela vai para um repositório privado do
desenvolvedor, nomeado uma vez em `~/.claude/agent-container/journal.json` como
`{"repository": "<owner>/<repo>"}`, como um arquivo por dia em `<project>/<day>.md`. Um repositório
público é recusado: a entrada espera em vez de ir para onde qualquer um a lê. O dia é a data local,
então uma retro feita tarde da noite pertence àquele dia, e uma segunda retro no mesmo dia reescreve
o arquivo daquele dia. **Uma retro feita antes das 04:00 pertence ao dia anterior**: ela fecha o
trabalho do dia que acabou de terminar, e o planning daquela manhã a procura lá. O `retro-gather`
junta o trabalho desse dia e o `journal-write` diz qual dia a entrada recebe.

O fluxo de configuração de Create, Configure e Open pergunta por esse repositório quando o projeto
usa Beads. O repositório atual aparece como valor inicial; limpe-o para usar a caixa de saída. Uma
URL do GitHub ou `owner/repo` é normalizada para `owner/repo`. Em WSL, a configuração é escrita no
home do usuário da distro, que o container monta.

`journal-write` primeiro guarda a entrada na caixa de saída, `~/.claude/agent-container/journal-outbox/`,
no disco do host para que sobreviva a um rebuild, e `journal-flush` a envia pela API do GitHub com o
próprio `gh` do sandbox. Ela só sai da caixa de saída depois que o GitHub a confirma. Offline, sem
repositório nomeado, ou com um que a recusa, a entrada espera e a retro diz por quê; a próxima retro
ou o próximo planning a envia. O planning lê a entrada de ontem do repositório e da caixa de saída, e
diz quando uma ainda não foi enviada.

Entradas que um rastreador guarda de antes de o diário mudar de lugar são movidas com
`journal-move`, com o sim do desenvolvedor: cada uma é copiada, lida de volta, e só então apagada. O
histórico do rastreador ainda as guarda, porque apagar não reescreve `refs/dolt/data`.

As seções, nesta ordem e com estes nomes exatos, porque o planning e a skill de estudo as leem:

```
## Discovered
### <one discovery>
How it was found: …
Why it matters: …
Blog candidate: yes | no
## Surprised
## Went wrong
## Decided alone
## What I want to learn
## Left open
## Links
```

`journal-write` recusa uma entrada sem "What I want to learn", ou com "Decided alone" vazio; essa seção diz
"Nothing." quando não houve nada. Uma entrada escrita ainda com o título antigo, "What I
learned", é aceita como foi escrita. `Blog candidate: yes` marca uma descoberta sobre a qual o
desenvolvedor escolheu escrever, e a skill de estudo a lista como tópico.
Quando o último dia com trabalho não tem entrada, o planning seguinte diz que a retro foi pulada.

## O que uma task registra

Num projeto que tem rastreador, uma task registra três coisas.

- **O seu critério de pronto**, em `acceptance_criteria`, escrito no refinement.
- **O seu pull request**, registrado quando o pull request é aberto, com
  `bd update <id> --set-metadata pr=<n>`. O review o lê para mostrar o que mudou e para fechar a task
  quando ele entra. É metadado, não `external_ref`, que guarda de onde um item veio, como `gh-154`
  para uma dívida aberta como issue do GitHub. Uma dívida corrigida por um pull request tem os dois.
- **A sua aceitação**, nas palavras do desenvolvedor, nas suas notas.

## Onde não se aplica

Um projeto sem rastreador não tem cerimônias. As skills estão na sua imagem e recusam numa linha. O
seu trabalho segue o [Workflow](WORKFLOW.md) como antes.
