local picker = require("rails_navigation.picker")

describe("picker.build_items", function()
  it("builds snacks items with text, file, and padded label — preserving order", function()
    local root = "/proj"
    local related = {
      { file = "/proj/spec/models/user_spec.rb", label = "spec" },
      { file = "/proj/app/controllers/users_controller.rb", label = "controller" },
    }
    assert.are.same({
      {
        text = "spec spec/models/user_spec.rb",
        file = "/proj/spec/models/user_spec.rb",
        label = "spec      ",
      },
      {
        text = "controller app/controllers/users_controller.rb",
        file = "/proj/app/controllers/users_controller.rb",
        label = "controller",
      },
    }, picker.build_items(related, root))
  end)

  it("pads labels to the widest label present", function()
    local items = picker.build_items({ { file = "/proj/spec/models/user_spec.rb", label = "spec" } }, "/proj")
    assert.are.equal("spec", items[1].label)
  end)
end)

describe("picker.show", function()
  after_each(function()
    package.loaded.snacks = nil
  end)

  it("passes the namespaced title, items, and user options to snacks", function()
    local picked
    package.loaded.snacks = {
      picker = {
        pick = function(opts)
          picked = opts
        end,
      },
    }
    local entity = { type = "controller", singular = "user", plural = "users", namespace = "admin" }
    local related = { { file = "/proj/app/models/user.rb", label = "model" } }
    picker.show(entity, related, "/proj", { layout = "vscode" })
    assert.are.equal("Rails: admin/users", picked.title)
    assert.are.equal("vscode", picked.layout) -- user opts merged in
    assert.are.equal("/proj", picked.cwd)
    assert.are.same({
      { text = "model app/models/user.rb", file = "/proj/app/models/user.rb", label = "model" },
    }, picked.items)
  end)

  it("lets user options override the defaults", function()
    local picked
    package.loaded.snacks = {
      picker = {
        pick = function(opts)
          picked = opts
        end,
      },
    }
    local entity = { type = "model", singular = "user", plural = "users", namespace = "" }
    picker.show(entity, {}, "/proj", { title = "Custom" })
    assert.are.equal("Custom", picked.title)
  end)
end)
