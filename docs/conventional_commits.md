# Conventional Commits: памятка

## Формат

```
<тип>(<область>): <описание>

<тело: зачем и почему, необязательно>

<футер: Closes #12, BREAKING CHANGE: ...>
```

Область необязательна.

## Типы

| Тип | Когда | Пример |
|---|---|---|
| `feat` | новая функция | `feat(layers): add Dropout` |
| `fix` | исправление бага | `fix(softmax): prevent overflow` |
| `docs` | только документация | `docs: update README` |
| `style` | форматирование, логика не меняется | `style: format with black` |
| `refactor` | переделка кода без новых функций и фиксов | `refactor: extract forward pass` |
| `perf` | ускорение | `perf: vectorize loss` |
| `test` | тесты | `test: add BatchNorm tests` |
| `build` | сборка, зависимости | `build: bump numpy` |
| `ci` | настройки CI | `ci: add lint job` |
| `chore` | прочая рутина | `chore: update .gitignore` |
| `revert` | откат | `revert: feat(layers): add Dropout` |

## Правила заголовка

- Повелительное наклонение: `add`, а не `added` или `adds`.
- Коротко, примерно до 50 символов (максимум 72).
- Без точки в конце, после двоеточия пробел.
- Один коммит = одно логическое изменение.
- Язык (английский или русский) один на весь проект.

## Ломающие изменения

`!` после типа или футер `BREAKING CHANGE:`.

```
feat(api)!: rename forward() to __call__()

BREAKING CHANGE: forward() is removed
```

## Команды

```bash
git add -p                      # добавить изменения по кускам
git commit -m "fix: ..."        # только заголовок
git commit                      # редактор: заголовок + тело
git commit --amend              # поправить последний (до push)
```

## Проверка себя

Заголовок должен продолжать фразу: *If applied, this commit will...* **add Dropout layer**.
