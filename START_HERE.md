# beeb-port-kit: start here

A starter kit for porting games (C64, CPC, arcade) to the BBC Micro with a coding agent: the playbook (PORTING.md), measured facts, agent skills, shared 6502 and Python libraries, and a template project. Docs/library, distilled from the Paradroid, edge-beeb, 1942, Stryker's Run, CPC (Isometrikum, Square Roots) and phX ports.

| | |
|---|---|
| GitHub | https://github.com/kieranhj/beeb-port-kit (public) |
| Local path | D:\beeb\mine\beeb-port-kit (moved from OneDrive\BEEB\Repos\beeb-port-kit in the 2026-11 tidy) |
| Branch | master (the only branch) |
| Last commit | 2026-11-27: the docs pass, the private links dropped, jsbeeb-mcp 4.7.0 pinned |

## What's in here
- `PORTING.md`: the playbook. `docs\`: measured facts and rules (e.g. toolchain-baron.md, build-portability.md).
- `skills\`: agent skills (beeb-start-port, beeb-micro-grind, beeb-measure-fact, beeb-cpc-reference, ...); `skills\README.md` lists them.
- `lib\`: shared 6502 code (loaders, ZX0/ZX02/Shrinkler depackers, IRQ, AY->SN, SWRAM probe, sfx); `lib\test\` benches.
- `py\`: the `beeb_port_kit` Python package (pyproject.toml), examples and tests.
- `template\`: a starting project with `build.ps1` (Windows) and a POSIX-only `Makefile`.

## Build and run
- `make`: prints that the kit has nothing to build at the top level (Makefile added 2026-11-22).
- `make template`: runs `template\build.ps1` -> `template\build\game.ssd` (Baron and zx02 from `template\bin\`, via the gitignored `template\local.ps1`). Works. `template\build.ps1 -Run` launches b2.
- Typing `make` inside `template\` does not work on Windows: its Makefile is `.POSIX:` and needs `sh`.
- Python: `pip install -e py` (Pillow; `[arcade]` extra for z80/numpy); tests under `py\tests\`.

## Local changes
- 2026-11-22: `template\local.ps1` (gitignored, this machine only) `B2` changed to `D:\tools\beeb\b2\b2\b2.exe`.
- Stale default paths still in tracked code (not changed): `py\tests\paths.py`, `py\tests\test_ay2sn.py`, `test_mame_orient.py`, `test_mame_romset.py`, `test_mame_z80sub.py`, `lib\test\bench\bench_depack.py` and `py\examples\make_disc_example.py` default to `C:\Users\khcon\OneDrive\BEEB\...` (repos are now under `D:\beeb\mine\`, exes under `D:\tools\beeb\Bin\`; OneDrive\Dev\path-references.csv lists each). Set the environment variables `py\README.md` names to run the cross-checks. Other repos' CLAUDE.md files also point at the kit's old OneDrive path.
- `py\tests\test_baron_dbg.py` `TemplateTest` has errored since the move to D: (`ValueError: path is on mount 'C:', start on mount 'D:'`): it writes into a temp folder on C:, and `baron_dbg.py` takes a path relative to the template on D:. The other 212 tests pass (2026-11-27, with the env vars set and `ZX02_EXE` = the template's own `bin\zx02.exe`; `D:\tools\beeb\Bin\zx02.exe` fails `test_music_pipeline`).
- pytest is not installed; from `py\`, `python -m unittest discover -s tests` runs the tests.

## Status and next steps
- Active: the latest merges (2026-11-14 and 2026-11-18) added what the CPC demo ports (Isometrikum, Square Roots) and the phX port taught, phX's tools and three new skills. Since then only path fixes and this file. Ports since phX (space-trip-beeb, push-beeb, linear-roto) have not been distilled into the kit.
- A docs pass on 2026-11-27 (branch `docs-pass-2026-11-27`) brought the indexes and paths up to date. Left open, because each is code, not a document:
  - comments that cite `py/<module>.py` where the module is `py/beeb_port_kit/<module>.py`: `lib/loader.6502`, `lib/zx02depack.6502`, `lib/zx0depack.6502`, `py/beeb_port_kit/dfs.py` (its header, and `compress()`'s "one-line fix", now v3 unmodified); `lib/unshrinkler.6502` and `lib/ay2sn_tables.6502` cite `tools/` for `template/tools/`; `py/beeb_port_kit/__init__.py`'s module list lacks `sfx50`, `baron_dbg`, `beebasm_dataflow`
  - `lib/ay2sn.6502` and `lib/unshrinkler.6502` have no kit runtime test, and their headers do not say so (lib/README's rule)
  - `py/tests/paths.py` and the other test defaults above; `test_baron_dbg`'s cross-drive error
  - beebgame is at `D:\beeb\third-party\beebgame`, which `template/tools/analyse.py`'s relative fallbacks do not reach: set `$BEEBGAME`
- 2026-11-27, after the pass: the links into 1942-beeb (a private repository) became plain citations, the game's name linking to its release page; the jsbeeb pin moved to `jsbeeb-mcp@4.7.0` (jsbeeb 2.28.0), the template's suite and the lib tests passing on both (`template\docs\layer-0-toolchain.md`); the merged `phx-tools` and `takeaways-phx` branches deleted from origin.
- No PLAN/TODO at the top level; `template\PLAN.md` and `template\BUGS.md` are the template's own.

## See also
- README.md, PORTING.md, skills\README.md, lib\README.md, py\README.md.
- Repos under D:\beeb\mine that point at the kit (CLAUDE.md or skills): cpc-roto, ddd2, isometrikum, Paradroid, phX, phX-bobsint, physics, puzzle-beeble, square-roots, strykers, unspoken; its tests read 1942-beeb and edge-beeb.
