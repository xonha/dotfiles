return {
  "nvim-neo-tree/neo-tree.nvim",
  opts = {
    window = { position = "right" },
    filesystem = {
      -- dotfiles visiveis (em cinza) por padrao; H alterna
      filtered_items = { visible = true },
    },
    -- Ordem: pastas antes de arquivos; em cada secao, ocultos (".x") primeiro,
    -- so em ordem alfabetica. Demais arquivos: por extensao, sem extensao no
    -- fim, README.md primeiro entre os .md. Nomes sem diferenciar maiusculas e
    -- com numeros em ordem natural (file2 antes de file10).
    sort_function = function(a, b)
      if a.type ~= b.type then
        return a.type < b.type
      end
      local name_a = (a.path:match("[^/]+$") or a.path):lower()
      local name_b = (b.path:match("[^/]+$") or b.path):lower()
      local hidden_a = name_a:sub(1, 1) == "."
      local hidden_b = name_b:sub(1, 1) == "."
      if hidden_a ~= hidden_b then
        return hidden_a
      end
      if a.type == "file" and not hidden_a then
        local ext_a = name_a:match("%.([^%.]+)$") or ""
        local ext_b = name_b:match("%.([^%.]+)$") or ""
        if ext_a ~= ext_b then
          if ext_a == "" or ext_b == "" then
            return ext_b == ""
          end
          return ext_a < ext_b
        end
        local readme_a = name_a == "readme.md"
        local readme_b = name_b == "readme.md"
        if readme_a ~= readme_b then
          return readme_a
        end
      end
      local function natural(name)
        return (name:gsub("%d+", function(d)
          return ("0"):rep(math.max(0, 20 - #d)) .. d
        end))
      end
      local key_a, key_b = natural(name_a), natural(name_b)
      if key_a ~= key_b then
        return key_a < key_b
      end
      return a.path < b.path
    end,
  },
}
