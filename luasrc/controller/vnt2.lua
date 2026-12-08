-- -*- coding: utf-8 -*-
--
-- luci-app-vnt2-web 控制器
--   /admin/services/vnt2            页面：状态 + 版本选择/上传 + 启停 + 后台入口
--   /admin/services/vnt2/ctrl       启停 / 开机自启 动作
--   /admin/services/vnt2/upload     浏览器上传 / 切换 vnt2_web | vnt2_web_mini
--   /admin/services/vnt2/download   从 URL 下载安装
--
module("luci.controller.vnt2", package.seeall)

local http = require "luci.http"
local disp = require "luci.dispatcher"
local sys  = require "luci.sys"
local fs   = require "nixio.fs"

local PROG_DIR     = "/usr/bin"
local TMP_UP       = "/tmp/vnt2_web.upload"
local INIT         = "/etc/init.d/vnt2"
local DEFAULT_PROG = "vnt2_web"

-- 允许管理的程序名白名单（避免拼接路径时被注入）
local PROGS = { "vnt2_web", "vnt2_web_mini" }

local function valid_prog(name)
	for _, p in ipairs(PROGS) do
		if name == p then return true end
	end
	return false
end

local function prog_path(name)
	return PROG_DIR .. "/" .. name
end

-- 当前选中的程序：读 UCI，缺失或非法时回落到默认值
local function current_prog()
	local p = (sys.exec("uci -q get vnt2.main.prog 2>/dev/null") or ""):gsub("%s", "")
	if valid_prog(p) then return p end
	return DEFAULT_PROG
end

function index()
	-- 菜单始终显示：这样才能在还没装程序文件时进入页面上传
	entry({"admin", "services", "vnt2"}, template("vnt2"), _("VNT2 Client"), 60)
	entry({"admin", "services", "vnt2", "ctrl"},     call("action_ctrl"))
	entry({"admin", "services", "vnt2", "upload"},   call("action_upload"))
	entry({"admin", "services", "vnt2", "switch"},   call("action_switch"))
	entry({"admin", "services", "vnt2", "download"}, call("action_download"))
end

local function back(msg)
	http.redirect(disp.build_url("admin", "services", "vnt2") .. "?msg=" .. http.urlencode(msg or ""))
end

-- 记录当前选中的程序，供 init 脚本启动时使用
local function set_prog(name)
	sys.call(string.format("uci -q set vnt2.main.prog='%s' && uci -q commit vnt2", name))
end

-- 把 /tmp 里已收到的文件安装到指定程序名并赋予可执行权限
local function install_bin(name)
	if not fs.access(TMP_UP) then
		return false, "没有收到上传的文件"
	end

	local st = fs.stat(TMP_UP)
	if not st or (st.size or 0) < 1024 then
		fs.remove(TMP_UP)
		return false, "文件过小，可能不是有效的 vnt2_web / vnt2_web_mini 程序"
	end

	-- 校验 ELF 魔数，避免把普通文件当程序装进去
	local iself = false
	local fh = io.open(TMP_UP, "rb")
	if fh then
		local magic = fh:read(4)
		fh:close()
		if magic == "\127ELF" then iself = true end
	end
	if not iself then
		fs.remove(TMP_UP)
		return false, "该文件不是 Linux 可执行文件（ELF），请上传与路由器架构匹配的程序文件"
	end

	local target = prog_path(name)
	local rc = sys.call(string.format("cp -f '%s' '%s' && chmod 755 '%s'", TMP_UP, target, target))
	fs.remove(TMP_UP)
	if rc ~= 0 then
		return false, "写入 " .. target .. " 失败，可能是路由器存储空间不足"
	end

	return true
end

function action_ctrl()
	local op = http.formvalue("op")
	local cmd

	if op == "start" then
		cmd = INIT .. " start"
	elseif op == "stop" then
		cmd = INIT .. " stop"
	elseif op == "restart" then
		cmd = INIT .. " restart"
	elseif op == "enable" then
		cmd = INIT .. " enable"
	elseif op == "disable" then
		cmd = INIT .. " disable"
	end

	if cmd then
		sys.call(cmd .. " >/dev/null 2>&1")
	end

	back("操作已执行")
end

-- “切换到…”：目标版本由页面传入（以“当前正在运行的版本”为准算出）。
-- 不要求上传文件，但目标版本的程序文件必须已安装。
function action_switch()
	local target = http.formvalue("target") or ""
	if not valid_prog(target) then
		local cur = current_prog()
		target = DEFAULT_PROG
		for _, p in ipairs(PROGS) do
			if p ~= cur then target = p end
		end
	end

	if not fs.access(prog_path(target)) then
		back("未发现 " .. prog_path(target) .. "，请先上传该版本的程序文件")
		return
	end

	set_prog(target)
	sys.call(INIT .. " restart >/dev/null 2>&1")
	back("已切换到 " .. target .. "，服务已重启")
end

function action_upload()
	local fp
	local got = false
	local werr

	-- 注意：setfilehandler 必须放在函数体最前面，且随后要调用一次 formvalue，
	--       否则上传解析不会被触发
	http.setfilehandler(function(meta, chunk, eof)
		if not fp then
			fp = io.open(TMP_UP, "wb")
			if not fp then
				werr = "无法在 /tmp 创建临时文件（存储空间不足？）"
				return
			end
		end
		if chunk then fp:write(chunk) end
		if eof then
			fp:close()
			fp = nil
			got = true
		end
	end)

	-- 第一次 formvalue 会触发整个请求体解析（包含上面的文件）
	local prog = http.formvalue("prog") or ""
	if not valid_prog(prog) then prog = current_prog() end

	if werr then
		back(werr)
		return
	end

	if not got then
		back("没有收到上传的文件，请重新选择与路由器架构匹配的 vnt2_web 或 vnt2_web_mini")
		return
	end

	local ok, msg = install_bin(prog)
	if ok then
		set_prog(prog)
		sys.call(INIT .. " restart >/dev/null 2>&1")
		back("上传成功，已安装到 " .. prog_path(prog) .. " 并重启服务")
	else
		back(msg)
	end
end

function action_download()
	local url  = http.formvalue("url")  or ""
	local prog = http.formvalue("prog") or ""
	if not valid_prog(prog) then prog = current_prog() end

	if not url:match("^https?://") then
		back("请填写以 http:// 或 https:// 开头的完整下载地址")
		return
	end
	-- 只允许常规 URL 字符，避免把地址拼进 shell 时被注入
	if not url:match("^https?://[%w%-%._~:/?%%#=&+@]+$") then
		back("下载地址包含非法字符，已拒绝")
		return
	end

	fs.remove(TMP_UP)

	local dl
	if fs.access("/usr/bin/curl") then
		dl = string.format("curl -fLk -o '%s' '%s' >/dev/null 2>&1", TMP_UP, url)
	else
		dl = string.format("wget -O '%s' '%s' >/dev/null 2>&1", TMP_UP, url)
	end

	local rc = sys.call(dl)
	if rc ~= 0 or not fs.access(TMP_UP) then
		back("下载失败，请检查地址与网络；也可在本机下载后改用上面的上传功能")
		return
	end

	local ok, msg = install_bin(prog)
	if ok then
		set_prog(prog)
		sys.call(INIT .. " restart >/dev/null 2>&1")
		back("下载并安装成功，已重启服务")
	else
		back(msg)
	end
end
