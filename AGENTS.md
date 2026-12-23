# Project memory

## API fixtures & liveness check

- Saved live API responses for development and contract checks are in `api-fixtures/`
  (`manifest.json`, `responses/*.json`, `liveness_check.py`, `README.md`), captured 2026-12-23.
- Prefer `api-fixtures/responses/` (or the test bundle's `Threads.json` / `ThreadContent.json`,
  refreshed from those fixtures) over hitting live hosts in tests and local development.
- Before releases, run the liveness check (needs network):
  `python3 api-fixtures/liveness_check.py`.
  `--refresh` recaptures fixtures and updates the manifest; `--only NAME` narrows the run.
  Critical failures return non-zero; optional legacy/rotating endpoints only warn.
- Never commit real cookies/tokens. `nmbxd1.com` invalidates synthetic `userhash` cookies with
  `set-cookie: userhash=deleted`, which is not an outage.
- Details, endpoint list and caveats: `api-fixtures/README.md`.

## UI uplift build review loop

- Screenshot review artifacts, the side-by-side report and the running worker/fix memory live in
  `ui-uplift/build-review-2026-12-23/` (`REPORT.md`, `index.html`, `MEMORY.md`).
- Re-capture playbook (temporary in-app tour harness in `/tmp/civ-tour` + host watcher
  `/tmp/civ-tour-host.sh`, mock rendering via headless Chrome) is recorded in `MEMORY.md`.
