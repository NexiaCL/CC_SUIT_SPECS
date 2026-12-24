# Glosario del plan POS

Published artifact: https://claude.ai/artifact/U1VzBvWAcUcs6h3un1ZnCd (private; version 1 was hand-written, later versions come from `build.py`).

| File | Role |
|---|---|
| `changes.json` | Static data per change: id, plain-language description, slug, lane, note of what is missing. Edit the note when it changes. |
| `in-progress.json` | Changes being worked on right now (`{id, by, since}`); they show as "En curso". |
| `template.html` | The page; `build.py` fills `/*DATA*/`, `/*RUNNING*/`, `/*STAMP*/`. |
| `build.py` | Counts `- [x]` and `- [ ]` in each change's `tasks.md` and writes `pos-plan-glosario.html`. |

Update rule: `docs/base-standards.md` section 8. Publish: Artifact tool with `file_path` = `pos-plan-glosario.html` and `url` = the link above.
