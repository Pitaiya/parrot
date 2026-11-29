# Handoff do parrot

## Escopo

O `parrot` é o **núcleo** dos scanners da Pitaiya: o CLI, a imagem Docker e a descoberta de scanners. Os scanners são gems Ruby em repos próprios (`gem-debt-scanner`, e depois o de criticidade) e são carregados pelo núcleo. O `parrot` é a **única imagem Docker**. O `ms-database-scanner` não faz parte desta família.

O `parrot` não tem lógica de detecção. Ele lê a configuração, roda o scanner, valida e completa cada finding e monta o relatório.

## O que existe

- `parrot version`, `parrot validate [CAMINHO]`, `parrot scanners` e `parrot scan ID [CAMINHO] [--output ARQUIVO]`.
- `Parrot::Config::Loader`: localiza a seção `debt_analyzer` em `.parrot` (padrão) ou em `service.yaml`. Se ambos a definirem, o `.parrot` vence e há um aviso, sem merge.
- `Parrot::Service`: lê `id`, `criticality` (`low`, `medium`, `high`, `critical`; padrão `medium`) e `dependencies` do `service.yaml`.
- `Parrot::Scanners`: descobre scanners por convenção de arquivo (`parrot/scanners/*.rb` nas gems instaladas e no load path).
- `Parrot::Finding`: valida o que o scanner devolve e acrescenta serviço, `fingerprint` e `source`.
- `Parrot::Runner`: junta tudo e devolve o relatório (`schema_version` 1).

## Decisões

- Configuração do cliente é **dado** (YAML), nunca código. O YAML é lido com `safe_load`, sem aliases nem classes arbitrárias.
- Os scanners **orquestram ferramentas existentes** (por exemplo OSV-Scanner) e normalizam a saída. Só o que usa contexto do serviço é código próprio.
- Os scanners **nunca escrevem no repo do cliente**. Só emitem findings.
- O job de CI **não falha por causa de findings**. Comentários em PR e bloqueio de merge vêm de uma integração do lado do servidor, configurada na web.
- **Sem dependência de código** entre o `parrot` e as gems dos scanners. A fronteira é a convenção de arquivo e o formato do finding. A imagem instala o `parrot` e as gems no build.
- O `fingerprint` (SHA-256 de serviço, scanner, check, caminho e `key`) **não inclui o número da linha**.
- Namespace de scanners: `Parrot::Scanners::<Nome>`. Nunca `Gem::...`, que colide com o RubyGems.
- Só carregue gems de scanner de fontes confiáveis: o `parrot` executa o código delas ao descobri-las.

## Restrições e pendências

- O schema do `Finding` e o da configuração devem viver no repo `contracts` e ser validados pelo `parrot`. Hoje o formato está só no código.
- Falta o envelope de PR: `commit`, `ref`, `is_default_branch`, `pull_request`, `base_commit` e `status` (`new` ou `existing`, pela comparação com o commit base).
- Falta a entrega ao `ms-debt-manager` (HTTP com chave de API e OIDC do GitHub) e o resumo do job como alternativa.
- O `context.config` entrega só a seção `debt_analyzer`. O scanner de criticidade precisará da própria seção.
- Falta o `Dockerfile` e a GitHub Action.
- `kind: app` no `service.yaml` é a opção mais próxima do formato atual da Station (`service`, `worker`, `app`, `contracts`). Não há um tipo para CLI.
- O catálogo da Station ainda não tem o `parrot` nem o `gem-debt-scanner` renomeado.

## Onde começar

`lib/parrot/cli.rb` define os comandos, `lib/parrot/runner.rb` o fluxo de um scan e `lib/parrot/scanners.rb` a descoberta. Os testes ficam em `test/`. Um scanner de exemplo para os testes está em `test/fixtures/scanners/`.
