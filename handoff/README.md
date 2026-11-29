# Handoff do parrot

## Escopo

O `parrot` é o **núcleo** dos scanners da Pitaiya: o CLI, a imagem Docker e a interface de plugin. Os scanners vivem em repos próprios (`gem-debt-scanner`, e depois o de criticidade) e são carregados pelo núcleo. O `ms-database-scanner` não faz parte desta família.

Hoje o repo tem apenas o esqueleto:

- `parrot version` e `parrot validate [CAMINHO]`.
- `Parrot::Config::Loader`: localiza a seção `debt_analyzer` em `.pitaiya` (padrão) ou em `service.yaml`. Se ambos a definirem, o `.pitaiya` vence e há um aviso, sem merge.
- `parrot scan debt` e `parrot scan critic` são stubs que falham com "not implemented yet".

## Decisões

- Configuração do cliente é **dado** (YAML), nunca código. O YAML é lido com `safe_load`, sem aliases nem classes arbitrárias.
- Os scanners **orquestram ferramentas existentes** (por exemplo OSV-Scanner) e normalizam a saída em `Finding`. Só o que usa contexto do serviço é código próprio.
- Os scanners **nunca escrevem no repo do cliente**. Só emitem findings.
- O job de CI **não falha por causa de findings**. Comentários em PR e bloqueio de merge vêm de uma integração do lado do servidor, configurada na web.
- Direção das dependências: scanners dependem do núcleo. O núcleo não depende dos scanners. A imagem instala o `parrot` e os scanners.

## Restrições e pendências

- O contrato do `Finding` e o schema da configuração devem viver no repo `contracts`. Ainda não existem lá.
- O mecanismo de carga de plugins ainda não foi desenhado.
- `kind: app` no `service.yaml` é a opção mais próxima do formato atual da Station (`service`, `worker`, `app`, `contracts`). Não há um tipo para CLI.
- O catálogo da Station ainda não tem o `parrot` nem o `gem-debt-scanner` renomeado.

## Onde começar

`lib/parrot/cli.rb` define os comandos e `lib/parrot/config.rb` a leitura da configuração. Os testes ficam em `test/`.
