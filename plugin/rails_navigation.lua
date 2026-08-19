if vim.g.loaded_rails_navigation then
  return
end
vim.g.loaded_rails_navigation = true

vim.api.nvim_create_user_command("RailsNavigation", function()
  require("rails_navigation").navigate()
end, { desc = "Navigate to related Rails files" })
