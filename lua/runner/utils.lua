local M = {}

function M.new_task(opts)
	local task = opts
	vim.tbl_deep_extend("force", {
		name = "[no name]",
		argc = "",
		argv = "",
		description = "[no description]",
	}, task)
	return task
end

function M.execute_task(task)
	vim.cmd("split")
	vim.cmd(
		"terminal cd "
			.. vim.fn.shellescape(vim.fn.getcwd())
			.. " && "
			.. vim.fn.shellescape(task.argc .. " " .. table.concat(task.argv, " "))
	)
end

local function format_task(task)
	return ("%s (%s)"):format(task.name, task.argc)
end

function M.picker(type, opts)
	if type == "snacks" then
		return function(choices, on_select)
			local snacks = require("snacks")
			snacks.picker.select(choices, opts, function(task)
				if task then
					on_select(task)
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
					prompt_title = "Tasks",
					finder = finders.new_table({
						results = choices,
						entry_maker = function(entry)
							return {
								value = entry,
								display = format_task,
								ordinal = entry.name,
							}
						end,
					}),
					sorter = conf.generic_sorter(opts),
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
