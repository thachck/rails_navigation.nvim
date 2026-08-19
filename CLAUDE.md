# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project overview

Neovim plugin (Lua, Neovim >= 0.10) that navigates between related files in a
Ruby on Rails project. From the current file it detects the Rails entity
(model, controller, view, or RSpec spec) and opens a
[snacks.nvim](https://github.com/folke/snacks.nvim) picker with related files.
RSpec structure only (`spec/`, not Minitest's `test/`). Requires ripgrep
(`rg` on `PATH`) at runtime to find the related files.

## Commands

Tooling is managed with [mise](https://mise.jdx.dev) (`mise install` installs
Lua 5.1, StyLua, and selene; `mise.toml` puts `~/.luarocks/bin` on `PATH` and
exports the `LUA_PATH` / `LUA_CPATH` needed by nlua). ripgrep must be
installed and on `PATH` to run the tests (the finder specs shell out to it;
it is intentionally not managed via `mise.toml`).

```sh
luarocks test --local        # first run only: installs busted + nlua into ~/.luarocks
busted                       # run all tests
busted spec/entity_spec.lua  # run one spec file
selene lua plugin spec       # lint
stylua lua plugin spec       # format
```

Tests run with busted under a real Neovim via nlua: `.busted` sets
`lua = "nlua"` and an `lpath` including `lua/`, and the rockspec declares
`test_dependencies = { "nlua" }` with `test.type = "busted"`.

## Architecture

Call flow: `:RailsNavigation` → `init.navigate()` → `finder.rails_root()` →
`entity.detect()` → `finder.related()` → `picker.show()`.

- `plugin/rails_navigation.lua` — defines the `:RailsNavigation` user command.
- `lua/rails_navigation/init.lua` — config (`irregulars`, `picker`) and the
  `navigate()` orchestration.
- `lua/rails_navigation/entity.lua` — parses a Rails-root-relative path into a
  `RailsEntity` (`type`, `singular`, `plural`, `namespace`); unmatched
  `app/**.rb` / `spec/**_spec.rb` files fall back to generic `app/` ↔ `spec/`
  path mirroring (`generic` / `generic_spec` types).
- `lua/rails_navigation/finder.lua` — locates the Rails root (directory whose
  `config/application.rb` exists) and finds related files with ripgrep
  (`rg --files` plus `-g` globs, run synchronously via `vim.system`), so
  namespaced resources (`app/controllers/admin/…`) are found naturally; rg
  skips hidden files and honors `.gitignore` inside git repos. Returns results
  already in final picker order (specs, controller, model, views).
- `lua/rails_navigation/picker.lua` — snacks.nvim picker integration. Items
  are pre-sorted; snacks preserves insertion order on an empty prompt.
- `lua/rails_navigation/inflector.lua` — minimal English
  pluralize/singularize for Rails naming; operates on the last
  underscore-separated segment (`sales_person` → `sales_people`). Users can
  extend it via the `irregulars` config option.

## Style

- `stylua.toml`: 2-space indent, 120 column width, `sort_requires` enabled —
  keep `require` statements alphabetized.
- `selene.toml`: `std = "vim"` (standard library defined in `vim.yml`).
