# AGENTS.md — Ostov

Универсальный архитектурный гейт: типизированные отношения, решётка
вердиктов, сертификаты, отрицательные контроли.

## Команды

```sh
nix develop -c dune build --root .
nix develop -c dune runtest --root . --force
mathc run --changed
mathc map
mathc next
```

## Архитектура

- `lib/` — чистые типы и законы, без I/O; у каждого модуля `.mli`.
- `bin/` — CLI.
- `test/` — законы решётки и линты формы репозитория.
- `docs/` — архитектура и ADR; смена контракта — через ADR.
- `spec.json` — claims проекта; менять только через `mathc`, не руками.

## Перед изменением

Прочитай `PHILOSOPHY.md`, `AXIOMS.md` и ADR затронутого контракта.
Каноническая философия самостоятельна; архитектура её не заменяет.

## Практики и запреты

- Не добавлять параллельную модель вердикта или старую реализацию
  рядом с новой.
- Не ослаблять законы решётки: `unknown` не проходит, `refuted`
  поглощает.
- Не менять форму репозитория без ADR: `.mli` у модулей ядра
  обязательна.
- Не терять ошибки: кодеки строгие, версионированные.
- Не выдавать `holds` без свежести и доказанного контроля.
- После изменений: `git diff --check`, сборка, все тесты, фактический
  сценарий пользователя. Красные проверки останавливают commit.

<!-- math-coding:begin -->
## math-coding in this project

v0.1 fractal skeleton: typed verdict lattice and closed relation model

2 claim(s).

```sh
mathc run --changed # daily
mathc run # full gate
```

Verbs: mathc help mathc init mathc goal mathc add mathc run mathc map mathc next mathc context mathc waive mathc record mathc install mathc doctor mathc compact mathc adopt mathc import-adr mathc import-junit mathc authorize mathc approve mathc re-evaluate mathc review-source mathc review-decision mathc migrate mathc mcp mathc archive mathc bundle mathc amend mathc dormant mathc activate
<!-- math-coding:end -->
