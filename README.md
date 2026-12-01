# parrot

CLI único dos scanners da Pitaiya, para rodar na CI do cliente ou localmente. É o núcleo: os scanners são gems em repos próprios, descobertas e carregadas por ele. Veja o [handoff](handoff/README.md) para escopo e decisões.

Estado: o núcleo (descoberta, execução de vários scanners, relatório, envelope e comparação com o commit base) funciona, com o scanner [gem-debt-scanner](https://github.com/Pitaiya/gem-debt-scanner). A imagem e a Action ainda não foram publicadas.

## Pré-requisitos

Ruby 3.4 ou superior, Bundler e Git.

## Uso

```sh
bundle install
bundle exec ruby bin/parrot version
bundle exec ruby bin/parrot init [CAMINHO] [--only ID...] [--force]
bundle exec ruby bin/parrot validate [CAMINHO]
bundle exec ruby bin/parrot scanners
bundle exec ruby bin/parrot scan [CAMINHO] [--only ID...] [--output ARQUIVO] [--base COMMIT]
```

- `init` escreve um `.parrot` inicial com os scanners instalados (ou os de `--only`), cada um sem configurações, o que o habilita com os padrões. Não sobrescreve um `.parrot` existente sem `--force`, e avisa se o `service.yaml` também define `scanners`. Nada mais no repositório é alterado.
- `validate` localiza a configuração `scanners`: o arquivo `.parrot` (padrão) ou a seção `scanners` do `service.yaml`. Se ambos definirem, o `.parrot` vence e há um aviso.
- `scanners` lista os scanners instalados.
- `scan` roda os scanners escolhidos no repositório e imprime um único relatório JSON (ou grava em `--output`). O comando termina com sucesso mesmo com achados. O diretório precisa ser a raiz de um checkout Git.
- Quais scanners rodam: `--only` vence; sem ele, valem os listados em `scanners` na configuração; sem configuração, rodam todos os instalados.
- Com `--base`, o `scan` roda também no commit base e marca cada achado como `new` ou `existing`, além de contar os `resolved`. Em um PR do GitHub Actions o commit base vem do evento e não precisa ser informado. Se o checkout for raso e não tiver o commit base, o `parrot` o busca com `git fetch --depth=1`; se não conseguir, a comparação é pulada com um aviso. O commit base é lido num repositório temporário, que só consulta os objetos do seu repo.

## Configuração

A seção `scanners` vai no `.parrot` ou no `service.yaml` e mapeia o id de cada scanner às configurações dele. Listar um scanner sem configurações o habilita com os padrões:

```yaml
scanners:
  debt:
    checks:
      - type: overdue-debt
```

Com a seção, só os scanners listados rodam. Cada scanner recebe apenas a própria parte. Um id que não está instalado é um erro.

## Como um scanner se encaixa

Uma gem de scanner traz `parrot/scanners/<id>.rb` com um módulo em `Parrot::Scanners` que tem as constantes `ID` e `API_VERSION` e o método `call(context)`. O `parrot` descobre esses arquivos nas gems instaladas, sem lista fixa e sem dependência de código entre as gems e o `parrot`.

`API_VERSION` é a versão da interface de plugin (hoje `Parrot::Scanners::API_VERSION`, igual a 1). O `parrot` recusa o scanner que declara outra versão ou nenhuma, com uma mensagem clara.

`context` tem:

- `root`: a raiz do repo.
- `files`: os arquivos rastreados pelo Git, como uma lista de `Parrot::Files::Entry` com `path` (relativo à raiz) e `real_path` (absoluto). O `parrot` os lista uma vez e já descarta symlinks e caminhos que saem do checkout. Os scanners não percorrem o repositório por conta própria.
- `config`: a seção do scanner em `scanners` (ou `nil`).
- `today`: a data em UTC.

O scanner devolve uma lista de hashes com `check`, `severity` (`low`, `medium`, `high`, `critical`), `title`, `message`, `location` (`path` e `line`) e `key`, e opcionalmente `category` e `evidence`. O `parrot` valida, acrescenta `service_id`, `criticality`, `dependencies`, `fingerprint` e `source`, e monta o relatório.

O `fingerprint` não inclui o número da linha: usa serviço, scanner, check, caminho e `key`. Quando o mesmo check, caminho e `key` se repetem, as repetições entram no fingerprint pela ordem em que aparecem, e a primeira ocorrência mantém o fingerprint simples.

## Relatório

Além dos achados, o relatório traz `schema_version`, `scan_id`, `parrot_version`, `started_at`, `scanners` (os ids que rodaram), `service`, `warnings` e o envelope do run: `repo`, `commit`, `ref`, `is_default_branch`, `pull_request` e `base_commit`. Cada achado indica o scanner em `source`. No GitHub Actions o envelope vem do ambiente e do evento. Fora dele, só o `commit` é conhecido, quando o diretório é um checkout Git.

## Imagem, GitHub Action e release

O [Dockerfile](Dockerfile) instala o `parrot` e os scanners de [image/Gemfile](image/Gemfile), nas versões exatas de `image/Gemfile.lock`. O build é congelado: se o lock estiver desatualizado, ele falha em vez de resolver outra versão. Para atualizar um scanner, rode `BUNDLE_GEMFILE=image/Gemfile bundle update NOME-DA-GEM` e commite o lock.

A [Action](action.yml) executa a imagem `pitaiya/parrot` e tem as entradas `scanners` (separados por espaço ou vírgula; vazio segue a configuração), `directory` e `report`. Ela expõe o caminho do relatório.

O workflow [image.yml](.github/workflows/image.yml) publica a imagem no Docker Hub **quando um release do GitHub é publicado**. Ele constrói a partir do commit da tag do release, exige que esse commit esteja na `main` e que a tag seja `vX.Y.Z` igual a `Parrot::VERSION`. As tags da imagem são `X.Y.Z` sempre e, só em release final (não pré-release), também `X.Y`, `X` e `latest`. Ele precisa dos secrets `DOCKERHUB_USERNAME` e `DOCKERHUB_TOKEN` e usa o namespace da variável `DOCKERHUB_NAMESPACE` (padrão `pitaiya`).

Para lançar uma versão: ajuste `lib/parrot/version.rb`, a imagem em `action.yml` e a versão do `parrot` em `image/Gemfile.lock`, faça o merge na `main` e publique o release `vX.Y.Z`. O teste `test/parrot/release_test.rb` falha se essas peças divergirem.

## Verificação

```sh
bundle exec rake test
bundle exec rubocop
```
