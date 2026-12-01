return {
  "mfussenegger/nvim-lint",
  opts = function()
    local namespace = require("lint").get_namespace("markdownlint-cli2")
    vim.diagnostic.config({ virtual_text = false, virtual_lines = false }, namespace)
  end,
}
