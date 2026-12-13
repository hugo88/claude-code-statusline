# claude-code-statusline

Wieloliniowa [statusline](https://code.claude.com/docs/en/statusline) do Claude Code: zajętość kontekstu, model i poziom myślenia, gałąź git, koszt i czas sesji oraz limity 5h i tygodniowy z odliczaniem do resetu.

*English summary below.*

## Jak wygląda

```
Context: [████████████░░░░░░░░░░░░░░░░░░] 168k (42%) | Model: Opus 5.5 | Thinking: high
⌐ jan.laptop/2026-10-09 | # main |  .../projekty/sklep
Session: 31m | Cost: $3.46 | Cache: warm 410k / cold 8k | TTL 1h: 42m
5h: 23.5% | Weekly: 61.0% | Weekly Reset: 2d 7hr 33m | 5h Reset: 2hr 1m
```

| Linia | Co pokazuje |
|---|---|
| 1 | Pasek kontekstu (szary, od 50% żółty, od 80% czerwony), zużyte tokeny i procent okna (`used_percentage` od Claude Code; `context_window_size` pomijamy, bo bywa fałszywe), model, poziom myślenia |
| 2 | `użytkownik.host/data`, gałąź git (albo skrót commita), dwa ostatnie człony katalogu |
| 3 | Czas sesji, koszt w USD; cache ostatniego wywołania API: `warm` = tokeny odczytane z cache, `cold` = tokeny do niego zapisane; `TTL` = ile zostało, zanim cache wygaśnie (pole `prompt_cache` z Claude Code), po czasie czerwone `expired` |
| 4 | Zużycie limitu 5h i tygodniowego, czas do resetu; każde okno pokazuje się tylko, gdy Claude Code je podaje, a bez limitów (np. klucz API) linia znika |

Gałąź git jest odświeżana co najwyżej co 5 s (cache w `/tmp/cc-git-<sesja>.cache`), więc statusline nie odpala gita przy każdym odświeżeniu.

### Wskaźnik nagrywania (opcjonalnie)

Gdy masz zainstalowany mod [recording-mode](https://github.com/hugo88/claude-code-recording-mode) i włączysz `/rec on` albo `/rec strict`, pierwsza linia zaczyna się od czerwonego `● REC ON` / `● REC STRICT`. Bez moda nic się nie pokazuje.

## Instalacja

Wymagania: `bash`, `jq`, `git`, `awk`; terminal z czcionką, która ma znaki `█` i `░`. Sprawdzone na Linuksie i WSL.

```sh
curl -fsSL https://raw.githubusercontent.com/hugo88/claude-code-statusline/main/statusline.sh -o ~/.claude/statusline.sh
```

W `~/.claude/settings.json`:

```json
{
  "statusLine": {
    "type": "command",
    "command": "bash ~/.claude/statusline.sh"
  }
}
```

Statusline odświeża się sama po zdarzeniach w sesji. Jeśli używasz wskaźnika REC i chcesz, żeby zmieniał się od razu po `/rec on`, dopisz `"refreshInterval": 2` (sekundy, minimum 1).

**Sprawdzenie bez uruchamiania Claude Code:**

```sh
echo '{"model":{"display_name":"Opus"},"context_window":{"used_percentage":42,"context_window_size":200000,"total_input_tokens":84000}}' | bash ~/.claude/statusline.sh
```

## Odinstalowanie

Usuń klucz `statusLine` z `~/.claude/settings.json` i plik `~/.claude/statusline.sh`.

---

## English

A four-line [status line](https://code.claude.com/docs/en/statusline) for Claude Code: context usage bar, model and effort level, git branch, session time and cost, prompt cache (warm = read, cold = written, time left before it expires), and the 5-hour and weekly rate limits with time to reset. With the [recording-mode](https://github.com/hugo88/claude-code-recording-mode) mod turned on, it shows a red `● REC` indicator. Labels are in English, comments and docs in Polish.

Install: download `statusline.sh` to `~/.claude/statusline.sh` (command above) and set `statusLine` in `~/.claude/settings.json` as shown. Needs `bash`, `jq`, `git` and `awk`.

## Licencja

MIT
