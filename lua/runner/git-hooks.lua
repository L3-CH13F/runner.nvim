local M = {}

local utils = require("runner.utils")

-- Default configuration
local config = {
	git_hooks_path = nil,
	show_non_executable = true,
	show_descriptions = true,
	picker = "auto",
	picker_opts = {},
}

-- Setup function for user configuration
function M.setup(opts)
	config = vim.tbl_deep_extend("force", config, opts or {})
end

local function get_hooks_dir()
	if config.git_hooks_path then
		return config.git_hooks_path
	end

	local git_dir = vim.fs.find(".git", { limit = math.huge, type = "directory" })
	if git_dir ~= nil then
		return nil
	end

	return git_dir .. "/hooks"
end

-- Read and parse git hooks
function M.get_git_hooks(opts)
	local hooks = {}
	for i, dir in ipairs(vim.fs.find(".git", { limit = opts.maxdepth or math.huge, type = "directory" })) do
		local current_hooks_dir = vim.fs.joinpath(dir, "hooks")
		local current_hooks = vim.fs.dir(current_hooks_dir, {
			skip = function(name)
				if utils.is_executable(current_hooks_dir) and not name:match("%.sample") then
					return true
				end
				return false
			end,
		})
		for hook in current_hooks do
			table.insert(
				hooks,
				utils.new_task({
					name = ("(%d) "):format(i) .. hook,
					argc = vim.fs.joinpath(current_hooks_dir, hook),
					description = ("Git Hook %s in dir %s"):format(hook, current_hooks_dir),
				})
			)
		end
	end

	table.sort(hooks, function(a, b)
		return a.name < b.name
	end)
	return hooks
end

-- Execute a git hook
local function execute(hook_path, hook_name)
	if not utils.file_exists(hook_path) then
		vim.notify("Hook file does not exist: " .. hook_path, vim.log.levels.ERROR)
		return
	end

	if not utils.is_executable(hook_path) then
		vim.notify("Hook is not executable: " .. hook_name, vim.log.levels.WARN)
		local choice = vim.fn.confirm("Make it executable and run?", "&Yes\n&No", 2)
		if choice == 1 then
			vim.fn.system('chmod +x "' .. hook_path .. '"')
		else
			return
		end
	end

	vim.notify("Executing hook: " .. hook_name, vim.log.levels.INFO)

	-- Execute in terminal split
	vim.cmd("split")
	vim.cmd("terminal cd " .. vim.fn.shellescape(vim.fn.getcwd()) .. " && " .. vim.fn.shellescape(hook_path))
	vim.cmd("startinsert")
end

-- Format hook for display
local function format_hook_display(hook)
	local display = hook.name

	if config.show_descriptions and hook.description then
		display = display .. " - " .. hook.description
	end

	return display
end

-- Generic picker function
local function show_picker(hooks, callback)
	local picker_type = config.picker
	local opts = { prompt = "Select Git Hook", format_item = format_hook_display }
	local picker = utils.picker("vim_ui", opts)
	if picker_type == "auto" then
		picker = utils.get_picker_callback(opts)
	elseif picker_type == "telescope" then
		picker = utils.picker("telescope", opts)
	elseif picker_type == "snacks" then
		picker = utils.picker("snacks", opts)
	end
	picker(hooks, callback)
end

-- Hook action handler
local function handle_hook_action(hook, action)
	if action == "execute" then
		execute(hook.path, hook.name)
	elseif action == "edit" then
		vim.cmd("edit " .. hook.path)
	elseif action == "make_executable" then
		vim.fn.system('chmod +x "' .. hook.path .. '"')
		vim.notify("Made executable: " .. hook.name, vim.log.levels.INFO)
	elseif action == "toggle_executable" then
		if hook.executable then
			vim.fn.system('chmod -x "' .. hook.path .. '"')
			vim.notify("Made non-executable: " .. hook.name, vim.log.levels.INFO)
		else
			vim.fn.system('chmod +x "' .. hook.path .. '"')
			vim.notify("Made executable: " .. hook.name, vim.log.levels.INFO)
		end
	end
end

-- Convenience functions
function M.execute_hook()
	M.show_hooks({ action = "execute" })
end

M.commands = {
	{
		name = "GitHooks",
		fn = function()
			vim.api.nvim_create_user_command("GitHooks", function(cmd_opts)
				local picker_override = cmd_opts.fargs[1]
				if picker_override and vim.tbl_contains({ "telescope", "snacks", "vim_ui" }, picker_override) then
					local old_picker = config.picker
					config.picker = picker_override
					M.show_hooks()
					config.picker = old_picker
				else
					M.show_hooks()
				end
			end, {
				nargs = "?",
				complete = function()
					return { "telescope", "snacks", "vim_ui" }
				end,
				desc = "Show git hooks with picker (optional: telescope|snacks|vim_ui)",
			})
		end,
	},
	{
		name = "GitHooksExecute",
		fn = function()
			vim.api.nvim_create_user_command("GitHooksExecute", function()
				M.execute_hook()
			end, {
				desc = "Quick execute git hook",
			})
		end,
	},
}

return M
