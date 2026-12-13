-- Keymaps are automatically loaded on the VeryLazy event
-- Default keymaps that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/keymaps.lua
-- Add any additional keymaps here

-- >>> gentle-shell-lazyvim (managed) >>>

-- From Gentleman.Dots (Neovim only; tmux/obsidian/AI-plugin maps intentionally left out).
vim.keymap.set("i", "<C-b>", "<C-o>de", { desc = "Delete to end of word" })
vim.keymap.set({ "i", "n", "v" }, "<C-c>", [[<C-\><C-n>]], { desc = "Escape" })
vim.keymap.set(
  "n",
  "<leader>bq",
  '<Esc>:%bdelete|edit #|normal`"<Return>',
  { desc = "Delete other buffers but the current one" }
)

-- GitLab CLI
vim.keymap.set("n", "<leader>gL", "<cmd>terminal glab mr list<cr>", {
  desc = "GitLab Merge Requests",
})

vim.keymap.set("n", "<leader>gA", "<cmd>terminal glab issue list<cr>", {
  desc = "GitLab Issues",
})

-- Pi (+ gentle-pi) in a right-hand terminal split, rooted at the project.
-- Pi is the only AI engine: no second agent stack lives inside Neovim.
local function pi_terminal()
  Snacks.terminal({ "pi" }, { cwd = LazyVim.root(), win = { position = "right", width = 0.45 } })
end
vim.keymap.set("n", "<leader>ap", pi_terminal, { desc = "Pi / Gentle Shell (project root)" })
vim.keymap.set("n", "<leader>aP", function()
  Snacks.terminal({ "pi" }, { cwd = vim.fn.getcwd(), win = { position = "right", width = 0.45 } })
end, { desc = "Pi / Gentle Shell (cwd)" })
-- <<< gentle-shell-lazyvim (managed) <<<
