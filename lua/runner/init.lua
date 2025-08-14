local M = {}
M.git = require("runner.git-hooks")

local function map(mode, keybind, target, description)
	vim.keymap.set(mode, keybind, target, { noremap = true, silent = true, desc = description })
end

local function set_keybinds()
	local title = { title = "Runner Start" }
	map("n", "<leader>rs", function()
		vim.notify("show possible tasks", vim.log.levels.INFO, title)
	end, "Show available Tasks")
	map("n", "<leader>rl", function()
		vim.notify("run last", vim.log.levels.INFO, title)
	end, "Run last executed Task")
end

function M.setup(opts)
	local user_args = opts or {}
	M.git.setup(opts)
	if not user_args.no_keybinds then
		set_keybinds()
	end
end

return M
