local entity = require("rails_navigation.entity")

describe("entity.detect", function()
  local cases = {
    { "app/models/user.rb", { type = "model", singular = "user", plural = "users", namespace = "" } },
    { "app/models/blog_post.rb", { type = "model", singular = "blog_post", plural = "blog_posts", namespace = "" } },
    {
      "app/models/admin/setting.rb",
      { type = "model", singular = "setting", plural = "settings", namespace = "admin" },
    },
    {
      "app/controllers/users_controller.rb",
      { type = "controller", singular = "user", plural = "users", namespace = "" },
    },
    {
      "app/controllers/admin/billing/invoices_controller.rb",
      { type = "controller", singular = "invoice", plural = "invoices", namespace = "admin/billing" },
    },
    { "app/views/users/index.html.erb", { type = "view", singular = "user", plural = "users", namespace = "" } },
    { "app/views/users/_form.html.erb", { type = "view", singular = "user", plural = "users", namespace = "" } },
    {
      "app/views/admin/users/show.html.erb",
      { type = "view", singular = "user", plural = "users", namespace = "admin" },
    },
    { "spec/models/user_spec.rb", { type = "model_spec", singular = "user", plural = "users", namespace = "" } },
    {
      "spec/models/admin/setting_spec.rb",
      { type = "model_spec", singular = "setting", plural = "settings", namespace = "admin" },
    },
    {
      "spec/controllers/users_controller_spec.rb",
      { type = "controller_spec", singular = "user", plural = "users", namespace = "" },
    },
    { "spec/requests/users_spec.rb", { type = "request_spec", singular = "user", plural = "users", namespace = "" } },
    -- the _controller_spec suffix must take precedence over the plain _spec suffix
    {
      "spec/requests/users_controller_spec.rb",
      { type = "request_spec", singular = "user", plural = "users", namespace = "" },
    },
    {
      "spec/requests/admin/users_spec.rb",
      { type = "request_spec", singular = "user", plural = "users", namespace = "admin" },
    },
    {
      "spec/views/users/index.html.erb_spec.rb",
      { type = "view_spec", singular = "user", plural = "users", namespace = "" },
    },
  }

  for _, case in ipairs(cases) do
    it("detects " .. case[1], function()
      assert.are.same(case[2], entity.detect(case[1]))
    end)
  end

  local non_entities = {
    "Gemfile",
    "config/routes.rb",
    "lib/tasks/foo.rake",
    "app/helpers/users_helper.rb",
    "app/views/index.html.erb", -- file directly under app/views has no resource dir
    "app/controllers/concerns/authentication.rb", -- not *_controller.rb
    "spec/models/user.rb", -- not *_spec.rb
    "spec/spec_helper.rb",
  }

  for _, path in ipairs(non_entities) do
    it("returns nil for " .. path, function()
      assert.is_nil(entity.detect(path))
    end)
  end

  it("threads user irregulars into inflection", function()
    local detected = entity.detect("app/models/octopus.rb", { octopus = "octopi" })
    assert.are.equal("octopi", detected.plural)
  end)
end)
