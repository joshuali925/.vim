local M = {}

local methods = { GET = true, POST = true, PUT = true, PATCH = true, DELETE = true, HEAD = true, OPTIONS = true }
local var_name = "[%w_%-%.]+"
local var_pattern = "{{%s*(" .. var_name .. ")%s*}}"
local var_def = "^@(" .. var_name .. ")%s*=%s*(.-)%s*$"
local response = {}

local function notify(msg, level) vim.notify(msg, level or vim.log.levels.ERROR, { title = "http" }) end

local function is_request_line(line) return methods[line:match("^(%u+)%s+%S") or ""] end

local function is_comment(line) return line:match("^%s*#") or line:match("^%s*//") end

local function ends(line) return line == nil or is_request_line(line) or line:match("^###") end

local function substitute(str, vars)
    for _ = 1, 10 do
        local new = str:gsub(var_pattern, function(name) return vars[name] or vim.env[name] end)
        if new == str then break end
        str = new
    end
    local missing = str:match(var_pattern)
    if missing then error("Unresolved variable: " .. missing, 0) end
    return str
end

local function find_start(lines, cursor)
    for i = cursor, 1, -1 do
        if is_request_line(lines[i]) then return i end
        if lines[i]:match("^###") then break end
    end
    for i = cursor + 1, #lines do
        if is_request_line(lines[i]) then return i end
    end
    error("No request under cursor", 0)
end

local function sigv4_args(spec, url)
    local opts, keys = {}, {}
    for word in spec:gmatch("%S+") do
        local key, value = word:match("^(%a+):(.+)$")
        if key then opts[key] = value else table.insert(keys, word) end
    end
    local access_key, secret_key, token = keys[1], keys[2], opts.token
    if not secret_key and not opts.profile then
        access_key, secret_key, token = vim.env.AWS_ACCESS_KEY_ID, vim.env.AWS_SECRET_ACCESS_KEY, vim.env.AWS_SESSION_TOKEN
    end
    if not (access_key and secret_key) then
        local result = vim.system(vim.list_extend({ "aws", "configure", "export-credentials" }, opts.profile and { "--profile", opts.profile } or {}), { text = true }):wait()
        if result.code ~= 0 then error("aws configure export-credentials failed: " .. vim.trim(result.stderr), 0) end
        local creds = vim.json.decode(result.stdout)
        access_key, secret_key, token = creds.AccessKeyId, creds.SecretAccessKey, creds.SessionToken
    end
    local region_pattern = "^%l%l%-%l+%-%d+$"
    local a, b = (url:match("^%a+://([^/:?#]+)") or ""):match("([%w-]+)%.([%w-]+)%.amazonaws%.com$")
    if b and b:match(region_pattern) then a, b = b, a end
    local from_host = a and a:match(region_pattern)
    local region = opts.region or from_host and a or vim.env.AWS_REGION or vim.env.AWS_DEFAULT_REGION
    local service = opts.service or from_host and b
    if not (region and service) then error("SigV4 needs region:<region> and service:<service>", 0) end
    return vim.list_extend({ "--aws-sigv4", "aws:amz:" .. region .. ":" .. service, "--user", access_key .. ":" .. secret_key }, token and { "-H", "x-amz-security-token: " .. token } or {})
end

local function header_args(name, value, url)
    local auth = name:lower() == "authorization"
    local basic = auth and value:match("^Basic%s+(.-)$")
    if basic and basic:match("[%s:]") then return { "-u", (basic:gsub("%s+", ":", 1)) } end
    if auth and (value .. " "):match("^AWS%s") then return sigv4_args(value:sub(4), url) end
    return { "-H", name .. ": " .. value }
end

local function parse()
    local lines = vim.api.nvim_buf_get_lines(0, 0, -1, false)
    local vars = {}
    for _, line in ipairs(lines) do
        local name, value = line:match(var_def)
        if name then vars[name] = value end
    end
    local start = find_start(lines, vim.api.nvim_win_get_cursor(0)[1])
    local stop = start + 1
    while not ends(lines[stop]) do stop = stop + 1 end
    while stop - 1 > start and (not lines[stop - 1]:match("%S") or is_comment(lines[stop - 1]) or lines[stop - 1]:match(var_def)) do
        stop = stop - 1
    end
    local method, url = lines[start]:match("^(%u+)%s+(%S+)")
    local i = start + 1
    while i < stop and lines[i]:match("^%s*[?&]") do
        url = url .. vim.trim(lines[i])
        i = i + 1
    end
    url = substitute(url, vars)
    local args = vim.list_extend({ "curl", "-sS", "-k", url }, method == "HEAD" and { "-I" } or { "-X", method })
    while i < stop and lines[i]:match("%S") do
        local name, value = lines[i]:match("^([^:]+):%s*(.-)%s*$")
        if name and not is_comment(lines[i]) then vim.list_extend(args, header_args(substitute(vim.trim(name), vars), substitute(value, vars), url)) end
        i = i + 1
    end
    return args, substitute(table.concat(vim.list_slice(lines, i + 1, stop - 1), "\n"), vars), method
end

local function format_size(bytes)
    if bytes < 1024 then return bytes .. "B" end
    if bytes < 1048576 then return string.format("%.1fKB", bytes / 1024) end
    return string.format("%.1fMB", bytes / 1048576)
end

local function show()
    local buf = response.view_headers and response.headers_buf or response.body_buf
    local win = vim.fn.bufwinid(response.body_buf)
    if win == -1 then win = vim.fn.bufwinid(response.headers_buf) end
    if win == -1 then win = vim.api.nvim_open_win(buf, false, { split = "right", win = -1 }) else vim.api.nvim_win_set_buf(win, buf) end
    local function tab(name, active) return active and "%#Title#" .. name .. "%*" or name end
    vim.wo[win].winbar = response.winbar .. "%=" .. tab("Body", not response.view_headers) .. " │ " .. tab("Headers", response.view_headers) .. " %#Comment#<Tab>%*"
end

local function ensure_buffers()
    if response.body_buf and vim.api.nvim_buf_is_loaded(response.body_buf) and vim.api.nvim_buf_is_loaded(response.headers_buf) then return end
    for _, buf in pairs({ response.body_buf, response.headers_buf }) do pcall(vim.api.nvim_buf_delete, buf, { force = true }) end
    response.body_buf, response.headers_buf = vim.api.nvim_create_buf(false, true), vim.api.nvim_create_buf(false, true)
    for _, buf in ipairs({ response.body_buf, response.headers_buf }) do
        vim.bo[buf].filetype = "http_response"
        vim.keymap.set("n", "<Tab>", function()
            response.view_headers = not response.view_headers
            show()
        end, { buffer = buf })
    end
    vim.api.nvim_buf_call(response.headers_buf, function()
        vim.cmd([=[
            syntax match httpResponseHeader /^[^:[:space:]]\+:/
            syntax match httpResponseStart /^\(\u\+ \S\+\|HTTP\/\S\+\) .*/
            highlight default link httpResponseHeader Identifier
            highlight default link httpResponseStart Title
        ]=])
    end)
end

local function render_body(lines, lang)
    local buf = response.body_buf
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    pcall(vim.treesitter.stop, buf)
    vim.bo[buf].syntax = ""
    if lang ~= "" and not pcall(vim.treesitter.start, buf, lang) then vim.bo[buf].syntax = lang end
    show()
end

local function on_exit(result)
    local verbose, time, size, content_type = result.stderr:match("^(.-)\n?([%d.]+) (%d+) ?([^\n]*)$")
    local headers, errors = { [">"] = {}, ["<"] = {} }, {}
    for _, line in ipairs(vim.split(verbose or result.stderr, "\n", { plain = true })) do
        local direction, text = line:gsub("\r$", ""):match("^([<>]) (.*)$")
        if direction then
            if text:match("^HTTP/") then headers[direction] = {} end
            if text ~= "" then table.insert(headers[direction], text) end
        elseif line:match("%S") and not line:match("^[*{}]") then
            table.insert(errors, line)
        end
    end
    ensure_buffers()
    vim.api.nvim_buf_set_lines(response.headers_buf, 0, -1, false, vim.list_extend(vim.list_extend(headers[">"], { "" }), headers["<"]))
    if result.code ~= 0 then
        response.winbar = "curl exited with " .. result.code
        return render_body(errors, "")
    end
    local status = vim.trim((headers["<"][1] or ""):gsub("^HTTP/%S+%s+", ""))
    local limit = require("states").size_threshold * 5
    local lang = content_type:match("json") or content_type:match("html") or content_type:match("xml") or ""
    local function finish(body)
        local truncated = #body > limit
        response.winbar = table.concat({ status, math.floor(time * 1000) .. "ms", format_size(tonumber(size)) }, " · ") .. (truncated and " · truncated" or "")
        render_body(vim.split(body:sub(1, limit):gsub("\n$", ""), "\n", { plain = true }), lang)
    end
    if lang ~= "json" or #result.stdout > limit or vim.fn.executable("jq") == 0 then return finish(result.stdout) end
    vim.system({ "jq", "." }, { stdin = result.stdout, text = true }, vim.schedule_wrap(function(formatted) finish(formatted.code == 0 and formatted.stdout or result.stdout) end))
end

function M.run()
    local ok, args, body, method = pcall(parse)
    if not ok then return notify(args) end
    if response.job then response.job:kill(9) end
    vim.list_extend(args, { "-v", "-w", "%{stderr}\n%{time_total} %{size_download} %{content_type}" })
    if body ~= "" then vim.list_extend(args, { "--data-binary", "@-" }) end
    if method == "HEAD" then vim.list_extend(args, { "-o", "/dev/null" }) end
    local job
    job = vim.system(args, { stdin = body ~= "" and body, text = true }, vim.schedule_wrap(function(result)
        if response.job ~= job then return end
        response.job = nil
        on_exit(result)
    end))
    response.job = job
end

function M.copy()
    local ok, args, body = pcall(parse)
    if not ok then return notify(args) end
    if body ~= "" then vim.list_extend(args, { "--data-raw", body }) end
    vim.fn.setreg("+", table.concat(vim.tbl_map(function(arg) return arg:match("^[%w%-_./:=@,+]+$") and arg or vim.fn.shellescape(arg) end, args), " "))
    notify("Copied curl", vim.log.levels.INFO)
end

return M
