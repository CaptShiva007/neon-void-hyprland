-- NEON//VOID neovim (0.12, built-in vim.pack — no plugin manager bootstrap needed)
vim.g.mapleader = " "

local o = vim.opt
o.number, o.relativenumber = true, true
o.termguicolors  = true
o.cursorline     = true
o.signcolumn     = "yes"
o.expandtab, o.shiftwidth, o.tabstop = true, 4, 4
o.smartindent    = true
o.ignorecase, o.smartcase = true, true
o.clipboard      = "unnamedplus"
o.scrolloff      = 8
o.undofile       = true
o.splitright, o.splitbelow = true, true
o.mouse          = "a"
o.laststatus     = 3

vim.pack.add({
    "https://github.com/scottmckendry/cyberdream.nvim",
    "https://github.com/nvim-lualine/lualine.nvim",
    "https://github.com/nvim-lua/plenary.nvim",
    "https://github.com/nvim-telescope/telescope.nvim",
    "https://github.com/lewis6991/gitsigns.nvim",
    "https://github.com/folke/which-key.nvim",
    "https://github.com/nvim-tree/nvim-web-devicons",
})

local function setup(mod, cfg)
    local ok, m = pcall(require, mod)
    if ok then m.setup(cfg or {}) end
    return ok
end

if setup("cyberdream", { transparent = true, italic_comments = true, borderless_pickers = false }) then
    vim.cmd.colorscheme("cyberdream")
end
setup("lualine", { options = { theme = "auto", section_separators = { left = "", right = "" },
                                component_separators = "│", globalstatus = true } })
setup("gitsigns")
setup("which-key")
setup("telescope")

local map = vim.keymap.set
map("n", "<leader>ff", "<cmd>Telescope find_files<cr>", { desc = "find files" })
map("n", "<leader>fg", "<cmd>Telescope live_grep<cr>",  { desc = "grep" })
map("n", "<leader>fb", "<cmd>Telescope buffers<cr>",    { desc = "buffers" })
map("n", "<leader>e",  "<cmd>Ex<cr>",                   { desc = "file explorer" })
map("n", "<leader>w",  "<cmd>w<cr>",                    { desc = "save" })
map("n", "<Esc>",      "<cmd>nohlsearch<cr>")
map("v", "J", ":m '>+1<cr>gv=gv")
map("v", "K", ":m '<-2<cr>gv=gv")
