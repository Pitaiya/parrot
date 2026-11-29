# Handoff do parrot

## Escopo

O `parrot` é o **núcleo** dos scanners da Pitaiya: o CLI, a imagem Docker e a descoberta de scanners. Os scanners são gems Ruby em repos próprios (`gem-debt-scanner`, e depois o de criticidade) e são carregados pelo núcleo. O `parrot` é a **única imagem Docker**. O `ms-database-scanner` não faz parte desta família.

O `parrot` não tem lógica de detecção. Ele lê a configuração, roda o scanner, valida e completa cada finding, compara com o commit base de um PR e monta o relatório.

## O que existe

- `parrot version`, `parrot validate [CAMINHO]`, `parrot scanners` e `parrot scan ID [CAMINHO] [--output ARQUIVO] [--base COMMIT]`.
- `Parrot::Config::Loader`: localiza a seção `debt_analyzer` em `.parrot` (padrão) ou em `service.yaml`. Se ambos a definirem, o `.parrot` vence e há um aviso, sem merge.
- `Parrot::Service`: lê `id`, `criticality` (`low`, `medium`, `high`, `critical`; padrão `medium`) e `dependencies` do `service.yaml`.
- `Parrot::Scanners`: descobre scanners por convenção de arquivo (`parrot/scanners/*.rb` nas gems instaladas e no load path).
- `Parrot::Finding`: valida o que o scanner devolve e acrescenta serviço, `fingerprint` e `source`.
- `Parrot::Envelope`: `repo`, `commit`, `ref`, `is_default_branch`, `pull_request` e `base_commit`, a partir do ambiente do GitHub Actions e do evento.
- `Parrot::Baseline`: faz checkout do commit base num worktree temporário. O `Runner` roda o scanner nos dois e marca cada finding como `new` ou `existing`, com a contagem de `resolved` em `comparison`.
- `Parrot::Runner`: junta tudo e devolve o relatório (`schema_version` 1).
- `Dockerfile`, `image/Gemfile`, `action.yml`, `action/entrypoint.sh` e os workflows `ci.yml` e `image.yml`.

## Decisões

- Configuração do cliente é **dado** (YAML), nunca código. O YAML é lido com `safe_load`, sem aliases nem classes arbitrárias.
- Os scanners **orquestram ferramentas existentes** (por exemplo OSV-Scanner) e normalizam a saída. Só o que usa contexto do serviço é código próprio.
- Os scanners **nunca escrevem no repo do cliente**. Só emitem findings.
- O job de CI **não falha por causa de findings**. Comentários em PR e bloqueio de merge vêm de uma integração do lado do servidor, configurada na web.
- **Sem dependência de código** entre o `parrot` e as gems dos scanners. A fronteira é a convenção de arquivo e o formato do finding. A imagem instala o `parrot` e as gems no build.
- O `fingerprint` (SHA-256 de serviço, scanner, check, caminho e `key`) **não inclui o número da linha**.
- A comparação usa as mesmas informações de serviço e a mesma configuração do commit atual nos dois lados, para os fingerprints serem comparáveis.
- Namespace de scanners: `Parrot::Scanners::<Nome>`. Nunca `Gem::...`, que colide com o RubyGems.
- Só carregue gems de scanner de fontes confiáveis: o `parrot` executa o código delas ao descobri-las.
- O workflow de imagem roda só em tags `v*` e manualmente, porque o build depende do `main` do `gem-debt-scanner`.

## Restrições e pendências

- **A imagem não foi construída nem publicada.** O Dockerfile foi escrito, mas o daemon do Docker estava parado na máquina de desenvolvimento. O que foi verificado: `bundle install` com `image/Gemfile` e o `entrypoint.sh` rodando de ponta a ponta fora de contêiner. Falta um `docker build` de verdade.
- O namespace do Docker Hub (`pitaiya`) e o tag `0.1.0` da Action são suposições. Confirme o namespace e configure os secrets antes de criar uma tag.
- O `image/Gemfile` usa `branch: main` do `gem-debt-scanner`. Falta um `image/Gemfile.lock` para um build reproduzível e, depois, fixar por tag.
- Falta a entrega ao `ms-debt-manager` (HTTP com chave de API e OIDC do GitHub) e o resumo do job (`$GITHUB_STEP_SUMMARY`) como alternativa.
- O schema do `Finding` e o da configuração devem viver no repo `contracts` e ser validados pelo `parrot`. Hoje o formato está só no código.
- O `context.config` entrega só a seção `debt_analyzer`. O scanner de criticidade precisará da própria seção.
- `kind: app` no `service.yaml` é a opção mais próxima do formato atual da Station (`service`, `worker`, `app`, `contracts`). Não há um tipo para CLI.

## Onde começar

`lib/parrot/cli.rb` define os comandos, `lib/parrot/runner.rb` o fluxo de um scan e `lib/parrot/scanners.rb` a descoberta. Os testes ficam em `test/`. Um scanner de exemplo para os testes está em `test/fixtures/scanners/`.
