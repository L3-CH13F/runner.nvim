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

	local git_dir = vim.fn.finddir(".git", vim.fn.getcwd() .. ";")
	if git_dir == "" then
		return nil
	end

	return git_dir .. "/hooks"
end

-- Read and parse git hooks
local function get_git_hooks()
	local hooks_dir = get_hooks_dir()
	if not hooks_dir or not utils.dir_exists(hooks_dir) then
		return {}
	end

	local hooks = {}
	local handle = vim.loop.fs_scandir(hooks_dir)

	if handle then
		while true do
			local name, type = vim.loop.fs_scandir_next(handle)
			if not name then
				break
			end

			if type == "file" then
				local full_path = hooks_dir .. "/" .. name
				local is_executable = utils.is_executable(full_path)

				-- Skip .sample files and non-executable files if configured
				if not name:match("%.sample$") and (config.show_non_executable or is_executable) then
					table.insert(hooks, {
						name = name,
						path = full_path,
						executable = is_executable,
						description = utils.get_hook_description(name),
					})
				end
			end
		end
	end

	-- Sort hooks alphabetically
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

	if not hook.executable then
		display = display .. " (not executable)"
	end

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

-- Main picker with action selection
function M.show_hooks(opts)
	opts = opts or {}

	local hooks = get_git_hooks()

	if #hooks == 0 then
		vim.notify("No tasks found in current repository", vim.log.levels.WARN)
		return
	end

	-- Filter hooks based on action
	local filtered_hooks = hooks
	if action == "execute" then
		filtered_hooks = vim.tbl_filter(function(hook)
			return hook.executable
		end, hooks)
		if #filtered_hooks == 0 then
			vim.notify("No tasks hooks found", vim.log.levels.WARN)
			return
		end
	end

	show_picker(filtered_hooks, function(hook)
		if action == "execute" then
			handle_hook_action(hook, "execute")
		elseif action == "edit" then
			handle_hook_action(hook, "edit")
		else
			-- Show action selection
			local actions = { "Execute", "Edit" }

			if hook.executable then
				table.insert(actions, "Make non-executable")
			end

			vim.ui.select(actions, { prompt = "Action for " .. hook.name .. ":" }, function(choice)
				if not choice then
					return
				end

				if choice == "Execute" then
					handle_hook_action(hook, "execute")
				elseif choice == "Make non-executable" then
					handle_hook_action(hook, "toggle_executable")
				end
			end)
		end
	end)
end

-- Convenience functions
function M.execute_hook()
	M.show_hooks({ action = "execute" })
end

function M.edit_hook()
	M.show_hooks({ action = "edit" })
end

-- Create user commands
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

vim.api.nvim_create_user_command("GitHooksExecute", function()
	M.execute_hook()
end, {
	desc = "Quick execute git hook",
})

vim.api.nvim_create_user_command("GitHooksEdit", function()
	M.edit_hook()
end, {
	desc = "Quick edit git hook",
})

return M
