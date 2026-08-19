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
    {
      "spec/controllers/admin/users_controller_spec.rb",
      { type = "controller_spec", singular = "user", plural = "users", namespace = "admin" },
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
    -- system and feature specs are controller-shaped, like request specs
    { "spec/system/users_spec.rb", { type = "request_spec", singular = "user", plural = "users", namespace = "" } },
    {
      "spec/system/admin/users_spec.rb",
      { type = "request_spec", singular = "user", plural = "users", namespace = "admin" },
    },
    { "spec/features/users_spec.rb", { type = "request_spec", singular = "user", plural = "users", namespace = "" } },
    {
      "spec/features/users_controller_spec.rb",
      { type = "request_spec", singular = "user", plural = "users", namespace = "" },
    },
    {
      "spec/views/users/index.html.erb_spec.rb",
      { type = "view_spec", singular = "user", plural = "users", namespace = "" },
    },
    {
      "spec/views/admin/users/show.html.erb_spec.rb",
      { type = "view_spec", singular = "user", plural = "users", namespace = "admin" },
    },
    -- generic fallback: app/abc/xyz.rb <-> spec/abc/xyz_spec.rb
    {
      "app/services/payment_processor.rb",
      { type = "generic", singular = "payment_processor", plural = "payment_processor", namespace = "services" },
    },
    {
      "app/services/billing/invoice_builder.rb",
      { type = "generic", singular = "invoice_builder", plural = "invoice_builder", namespace = "services/billing" },
    },
    {
      "app/helpers/users_helper.rb",
      { type = "generic", singular = "users_helper", plural = "users_helper", namespace = "helpers" },
    },
    -- prefix matches the controller branch but the filename doesn't, so it
    -- falls through to the generic fallback
    {
      "app/controllers/concerns/authentication.rb",
      { type = "generic", singular = "authentication", plural = "authentication", namespace = "controllers/concerns" },
    },
    -- model concerns are explicitly guarded into the same generic fallback
    -- (their filenames would otherwise match the bare .rb model suffix)
    {
      "app/models/concerns/commentable.rb",
      { type = "generic", singular = "commentable", plural = "commentable", namespace = "models/concerns" },
    },
    {
      "spec/models/concerns/commentable_spec.rb",
      { type = "generic_spec", singular = "commentable", plural = "commentable", namespace = "models/concerns" },
    },
    { "app/foo.rb", { type = "generic", singular = "foo", plural = "foo", namespace = "" } },
    {
      "spec/services/payment_processor_spec.rb",
      { type = "generic_spec", singular = "payment_processor", plural = "payment_processor", namespace = "services" },
    },
    {
      "spec/controllers/concerns/authentication_spec.rb",
      {
        type = "generic_spec",
        singular = "authentication",
        plural = "authentication",
        namespace = "controllers/concerns",
      },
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
    "app/views/index.html.erb", -- not .rb, so no generic fallback either
    "spec/views/users/notes.txt", -- has a parent dir, but isn't a *_spec.rb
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
