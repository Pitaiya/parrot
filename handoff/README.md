# Handoff do parrot

## Escopo

O `parrot` é o **núcleo** dos scanners da Pitaiya: o CLI, a imagem Docker e a descoberta de scanners. Os scanners são gems Ruby em repos próprios (`gem-debt-scanner`, e depois o de criticidade) e são carregados pelo núcleo. O `parrot` é a **única imagem Docker**. O `ms-database-scanner` não faz parte desta família.

O `parrot` não tem lógica de detecção. Ele lê a configuração, lista os arquivos rastreados, roda os scanners escolhidos, valida e completa cada finding, compara com o commit base de um PR e monta um relatório único.

## O que existe

- `parrot version`, `parrot validate [CAMINHO]`, `parrot scanners` e `parrot scan [CAMINHO] [--only ID...] [--output ARQUIVO] [--base COMMIT]`.
- `Parrot::Config::Loader`: localiza a seção `scanners` em `.parrot` (padrão) ou em `service.yaml`. Ela mapeia o id de cada scanner às configurações dele. Se ambos os arquivos a definirem, o `.parrot` vence e há um aviso, sem merge.
- `Parrot::Service`: lê `id`, `criticality` (`low`, `medium`, `high`, `critical`; padrão `medium`) e `dependencies` do `service.yaml`.
- `Parrot::Scanners`: descobre scanners por convenção de arquivo (`parrot/scanners/*.rb` nas gems instaladas e no load path) e recusa o que declara outra `API_VERSION`.
- `Parrot::Files`: lista os arquivos rastreados uma única vez, sem symlinks nem caminhos fora do checkout. Os scanners recebem essa lista em `context.files`.
- `Parrot::Finding`: valida o que o scanner devolve e acrescenta serviço, `fingerprint` e `source`. Repetições do mesmo check, caminho e `key` ganham a ordem de ocorrência no fingerprint.
- `Parrot::Envelope`: `repo`, `commit`, `ref`, `is_default_branch`, `pull_request` e `base_commit`, a partir do ambiente do GitHub Actions e do evento.
- `Parrot::Baseline`: lê o commit base num repositório temporário que só consulta os objetos do repo escaneado (`GIT_ALTERNATE_OBJECT_DIRECTORIES`). Se o commit não existir (checkout raso), busca com `git fetch --depth=1`. O `Runner` roda os scanners nos dois e marca cada finding como `new` ou `existing`, com a contagem de `resolved` em `comparison`.
- `Parrot::Runner`: junta tudo e devolve um único relatório (`schema_version` 1) com os `scanners` que rodaram.
- `Dockerfile`, `image/Gemfile` e `image/Gemfile.lock`, `action.yml`, `action/entrypoint.sh` e os workflows `ci.yml` e `image.yml`.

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
- A interface de plugin tem versão (`Parrot::Scanners::API_VERSION`). Mudar o `Context` ou o formato do finding exige subir a versão e atualizar os scanners.
- O `parrot` lista os arquivos rastreados e os entrega em `context.files`; nenhum scanner percorre o repositório por conta própria.
- A imagem é publicada a cada **release do GitHub** (não a cada tag nem a cada push na `main`), construída a partir do commit da tag, que precisa estar na `main`. As tags da imagem são `X.Y.Z` e, em release final, `X.Y`, `X` e `latest`.
- O build da imagem é congelado e reproduzível: `image/Gemfile.lock` fixa o commit de cada scanner.

## Restrições e pendências

- **A imagem não foi construída nem publicada.** O Dockerfile foi escrito, mas o daemon do Docker estava parado na máquina de desenvolvimento. O que foi verificado: `bundle install` com `image/Gemfile` e o `entrypoint.sh` rodando de ponta a ponta fora de contêiner. Falta um `docker build` de verdade.
- O namespace do Docker Hub (`pitaiya`) é uma suposição. Confirme o namespace e configure os secrets `DOCKERHUB_USERNAME` e `DOCKERHUB_TOKEN` antes do primeiro release; sem eles o job de publicação falha com uma mensagem clara e pode ser re-executado depois.
- O lock da imagem aponta um commit do `gem-debt-scanner`. Atualize-o (`bundle update gem-debt-scanner` com `BUNDLE_GEMFILE=image/Gemfile`) sempre que o scanner mudar e antes de cada release. Quando o scanner tiver releases, fixe por tag.
- Um release exige alinhar `lib/parrot/version.rb`, a imagem em `action.yml` e o `parrot` em `image/Gemfile.lock`. O `release_test.rb` falha se divergirem.
- Falta a entrega ao `ms-debt-manager` (HTTP com chave de API e OIDC do GitHub) e o resumo do job (`$GITHUB_STEP_SUMMARY`) como alternativa.
- O schema do `Finding` e o da configuração devem viver no repo `contracts` e ser validados pelo `parrot`. Hoje o formato está só no código.
- `kind: app` no `service.yaml` é a opção mais próxima do formato atual da Station (`service`, `worker`, `app`, `contracts`). Não há um tipo para CLI.

## Onde começar

`lib/parrot/cli.rb` define os comandos, `lib/parrot/runner.rb` o fluxo de um scan e `lib/parrot/scanners.rb` a descoberta. Os testes ficam em `test/`. Um scanner de exemplo para os testes está em `test/fixtures/scanners/`.
