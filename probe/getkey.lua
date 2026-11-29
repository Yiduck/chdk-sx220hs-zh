-- 仅用于在【你自己的相机】上读取本机 ROM 数据；脚本不含任何密钥值。
-- 使用者需自行确认所在司法辖区对规避技术措施的规定（如 DMCA 1201）。
--[[
@title ROM key bytes (paged)
@chdk_version 1.5
]]

-- 3 pages, 2 chunks per page. Each chunk = 3 short lines (<=17 chars) so nothing wraps.
-- Press any button to go to the next page. Photo each page.

local base = { 0xFFFF3600, 0xFFFF3610, 0xFFFF3620, 0xFFFF3630,
               0xFF49B4C0, 0xFF49B4D0 }

local function byte_at(a)
    local b = peek(a, 1)
    if b == nil then return "??" end
    return string.format("%02X", b)
end

local function chunk(a)
    local s1 = ""
    local s2 = ""
    local i = 0
    while i < 8 do
        s1 = s1 .. byte_at(a + i)
        i = i + 1
    end
    i = 8
    while i < 16 do
        s2 = s2 .. byte_at(a + i)
        i = i + 1
    end
    print(string.format("%08X", a))
    print(s1)
    print(s2)
end

local page = 0
while page < 3 do
    chunk(base[page * 2 + 1])
    chunk(base[page * 2 + 2])
    page = page + 1
    if page < 3 then
        print("-- press any key --")
        wait_click()
    end
end
print("done")
