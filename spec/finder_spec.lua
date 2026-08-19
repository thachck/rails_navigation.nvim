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

describe("finder", function()
  local root

  before_each(function()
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
      "app/services/payment_processor.rb",
      "spec/services/payment_processor_spec.rb",
      "app/foo.rb",
      "spec/foo_spec.rb",
    })
  end)

  after_each(function()
    vim.fs.rm(root, { recursive = true, force = true })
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
      local rel = finder.related(entity("model"), root, root .. "/app/models/user.rb")
      assert.are.same({
        { file = root .. "/spec/models/user_spec.rb", label = "spec" },
        { file = root .. "/app/controllers/admin/users_controller.rb", label = "controller" },
        { file = root .. "/app/controllers/users_controller.rb", label = "controller" },
        { file = root .. "/app/views/admin/users/show.html.erb", label = "view" },
        { file = root .. "/app/views/users/_form.html.erb", label = "view" },
        { file = root .. "/app/views/users/index.html.erb", label = "view" },
      }, rel)
    end)

    it("for a controller: controller+request specs, model, views", function()
      local rel = finder.related(entity("controller"), root, root .. "/app/controllers/users_controller.rb")
      assert.are.same({
        { file = root .. "/spec/controllers/users_controller_spec.rb", label = "spec" },
        { file = root .. "/spec/requests/users_spec.rb", label = "spec" },
        { file = root .. "/app/models/user.rb", label = "model" },
        { file = root .. "/app/views/admin/users/show.html.erb", label = "view" },
        { file = root .. "/app/views/users/_form.html.erb", label = "view" },
        { file = root .. "/app/views/users/index.html.erb", label = "view" },
      }, rel)
    end)

    it("for a model spec: the model only", function()
      local rel = finder.related(entity("model_spec"), root, root .. "/spec/models/user_spec.rb")
      assert.are.same({ { file = root .. "/app/models/user.rb", label = "model" } }, rel)
    end)

    it("for a request spec: the controllers only", function()
      local rel = finder.related(entity("request_spec"), root, root .. "/spec/requests/users_spec.rb")
      assert.are.same({
        { file = root .. "/app/controllers/admin/users_controller.rb", label = "controller" },
        { file = root .. "/app/controllers/users_controller.rb", label = "controller" },
      }, rel)
    end)

    it("for a view: specs, controllers, model — no views", function()
      local rel = finder.related(entity("view"), root, root .. "/app/views/users/index.html.erb")
      assert.are.same({
        { file = root .. "/spec/controllers/users_controller_spec.rb", label = "spec" },
        { file = root .. "/spec/requests/users_spec.rb", label = "spec" },
        { file = root .. "/spec/models/user_spec.rb", label = "spec" },
        { file = root .. "/app/controllers/admin/users_controller.rb", label = "controller" },
        { file = root .. "/app/controllers/users_controller.rb", label = "controller" },
        { file = root .. "/app/models/user.rb", label = "model" },
      }, rel)
    end)

    it("excludes the current file from the results", function()
      local rel = finder.related(entity("view_spec"), root, root .. "/app/views/users/index.html.erb")
      assert.are.same({
        { file = root .. "/app/views/admin/users/show.html.erb", label = "view" },
        { file = root .. "/app/views/users/_form.html.erb", label = "view" },
      }, rel)
    end)

    it("for a generic app file: its mirrored spec", function()
      local processor =
        { type = "generic", singular = "payment_processor", plural = "payment_processor", namespace = "services" }
      local rel = finder.related(processor, root, root .. "/app/services/payment_processor.rb")
      assert.are.same({ { file = root .. "/spec/services/payment_processor_spec.rb", label = "spec" } }, rel)
    end)

    it("for a generic spec: its mirrored source", function()
      local processor =
        { type = "generic_spec", singular = "payment_processor", plural = "payment_processor", namespace = "services" }
      local rel = finder.related(processor, root, root .. "/spec/services/payment_processor_spec.rb")
      assert.are.same({ { file = root .. "/app/services/payment_processor.rb", label = "source" } }, rel)
    end)

    it("for a generic file with an empty namespace: searches the whole mirrored tree", function()
      local foo = { type = "generic", singular = "foo", plural = "foo", namespace = "" }
      local rel = finder.related(foo, root, root .. "/app/foo.rb")
      assert.are.same({ { file = root .. "/spec/foo_spec.rb", label = "spec" } }, rel)
    end)

    it("returns {} for a resource with no related files", function()
      local widget = { type = "model", singular = "widget", plural = "widgets", namespace = "" }
      assert.are.same({}, finder.related(widget, root, root .. "/app/models/widget.rb"))
    end)

    it("tolerates missing subtrees (no spec/, controllers/, views/ dirs)", function()
      local bare = make_tree({ "config/application.rb", "app/models/post.rb" })
      local post = { type = "model", singular = "post", plural = "posts", namespace = "" }
      assert.are.same({}, finder.related(post, bare, bare .. "/app/models/post.rb"))
      vim.fs.rm(bare, { recursive = true, force = true })
    end)

    it("skips gitignored files inside a git repo", function()
      -- .git/HEAD makes rg treat the tree as a repo and honor .gitignore.
      -- rg then also honors the user's global core.excludesFile, but the
      -- explicit vendor/ pattern keeps this assertion self-sufficient.
      local repo = make_tree({
        "config/application.rb",
        ".git/HEAD",
        "app/models/user.rb",
        "app/models/vendor/user.rb",
        "spec/models/user_spec.rb",
      })
      vim.fn.writefile({ "app/models/vendor/" }, repo .. "/.gitignore")
      local rel = finder.related(entity("model_spec"), repo, repo .. "/spec/models/user_spec.rb")
      assert.are.same({ { file = repo .. "/app/models/user.rb", label = "model" } }, rel)
      vim.fs.rm(repo, { recursive = true, force = true })
    end)
  end)
end)
