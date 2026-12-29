-- Marksman has no setting to turn off these two false positives:
--   * footnotes ([^x]) reported as a missing link definition (marksman#175)
--   * a relative link reported as ambiguous when another file or heading has the same name (marksman#456)
local function is_false_positive(message)
  return vim.startswith(message, "Ambiguous link to document '")
    or vim.startswith(message, "Link to non-existent link definition with the label '^")
end

return {
  "neovim/nvim-lspconfig",
  opts = {
    servers = {
      marksman = {
        handlers = {
          ["textDocument/publishDiagnostics"] = function(err, result, ctx)
            if result and result.diagnostics then
              result.diagnostics = vim.tbl_filter(function(diagnostic)
                return not is_false_positive(diagnostic.message)
              end, result.diagnostics)
            end
            vim.lsp.handlers["textDocument/publishDiagnostics"](err, result, ctx)
          end,
        },
      },
    },
  },
}
