# parrot

CLI único dos scanners da Pitaiya, para rodar na CI do cliente ou localmente. É o núcleo: os scanners ficam em repos próprios e são carregados por ele. Veja o [handoff](handoff/README.md) para escopo e decisões.

Estado: esqueleto inicial. Nenhum scanner foi implementado.

## Pré-requisitos

Ruby 3.4 ou superior e Bundler.

## Uso

```sh
bundle install
bundle exec ruby bin/parrot version
bundle exec ruby bin/parrot validate [CAMINHO]
bundle exec ruby bin/parrot scan debt      # ainda não implementado
bundle exec ruby bin/parrot scan critic    # ainda não implementado
```

`validate` localiza a configuração `debt_analyzer`: o arquivo `.pitaiya` (padrão) ou a seção `debt_analyzer` do `service.yaml`. Se ambos definirem, o `.pitaiya` vence e há um aviso.

## Verificação

```sh
bundle exec rake test
bundle exec rubocop
```
