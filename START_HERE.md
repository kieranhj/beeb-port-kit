# beeb-port-kit: start here

A starter kit for porting games (C64, CPC, arcade) to the BBC Micro with a coding agent: the playbook (PORTING.md), measured facts, agent skills, shared 6502 and Python libraries, and a template project. Docs/library, distilled from the 1942, Paradroid, edge-beeb, CPC and phX ports.

| | |
|---|---|
| GitHub | https://github.com/kieranhj/beeb-port-kit (public) |
| Local path | D:\beeb\mine\beeb-port-kit (moved from OneDrive\BEEB\Repos\beeb-port-kit in the 2026-11 tidy) |
| Branch | master; others: phx-tools, takeaways-phx (both already merged into master, local only) |
| Last commit | 2026-11-18: Merge branch 'phx-tools' |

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
- Working tree clean apart from the new Makefile and this file.
- 2026-11-22: `template\local.ps1` (gitignored, this machine only) `B2` changed to `D:\tools\beeb\b2\b2\b2.exe`.
- Stale paths still in tracked files (not changed): `py\tests\paths.py`, `py\tests\test_*.py`, `lib\test\bench\bench_depack.py`, `py\examples\make_disc_example.py`, `skills\beeb-start-port\SKILL.md` point at `C:\Users\khcon\OneDrive\Retro\BEEB\...` (the new paths are listed in OneDrive\Dev\path-references.csv). Other repos' CLAUDE.md files also point at the kit's old OneDrive path.

## Status and next steps
- Active: the latest merges (2026-11-14 and 2026-11-18) added what the CPC demo ports (Isometrikum, Square Roots) and the phX port taught, phX's tools and three new skills.
- No PLAN/TODO at the top level; `template\PLAN.md` and `template\BUGS.md` are the template's own.
- `phx-tools` and `takeaways-phx` can be deleted once you are happy (merged).

## See also
- README.md, PORTING.md, skills\README.md, lib\README.md, py\README.md.
- Repos under D:\beeb\mine that point at the kit (CLAUDE.md or skills): cpc-roto, ddd2, isometrikum, Paradroid, phX, phX-bobsint, physics, puzzle-beeble, square-roots, strykers, unspoken; its tests read 1942-beeb and edge-beeb.
