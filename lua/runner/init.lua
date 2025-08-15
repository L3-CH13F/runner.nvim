local M = {}
M.git = require("runner.git-hooks")
M.utils = require("runner.utils")

local function map(mode, keybind, target, description)
	vim.keymap.set(mode, keybind, target, { noremap = true, silent = true, desc = description })
end

local function get_choices()
	local hooks = M.git.get_git_hooks(M.opts)
	if M.choices and M.choices == hooks then
		return hooks
	end
	M.hooks = hooks
	return hooks
end

function M.show()
	local choices = get_choices()
	M.picker(choices, function(task)
		M.utils.execute_task(task)
		M.last = task
	end)
end

local function set_keybinds()
	local title = { title = "Runner Start" }
	map("n", "<leader>rs", M.show, "Show available Tasks")
	map("n", "<leader>rl", function()
		vim.notify("run last", vim.log.levels.INFO, title)
	end, "Run last executed Task")
end

function M.setup(opts)
	local user_args = opts or {}
	vim.tbl_deep_extend("force", {
		keybings = true,
		commands = true,
		maxdepth = math.huge,
	}, opts)
	M.picker = M.utils.get_picker_callback(opts)
	M.git.setup(opts)
	M.opts = user_args
	if user_args.keybinds then
		set_keybinds()
	end
	if user_args.commands then
		for cmd in M.git.commands do
			cmd.fn()
		end
	end
end

return M
