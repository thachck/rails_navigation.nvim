# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project overview

Neovim plugin (Lua, Neovim >= 0.10) that navigates between related files in a
Ruby on Rails project. From the current file it detects the Rails entity
(model, controller, view, or RSpec spec) and opens a
[snacks.nvim](https://github.com/folke/snacks.nvim) picker with related files.
RSpec structure only (`spec/`, not Minitest's `test/`). Requires
[plenary.nvim](https://github.com/nvim-lua/plenary.nvim) (async searches) and
ripgrep (`rg` on `PATH`) at runtime to find the related files.

## Commands

Tooling is managed with [mise](https://mise.jdx.dev) (`mise install` installs
Lua 5.1, StyLua, and selene; `mise.toml` puts `~/.luarocks/bin` on `PATH` and
exports the `LUA_PATH` / `LUA_CPATH` needed by nlua). ripgrep must be
installed and on `PATH` to run the tests (the finder specs shell out to it;
it is intentionally not managed via `mise.toml`).

```sh
luarocks test --local        # first run only: installs busted + nlua + plenary into ~/.luarocks
busted                       # run all tests
busted spec/entity_spec.lua  # run one spec file
selene lua plugin                      # lint the plugin code (std = vim)
selene --config selene_spec.toml spec  # lint the specs (std = busted, base vim)
stylua lua plugin spec       # format
```

Tests run with busted under a real Neovim via nlua: `.busted` sets
`lua = "nlua"` and an `lpath` including `lua/`, and the rockspec
(`rails_navigation-scm-1.rockspec`, format 3.0) declares
`test_dependencies = { "nlua", "plenary.nvim" }` with `test.type = "busted"`.
Selene standard libraries: `vim.yml` (vim globals, used by `selene.toml`) and
`busted.yml` (test globals, `base: vim`, used by `selene_spec.toml`) — busted
globals deliberately do not leak into the lint of `lua/` and `plugin/`.

## Architecture

Call flow: `:RailsNavigation` → `init.navigate()` → `finder.rails_root()` →
`entity.detect()` → `async.run` → `finder.related()` → `picker.show()`.

- `plugin/rails_navigation.lua` — defines the `:RailsNavigation` user command.
- `lua/rails_navigation/init.lua` — config (`irregulars`, `picker`) with
  unknown-key validation, preflight checks (snacks, plenary, rg, buffer
  kind), and the `navigate()` orchestration; the search + picker pipeline
  runs inside `plenary.async.run`, hopping back to the main loop
  (`a.util.scheduler()`) before any API call.
- `lua/rails_navigation/entity.lua` — parses a Rails-root-relative path into a
  `RailsEntity` (`type`, `singular`, `plural`, `namespace`) via an ordered
  `RULES` table (prefix + suffix/parse/guard); a rule whose prefix matches
  but filename doesn't falls through to later rules, ending at the generic
  `app/` ↔ `spec/` mirroring fallbacks (`generic` / `generic_spec`).
  `spec/system/` and `spec/features/` parse like `spec/requests/`
  (`request_spec`); concern dirs are guarded into the generic fallback.
- `lua/rails_navigation/finder.lua` — locates the Rails root (directory whose
  `config/application.rb` exists) and finds related files with ripgrep
  (`rg --files` plus `-g` globs). Searches are async (plenary `a.wrap` around
  `vim.system` with a timeout, groups joined concurrently via `a.util.join`),
  so `M.related` must be called from an async context; it returns
  `results, err` — rg failures (exit >= 2, timeouts) are surfaced, never
  thrown (post-await errors would be coroutine noise). Glob metacharacters in
  entity names are escaped (`escape_glob`); results in the entity's namespace
  are ranked first (plain prefix comparison, no patterns). Returns results
  already in final picker order (specs, controller, model, views).
- `lua/rails_navigation/picker.lua` — snacks.nvim picker integration. Items
  are pre-sorted; snacks preserves insertion order on an empty prompt. The
  label word leads `item.text` so typing "spec"/"view" filters by kind.
- `lua/rails_navigation/inflector.lua` — minimal English
  pluralize/singularize for Rails naming; operates on the last
  underscore-separated segment (`sales_person` → `sales_people`). Words that
  are already known singulars are returned unchanged (`status` stays
  `status`). Users can extend it via the `irregulars` config option (user
  entries win over built-ins in both directions).
- `lua/rails_navigation/util.lua` — shared `relpath(root, file)` helper.

## Style

- `stylua.toml`: 2-space indent, 120 column width, `sort_requires` enabled —
  keep `require` statements alphabetized.
- `selene.toml`: `std = "vim"` for `lua/` and `plugin/`; `selene_spec.toml`:
  `std = "busted"` (whose `base: vim` chains the vim globals) for `spec/`.
