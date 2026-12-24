#!/usr/bin/env python3
"""Regenerate pos-plan-glosario.html from the tasks.md of every change in changes.json.

Usage: python3 build.py            (run from anywhere)
State per change: run (listed in in-progress.json), ok (at most 4 open tasks), warn, idle (0 done).
Publish the output with the Artifact tool using the URL in README.md.
"""
import datetime, json, os, re, sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..', '..', '..'))
CHANGES = os.path.join(ROOT, 'openspec', 'changes')


def tasks_path(slug):
    direct = os.path.join(CHANGES, slug, 'tasks.md')
    if os.path.exists(direct):
        return direct
    archived = sorted(p for p in os.listdir(os.path.join(CHANGES, 'archive')) if p.endswith(slug)) \
        if os.path.isdir(os.path.join(CHANGES, 'archive')) else []
    return os.path.join(CHANGES, 'archive', archived[-1], 'tasks.md') if archived else None


def count(path):
    text = open(path).read()
    return len(re.findall(r'^- \[x\]', text, re.M)), len(re.findall(r'^- \[ \]', text, re.M))


def main():
    rows = json.load(open(os.path.join(HERE, 'changes.json')))
    running = json.load(open(os.path.join(HERE, 'in-progress.json')))
    by_id = {r['id']: r for r in rows}
    run_ids = {i['id'] for i in running['items']}
    unknown = run_ids - set(by_id)
    if unknown:
        sys.exit(f'in-progress.json names ids that are not in changes.json: {sorted(unknown)}')
    for r in rows:
        path = tasks_path(r['slug'])
        if path is None:
            sys.exit(f"no tasks.md for {r['id']} ({r['slug']})")
        r['done'], r['open'] = count(path)
        r['state'] = 'run' if r['id'] in run_ids else 'ok' if r['open'] <= 4 else 'idle' if r['done'] == 0 else 'warn'
    live = [{'id': i['id'], 'what': by_id[i['id']]['what'], 'by': i.get('by', ''), 'since': i.get('since', '')}
            for i in running['items']]
    html = open(os.path.join(HERE, 'template.html')).read()
    html = html.replace('/*DATA*/', json.dumps(rows, ensure_ascii=False)) \
               .replace('/*RUNNING*/', json.dumps(live, ensure_ascii=False)) \
               .replace('/*STAMP*/', datetime.datetime.now().strftime('%Y-%m-%d %H:%M'))
    out = os.path.join(HERE, 'pos-plan-glosario.html')
    open(out, 'w').write(html)
    print(f'{out}: {len(rows)} changes, {len(live)} in progress')


if __name__ == '__main__':
    main()
