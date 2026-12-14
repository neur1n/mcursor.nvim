<pre align="center" style="line-height:1" role="img" aria-label="E = MCⁿ">
█▀▀▀▀▀▀▀███████████▀▀▀▀▀▀▀█▀▀▀▀▀▀▀█▀▀█▀▀██
█   ▄▄▄▄██       ██  ▄ ▄  █   ▄▄  █  ▄█  █
█      ████████████  █ █  █   █████▄▄██▄▄█
█   ▀▀▀▀██       ██  █ █  █   ▀▀  ████████
█▄▄▄▄▄▄▄███████████▄▄█▄█▄▄█▄▄▄▄▄▄▄████████
</pre>

<p align="center">
  <strong>mcursor.nvim</strong> - Extended Multicursor mode for Neovim's native cursors.
</p>

<details open=true>
  <summary>Table of Contents</summary>
  <ul>
    <li><a href="#requirements">Requirements</a></li>
    <li><a href="#installation">Installation</a></li>
    <li><a href="#usage">Usage</a></li>
    <li><a href="#configuration">Configuration</a></li>
    <li><a href="#api">API</a></li>
    <li><a href="#limitations">Limitations</a></li>
    <li><a href="#license">License</a></li>
  </ul>
</details>

## Requirements
- Neovim 0.13 or newer. See `:help mcursor`.
- No external dependencies.

## Installation
With [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{
  "neur1n/mcursor.nvim",
  opts = {},
}
```

With `vim.pack`:

```lua
vim.pack.add({"https://github.com/neur1n/mcursor.nvim"})
require("mcursor").setup()
```

## Usage

Press `<M-d>` or `<M-a>` on a word or a Visual selection to enter Extended
Multicursor mode. Native commands such as `Q` and `zq*` do not enter it.

| Key | Action |
| --- | --- |
| `<M-d>` | Mark this match. Press again for the next one. |
| `<M-a>` | Mark all reachable matches. |
| `n` / `N` | Repeat the current search forward or backward as usual and mark the result. |
| `<M-s>` | Skip this position and mark the next match, wrapping forward. |
| `<Esc>` | Exit from Normal mode and keep the cursors. |
| `<C-l>` | Exit from Normal mode and clear the cursors. |

Skip the second match. Brackets show marked matches:

```text
<M-d>    [foo]  foo   foo
n        [foo] [foo]  foo
<M-s>    [foo]  foo  [foo]
```

`n`, `N`, and `<M-s>` stay active across edits and searches until you exit
or leave the buffer. From Insert mode, press `<Esc>` once to return to Normal
and again to exit. `Q` keeps its native behavior. See `:help mcursor`.

### Match Highlighting
Only matches of the current search with an extra cursor at their start are
highlighted. Changing the search keeps existing cursors. Press `q=` to toggle
`follow`.

| `follow` | Highlight group | Dark | Light |
| --- | --- | --- | --- |
| Off | `MCursorMatch` | `NvimDarkGreen` | `NvimLightGreen` |
| On | `MCursorMatchFollow` | `NvimDarkYellow` | `NvimLightYellow` |

## Configuration
Defaults:

```lua
require("mcursor").setup({
  mapping = {
    select = "<M-d>",
    select_all = "<M-a>",
    next = "n",
    prev = "N",
    skip = "<M-s>",
  },
  indicator = {
    cmdline = true,
    statusline = false,
  },
})
```

Omitted keys keep their defaults. Set a key to `false` to disable it,
or use `mapping = false` to disable all plugin mappings.

Combine temporary command-line messages and a window-local statusline override
as needed. Both use `MCursorMode`. Set `indicator = false` to disable both
and use `mc.mode()` in your own statusline.

## API

```lua
local mc = require("mcursor")
```

| Function | Description |
| --- | --- |
| `mc.setup(opts)` | Configure mappings and indicators. |
| `mc.select()` | Enter extended mode or mark the next match. |
| `mc.select_all()` | Mark all reachable matches. |
| `mc.next()` / `mc.prev()` | Mark the next / previous match. |
| `mc.skip()` | Remove any cursor here and mark the next match. |
| `mc.is_active()` | Check whether extended mode is active in this buffer. |
| `mc.mode()` | Return `nil`, `"mcursor"`, or `"mcursor-follow"`. |

`mc.next()`, `mc.prev()`, and `mc.skip()` only work in extended mode.
See `:help mcursor.nvim` for details.

## Limitations
- `<M-d>` and `<M-a>` accept only single-line, characterwise Visual selections.
  For multiline text, select it and use Neovim's `*zqgn`.
- Match highlighting works line by line and ignores `smartcase`. Use `\C`
  or `\c` in the search pattern to make case handling explicit.

## License
Distributed under the [MulanPSL-2.0](http://license.coscl.org.cn/MulanPSL2) license. See [LICENSE](LICENSE) for details.

<details>
  <summary>Why MulanPSL-2.0?</summary>

The Mulan Permissive Software License v2 allows commercial use, modification,
and redistribution and includes an express patent grant. When redistributing
the software, include the license and retain the original notices. The
[license](LICENSE) includes both Chinese and English texts.
</details>
