<div align="center">
  <img src="assets/logo.svg" width="240" alt="love-antigravity">
  <p>O fluxo do love no Antigravity CLI.</p>
  <p><a href="README.md">English</a> · <a href="CHANGELOG.md">Changelog</a> · <a href="https://github.com/thdtr/love">love</a></p>
  <p>
    <a href="https://github.com/thdtr/love-antigravity/actions/workflows/ci.yml"><img src="https://github.com/thdtr/love-antigravity/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
    <a href="https://github.com/thdtr/love-antigravity/releases/latest"><img src="https://img.shields.io/github/v/release/thdtr/love-antigravity?include_prereleases" alt="Release"></a>
    <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue" alt="Licença"></a>
  </p>
</div>

O love-antigravity roda o fluxo do [love](https://github.com/thdtr/love) no [Antigravity CLI](https://antigravity.google/cli) (`agy`). Ele é feito só para o CLI. A IDE e o app desktop do Antigravity não são suportados.

Use quando a cota do Claude Code acabar. Os dois leem e escrevem os mesmos arquivos do projeto, então você para num e continua no outro.

## O que você precisa

- Linux
- Antigravity CLI, logado
- git, bash 5 e jq
- [GitHub CLI](https://cli.github.com/), logado com `gh auth login`
- [gitleaks](https://github.com/gitleaks/gitleaks), se quiser barrar senhas e chaves antes de cada commit
- Um projeto configurado pelo `/kickoff` do love 0.5.0 ou mais novo, no Claude Code

## Instalação

```sh
agy plugin install https://github.com/thdtr/love-antigravity/tree/main/plugins/love
```

Abra o `agy` num projeto configurado pelo love e rode `/love-kickoff`. Para atualizar, rode o mesmo comando de novo.

## Comandos

| Comando | O que faz |
|---|---|
| `/love-spec` | Sozinho, mostra a sua caixa de entrada. Com uma descrição ou `#42`, faz a entrevista e escreve a spec em `docs/specs/` |
| `/love-build` | Implementa a spec fatia por fatia, cada uma com um teste que falha primeiro e um commit |
| `/love-fix` | Acha a causa do bug antes de mexer no código |
| `/love-wrap` | Abre o pull request e espera o CI. Só faz o merge quando você mandar |
| `/love-kickoff` | Confere se a sua máquina e o projeto estão prontos e liga os git hooks do projeto neste clone. Não muda nenhum arquivo |

Os comandos começam com `love-` porque o Antigravity CLI dá a cada comando o nome da skill, sem o prefixo do plugin.

## Trocando de ferramenta

Faça o commit antes de trocar. A spec, com as fatias marcadas, e os commits são tudo o que a outra ferramenta precisa.

```text
claude  > /spec "o cliente pode salvar produtos numa lista de desejos"
agy     > /love-build wishlist
claude  > /build wishlist
claude  > /wrap
```

O último `/build` no Claude Code pula as fatias já marcadas na spec e faz a revisão final.

## O que muda em relação ao love

| love no Claude Code | love-antigravity |
|---|---|
| `/kickoff` configura o projeto | `/love-kickoff` só confere. Configure no Claude Code |
| Dois revisores no fim do `/build` | Ainda sem revisão. Rode `/build <slug>` no Claude Code |
| Perguntas com respostas para clicar e versões rápidas para comparar | Perguntas em texto, cada uma com uma resposta sugerida |
| Bots | Nenhum |

As verificações são as mesmas. Antes de cada commit elas rodam como git hooks do projeto, em `.githooks/`, então não dependem dos hooks do Antigravity, e no fim de cada resposta o plugin roda o mesmo gate rápido. O Antigravity deixa a ação passar quando um hook quebra, então os hooks do love-antigravity sempre devolvem uma decisão explícita, recusam `--no-verify` e qualquer mudança no `core.hooksPath`, e o CI roda o `gate.sh --all` antes de qualquer merge.

Os passos que só juntam informação rodam num script cada, os mesmos que o love usa no Claude Code: `doctor.sh`, `inbox.sh`, `pr-state.sh` e `ci-log.sh`.

## Licença

[MIT](LICENSE)
