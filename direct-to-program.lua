--[[
direct-to-program.lua  -  Script for OBS Studio 30+ (Tools > Scripts)
Lua is built into OBS: nothing to install (Windows, Linux, macOS).

Hotkeys that send a scene STRAIGHT to Program, without going through the
preview: the selection in the scene list stays where the operator left it.

  1. Each scene in the list gets an entry "Direct to Program: <scene> (keep
     preview)" in Settings > Hotkeys, where its key is set. The scene goes on
     air with the current transition.
  2. Recommended: uncheck "Swap Preview/Program Scenes After Transitioning"
     (gear of the Transition button). With that option on, the script puts
     the preview back where it was as soon as the transition ends.
  3. Renaming a listed scene in OBS updates the list and keeps its hotkey.
  4. Removing a scene from the list keeps its hotkey, in case it comes back.
  5. Made for fixed scenes, whose names do not change. To use it with a scene
     of sequence-to-scenes.lua, turn off that script's trail: the trail
     marks change the scene names.

Requirements: OBS 30+. Made for Studio Mode; outside it, the hotkey just
switches scenes.
]]

local obs = obslua

local LIST_KEY = "scenes"     -- scene list in the settings
local scenes = {}             -- names of the listed scenes
local config = nil            -- script settings (kept in script_load)
local hotkeys = {}            -- [scene name] = { id = ..., callback = ... }
local pending_preview = nil   -- { name, scene, deadline = ns } preview to restore

-- Texts shown in the interface and in the log, per language. MSG holds the ones of
-- the chosen language (see set_language).
local TEXTS = {}
TEXTS.en = {
    hotkey_scene_missing = "Hotkey scene not found: '%s'",
    hotkey_name          = "Direct to Program: %s (keep preview)",
    renamed              = "Renamed in OBS: '%s' -> '%s'. List and hotkey updated.",
    description          = "<b>Direct to Program</b><br>"
                           .. "Hotkeys that put a scene on air without touching the preview "
                           .. "or the selection in the scene list.<br>"
                           .. "Requires OBS 30+.",
    usage                = "Add the scene name to the list below with the <b>+</b> button. "
                           .. "To set its key, open <b>Settings → Hotkeys</b> and type "
                           .. "<b>Direct to Program</b> in the Filter field. Each listed "
                           .. "scene has its own key.",
    list_label           = "Scenes (type the scene name)",
}
TEXTS.pt = {
    hotkey_scene_missing = "Cena do atalho não encontrada: '%s'",
    hotkey_name          = "Direct to Program: %s (mantém a pré-visualização)",
    renamed              = "Renomeada no OBS: '%s' -> '%s'. Lista e atalho atualizados.",
    description          = "<b>Direct to Program</b><br>"
                           .. "Atalhos que põem uma cena no ar sem mexer na pré-visualização "
                           .. "nem na seleção da lista de cenas.<br>"
                           .. "Requer OBS 30+.",
    usage                = "Acrescente o nome da cena à lista abaixo com o botão <b>+</b>. "
                           .. "Para definir a tecla, abra <b>Configurações → Teclas de "
                           .. "atalho</b> e digite <b>Direct to Program</b> no campo Procurar. "
                           .. "Cada cena da lista tem a sua tecla.",
    list_label           = "Cenas (digite o nome da cena)",
}
local MSG = {}

-- --------------------------------------------------------------------------
-- Scene list on the script screen, language and hotkey keys
-- --------------------------------------------------------------------------

TEXTS.en.scene_missing_one  = "⚠️ Scene not found: "
TEXTS.en.scene_missing_many = "⚠️ Scenes not found: "
TEXTS.en.scene_missing_hint = ". Check accents, upper/lower case and spaces."
TEXTS.en.duplicate_removed  = "⚠️ Already in the list, removed the duplicate: "
TEXTS.en.rename_error       = "Error while handling a rename: %s"
TEXTS.pt.scene_missing_one  = "⚠️ Cena não encontrada: "
TEXTS.pt.scene_missing_many = "⚠️ Cenas não encontradas: "
TEXTS.pt.scene_missing_hint = ". Confira acentos, maiúsculas/minúsculas e espaços."
TEXTS.pt.duplicate_removed  = "⚠️ Já estava na lista, a repetida foi removida: "
TEXTS.pt.rename_error       = "Erro ao tratar uma renomeação: %s"

local function trim(s)
    return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function log(level, context, msg)
    if context then msg = "[" .. context .. "] " .. msg end
    obs.script_log(level, msg)
end

-- Non-empty lines of the scene list
local function read_lines(settings)
    local lines = {}
    local arr = obs.obs_data_get_array(settings, LIST_KEY)
    if arr then
        for i = 0, obs.obs_data_array_count(arr) - 1 do
            local item = obs.obs_data_array_item(arr, i)
            local line = trim(obs.obs_data_get_string(item, "value"))
            obs.obs_data_release(item)
            if line ~= "" then lines[#lines + 1] = line end
        end
        obs.obs_data_array_release(arr)
    end
    return lines
end

local function write_lines(settings, lines)
    local arr = obs.obs_data_array_create()
    for _, v in ipairs(lines) do
        local item = obs.obs_data_create()
        obs.obs_data_set_string(item, "value", v)
        obs.obs_data_array_push_back(arr, item)
        obs.obs_data_release(item)
    end
    obs.obs_data_set_array(settings, LIST_KEY, arr)
    obs.obs_data_array_release(arr)
end

-- The Scripts window does not redraw the list when a scene is renamed: it keeps
-- showing the old name and, if the user edits the list like that, OBS writes the
-- old name back. Here old names are replaced by the current ones, and duplicated
-- scenes leave the list.
local renamed = {}             -- [old name] = new name, of listed scenes
local list_fixed = false       -- the screen still shows the list before the fix
local duplicates = {}          -- names removed from the list, for the warning
local function fix_list(settings)
    local lines, seen, changed = {}, {}, false
    for _, name in ipairs(read_lines(settings)) do
        local current = name
        for _ = 1, 20 do   -- follows renames in a row (A -> B -> C)
            if not renamed[current] then break end
            local src = obs.obs_get_source_by_name(current)
            if src then   -- a scene with this name exists: it wins
                obs.obs_source_release(src)
                break
            end
            current = renamed[current]
        end
        if seen[current] then
            duplicates[#duplicates + 1] = current
            changed = true
        else
            seen[current] = true
            lines[#lines + 1] = current
            if current ~= name then changed = true end
        end
    end
    if changed then
        write_lines(settings, lines)
        list_fixed = true
    end
end

-- A scene was renamed in OBS: change the name in the list. Returns true if it was there.
local function rename_in_list(settings, old, new)
    local lines = read_lines(settings)
    for i, name in ipairs(lines) do
        if name == old then
            lines[i] = new
            renamed[old], renamed[new] = new, nil
            write_lines(settings, lines)
            return true
        end
    end
    return false
end

local function scene_exists(name)
    local src = obs.obs_get_source_by_name(name)
    if not src then return false end
    local exists = obs.obs_scene_from_source(src) ~= nil   -- may be a source's name
    obs.obs_source_release(src)
    return exists
end

-- "<b>name</b>, <b>name</b>": the warning text is shown as HTML
local function in_bold(names)
    local parts = {}
    for i, name in ipairs(names) do
        parts[i] = "<b>" .. name:gsub("&", "&amp;"):gsub("<", "&lt;") .. "</b>"
    end
    return table.concat(parts, ", ")
end

-- --------------------------------------------------------------------------
-- Language of the texts
-- --------------------------------------------------------------------------

TEXTS.en.language_label = "Language / Idioma"   -- the same in all: easy to find when lost
TEXTS.en.language_auto  = "Automatic (OBS: %s)"
TEXTS.pt.language_auto  = "Automático (OBS: %s)"

local LANGUAGE_KEY = "language"   -- "auto" (the OBS language), "en" or "pt"
local LANGUAGES = { { "en", "English" }, { "pt", "Português (Brasil)" } }  -- own names

-- Language of the OBS interface, among the script's ones
local function obs_language()
    local locale = obs.obs_get_locale and obs.obs_get_locale() or ""
    if locale:match("^pt") then return "pt" end
    return "en"
end

-- Fills MSG with the texts of `choice` ("auto" or empty = the OBS language).
-- English fills in whatever the other language lacks.
local function set_language(choice)
    local lang = TEXTS[choice] and choice or obs_language()
    for key in pairs(MSG) do MSG[key] = nil end
    for key, text in pairs(TEXTS.en) do MSG[key] = text end
    for key, text in pairs(TEXTS[lang]) do MSG[key] = text end
end

-- Texts of the script screen, to redraw it in another language: [property name] = key
-- of its text in MSG, or f(prop, props, settings) that redraws the property
local screen = {}

-- Text `key` of property `name`, noted to be redrawn
local function label(name, key)
    screen[name] = key
    return MSG[key]
end

local function redraw_with(name, f) screen[name] = f end

local function redraw_screen(props, settings)
    for name, how in pairs(screen) do
        local prop = obs.obs_properties_get(props, name)
        if prop then
            if type(how) == "function" then how(prop, props, settings)
            else obs.obs_property_set_description(prop, MSG[how]) end
        end
    end
end

local function fill_languages(list)
    obs.obs_property_list_clear(list)
    local own = {}
    for _, l in ipairs(LANGUAGES) do own[l[1]] = l[2] end
    obs.obs_property_list_add_string(list, MSG.language_auto:format(own[obs_language()]),
                                     "auto")
    for _, l in ipairs(LANGUAGES) do obs.obs_property_list_add_string(list, l[2], l[1]) end
end

-- Puts the language option on screen; changing it redraws the screen at once
local function add_language_option(props)
    local list = obs.obs_properties_add_list(props, LANGUAGE_KEY, MSG.language_label,
        obs.OBS_COMBO_TYPE_LIST, obs.OBS_COMBO_FORMAT_STRING)
    fill_languages(list)
    redraw_with(LANGUAGE_KEY, fill_languages)
    obs.obs_property_set_modified_callback(list, function(ps, _, settings)
        set_language(obs.obs_data_get_string(settings, LANGUAGE_KEY))
        redraw_screen(ps, settings)
        return true
    end)
end

-- Shows on screen the listed names that match no scene and the ones removed as
-- duplicates (or hides the warning). Returns true if the warning changed and the
-- screen must be redrawn.
local function update_warning(props, settings)
    local missing, sentences = {}, {}
    for _, name in ipairs(read_lines(settings)) do
        if not scene_exists(name) then missing[#missing + 1] = name end
    end
    if #missing > 0 then
        sentences[1] = (#missing == 1 and MSG.scene_missing_one or MSG.scene_missing_many)
                       .. in_bold(missing) .. MSG.scene_missing_hint
    end
    if #duplicates > 0 then
        sentences[#sentences + 1] = MSG.duplicate_removed .. in_bold(duplicates) .. "."
        duplicates = {}
    end
    local text = table.concat(sentences, "<br>")
    local warning = obs.obs_properties_get(props, "name_warning")
    if (obs.obs_property_description(warning) or "") == text then return false end
    obs.obs_property_set_description(warning, text)
    obs.obs_property_set_visible(warning, text ~= "")
    return true
end

-- Puts the scene list on screen and, below it, the warning about bad names
local function add_list(props, settings)
    local list = obs.obs_properties_add_editable_list(props, LIST_KEY,
        label(LIST_KEY, "list_label"), obs.OBS_EDITABLE_LIST_TYPE_STRINGS, nil, nil)
    -- List edited: OBS already called script_update, which fixed old and
    -- duplicated names; returning true asks for a redraw
    obs.obs_property_set_modified_callback(list, function(ps, _, new_settings)
        local redraw = list_fixed
        list_fixed = false
        return update_warning(ps, new_settings) or redraw
    end)
    local warning = obs.obs_properties_add_text(props, "name_warning", "", obs.OBS_TEXT_INFO)
    obs.obs_property_text_set_info_type(warning, obs.OBS_TEXT_INFO_WARNING)
    obs.obs_property_set_visible(warning, false)
    redraw_with("name_warning", function(_, ps, s) update_warning(ps, s) end)
    if settings then update_warning(props, settings) end
end

-- OBS does not keep the keys of a script's hotkeys: each script saves them in its
-- settings, under `key`
local function load_hotkey(settings, key, id)
    local keys = obs.obs_data_get_array(settings, key)
    if keys then
        obs.obs_hotkey_load(id, keys)
        obs.obs_data_array_release(keys)
    end
end

local function save_hotkey(settings, key, id)
    local keys = obs.obs_hotkey_save(id)
    obs.obs_data_set_array(settings, key, keys)
    obs.obs_data_array_release(keys)
end


-- --------------------------------------------------------------------------
-- Scene straight to Program
-- --------------------------------------------------------------------------

-- The hotkey runs outside the UI thread, with the script locked. Calling
-- obs_frontend_set_current_scene from there makes the hotkey wait for the UI; if
-- at that moment the UI is saving the collection, it waits for the script, and
-- OBS freezes. So the switches are queued on the UI thread, without waiting,
-- using the OBS C functions through LuaJIT's FFI.
local has_ffi, ffi = pcall(require, "ffi")
local libobs, libfrontend
if has_ffi then
    has_ffi = pcall(function()
        ffi.cdef[[
            typedef void (*direct_to_program_task_t)(void *param);
            void obs_queue_task(int type, direct_to_program_task_t task, void *param, bool wait);
            void *obs_get_source_by_name(const char *name);
            void obs_source_release(void *source);
            void obs_frontend_set_current_scene(void *scene);
            void obs_frontend_set_current_preview_scene(void *scene);
        ]]
        -- Linux and macOS: already loaded in the process; Windows: obs.dll etc.
        local function find_lib(library, symbol)
            if pcall(function() return ffi.C[symbol] end) then return ffi.C end
            local lib = ffi.load(library)
            assert(lib[symbol])
            return lib
        end
        libobs = find_lib("obs", "obs_queue_task")
        libfrontend = find_lib("obs-frontend-api", "obs_frontend_set_current_scene")
    end)
end

-- Calls obs_frontend_<func>(scene) on the UI thread, without waiting
local function switch_scene(func, name)
    if has_ffi then
        local src = libobs.obs_get_source_by_name(name)
        if src == nil then return end
        local function enqueue(f)
            libobs.obs_queue_task(obs.OBS_TASK_UI, ffi.cast("direct_to_program_task_t", f),
                                  src, false)
        end
        enqueue(libfrontend["obs_frontend_" .. func])
        enqueue(libobs.obs_source_release)   -- only after the switch
    else
        local src = obs.obs_get_source_by_name(name)
        if not src then return end
        obs["obs_frontend_" .. func](src)
        obs.obs_source_release(src)
    end
end
-- On the UI thread the switch runs at once, and OBS calls on_event in the middle of
-- the FFI call. In code already compiled by the JIT that crashes OBS, so this
-- function is never compiled.
if has_ffi then require("jit").off(switch_scene, true) end

local function restore_preview()
    if not pending_preview then return end
    if obs.os_gettime_ns() > pending_preview.deadline then  -- expired: give up
        pending_preview = nil
        return
    end
    switch_scene("set_current_preview_scene", pending_preview.name)
end

local function put_on_air(name)
    local scene = obs.obs_get_source_by_name(name)
    if not scene then
        log(obs.LOG_ERROR, nil, MSG.hotkey_scene_missing:format(name))
        return
    end
    obs.obs_source_release(scene)

    if obs.obs_frontend_preview_program_mode_active() then
        local prev = obs.obs_frontend_get_current_preview_scene()
        if prev then
            -- Keeps the current preview to restore it if OBS swaps it
            -- ("Swap Preview/Program Scenes After Transitioning" on).
            pending_preview = { name = obs.obs_source_get_name(prev), scene = name,
                                deadline = obs.os_gettime_ns() + 5e9 }
            obs.obs_source_release(prev)
        end
    end

    switch_scene("set_current_scene", name)  -- goes on air with the current transition
    restore_preview()
end

local function on_event(event)
    if event ~= obs.OBS_FRONTEND_EVENT_TRANSITION_STOPPED or not pending_preview then return end
    -- Only restores if the transition that ended was the hotkey's. If the operator
    -- already sent another scene on air, the current preview is their choice.
    local prog = obs.obs_frontend_get_current_scene()
    if prog then
        if obs.obs_source_get_name(prog) == pending_preview.scene then
            restore_preview()
        end
        obs.obs_source_release(prog)
    end
    pending_preview = nil
end

-- --------------------------------------------------------------------------
-- Hotkeys: one per listed scene
-- --------------------------------------------------------------------------

-- The keys of each hotkey live in the settings under "hotkey::<scene name>"
local function hotkey_key(name) return "hotkey::" .. name end

-- In Lua, obs_hotkey_unregister takes the callback FUNCTION, not the id
-- (OBS finds the hotkey through it and unregisters it).
local function remove_hotkey(name)
    local h = hotkeys[name]
    if not h then return end
    obs.obs_hotkey_unregister(h.callback)
    hotkeys[name] = nil
end

-- Keeps exactly one hotkey registered per listed scene
local function sync_hotkeys(settings)
    local wanted = {}
    for _, name in ipairs(scenes) do wanted[name] = true end

    for name, h in pairs(hotkeys) do
        if not wanted[name] then
            save_hotkey(settings, hotkey_key(name), h.id)  -- keeps the key, in case it comes back
            remove_hotkey(name)
        end
    end

    for _, name in ipairs(scenes) do
        if not hotkeys[name] then
            local callback = function(pressed)
                if pressed then put_on_air(name) end
            end
            local id = obs.obs_hotkey_register_frontend("direct_to_program::" .. name,
                                                        MSG.hotkey_name:format(name), callback)
            load_hotkey(settings, hotkey_key(name), id)
            hotkeys[name] = { id = id, callback = callback }
        end
    end
end

-- --------------------------------------------------------------------------
-- Reading and writing the configuration
-- --------------------------------------------------------------------------

local function apply_config(settings)
    set_language(obs.obs_data_get_string(settings, LANGUAGE_KEY))
    fix_list(settings)
    scenes = read_lines(settings)
    sync_hotkeys(settings)
    for name, h in pairs(hotkeys) do   -- descriptions in the current language
        obs.obs_hotkey_set_description(h.id, MSG.hotkey_name:format(name))
    end
end

-- Scene renamed in OBS: change the name in the list and keep the hotkey
local function on_rename(cd)
    if not config then return end
    local old = obs.calldata_string(cd, "prev_name")
    local new = obs.calldata_string(cd, "new_name")
    if not old or not new then return end

    local ok, err = pcall(function()
        if not rename_in_list(config, old, new) then return end
        if hotkeys[old] then
            save_hotkey(config, hotkey_key(new), hotkeys[old].id)
            remove_hotkey(old)
        end
        obs.obs_data_erase(config, hotkey_key(old))
        apply_config(config)
        log(obs.LOG_INFO, nil, MSG.renamed:format(old, new))
    end)
    if not ok then log(obs.LOG_ERROR, nil, MSG.rename_error:format(tostring(err))) end
end

-- --------------------------------------------------------------------------
-- Interface and script life cycle
-- --------------------------------------------------------------------------

function script_description()
    return MSG.description
end

function script_defaults(settings)
    obs.obs_data_set_default_string(settings, LANGUAGE_KEY, "auto")
    set_language(obs.obs_data_get_string(settings, LANGUAGE_KEY))
end

function script_properties()
    local props = obs.obs_properties_create()
    add_language_option(props)   -- first: whoever does not read the language finds it
    obs.obs_properties_add_text(props, "usage_info", label("usage_info", "usage"),
                                obs.OBS_TEXT_INFO)
    add_list(props, config)
    return props
end

function script_load(settings)
    config = settings
    apply_config(settings)
    obs.obs_frontend_add_event_callback(on_event)
    obs.signal_handler_connect(obs.obs_get_signal_handler(), "source_rename", on_rename)
end

function script_unload()
    obs.signal_handler_disconnect(obs.obs_get_signal_handler(), "source_rename", on_rename)
end

function script_save(settings)
    for name, h in pairs(hotkeys) do save_hotkey(settings, hotkey_key(name), h.id) end
end

function script_update(settings)
    apply_config(settings)
end
