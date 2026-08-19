local original_notify = vim.notify

local function touch(root, relpath)
  local path = root .. "/" .. relpath
  vim.fn.mkdir(vim.fs.dirname(path), "p")
  vim.fn.writefile({}, path)
end

local function make_tree(files)
  local root = vim.fs.normalize(vim.fn.tempname())
  for _, f in ipairs(files) do
    touch(root, f)
  end
  -- resolve symlinked temp dirs (macOS /var -> /private/var): buffer names
  -- come back resolved, and the paths under test must match them
  return vim.fs.normalize(vim.uv.fs_realpath(root) or root)
end

describe("init", function()
  local nav
  local notes
  local scratch

  local function scratch_tree(files)
    local tree = make_tree(files)
    scratch[#scratch + 1] = tree
    return tree
  end

  local function edit(path)
    vim.cmd.edit(vim.fn.fnameescape(path))
  end

  before_each(function()
    package.loaded["rails_navigation"] = nil -- fresh config per test
    nav = require("rails_navigation")
    notes = {}
    scratch = {}
    vim.notify = function(msg, level)
      notes[#notes + 1] = { msg = msg, level = level }
    end
    package.loaded.snacks = { picker = { pick = function() end } }
    vim.cmd.enew()
  end)

  after_each(function()
    vim.notify = original_notify
    package.loaded.snacks = nil
    for _, tree in ipairs(scratch) do
      vim.fs.rm(tree, { recursive = true, force = true })
    end
  end)

  describe("setup", function()
    it("deep-merges options into the defaults", function()
      nav.setup({ irregulars = { octopus = "octopi" }, picker = { layout = "select" } })
      assert.are.equal("octopi", nav.config.irregulars.octopus)
      assert.are.equal("select", nav.config.picker.layout)
    end)

    it("warns on unknown option keys", function()
      nav.setup({ irregular = { octopus = "octopi" } })
      assert.are.equal(1, #notes)
      assert.matches("unknown setup option", notes[1].msg)
      assert.are.equal(vim.log.levels.WARN, notes[1].level)
    end)
  end)

  describe("navigate", function()
    it("errors when snacks.nvim is missing", function()
      package.loaded.snacks = nil -- not installed in the test env, so require fails
      nav.navigate()
      assert.matches("snacks%.nvim is required", notes[1].msg)
      assert.are.equal(vim.log.levels.ERROR, notes[1].level)
    end)

    it("errors when rg is not executable", function()
      local path = vim.env.PATH
      finally(function()
        vim.env.PATH = path
      end)
      vim.env.PATH = ""
      nav.navigate()
      assert.matches("ripgrep", notes[1].msg)
      assert.are.equal(vim.log.levels.ERROR, notes[1].level)
    end)

    it("rejects non-file buffers", function()
      vim.bo.buftype = "nofile"
      nav.navigate()
      assert.matches("not a file", notes[1].msg)
      assert.are.equal(vim.log.levels.WARN, notes[1].level)
    end)

    it("rejects unnamed buffers", function()
      nav.navigate()
      assert.matches("has no file", notes[1].msg)
      assert.are.equal(vim.log.levels.WARN, notes[1].level)
    end)

    it("warns outside a Rails project", function()
      local tree = scratch_tree({ "app/models/user.rb" }) -- no config/application.rb
      edit(tree .. "/app/models/user.rb")
      nav.navigate()
      assert.matches("not inside a Rails project", notes[1].msg)
    end)

    it("warns on files that are not a Rails entity", function()
      local tree = scratch_tree({ "config/application.rb", "Gemfile" })
      edit(tree .. "/Gemfile")
      nav.navigate()
      assert.matches("not a recognized Rails file", notes[1].msg)
    end)

    it("reports when no related files exist", function()
      local tree = scratch_tree({ "config/application.rb", "app/models/widget.rb" })
      edit(tree .. "/app/models/widget.rb")
      nav.navigate()
      vim.wait(10000, function()
        return #notes > 0
      end)
      assert.matches("no related files found", notes[1].msg)
      assert.are.equal(vim.log.levels.INFO, notes[1].level)
    end)

    it("opens the picker with the related files", function()
      local picked
      package.loaded.snacks = {
        picker = {
          pick = function(opts)
            picked = opts
          end,
        },
      }
      local tree = scratch_tree({
        "config/application.rb",
        "app/models/user.rb",
        "spec/models/user_spec.rb",
      })
      edit(tree .. "/app/models/user.rb")
      nav.navigate()
      vim.wait(10000, function()
        return picked ~= nil
      end)
      assert.is_not_nil(picked, "picker was never opened")
      assert.are.equal("Rails: users", picked.title)
      assert.are.equal(tree, picked.cwd)
      assert.are.equal(1, #picked.items)
      assert.are.equal(tree .. "/spec/models/user_spec.rb", picked.items[1].file)
      assert.are.same({}, notes)
    end)
  end)
end)
