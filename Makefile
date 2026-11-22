# Wrapper so that `make` says what to do from PowerShell / Windows Terminal.
# GNU make runs recipes with cmd.exe here (no sh on PATH).
# The kit itself is docs, skills and libraries: nothing at the top level builds.
# template\Makefile is POSIX-only (.POSIX:, needs sh); on Windows the template
# builds with template\build.ps1, which is what `make template` runs.
.PHONY: all help template
all: help

help:
	@echo Nothing to build at the top level: this is the port kit (docs, skills, lib\ 6502, py\ Python).
	@echo make template - build the template project: template\build\game.ssd (template\build.ps1, no emulator)
	@echo make help     - this list
	@echo See START_HERE.md, README.md and PORTING.md

template:
	pwsh -NoProfile -ExecutionPolicy Bypass -File template\build.ps1
