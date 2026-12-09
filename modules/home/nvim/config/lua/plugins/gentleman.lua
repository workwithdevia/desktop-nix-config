-- managed-by: configure-gentle-shell-lazyvim
-- Gentleman.Dots (GentlemanNvim/nvim @ 59aee78) adapted to this config.
-- Only theme/UI/navigation pieces; every added plugin is pinned by commit.
return {
  -- Gentleman.Dots disables bufferline.
  { "akinsho/bufferline.nvim", enabled = false },

  {
    "Gentleman-Programming/gentleman-kanagawa-blur",
    name = "gentleman-kanagawa-blur",
    commit = "9a3b54edaf18dd6fa0e8b77726d3e7db0f8af6d3",
    lazy = false,
    priority = 1000,
  },
  { "LazyVim/LazyVim", opts = { colorscheme = "gentleman-kanagawa-blur" } },

  -- Oil owns directories (as in Gentleman.Dots), so snacks must not also hijack netrw.
  { "folke/snacks.nvim", opts = { explorer = { replace_netrw = false }, terminal = {} } },
  {
    "stevearc/oil.nvim",
    commit = "07f80ad645895af849a597d1cac897059d89b686",
    lazy = false,
    keys = {
      { "-", "<CMD>Oil<CR>", desc = "Open Oil (parent dir)" },
      { "<leader>E", "<CMD>Oil --float<CR>", desc = "Open Oil (floating)" },
    },
    opts = {
      default_file_explorer = true,
      restore_win_options = true,
      skip_confirm_for_simple_edits = false,
      prompt_save_on_select_new_entry = true,
      use_default_keymaps = false,
      keymaps = {
        ["g?"] = "actions.show_help",
        ["<CR>"] = "actions.select",
        ["<C-s>"] = { "actions.select", opts = { vertical = true }, desc = "Open in vertical split" },
        ["<C-v>"] = { "actions.select", opts = { horizontal = true }, desc = "Open in horizontal split" },
        ["<C-t>"] = { "actions.select", opts = { tab = true }, desc = "Open in new tab" },
        ["<C-p>"] = "actions.preview",
        ["<C-c>"] = "actions.close",
        ["<C-r>"] = "actions.refresh",
        ["-"] = "actions.parent",
        ["_"] = "actions.open_cwd",
        ["`"] = "actions.cd",
        ["gs"] = "actions.change_sort",
        ["gx"] = "actions.open_external",
        ["g."] = "actions.toggle_hidden",
        ["q"] = "actions.close",
      },
      view_options = {
        show_hidden = true,
        is_always_hidden = function(name)
          return name == ".." or name == ".git"
        end,
        natural_order = true,
        sort = { { "type", "asc" }, { "name", "asc" } },
      },
      float = { padding = 2, max_width = 100, max_height = 30, border = "rounded" },
    },
  },

  {
    "rmagatti/goto-preview",
    commit = "cf561d10b4b104db20375c48b86cf36af9f96e00",
    event = "BufEnter",
    config = true,
    keys = {
      { "gpd", "<cmd>lua require('goto-preview').goto_preview_definition()<CR>", desc = "goto preview definition" },
      { "gpD", "<cmd>lua require('goto-preview').goto_preview_declaration()<CR>", desc = "goto preview declaration" },
      { "gpi", "<cmd>lua require('goto-preview').goto_preview_implementation()<CR>", desc = "goto preview implementation" },
      { "gpy", "<cmd>lua require('goto-preview').goto_preview_type_definition()<CR>", desc = "goto preview type definition" },
      { "gpr", "<cmd>lua require('goto-preview').goto_preview_references()<CR>", desc = "goto preview references" },
      { "gP", "<cmd>lua require('goto-preview').close_all_win()<CR>", desc = "close all preview windows" },
    },
  },
}
