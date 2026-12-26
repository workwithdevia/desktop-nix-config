return {
  "harrisoncramer/gitlab.nvim",
  dependencies = {
    "MunifTanjim/nui.nvim",
    "nvim-lua/plenary.nvim",
    "sindrets/diffview.nvim",
  },
  build = function() require("gitlab.server").build(true) end,
  keys = {
    { "<leader>ml", function() require("gitlab").choose_merge_request() end, desc = "MR: elegir" },
    { "<leader>ms", function() require("gitlab").summary() end, desc = "MR: resumen" },
    { "<leader>mA", function() require("gitlab").approve() end, desc = "MR: aprobar" },
    { "<leader>mM", function() require("gitlab").merge() end, desc = "MR: fusionar" },
  },
  config = function()
    -- Reuses the glab token; it is not stored in the repo
    if not vim.env.GITLAB_TOKEN then
      vim.env.GITLAB_TOKEN = vim.trim(vim.fn.system({ "glab", "config", "get", "token", "--host", "gitlab.com" }))
    end
    require("gitlab").setup()
  end,
}
