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
end)
