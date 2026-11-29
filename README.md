# parrot

CLI único dos scanners da Pitaiya, para rodar na CI do cliente ou localmente. É o núcleo: os scanners são gems em repos próprios, descobertas e carregadas por ele. Veja o [handoff](handoff/README.md) para escopo e decisões.

Estado: o núcleo (descoberta, execução, relatório, envelope e comparação com o commit base) funciona, com o scanner [gem-debt-scanner](https://github.com/Pitaiya/gem-debt-scanner). A imagem e a Action ainda não foram publicadas.

## Pré-requisitos

Ruby 3.4 ou superior, Bundler e Git.

## Uso

```sh
bundle install
bundle exec ruby bin/parrot version
bundle exec ruby bin/parrot validate [CAMINHO]
bundle exec ruby bin/parrot scanners
bundle exec ruby bin/parrot scan ID [CAMINHO] [--output ARQUIVO] [--base COMMIT]
```

- `validate` localiza a configuração `debt_analyzer`: o arquivo `.parrot` (padrão) ou a seção `debt_analyzer` do `service.yaml`. Se ambos definirem, o `.parrot` vence e há um aviso.
- `scanners` lista os scanners instalados.
- `scan` roda o scanner `ID` no repositório e imprime um relatório JSON (ou grava em `--output`). O comando termina com sucesso mesmo com achados.
- Com `--base`, o `scan` roda também no commit base (num worktree temporário) e marca cada achado como `new` ou `existing`, além de contar os `resolved`. Em um PR do GitHub Actions o commit base vem do evento e não precisa ser informado. O checkout precisa ter o histórico: use `fetch-depth: 0`. Se o commit base não existir, a comparação é pulada com um aviso.

## Como um scanner se encaixa

Uma gem de scanner traz `parrot/scanners/<id>.rb` com um módulo em `Parrot::Scanners` que tem uma constante `ID` e um método `call(context)`. O `parrot` descobre esses arquivos nas gems instaladas, sem lista fixa e sem dependência de código entre as gems e o `parrot`.

`context` tem `root` (raiz do repo), `config` (a seção `debt_analyzer`, ou `nil`) e `today` (data em UTC). O scanner devolve uma lista de hashes com `check`, `severity` (`low`, `medium`, `high`, `critical`), `title`, `message`, `location` (`path` e `line`) e `key`, e opcionalmente `category` e `evidence`. O `parrot` valida, acrescenta `service_id`, `criticality`, `dependencies`, `fingerprint` e `source`, e monta o relatório.

O `fingerprint` não inclui o número da linha: usa serviço, scanner, check, caminho e `key`.

## Relatório

Além dos achados, o relatório traz `schema_version`, `scan_id`, `parrot_version`, `started_at`, `scanner`, `service`, `warnings` e o envelope do run: `repo`, `commit`, `ref`, `is_default_branch`, `pull_request` e `base_commit`. No GitHub Actions o envelope vem do ambiente e do evento. Fora dele, só o `commit` é conhecido, quando o diretório é um checkout Git.

## Imagem e GitHub Action

O [Dockerfile](Dockerfile) instala o `parrot` e os scanners listados em [image/Gemfile](image/Gemfile). O build aceita `GEM_DEBT_SCANNER_REF` para fixar a branch, a tag ou o commit do scanner. A [Action](action.yml) executa a imagem `pitaiya/parrot` e expõe o caminho do relatório. O workflow [image.yml](.github/workflows/image.yml) publica a imagem no Docker Hub quando uma tag `v*` é enviada e precisa dos secrets `DOCKERHUB_USERNAME` e `DOCKERHUB_TOKEN`.

## Verificação

```sh
bundle exec rake test
bundle exec rubocop
```
