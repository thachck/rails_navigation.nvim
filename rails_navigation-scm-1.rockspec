rockspec_format = "3.0"
package = "rails_navigation"
version = "scm-1"

source = {
  url = "git+https://github.com/thachck/rails_navigation.nvim",
}

description = {
  summary = "Neovim plugin that navigates between related files in a Ruby on Rails project",
  homepage = "https://github.com/thachck/rails_navigation.nvim",
  license = "MIT",
}

dependencies = {
  "lua >= 5.1",
}

build = {
  type = "builtin",
  copy_directories = { "plugin", "doc" },
}

test_dependencies = {
  "nlua",
  "plenary.nvim",
}

test = {
  type = "busted",
}
