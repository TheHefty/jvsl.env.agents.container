# Convenções: <projeto>

| | |
|---|---|
| **Status** | Rascunho |
| **Data** | AAAA-MM-DD |

Como o código é escrito neste projeto: as convenções que ele combinou, não as da linguagem nem as
de outra pessoa. Este arquivo mora em `docs/CONVENTIONS.md`. Ele é escrito na inicialização, depois
que a SRS é acordada e antes do primeiro épico — veja [Inicialização](INITIALIZATION.md) — e só muda
por uma task acordada no refinamento. O `CLAUDE.md` do projeto o importa, então ele governa toda
mudança que o agente escreve. O review mostra cada task contra ele.

**Uma convenção aqui é uma que o código já segue, ou vai seguir.** Cada uma nomeia um arquivo real
que a segue, para que quem lê a veja em vez de imaginá-la. Uma convenção que ninguém consegue
apontar é um desejo, e o lugar dela é um refinamento, não aqui.

**Toda convenção diz o que a segura**, na única forma que o `check-conventions` lê: um heading `### `
com o nome dela, depois quatro linhas, nesta ordem, com os nomes em inglês em toda língua:

- `**Rule:**` — o que se faz, em uma ou duas frases.
- `**Why:**` — o que dá errado sem ela. O motivo é o que permite saber quando a regra deixa de
  valer.
- `**Example:**` — um arquivo real que a segue, como `caminho:linha`.
- `**Held by:**` — o comando que a confere, entre crases, rodado da raiz do repositório. Uma regra
  de lint é nomeada com o comando que a roda: `` `npx eslint .` (regra no-console) ``. Ou
  `` `review only` ``, quando nada consegue conferi-la e é o review que a segura.

As seções abaixo são onde as convenções costumam cair. A que está sob cada uma é um exemplo, a ser
substituído pela do projeto ou removido com a sua seção; nenhuma delas é regra deste template.

## Nomes e formatação

### Arquivos têm o nome do que fazem

Um exemplo: substitua-o.

**Rule:** Um arquivo de código tem o nome da única coisa que faz, em kebab-case.
**Why:** Um nome que diz o que o arquivo faz é achado por busca; um que diz como ele é feito, não.
**Example:** `src/open/older-copy.ts:1`
**Held by:** `npx eslint .` (regra unicorn/filename-case)

## Erros e mensagens

### Um erro nomeia a própria causa

Um exemplo: substitua-o.

**Rule:** Um erro diz o que falhou, o que era esperado e o que fazer a respeito.
**Why:** Uma mensagem que só diz que falhou faz a próxima pessoa refazer o diagnóstico.
**Example:** `core/bin/bd.sh:40`
**Held by:** `review only`

## Comentários e testes

### Um teste fica ao lado do que exercita

Um exemplo: substitua-o.

**Rule:** Um teste é um arquivo `*.test.*` ao lado do código que ele dirige, e dirige o código real, não uma cópia.
**Why:** Um teste guardado em outro lugar se afasta do que testa, e um que copia a lógica prova a cópia.
**Example:** `core/bin/bd.test.sh:1`
**Held by:** `bash scripts/every-test-has-a-runner.test.sh`

## Logs e dependências

### Uma dependência é fixada

Um exemplo: substitua-o.

**Rule:** Toda dependência é fixada numa versão, e uma baixada, num digest.
**Why:** Uma dependência não fixada muda sob um build que não mudou nada.
**Example:** `package-lock.json:1`
**Held by:** `npm ci --dry-run`
