# parrot

CLI único dos scanners da Pitaiya, para rodar na CI do cliente ou localmente. É o núcleo: os scanners são gems em repos próprios, descobertas e carregadas por ele. Veja o [handoff](handoff/README.md) para escopo e decisões.

Estado: o núcleo (descoberta, execução e relatório) funciona. Nenhum scanner real foi portado ainda.

## Pré-requisitos

Ruby 3.4 ou superior e Bundler.

## Uso

```sh
bundle install
bundle exec ruby bin/parrot version
bundle exec ruby bin/parrot validate [CAMINHO]
bundle exec ruby bin/parrot scanners
bundle exec ruby bin/parrot scan ID [CAMINHO] [--output ARQUIVO]
```

- `validate` localiza a configuração `debt_analyzer`: o arquivo `.parrot` (padrão) ou a seção `debt_analyzer` do `service.yaml`. Se ambos definirem, o `.parrot` vence e há um aviso.
- `scanners` lista os scanners instalados.
- `scan` roda o scanner `ID` no repositório e imprime um relatório JSON (ou grava em `--output`). O comando termina com sucesso mesmo com findings.

## Como um scanner se encaixa

Uma gem de scanner traz `parrot/scanners/<id>.rb` com um módulo em `Parrot::Scanners` que tem uma constante `ID` e um método `call(context)`. O `parrot` descobre esses arquivos nas gems instaladas, sem lista fixa e sem dependência de código entre as gems e o `parrot`.

`context` tem `root` (raiz do repo), `config` (a seção `debt_analyzer`, ou `nil`) e `today` (data em UTC). O scanner devolve uma lista de hashes com `check`, `severity` (`low`, `medium`, `high`, `critical`), `title`, `message`, `location` (`path` e `line`) e `key`, e opcionalmente `category` e `evidence`. O `parrot` valida, acrescenta `service_id`, `criticality`, `dependencies`, `fingerprint` e `source`, e monta o relatório.

O `fingerprint` não inclui o número da linha: usa serviço, scanner, check, caminho e `key`.

## Verificação

```sh
bundle exec rake test
bundle exec rubocop
```
