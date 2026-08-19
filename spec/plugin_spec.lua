describe("plugin/rails_navigation.lua", function()
  it("defines the :RailsNavigation command", function()
    -- nlua doesn't auto-source plugin/, and the load guard is per-process
    vim.g.loaded_rails_navigation = nil
    vim.cmd.source("plugin/rails_navigation.lua")
    assert.are.equal(2, vim.fn.exists(":RailsNavigation"))
  end)
end)
