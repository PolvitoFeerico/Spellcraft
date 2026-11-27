local translation_path = "data/translations/common.csv"
local translations = ModTextFileGetContent(translation_path)

local reference = translations:match(
    "inventory_actiontype_passive,[^\r\n]+"
)

if reference then
    local _, separators = reference:gsub(",", "")

    local row = "inventory_actiontype_hestiagores"
        .. string.rep(",Hestiagores", 11)
        .. string.rep(",", separators - 11)

    if not translations:find(
        "inventory_actiontype_hestiagores,", 1, true
    ) then
        ModTextFileSetContent(
            translation_path,
            (translations .. "\n" .. row .. "\n"):gsub("\r", ""):gsub("\n\n+", "\n")
        )
    end
end

ModLuaFileAppend(
    "data/scripts/gun/gun_actions.lua",
    "mods/engine_lab/files/actions.lua"
)

-- EXT-001: experimental native category label (Noita x86, known build).
-- Noita.exe on disk is not modified. Close the process to remove the patch.
local function install_hestiagores()
    local ffi = require("ffi")
    if ffi.arch ~= "x86" or ffi.os ~= "Windows" then
        return false, "ARCHITECTURE ERROR"
    end

    ffi.cdef[[
        void* __stdcall GetModuleHandleA(const char*);
        void* __stdcall GetCurrentProcess(void);
        void* __stdcall VirtualAlloc(void*, size_t, uint32_t, uint32_t);
        int __stdcall VirtualFree(void*, size_t, uint32_t);
        int __stdcall VirtualProtect(void*, size_t, uint32_t, uint32_t*);
        int __stdcall FlushInstructionCache(void*, const void*, size_t);
        int __stdcall ReadProcessMemory(void*, const void*, void*, size_t, size_t*);
    ]]

    local kernel32 = ffi.load("kernel32")
    local process = kernel32.GetCurrentProcess()
    local module = kernel32.GetModuleHandleA(nil)
    if module == nil then return false, "MODULE ERROR" end

    local base = tonumber(ffi.cast("uintptr_t", module))
    local address = base + 0x75F6A1
    local old_address = base + 0x75F6FC
    local default_address = base + 0x75F6EA
    local common_address = base + 0x75F6E3

    local capacity = 256
    local table_size = capacity * 4
    local page_size = 0x1000
    local total_size = 2 * page_size
    local key_offset = 0x400
    local marker_offset = 0x440
    local key = "$inventory_actiontype_hestiagores" .. "\0"
    local marker = "ENGINE_LAB_EXT001_V1" .. "\0"

    local function read_memory(addr, size)
        local bytes = ffi.new("uint8_t[?]", size)
        local count = ffi.new("size_t[1]")
        local ok = kernel32.ReadProcessMemory(
            process, ffi.cast("const void*", addr), bytes, size, count
        )
        if ok == 0 or tonumber(count[0]) ~= size then return nil end
        return bytes
    end

    local function u32le(value)
        value = value % 4294967296
        local result = {}
        for i = 1, 4 do
            result[i] = string.char(value % 256)
            value = math.floor(value / 256)
        end
        return table.concat(result)
    end

    local function expected_stub(table_address)
        local stub_address = table_address + page_size
        -- PUSH imm32 (translation key), JMP rel32 (original common path).
        return string.char(0x68) .. u32le(table_address + key_offset)
            .. string.char(0xE9) .. u32le(common_address - (stub_address + 10))
    end

    local function validate_table(table_address, installed)
        local data = read_memory(table_address, installed and page_size or 32)
        if not data then return false, "TABLE READ ERROR" end
        local entries = ffi.cast("const uint32_t*", data)

        for i = 0, 7 do
            if tonumber(entries[i]) ~= base + 0x75F6AD + i * 7 then
                return false, "ORIGINAL ENTRY ERROR"
            end
        end

        if installed then
            if tonumber(entries[8]) ~= table_address + page_size then
                return false, "HESTIAGORES ENTRY ERROR"
            end
            for i = 9, capacity - 1 do
                if tonumber(entries[i]) ~= default_address then
                    return false, "DEFAULT ENTRY ERROR"
                end
            end
            if ffi.string(ffi.cast("const uint8_t*", data) + key_offset, #key) ~= key
                or ffi.string(ffi.cast("const uint8_t*", data) + marker_offset, #marker) ~= marker then
                return false, "UNKNOWN TABLE DATA"
            end
            local stub = read_memory(table_address + page_size, 10)
            if not stub or ffi.string(stub, 10) ~= expected_stub(table_address) then
                return false, "STUB VALIDATION ERROR"
            end
        end
        return true
    end

    local head = read_memory(address, 12)
    if not head then return false, "SIGNATURE READ ERROR" end
    local expected = {0x83, 0xFA, 0x07, 0x77, 0x44, 0xFF, 0x24, 0x95}
    local limit = tonumber(head[2])
    if limit ~= 7 and limit ~= 8 then
        return false, "UNKNOWN LIMIT"
    end
    for i = 0, 7 do
        if i ~= 2 and head[i] ~= expected[i + 1] then
            return false, "SIGNATURE ERROR"
        end
    end
    local active_address = tonumber(ffi.cast("const uint32_t*", ffi.cast("const uint8_t*", head) + 8)[0])

    if limit == 8 then
        if active_address == old_address or active_address % page_size ~= 0 then
            return false, "UNKNOWN ACTIVE TABLE"
        end
        local ok, error_message = validate_table(active_address, true)
        if not ok then return false, error_message end
        return true, "ALREADY INSTALLED / RESTART OK"
    end

    if active_address ~= old_address then return false, "TABLE ADDRESS ERROR" end
    local ok, error_message = validate_table(old_address, false)
    if not ok then return false, error_message end

    -- First page: table, key, marker (RW). Second page: native stub (RX).
    local buffer = kernel32.VirtualAlloc(nil, total_size, 0x3000, 0x04)
    if buffer == nil then return false, "ALLOCATION ERROR" end

    local new_address = tonumber(ffi.cast("uintptr_t", buffer))
    local bytes = ffi.cast("uint8_t*", buffer)
    local new_table = ffi.cast("uint32_t*", buffer)
    local stub = bytes + page_size
    for i = 0, capacity - 1 do new_table[i] = default_address end
    for i = 0, 7 do new_table[i] = base + 0x75F6AD + i * 7 end
    new_table[8] = new_address + page_size
    ffi.copy(bytes + key_offset, key, #key)
    ffi.copy(bytes + marker_offset, marker, #marker)
    local code = expected_stub(new_address)
    ffi.copy(stub, code, #code)

    local protection = ffi.new("uint32_t[1]")
    if kernel32.VirtualProtect(stub, page_size, 0x20, protection) == 0 then
        kernel32.VirtualFree(buffer, 0, 0x8000)
        return false, "STUB PROTECTION ERROR"
    end
    if kernel32.FlushInstructionCache(process, stub, #code) == 0 then
        kernel32.VirtualFree(buffer, 0, 0x8000)
        return false, "STUB CACHE ERROR"
    end

    ok, error_message = validate_table(new_address, true)
    if not ok then
        kernel32.VirtualFree(buffer, 0, 0x8000)
        return false, error_message
    end

    -- Experimental startup patch: not safe against arbitrary concurrent patching.
    local original = ffi.cast("uint8_t*", address)
    local operand = ffi.cast("uint32_t*", original + 8)
    if kernel32.VirtualProtect(original, 12, 0x40, protection) == 0 then
        kernel32.VirtualFree(buffer, 0, 0x8000)
        return false, "PROTECTION ERROR"
    end

    operand[0] = new_address
    original[2] = 8

    local restored = ffi.new("uint32_t[1]")
    local restore_ok = kernel32.VirtualProtect(original, 12, protection[0], restored)
    local flush_ok = kernel32.FlushInstructionCache(process, original, 12)
    -- Once published, never free the allocation while the JMP can reference it.
    if restore_ok == 0 or flush_ok == 0 then
        return false, "ERROR - CLOSE GAME COMPLETELY"
    end

    local check = read_memory(address, 12)
    if not check or check[2] ~= 8
        or tonumber(ffi.cast("const uint32_t*", ffi.cast("const uint8_t*", check) + 8)[0]) ~= new_address then
        return false, "PATCH CHECK ERROR - CLOSE GAME COMPLETELY"
    end
    GamePrint(string.format("New table: %08X", new_address))
    return true, "HESTIAGORES INSTALLED"
end

-- EXT-001: independent experimental inventory background selector.
-- Category 8 uses the approved standalone resource in this mod.
local function install_hestiagores_graphics()
    local ffi = require("ffi")
    -- Windows FFI declarations are registered by install_hestiagores first.
    if ffi.arch ~= "x86" or ffi.os ~= "Windows" then
        return false, "ARCHITECTURE ERROR"
    end
    local kernel32 = ffi.load("kernel32")
    local process = kernel32.GetCurrentProcess()
    local module = kernel32.GetModuleHandleA(nil)
    if module == nil then return false, "MODULE ERROR" end
    local base = tonumber(ffi.cast("uintptr_t", module))
    local address = base + 0x753A54
    local old_address = base + 0x753B74
    local default_address = base + 0x753B54
    local first_case = base + 0x753A64
    local common_address = base + 0x753A69
    local capacity = 256
    local page_size = 0x1000
    local total_size = 2 * page_size
    local path_offset = 0x400
    local marker_offset = 0x480
    local asset = "mods/engine_lab/files/item_bg_hestiagores.png" .. "\0"
    local marker = "ENGINE_LAB_GRAPHICS_EXT001_V2" .. "\0"

    local function read_memory(addr, size)
        local bytes = ffi.new("uint8_t[?]", size)
        local count = ffi.new("size_t[1]")
        local ok = kernel32.ReadProcessMemory(
            process, ffi.cast("const void*", addr), bytes, size, count
        )
        if ok == 0 or tonumber(count[0]) ~= size then return nil end
        return bytes
    end

    local function u32le(value)
        value = value % 4294967296
        local result = {}
        for i = 1, 4 do
            result[i] = string.char(value % 256)
            value = math.floor(value / 256)
        end
        return table.concat(result)
    end

    local function expected_stub(table_address)
        local stub_address = table_address + page_size
        return string.char(0x68) .. u32le(table_address + path_offset)
            .. string.char(0xE9) .. u32le(common_address - (stub_address + 10))
    end

    local function validate_table(table_address, installed)
        local data = read_memory(table_address, installed and page_size or 32)
        if not data then return false, "TABLE READ ERROR" end
        local entries = ffi.cast("const uint32_t*", data)
        for i = 0, 7 do
            if tonumber(entries[i]) ~= first_case + i * 0x1E then
                return false, "ORIGINAL ENTRY ERROR"
            end
        end
        if installed then
            if tonumber(entries[8]) ~= table_address + page_size then
                return false, "HESTIAGORES ENTRY ERROR"
            end
            for i = 9, capacity - 1 do
                if tonumber(entries[i]) ~= default_address then
                    return false, "DEFAULT ENTRY ERROR"
                end
            end
            if ffi.string(ffi.cast("const uint8_t*", data) + marker_offset, #marker) ~= marker
                or ffi.string(ffi.cast("const uint8_t*", data) + path_offset, #asset) ~= asset then
                return false, "UNKNOWN TABLE DATA"
            end
            local stub = read_memory(table_address + page_size, 10)
            if not stub or ffi.string(stub, 10) ~= expected_stub(table_address) then
                return false, "STUB VALIDATION ERROR"
            end
        end
        return true
    end

    -- Verify the original MOV ECX,ESI and CALL destination reused by the stub.
    local common = read_memory(common_address, 7)
    local expected_common = string.char(0x8B, 0xCE, 0xE8)
        .. u32le((base + 0x39530) - (common_address + 7))
    if not common or ffi.string(common, 7) ~= expected_common then
        return false, "COMMON PATH SIGNATURE ERROR"
    end

    local head = read_memory(address, 16)
    if not head then return false, "SIGNATURE READ ERROR" end
    local expected = {0x83, 0xF8, 0x07, 0x0F, 0x87, 0xF7,
                      0x00, 0x00, 0x00, 0xFF, 0x24, 0x85}
    local limit = tonumber(head[2])
    if limit ~= 7 and limit ~= 8 then return false, "UNKNOWN LIMIT" end
    for i = 0, 11 do
        if i ~= 2 and head[i] ~= expected[i + 1] then
            return false, "SIGNATURE ERROR"
        end
    end
    local active_address = tonumber(ffi.cast("const uint32_t*", ffi.cast("const uint8_t*", head) + 12)[0])
    if limit == 8 then
        if active_address == old_address or active_address % page_size ~= 0 then
            return false, "UNKNOWN ACTIVE TABLE"
        end
        local ok, message = validate_table(active_address, true)
        if not ok then return false, message end
        return true, "ALREADY INSTALLED / RESTART OK"
    end
    if active_address ~= old_address then return false, "TABLE ADDRESS ERROR" end
    local ok, message = validate_table(old_address, false)
    if not ok then return false, message end

    local buffer = kernel32.VirtualAlloc(nil, total_size, 0x3000, 0x04)
    if buffer == nil then return false, "ALLOCATION ERROR" end
    local new_address = tonumber(ffi.cast("uintptr_t", buffer))
    local bytes = ffi.cast("uint8_t*", buffer)
    local new_table = ffi.cast("uint32_t*", buffer)
    for i = 0, capacity - 1 do new_table[i] = default_address end
    for i = 0, 7 do new_table[i] = first_case + i * 0x1E end
    new_table[8] = new_address + page_size
    ffi.copy(bytes + path_offset, asset, #asset)
    ffi.copy(bytes + marker_offset, marker, #marker)
    local stub = bytes + page_size
    local code = expected_stub(new_address)
    ffi.copy(stub, code, #code)
    local stub_protection = ffi.new("uint32_t[1]")
    if kernel32.VirtualProtect(stub, page_size, 0x20, stub_protection) == 0 then
        kernel32.VirtualFree(buffer, 0, 0x8000)
        return false, "STUB PROTECTION ERROR"
    end
    if kernel32.FlushInstructionCache(process, stub, #code) == 0 then
        kernel32.VirtualFree(buffer, 0, 0x8000)
        return false, "STUB CACHE ERROR"
    end
    ok, message = validate_table(new_address, true)
    if not ok then
        kernel32.VirtualFree(buffer, 0, 0x8000)
        return false, message
    end

    -- Startup-only experimental patch. No concurrent patching guarantee.
    local original = ffi.cast("uint8_t*", address)
    local operand = ffi.cast("uint32_t*", original + 12)
    local protection = ffi.new("uint32_t[1]")
    if kernel32.VirtualProtect(original, 16, 0x40, protection) == 0 then
        kernel32.VirtualFree(buffer, 0, 0x8000)
        return false, "PROTECTION ERROR"
    end
    operand[0] = new_address
    original[2] = 8
    local restored = ffi.new("uint32_t[1]")
    local restore_ok = kernel32.VirtualProtect(original, 16, protection[0], restored)
    local flush_ok = kernel32.FlushInstructionCache(process, original, 16)
    -- Never release a published table while the native JMP can reference it.
    if restore_ok == 0 or flush_ok == 0 then
        return false, "ERROR - CLOSE GAME COMPLETELY"
    end
    local check = read_memory(address, 16)
    if not check or check[2] ~= 8
        or tonumber(ffi.cast("const uint32_t*", ffi.cast("const uint8_t*", check) + 12)[0]) ~= new_address then
        return false, "PATCH CHECK ERROR - CLOSE GAME COMPLETELY"
    end
    GamePrint(string.format("Graphics table: %08X", new_address))
    return true, "HESTIAGORES BACKGROUND INSTALLED"
end

function OnPlayerSpawned(player)

    local translation = GameTextGet("$inventory_actiontype_hestiagores")
    GamePrint("Translation: " .. tostring(translation))
    if translation ~= "Hestiagores" then
        GamePrint("Engine Lab: TRANSLATION ERROR")
        return
    end

    local called, ok, message = pcall(install_hestiagores)
    if not called then
        GamePrint("Engine Lab: LUA ERROR")
        print(tostring(ok))
        return
    end
    GamePrint("Engine Lab: " .. message)
    if not ok then return end

    local graphics_called, graphics_ok, graphics_message = pcall(install_hestiagores_graphics)
    if not graphics_called then
        GamePrint("Engine Lab Graphics: LUA ERROR")
        print(tostring(graphics_ok))
        return
    end
    GamePrint("Engine Lab Graphics: " .. graphics_message)
    if not graphics_ok then return end

    if GameHasFlagRun("engine_lab_spawned") then
        GamePrint("Engine Lab: SAVE RESUME OK")
        return
    end

    GameAddFlagRun("engine_lab_spawned")
    local x, y = EntityGetTransform(player)
    CreateItemActionEntity("ENGINE_LAB_CONTROL", x + 20, y)
end

