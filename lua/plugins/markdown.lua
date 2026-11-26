-- Markdown linting and formatting configuration
-- Points markdownlint-cli2 (linter and formatter) at ~/.markdownlint-cli2.jsonc
local config = vim.fs.normalize('~/.markdownlint-cli2.jsonc')
-- Only force the global config when it actually exists, so markdown tooling
-- doesn't break on machines where the dotfile isn't present.
local has_config = vim.uv.fs_stat(config) ~= nil

---@type LazySpec
return {
  {
    'mfussenegger/nvim-lint',
    optional = true,
    opts = function(_, opts)
      if has_config then
        opts.linters = opts.linters or {}
        opts.linters['markdownlint-cli2'] = vim.tbl_deep_extend(
          'force',
          opts.linters['markdownlint-cli2'] or {},
          { prepend_args = { '--config', config } }
        )
      end
      return opts
    end,
  },

  -- markdownlint-cli2 --fix runs after Prettier (LazyVim's order), so the
  -- markdownlint config wins where the two disagree (e.g. *emphasis* style).
  {
    'stevearc/conform.nvim',
    optional = true,
    ---@module 'conform'
    ---@param opts conform.setupOpts
    opts = function(_, opts)
      if has_config then
        opts.formatters = opts.formatters or {}
        local fmt = opts.formatters['markdownlint-cli2'] or {}
        fmt.prepend_args = { '--config', config }
        -- LazyVim runs this only when markdownlint diagnostics already exist;
        -- drop that gate so it always runs after Prettier and has the last word.
        fmt.condition = nil
        opts.formatters['markdownlint-cli2'] = fmt
      end
      return opts
    end,
  },

  -- render-markdown.nvim tweaks
  {
    'MeanderingProgrammer/render-markdown.nvim',
    ---@module 'render-markdown'
    ---@type render.md.UserConfig
    opts = {
      -- In-process LSP completions for callouts ([!NOTE]) and checkbox states.
      -- Rides on blink.cmp (LazyVim's default engine), no extra source needed.
      completions = { lsp = { enabled = true } },
      -- Repeat the quote bar on wrapped lines of block quotes & callouts.
      -- The window options are scoped to rendered view so they don't leak
      -- globally; they revert to 'default' in insert/visual mode.
      quote = { repeat_linebreak = true },
      win_options = {
        showbreak = { default = '', rendered = '  ' }, -- align past the '▋ '
        breakindent = { default = false, rendered = true },
        breakindentopt = { default = '', rendered = '' },
      },
      -- Don't conceal HTML comments (render-markdown hides them by default).
      html = {
        comment = {
          conceal = false,
        },
      },
    },
  },

  -- Browser preview: replace the abandoned markdown-preview.nvim (master frozen
  -- since 2023, requires a Node/yarn build) with the actively-maintained,
  -- pure-Lua live-preview.nvim.
  { 'iamcco/markdown-preview.nvim', enabled = false },
  {
    'brianhuster/live-preview.nvim',
    dependencies = { 'folke/snacks.nvim' },
    cmd = 'LivePreview',
    keys = {
      {
        '<leader>cp',
        '<cmd>LivePreview start<cr>',
        ft = { 'markdown', 'markdown.mdx' },
        desc = 'Markdown Preview (live-preview)',
      },
      {
        '<leader>cP',
        '<cmd>LivePreview close<cr>',
        ft = { 'markdown', 'markdown.mdx' },
        desc = 'Stop Markdown Preview',
      },
    },
    ---@module 'livepreview'
    ---@type LivePreviewConfig
    opts = {
      picker = 'snacks.picker',
      sync_scroll = true,
    },
    config = function(_, opts)
      require('livepreview.config').set(opts)
    end,
  },
}
