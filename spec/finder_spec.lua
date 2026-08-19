local a = require("plenary.async")
local finder = require("rails_navigation.finder")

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
  return root
end

--- finder.related is async; block on it with a timeout generous enough for
--- several rg spawns on a cold machine. On timeout block_on returns nil
--- silently, hence the explicit assert.
local function related_sync(e, root, current_file)
  local result = a.util.block_on(function()
    local files, err = finder.related(e, root, current_file)
    return { files = files, err = err }
  end, 10000)
  assert.is_not_nil(result, "finder.related timed out")
  return result.files, result.err
end

describe("finder", function()
  local root

  -- the shared tree is read-only for every test, so build it once
  setup(function()
    root = make_tree({
      "config/application.rb",
      "app/models/user.rb",
      "app/models/admin/setting.rb",
      "app/controllers/users_controller.rb",
      "app/controllers/admin/users_controller.rb",
      "app/views/users/index.html.erb",
      "app/views/users/_form.html.erb",
      "app/views/admin/users/show.html.erb",
      "spec/models/user_spec.rb",
      "spec/controllers/users_controller_spec.rb",
      "spec/requests/users_spec.rb",
      "spec/system/users_spec.rb",
      "spec/features/users_spec.rb",
      "app/services/payment_processor.rb",
      "spec/services/payment_processor_spec.rb",
      "app/foo.rb",
      "spec/foo_spec.rb",
    })
  end)

  teardown(function()
    vim.fs.rm(root, { recursive = true, force = true })
  end)

  -- trees created inside tests; cleaned in after_each so a failing assertion
  -- doesn't leak the temp dir
  local scratch = {}

  local function scratch_tree(files)
    local tree = make_tree(files)
    scratch[#scratch + 1] = tree
    return tree
  end

  after_each(function()
    for _, tree in ipairs(scratch) do
      vim.fs.rm(tree, { recursive = true, force = true })
    end
    scratch = {}
  end)

  describe("rails_root", function()
    it("finds the root from a nested file", function()
      assert.are.equal(root, finder.rails_root(root .. "/app/models/user.rb"))
    end)

    it("returns nil outside a Rails project", function()
      assert.is_nil(finder.rails_root(vim.fs.normalize(vim.fn.tempname()) .. "/foo.rb"))
    end)
  end)

  describe("related", function()
    local users = { singular = "user", plural = "users", namespace = "" }

    local function entity(type)
      return vim.tbl_extend("force", { type = type }, users)
    end

    it("for a model: model spec, controllers, views — in that order", function()
      local rel = related_sync(entity("model"), root, root .. "/app/models/user.rb")
      assert.are.same({
        { file = root .. "/spec/models/user_spec.rb", label = "spec" },
        { file = root .. "/app/controllers/admin/users_controller.rb", label = "controller" },
        { file = root .. "/app/controllers/users_controller.rb", label = "controller" },
        { file = root .. "/app/views/admin/users/show.html.erb", label = "view" },
        { file = root .. "/app/views/users/_form.html.erb", label = "view" },
        { file = root .. "/app/views/users/index.html.erb", label = "view" },
      }, rel)
    end)

    it("for a controller: controller+request+system+feature specs, model, views", function()
      local rel = related_sync(entity("controller"), root, root .. "/app/controllers/users_controller.rb")
      assert.are.same({
        { file = root .. "/spec/controllers/users_controller_spec.rb", label = "spec" },
        { file = root .. "/spec/requests/users_spec.rb", label = "spec" },
        { file = root .. "/spec/system/users_spec.rb", label = "spec" },
        { file = root .. "/spec/features/users_spec.rb", label = "spec" },
        { file = root .. "/app/models/user.rb", label = "model" },
        { file = root .. "/app/views/admin/users/show.html.erb", label = "view" },
        { file = root .. "/app/views/users/_form.html.erb", label = "view" },
        { file = root .. "/app/views/users/index.html.erb", label = "view" },
      }, rel)
    end)

    it("for a model spec: the model only", function()
      local rel = related_sync(entity("model_spec"), root, root .. "/spec/models/user_spec.rb")
      assert.are.same({ { file = root .. "/app/models/user.rb", label = "model" } }, rel)
    end)

    it("for a request spec: the controllers only", function()
      local rel = related_sync(entity("request_spec"), root, root .. "/spec/requests/users_spec.rb")
      assert.are.same({
        { file = root .. "/app/controllers/admin/users_controller.rb", label = "controller" },
        { file = root .. "/app/controllers/users_controller.rb", label = "controller" },
      }, rel)
    end)

    it("for a view: specs, controllers, model — no views", function()
      local rel = related_sync(entity("view"), root, root .. "/app/views/users/index.html.erb")
      assert.are.same({
        { file = root .. "/spec/controllers/users_controller_spec.rb", label = "spec" },
        { file = root .. "/spec/requests/users_spec.rb", label = "spec" },
        { file = root .. "/spec/system/users_spec.rb", label = "spec" },
        { file = root .. "/spec/features/users_spec.rb", label = "spec" },
        { file = root .. "/spec/models/user_spec.rb", label = "spec" },
        { file = root .. "/app/controllers/admin/users_controller.rb", label = "controller" },
        { file = root .. "/app/controllers/users_controller.rb", label = "controller" },
        { file = root .. "/app/models/user.rb", label = "model" },
      }, rel)
    end)

    it("excludes the current file from the results", function()
      local rel = related_sync(entity("view_spec"), root, root .. "/app/views/users/index.html.erb")
      assert.are.same({
        { file = root .. "/app/views/admin/users/show.html.erb", label = "view" },
        { file = root .. "/app/views/users/_form.html.erb", label = "view" },
      }, rel)
    end)

    it("ranks controllers in the entity's namespace first", function()
      local tree = scratch_tree({
        "config/application.rb",
        "app/controllers/api/users_controller.rb",
        "app/controllers/internal/users_controller.rb",
        "app/controllers/users_controller.rb",
      })
      -- alphabetically api < internal < users; the namespace wins
      local e = { type = "request_spec", singular = "user", plural = "users", namespace = "internal" }
      local rel = related_sync(e, tree, tree .. "/spec/requests/internal/users_spec.rb")
      assert.are.same({
        { file = tree .. "/app/controllers/internal/users_controller.rb", label = "controller" },
        { file = tree .. "/app/controllers/api/users_controller.rb", label = "controller" },
        { file = tree .. "/app/controllers/users_controller.rb", label = "controller" },
      }, rel)
    end)

    it("ranks views in the entity's namespace first", function()
      local tree = scratch_tree({
        "config/application.rb",
        "app/views/admin/users/show.html.erb",
        "app/views/internal/users/index.html.erb",
        "app/views/users/index.html.erb",
      })
      local e = { type = "view_spec", singular = "user", plural = "users", namespace = "internal" }
      local rel = related_sync(e, tree, tree .. "/spec/views/internal/users/index.html.erb_spec.rb")
      assert.are.same({
        { file = tree .. "/app/views/internal/users/index.html.erb", label = "view" },
        { file = tree .. "/app/views/admin/users/show.html.erb", label = "view" },
        { file = tree .. "/app/views/users/index.html.erb", label = "view" },
      }, rel)
    end)

    it("treats glob metacharacters in names literally", function()
      local tree = scratch_tree({
        "config/application.rb",
        "app/services/!important.rb",
        "spec/services/!important_spec.rb",
        "spec/services/other_spec.rb",
        "app/services/pay[1].rb",
        "spec/services/pay[1]_spec.rb",
      })
      -- an unescaped leading "!" would negate the glob and match every file
      local bang = { type = "generic", singular = "!important", plural = "!important", namespace = "services" }
      local rel = related_sync(bang, tree, tree .. "/app/services/!important.rb")
      assert.are.same({ { file = tree .. "/spec/services/!important_spec.rb", label = "spec" } }, rel)

      -- an unescaped "[1]" is a character class and misses the literal name
      local brackets = { type = "generic", singular = "pay[1]", plural = "pay[1]", namespace = "services" }
      rel = related_sync(brackets, tree, tree .. "/app/services/pay[1].rb")
      assert.are.same({ { file = tree .. "/spec/services/pay[1]_spec.rb", label = "spec" } }, rel)
    end)

    it("surfaces rg failures instead of pretending no results", function()
      local tree = scratch_tree({ "config/application.rb", "app/models/user.rb" })
      local models = tree .. "/app/models"
      vim.uv.fs_chmod(models, 0)
      finally(function()
        vim.uv.fs_chmod(models, 493) -- 0755, so after_each can remove the tree
      end)
      local e = { type = "model_spec", singular = "user", plural = "users", namespace = "" }
      local rel, err = related_sync(e, tree, tree .. "/spec/models/user_spec.rb")
      assert.are.same({}, rel)
      assert.is_string(err)
    end)

    it("for a generic app file: its mirrored spec", function()
      local processor =
        { type = "generic", singular = "payment_processor", plural = "payment_processor", namespace = "services" }
      local rel = related_sync(processor, root, root .. "/app/services/payment_processor.rb")
      assert.are.same({ { file = root .. "/spec/services/payment_processor_spec.rb", label = "spec" } }, rel)
    end)

    it("for a generic spec: its mirrored source", function()
      local processor =
        { type = "generic_spec", singular = "payment_processor", plural = "payment_processor", namespace = "services" }
      local rel = related_sync(processor, root, root .. "/spec/services/payment_processor_spec.rb")
      assert.are.same({ { file = root .. "/app/services/payment_processor.rb", label = "source" } }, rel)
    end)

    it("for a generic file with an empty namespace: searches the whole mirrored tree", function()
      local foo = { type = "generic", singular = "foo", plural = "foo", namespace = "" }
      local rel = related_sync(foo, root, root .. "/app/foo.rb")
      assert.are.same({ { file = root .. "/spec/foo_spec.rb", label = "spec" } }, rel)
    end)

    it("returns {} for a resource with no related files", function()
      local widget = { type = "model", singular = "widget", plural = "widgets", namespace = "" }
      local rel, err = related_sync(widget, root, root .. "/app/models/widget.rb")
      assert.are.same({}, rel)
      assert.is_nil(err)
    end)

    it("tolerates missing subtrees (no spec/, controllers/, views/ dirs)", function()
      local bare = scratch_tree({ "config/application.rb", "app/models/post.rb" })
      local post = { type = "model", singular = "post", plural = "posts", namespace = "" }
      assert.are.same({}, related_sync(post, bare, bare .. "/app/models/post.rb"))
    end)

    it("skips gitignored files inside a git repo", function()
      -- .git/HEAD makes rg treat the tree as a repo and honor .gitignore.
      -- rg then also honors the user's global core.excludesFile, but the
      -- explicit vendor/ pattern keeps this assertion self-sufficient.
      local repo = scratch_tree({
        "config/application.rb",
        ".git/HEAD",
        "app/models/user.rb",
        "app/models/vendor/user.rb",
        "spec/models/user_spec.rb",
      })
      vim.fn.writefile({ "app/models/vendor/" }, repo .. "/.gitignore")
      local rel = related_sync(entity("model_spec"), repo, repo .. "/spec/models/user_spec.rb")
      assert.are.same({ { file = repo .. "/app/models/user.rb", label = "model" } }, rel)
    end)
  end)
end)
