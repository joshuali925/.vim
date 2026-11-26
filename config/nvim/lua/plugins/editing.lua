return {
    { "unblevable/quick-scope", config = function() vim.g.qs_hi_priority = -1 end },
    {
        "Wansmer/treesj",
        install = false,
        keys = { { "n", "gS", "<Cmd>TSJSplit<CR>" }, { "n", "gJ", "<Cmd>TSJJoin<CR>" } },
        config = function() require("treesj").setup({ use_default_keymaps = false, max_join_length = 999 }) end,
    },
    {
        "kylechui/nvim-surround",
        install = false,
        keys = {
            { "n", "ys", "<Plug>(nvim-surround-normal)" },
            { "n", "ds", "<Plug>(nvim-surround-delete)" },
            { "n", "cs", "<Plug>(nvim-surround-change)" },
            { "n", "ysl", "<Plug>(nvim-surround-normal-cur-line)" },
            { "x", "s", "<Plug>(nvim-surround-visual)" },
            { "x", "s<CR>", "<Plug>(nvim-surround-visual-line)<Space>" },
            { "n", "yss", "ysiw", { remap = true } },
            { "n", "yS", "ysg_", { remap = true } },
        },
        init = function() vim.g.nvim_surround_no_mappings = true end,
        config = function()
            require("nvim-surround").setup({
                surrounds = {
                    ["j"] = { add = function() return { { "JSON.stringify(" }, { ")" } } end },
                    ["J"] = { add = function() return { { "JSON.stringify(" }, { ", null, 2)" } } end },
                    ["l"] = { add = function() return { { "console.log('❗', " }, { ")" } } end },
                    ["v"] = { add = function() return { { "${" }, { "}" } } end },
                    ["i"] = { -- modified to make right delimiter optional. ref https://github.com/kylechui/nvim-surround/blob/ae298105122c87bbe0a36b1ad20b06d417c0433e/lua/nvim-surround/config.lua#L96
                        add = function()
                            local left_delimiter = require("nvim-surround.input").get_input("Enter the left delimiter: ")
                            local right_delimiter = left_delimiter and left_delimiter ~= "" and require("nvim-surround.input").get_input("Enter the right delimiter: ")
                            if left_delimiter then return { { left_delimiter }, { right_delimiter ~= "" and right_delimiter or left_delimiter } } end
                        end,
                        find = function() end,
                        delete = function() end,
                    },
                },
            })
        end,
    },
    {
        "monaqa/dial.nvim",
        install = false,
        keys = { { { "n", "x" }, "<C-a>", "<Plug>(dial-increment)" }, { { "n", "x" }, "<C-x>", "<Plug>(dial-decrement)" } },
        config = function()
            local augend = require("dial.augend")
            require("dial.config").augends:register_group({
                default = {
                    augend.integer.alias.binary,
                    augend.integer.alias.decimal,
                    augend.integer.alias.hex,
                    augend.constant.alias.bool,
                    augend.semver.alias.semver,
                    augend.date.alias["%m/%d/%Y"],
                    augend.date.alias["%m/%d/%y"],
                    augend.date.alias["%m/%d"],
                    augend.date.alias["%-m/%-d"],
                    augend.date.alias["%Y-%m-%d"],
                    augend.date.alias["%H:%M:%S"],
                    augend.date.alias["%H:%M"],
                    augend.constant.new({ elements = { "&&", "||" }, word = false, cyclic = true }),
                    augend.constant.new({ elements = { "and", "or" }, word = true, cyclic = true }),
                    augend.constant.new({ elements = { "True", "False" }, word = true, cyclic = true }),
                    augend.constant.new({ elements = { "prev", "next" }, word = true, cyclic = true }),
                    augend.constant.new({ elements = { "_prev", "_next" }, word = false, cyclic = true }),
                    augend.constant.new({ elements = { "prev_", "next_" }, word = false, cyclic = true }),
                    augend.constant.new({ elements = { "[ ]", "[x]" }, word = false, cyclic = true }),
                    augend.constant.new({ elements = { "us-east-1", "us-west-2" }, word = true, cyclic = true }),
                },
            })
        end,
    },
}
