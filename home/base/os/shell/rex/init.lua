local terminal = "com.superlogical.terminal"

local function block_cwd(block_id)
  if block_id == nil then
    return nil
  end
  local ok, process = pcall(rex.block.call, terminal, "process", { block_id = block_id })
  return ok and process and process.foreground and process.foreground.cwd or nil
end

rex.action({
  name = "new_tab",
  title = "New Named Tab…",
  description = "Open a new tab and ask for its name",
  run = function(ctx)
    local window, err = rex.session.new_window({
      layout = rex.layout.block({
        flavor = terminal .. ".shell",
        options = { cwd = block_cwd(ctx.block_id) },
      }),
    })
    if err ~= nil then
      error(err, 0)
    end

    -- Prompts need Rex 0.1.0-preview.21 or later; on older servers this is a plain new tab
    if rex.ui == nil then
      return
    end

    local name = rex.ui.input({
      title = "Name this tab",
      placeholder = "Return or Escape to name it after its directory",
      confirm = "Name tab",
    })
    name = name and name:match("^%s*(.-)%s*$")
    if name == nil or name == "" then
      return
    end

    local _, label_err = rex.session.set_window_label({
      window_id = window.window_id,
      label = name,
    })
    if label_err ~= nil then
      error(label_err, 0)
    end
  end,
})

rex.bind("cmd+t", "new_tab")

local function prompt_label(title)
  if rex.ui == nil then
    return nil
  end
  local name = rex.ui.input({
    title = title,
    placeholder = "Leave empty to name it after its directory",
    confirm = "Rename",
  })
  return name and name:match("^%s*(.-)%s*$")
end

local function window_of(block_id)
  local view = rex.session.view({})
  if view == nil then
    return nil
  end
  for _, window in ipairs(view.windows or {}) do
    for _, layer in ipairs(window.layers or {}) do
      for _, block in ipairs(layer.blocks or {}) do
        if block.block_id == block_id then
          return window.window_id
        end
      end
    end
  end
  return view.active_window_id
end

rex.action({
  name = "rename_tab",
  title = "Rename Tab…",
  description = "Rename the focused tab",
  run = function(ctx)
    local name = prompt_label("Rename this tab")
    if name == nil then
      return
    end
    local window_id = window_of(ctx.block_id)
    if window_id == nil then
      return
    end
    local _, err = rex.session.set_window_label({
      window_id = window_id,
      label = name,
    })
    if err ~= nil then
      error(err, 0)
    end
  end,
})

rex.action({
  name = "rename_pane",
  title = "Rename Pane…",
  description = "Rename the focused pane",
  run = function(ctx)
    local name = prompt_label("Rename this pane")
    if name == nil then
      return
    end
    local _, err = rex.session.set_block_label({
      block_id = ctx.block_id,
      label = name,
    })
    if err ~= nil then
      error(err, 0)
    end
  end,
})

rex.bind("cmd+shift+r", "rename_tab")
rex.bind("cmd+r", "rename_pane")
