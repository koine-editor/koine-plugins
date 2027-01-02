-- AI Assistant plugin: OpenAI-compatible chat in the rightmost plugin panel.
-- Changes are proposed as koine-diff blocks and applied only after user approval.

local PANEL = "chat"
local MAX_MESSAGES = 40
local HISTORY = 16
local DOC_LIMIT = 40000

local messages = {}
local pending = {}
local last_error = nil
local busy = false
local streaming_text = nil

local PRESET_ORDER = { "polish", "summarize", "continue_writing", "translate_en", "translate_zh" }
local PRESETS = {
  polish = {
    label = "Polish",
    ask = "Polish the current document while preserving its meaning and tone. Put the changes in a koine-diff block at the end.",
  },
  summarize = {
    label = "Summarize",
    ask = "Summarize the current document in concise bullet points. Reply only; do not propose document changes.",
  },
  continue_writing = {
    label = "Continue",
    ask = "Continue writing from the current document in the same style. Append only new content using a koine-diff block containing only + lines.",
  },
  translate_en = {
    label = "Translate EN",
    ask = "Translate the entire current document into English. Put the full replacement in a koine-diff block at the end.",
  },
  translate_zh = {
    label = "Translate ZH",
    ask = "Translate the entire current document into Simplified Chinese. Put the full replacement in a koine-diff block at the end.",
  },
}

local function trim(value)
  return (tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function cut(value, limit)
  local text = tostring(value or "")
  if #text <= limit then return text end
  return string.sub(text, 1, limit) .. "\n..."
end

local function setting(key, fallback)
  local value = koine.settings.get(key)
  if value == nil or value == "" then return fallback end
  return value
end

local function trim_messages()
  while #messages > MAX_MESSAGES do
    table.remove(messages, 1)
  end
end

local function save_state()
  local data = {}
  for i, message in ipairs(messages) do
    data[i] = { role = message.role, text = message.text }
  end
  local ok, encoded = pcall(koine.json.encode, { messages = data })
  if ok and type(encoded) == "string" then
    pcall(koine.data.write, "state.json", encoded)
  end
end

local function load_state()
  local ok, raw = pcall(koine.data.read, "state.json")
  if not ok or type(raw) ~= "string" or raw == "" then return end
  local parsed_ok, obj = pcall(koine.json.decode, raw)
  if not parsed_ok or type(obj) ~= "table" or type(obj.messages) ~= "table" then return end
  for _, item in ipairs(obj.messages) do
    if type(item) == "table"
      and (item.role == "user" or item.role == "assistant")
      and type(item.text) == "string"
    then
      messages[#messages + 1] = { role = item.role, text = item.text }
    end
  end
  trim_messages()
end

local function document_context()
  local path = nil
  local ok, value = pcall(koine.document.get_path)
  if ok and type(value) == "string" then path = value end
  local text = ""
  local ok_text, value_text = pcall(koine.document.get_text)
  if ok_text and type(value_text) == "string" then text = value_text end
  if #text > DOC_LIMIT then text = cut(text, DOC_LIMIT) end
  return "CURRENT DOCUMENT\nPath: " .. (path or "(unsaved)") .. "\n" .. text
end

local function system_prompt()
  return table.concat({
    "You are Koine AI, a writing assistant embedded in the Koine editor.",
    "Help the user understand, revise, continue, summarize, translate and transform the active document.",
    "Use only the supplied document and conversation context. Do not invent quotes, files or completed actions.",
    "Reply normally in Markdown. Do not claim that changes were already applied.",
    "If the document should change, append one or more ```koine-diff fences at the very end of the reply.",
    "Inside a fence, lines starting with - are exact existing lines to replace and lines starting with + are replacement lines.",
    "Removed lines must match the current document verbatim and be contiguous. Use multiple fences in document order for separate edits.",
    "Inside a fence every line must start with - or +, including blank lines (write - or + alone for an empty line).",
    "Do not include context lines, headers, line numbers or other text inside the fence. Copy removed lines including indentation.",
    "To append new content without deleting lines, use only + lines. Never emit a diff fence for discussion only.",
    "The user must explicitly approve every change.",
    "",
    document_context(),
  }, "\n")
end

local function request_messages()
  local list = { { role = "system", content = system_prompt() } }
  local start = math.max(1, #messages - HISTORY + 1)
  for i = start, #messages do
    local message = messages[i]
    if message.role == "user" or message.role == "assistant" then
      list[#list + 1] = { role = message.role, content = message.text }
    end
  end
  return list
end

local function text_part(value)
  if type(value) == "string" then return value end
  if type(value) ~= "table" then return nil end
  if type(value.text) == "string" then return value.text end
  if type(value.content) == "string" then return value.content end
  if type(value.content) == "table" then
    local parts = {}
    for _, part in ipairs(value.content) do
      local text = text_part(part)
      if text then parts[#parts + 1] = text end
    end
    if #parts > 0 then return table.concat(parts) end
  end
  return nil
end

local function extract_content(obj)
  if type(obj) ~= "table" then return nil end
  local choices = obj.choices
  if type(choices) == "table" and type(choices[1]) == "table" then
    local choice = choices[1]
    if type(choice.delta) == "table" then
      local text = text_part(choice.delta.content)
      if text then return text end
    end
    if type(choice.message) == "table" then
      local text = text_part(choice.message.content)
      if text then return text end
    end
    if type(choice.text) == "string" then return choice.text end
  end
  if type(obj.output_text) == "string" then return obj.output_text end
  if type(obj.message) == "table" then
    local text = text_part(obj.message.content)
    if text then return text end
  end
  return nil
end

local function response_error(resp, raw)
  local function walk(obj)
    if type(obj) ~= "table" then return nil end
    if type(obj.error) == "table" and type(obj.error.message) == "string" then return obj.error.message end
    if type(obj.error) == "string" then return obj.error end
    if type(obj.message) == "string" then return obj.message end
    return nil
  end
  local message = resp and walk(resp.json)
  if message then return message end
  if type(raw) == "string" and raw ~= "" then
    local ok, parsed = pcall(koine.json.decode, raw)
    if ok then
      message = walk(parsed)
      if message then return message end
    end
  end
  local text = raw or (resp and resp.text) or ""
  if #text > 300 then text = cut(text, 300) end
  if text ~= "" then return text end
  if resp and resp.error then return tostring(resp.error) end
  if resp and resp.code then return "HTTP " .. tostring(resp.code) end
  return T("request failed")
end

local function request_config()
  local base = trim(setting("base_url", "https://api.openai.com/v1")):gsub("/+$", "")
  local model = trim(setting("model", "gpt-4o-mini"))
  local key = trim(setting("api_key", ""))
  if key == "" then
    return nil, T("No API key configured. Open Settings -> Plugins -> AI Assistant.")
  end
  if not base:match("^https?://") then
    return nil, T("Endpoint URL must start with https:// (or http:// for localhost).")
  end
  if model == "" then model = "gpt-4o-mini" end
  local url = base
  if not url:match("/chat/completions$") then url = url .. "/chat/completions" end
  return {
    url = url,
    model = model,
    key = key,
    stream = setting("stream", true) == true,
  }
end

local function diff_lines()
  local lines = {}
  for index, patch in ipairs(pending) do
    if index > 1 then lines[#lines + 1] = { op = " ", text = "" } end
    for _, line in ipairs(patch.remove or {}) do
      lines[#lines + 1] = { op = "-", text = line }
    end
    for _, line in ipairs(patch.add or {}) do
      lines[#lines + 1] = { op = "+", text = line }
    end
  end
  return lines
end

local function panel_blocks()
  local blocks = {}
  local key = trim(setting("api_key", ""))
  local model = trim(setting("model", "gpt-4o-mini"))
  if model == "" then model = "gpt-4o-mini" end
  blocks[#blocks + 1] = { kind = "text", tone = "muted", text = T("Model: ") .. model }
  if #messages == 0 and streaming_text == nil and #pending == 0 and not last_error and not busy then
    blocks[#blocks + 1] = {
      kind = "hero",
      title = T("Hello - let's write"),
      subtitle = T("Ask AI to polish, continue, summarize or translate the current document. Nothing is written until you approve proposed changes."),
    }
  end
  for _, message in ipairs(messages) do
    local from = "ai"
    if message.role == "user" then from = "user" end
    if message.role == "error" then from = "error" end
    blocks[#blocks + 1] = {
      kind = "message",
      from = from,
      text = cut(message.text, 8000),
      copy = true,
    }
  end
  if streaming_text ~= nil then
    blocks[#blocks + 1] = {
      kind = "message",
      from = "ai",
      text = streaming_text,
      streaming = busy,
      copy = false,
    }
  end
  if last_error then
    blocks[#blocks + 1] = { kind = "text", tone = "danger", text = last_error }
  end
  if #pending > 0 then
    blocks[#blocks + 1] = { kind = "separator" }
    blocks[#blocks + 1] = {
      kind = "heading",
      text = T("Changes waiting to be applied (not yet written to the document)"),
    }
    blocks[#blocks + 1] = { kind = "diff", title = T("Proposed changes"), lines = diff_lines() }
    blocks[#blocks + 1] = {
      kind = "buttons",
      items = {
        { label = T("Apply changes"), command = "apply_patch", style = "primary", disabled = busy },
        { label = T("Discard changes"), command = "discard_patch", disabled = busy },
        { label = T("Preview in editor"), command = "review_patch", disabled = busy },
      },
    }
  end
  if key == "" then
    blocks[#blocks + 1] = {
      kind = "text",
      tone = "warn",
      text = T("No API key yet. Fill it in under Settings -> Plugins -> AI Assistant; the input box appears once that is done."),
    }
    blocks[#blocks + 1] = {
      kind = "buttons",
      items = { { label = T("Open AI settings"), command = "open_settings" } },
    }
  else
    local chips = {}
    for _, id in ipairs(PRESET_ORDER) do
      chips[#chips + 1] = {
        label = T(PRESETS[id].label),
        command = "preset",
        args = { preset = id },
        disabled = busy,
      }
    end
    blocks[#blocks + 1] = {
      kind = "input",
      multiline = true,
      placeholder = T("Ask something, or have it edit the document..."),
      submitLabel = T("Send"),
      hint = T("Ctrl+Enter to send / Enter for a new line"),
      command = "send",
      chips = chips,
      disabled = busy,
    }
    blocks[#blocks + 1] = {
      kind = "buttons",
      items = { { label = T("New chat"), command = "clear", disabled = busy } },
    }
    blocks[#blocks + 1] = { kind = "separator" }
    blocks[#blocks + 1] = {
      kind = "text",
      tone = "muted",
      text = T("Model, endpoint and API key are in Settings -> Plugins -> AI Assistant."),
    }
    blocks[#blocks + 1] = {
      kind = "buttons",
      items = { { label = T("Open AI settings"), command = "open_settings" } },
    }
  end
  return blocks
end

local function push_panel()
  pcall(koine.ui.update_panel, PANEL, panel_blocks())
end

local function fail_request(message)
  last_error = message
  streaming_text = nil
  busy = false
  save_state()
  push_panel()
  return { ok = false, error = message }
end

local function finish_reply(full_text)
  local reply = full_text
  local patches = {}
  local ok, extracted = pcall(koine.diff.extract, full_text)
  if ok and type(extracted) == "table" then
    reply = type(extracted.reply) == "string" and extracted.reply or ""
    if type(extracted.patches) == "table" and #extracted.patches > 0 then
      patches = extracted.patches
    end
  end
  pending = patches
  if #patches > 0 and trim(reply) == "" then
    reply = T("I prepared changes to the document.")
  end
  if trim(reply) ~= "" then
    messages[#messages + 1] = { role = "assistant", text = reply }
  end
  trim_messages()
  save_state()
end

local function process(user_text)
  local cfg, config_error = request_config()
  if not cfg then return fail_request(config_error) end
  last_error = nil
  streaming_text = ""
  busy = true
  push_panel()
  local body = { model = cfg.model, messages = request_messages() }
  local full = nil
  if cfg.stream then
    body.stream = true
    local raw_parts = {}
    local buffer = ""
    local deltas = 0
    local stream_ok = true
    local stream_err = nil
    local stream_code = 0
    local function handle_lines(final)
      local parts = {}
      local start = 1
      while true do
        local index = string.find(buffer, "\n", start, true)
        if not index then break end
        parts[#parts + 1] = string.sub(buffer, start, index - 1)
        start = index + 1
      end
      if final then
        if start <= #buffer then parts[#parts + 1] = string.sub(buffer, start) end
        buffer = ""
      else
        buffer = string.sub(buffer, start)
      end
      for _, raw_line in ipairs(parts) do
        local line = raw_line:gsub("\r$", "")
        if line:sub(1, 5) == "data:" then
          local payload = trim(line:sub(6))
          if payload ~= "" and payload ~= "[DONE]" then
            local ok_json, obj = pcall(koine.json.decode, payload)
            if ok_json then
              local delta = extract_content(obj)
              if type(delta) == "string" and delta ~= "" then
                deltas = deltas + 1
                streaming_text = streaming_text .. delta
              end
            end
          end
        end
      end
    end
    local ok, result = pcall(koine.http.stream, {
      url = cfg.url,
      method = "POST",
      headers = {
        authorization = "Bearer " .. cfg.key,
        accept = "text/event-stream",
      },
      json = body,
      timeout_ms = 180000,
    }, function(chunk)
      if type(chunk) ~= "string" then return end
      raw_parts[#raw_parts + 1] = chunk
      buffer = buffer .. chunk
      handle_lines(false)
      if streaming_text ~= "" then push_panel() end
    end)
    if not ok then
      stream_ok = false
      stream_err = tostring(result)
    elseif type(result) ~= "table" then
      stream_ok = false
      stream_err = T("invalid stream response")
    elseif not result.ok then
      stream_ok = false
      stream_err = result.error or T("request failed")
    else
      stream_code = tonumber(result.code) or 0
    end
    handle_lines(true)
    local raw = table.concat(raw_parts)
    if stream_ok and stream_code >= 200 and stream_code < 300 then
      if streaming_text ~= "" then
        full = streaming_text
      else
        local parsed_ok, obj = pcall(koine.json.decode, raw)
        if parsed_ok then
          local text = extract_content(obj)
          if text then full = text end
        end
      end
      if not full then return fail_request(T("Response did not contain assistant text.")) end
    else
      local message = stream_err or response_error(nil, raw)
      if stream_code ~= 0 then message = "HTTP " .. stream_code .. ": " .. message end
      return fail_request(message)
    end
  else
    local ok, result = pcall(koine.http.request, {
      url = cfg.url,
      method = "POST",
      headers = { authorization = "Bearer " .. cfg.key },
      json = body,
      timeout_ms = 180000,
    })
    if not ok then return fail_request(T("Request failed: ") .. tostring(result)) end
    if type(result) ~= "table" or not result.ok then
      return fail_request(T("Request failed: ") .. response_error(result, nil))
    end
    local code = tonumber(result.code) or 0
    if code < 200 or code >= 300 then
      return fail_request("HTTP " .. code .. ": " .. response_error(result, nil))
    end
    local text = extract_content(result.json)
    if not text then return fail_request(T("Response did not contain assistant text.")) end
    full = text
  end
  streaming_text = nil
  busy = false
  finish_reply(full)
  last_error = nil
  push_panel()
  return { ok = true }
end

local function submit(text)
  text = trim(text)
  if text == "" then return { ok = true } end
  if busy then return { ok = false, error = T("A request is already running.") } end
  messages[#messages + 1] = { role = "user", text = text }
  trim_messages()
  save_state()
  return process(text)
end

local function patched_text()
  if #pending == 0 then return nil, T("There are no proposed changes to apply.") end
  local ok_text, document = pcall(koine.document.get_text)
  if not ok_text or type(document) ~= "string" then
    return nil, T("No active document is available.")
  end
  local result = koine.diff.apply(document, pending)
  if type(result) ~= "table" or not result.ok then
    local message = type(result) == "table" and result.error or T("patch could not be applied")
    return nil, T("Could not apply changes: ") .. tostring(message)
  end
  return result.text
end

local function apply_patch()
  if busy then return { ok = false, error = T("A request is already running.") } end
  local text, error = patched_text()
  if not text then return fail_request(error) end
  local ok_replace, replace_error = pcall(koine.document.replace_text, text)
  if not ok_replace then
    return fail_request(T("Could not update the document: ") .. tostring(replace_error))
  end
  pending = {}
  last_error = nil
  save_state()
  pcall(koine.ui.notify, T("Changes applied to the document."), "success")
  push_panel()
  return { ok = true }
end

local function review_patch()
  if busy then return { ok = false, error = T("A request is already running.") } end
  local text, error = patched_text()
  if not text then return fail_request(error) end
  local ok_open, open_error = pcall(koine.ui.review_diff, {
    title = T("Change preview"),
    text = text,
    diff = diff_lines(),
    accept = { label = T("Apply changes"), command = "apply_patch" },
    reject = { label = T("Discard changes"), command = "discard_patch" },
  })
  if not ok_open then
    return fail_request(T("Could not open editor preview: ") .. tostring(open_error))
  end
  last_error = nil
  push_panel()
  return { ok = true }
end

local function discard_patch()
  pending = {}
  last_error = nil
  push_panel()
  return { ok = true }
end

local function clear_chat()
  if busy then return { ok = false, error = T("A request is already running.") } end
  messages = {}
  pending = {}
  last_error = nil
  streaming_text = nil
  save_state()
  push_panel()
  return { ok = true }
end

load_state()

koine.ui.register_panel({
  id = PANEL,
  title = "AI Assistant",
  render = function()
    return panel_blocks()
  end,
  commands = {
    send = function(args)
      local text = type(args) == "table" and args.text or ""
      return submit(text)
    end,
    preset = function(args)
      local id = type(args) == "table" and args.preset or ""
      local preset = PRESETS[id]
      if not preset then return { ok = false, error = T("Unknown preset: ") .. tostring(id) } end
      return submit(preset.ask)
    end,
    apply_patch = function()
      return apply_patch()
    end,
    discard_patch = function()
      return discard_patch()
    end,
    review_patch = function()
      return review_patch()
    end,
    clear = function()
      return clear_chat()
    end,
    open_settings = function()
      koine.ui.open_settings()
      return { ok = true }
    end,
  },
})
