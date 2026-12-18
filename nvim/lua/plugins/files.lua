return {
  "nvim-neo-tree/neo-tree.nvim",
  opts = {
    window = { position = "right" },
    filesystem = {
      -- dotfiles visiveis (em cinza) por padrao; H alterna
      filtered_items = { visible = true },
    },
    -- Ordem: pastas ocultas, README.md, demais pastas, arquivos. Na raiz da
    -- arvore o README.md fica entre os arquivos, primeiro dos .md. Em cada secao,
    -- ocultos (".x") primeiro, so em ordem alfabetica, depois os ignorados
    -- pelo git, depois o resto. Arquivos nao ocultos: por extensao, sem
    -- extensao no fim. Nomes sem diferenciar maiusculas e com numeros em
    -- ordem natural (file2 antes de file10).
    sort_function = function(a, b)
      local name_a = (a.path:match("[^/]+$") or a.path):lower()
      local name_b = (b.path:match("[^/]+$") or b.path):lower()
      local hidden_a = name_a:sub(1, 1) == "."
      local hidden_b = name_b:sub(1, 1) == "."
      local ok, state = pcall(require("neo-tree.sources.manager").get_state, "filesystem")
      local root = ok and state and state.path
      local function block(item, name, hidden)
        if item.type == "directory" then
          return hidden and 1 or 3
        elseif item.type == "file" then
          -- README de subpasta funciona como indice: sobe para o topo
          return (name == "readme.md" and item.parent_path ~= root) and 2 or 4
        end
        return 5
      end
      local block_a, block_b = block(a, name_a, hidden_a), block(b, name_b, hidden_b)
      if block_a ~= block_b then
        return block_a < block_b
      end
      local function rank(item, hidden)
        if hidden then
          return 1
        end
        return item.filtered_by and item.filtered_by.gitignored and 2 or 3
      end
      local rank_a, rank_b = rank(a, hidden_a), rank(b, hidden_b)
      if rank_a ~= rank_b then
        return rank_a < rank_b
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
