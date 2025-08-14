local M = {}

-- Check if file exists
function M.file_exists(path)
	local stat = vim.loop.fs_stat(path)
	return stat and stat.type == "file"
end

-- Check if directory exists
function M.dir_exists(path)
	local stat = vim.loop.fs_stat(path)
	return stat and stat.type == "directory"
end

-- Check if file is executable (cross-platform)
function M.is_executable(path)
	local stat = vim.loop.fs_stat(path)
	if not stat then
		return false
	end

	-- On Windows, check file extension or just assume executable if it exists
	if vim.fn.has("win32") == 1 then
		return path:match("%.exe$") or path:match("%.bat$") or path:match("%.cmd$") or true
	end

	-- On Unix-like systems, check if any execute bit is set
	-- Mode is a number representing file permissions
	local exec_bits = 0x49 -- 0o111 in octal (owner, group, other execute bits)
	return bit and bit.band(stat.mode, exec_bits) ~= 0 or stat.mode % 2 == 1
end

-- Get hook description based on name
function M.get_hook_description(name)
	local descriptions = {
		["applypatch-msg"] = "Edit commit message during git am",
		["pre-applypatch"] = "Run before applying patch during git am",
		["post-applypatch"] = "Run after applying patch during git am",
		["pre-commit"] = "Run before creating commit",
		["prepare-commit-msg"] = "Prepare commit message",
		["commit-msg"] = "Edit or validate commit message",
		["post-commit"] = "Run after creating commit",
		["pre-rebase"] = "Run before rebasing",
		["post-checkout"] = "Run after checkout or switch",
		["post-merge"] = "Run after merge",
		["pre-push"] = "Run before pushing",
		["post-update"] = "Run after updating refs (bare repo)",
		["pre-auto-gc"] = "Run before automatic garbage collection",
		["post-rewrite"] = "Run after rewriting commits",
		["pre-receive"] = "Run before receiving objects (server-side)",
		["update"] = "Run when updating refs (server-side)",
		["post-receive"] = "Run after receiving objects (server-side)",
		["fsmonitor-watchman"] = "Query file system monitor",
		["p4-changelist"] = "Edit Perforce changelist message",
		["p4-prepare-changelist"] = "Prepare Perforce changelist",
		["p4-post-changelist"] = "Run after Perforce submit",
		["p4-pre-submit"] = "Run before Perforce submit",
		["push-to-checkout"] = "Run when pushing to checked out branch",
	}

	return descriptions[name]
end

function M.picker(type, opts)
	if type == "snacks" then
		return function(choices, on_select)
			local snacks = require("snacks")
			snacks.picker.select(choices, opts, function(item)
				if item and item.data then
					on_select(item.data)
				end
			end)
		end
	elseif type == "telescope" then
		vim.notify("telescope is currently not really supported", vim.log.levels.ERROR, { titles = "Runner" })
		return function(choices, on_select)
			local pickers = require("telescope.pickers")
			local finders = require("telescope.finders")
			local conf = require("telescope.config").values
			local actions = require("telescope.actions")
			local action_state = require("telescope.actions.state")

			pickers
				.new(opts, {
					prompt_title = "Git Hooks",
					finder = finders.new_table({
						results = choices,
						entry_maker = function(entry)
							return {
								value = entry,
								display = opts.format_hook_display,
								ordinal = entry.name,
							}
						end,
					}),
					sorter = conf.generic_sorter(opts),
					previewer = require("telescope.previewers").new_buffer_previewer({
						title = "Hook Content",
						define_preview = function(self, entry)
							local hook = entry.value
							vim.api.nvim_buf_call(self.state.bufnr, function()
								local lines = vim.fn.readfile(hook.path)
								vim.api.nvim_buf_set_lines(self.state.bufnr, 0, -1, false, lines)
								vim.bo[self.state.bufnr].filetype = "sh"
							end)
						end,
					}),
					attach_mappings = function(prompt_bufnr, map)
						actions.select_default:replace(function()
							actions.close(prompt_bufnr)
							local selection = action_state.get_selected_entry()
							if selection then
								on_select(selection.value)
							end
						end)

						-- Additional mapping to make hook executable
						map("i", "<C-x>", function()
							local selection = action_state.get_selected_entry()
							if selection then
								local hook = selection.value
								vim.fn.system('chmod +x "' .. hook.path .. '"')
								vim.notify("Made executable: " .. hook.name, vim.log.levels.INFO)
							end
						end)

						-- Additional mapping to edit hook
						map("i", "<C-e>", function()
							actions.close(prompt_bufnr)
							local selection = action_state.get_selected_entry()
							if selection then
								vim.cmd("edit " .. selection.value.path)
							end
						end)

						return true
					end,
				})
				:find()
		end
	else
		return function(choices, on_select)
			vim.ui.select(choices, opts, function(choice, idx)
				if choice and idx then
					on_select(choices[idx])
				end
			end)
		end
	end
end

function M.get_picker_callback(opts)
	local has_snacks = pcall(require, "snacks")
	local has_telescope = pcall(require, "telescope")

	if has_snacks and require("snacks").picker then
		return M.picker("snacks", opts)
	elseif has_telescope then
		return M.picker("telescope", opts)
	else
		return M.picker("vim_ui", opts)
	end
end

return M
