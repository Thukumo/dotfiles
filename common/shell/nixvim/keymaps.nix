{
  config,
  ...
}:

let
  mkLsp = key: desc: action: {
    mode = "n";
    inherit key action;
    options = {
      silent = true;
      inherit desc;
    };
  };

  mkDial = mode: key: action: {
    inherit mode key action;
  };
in

{
  programs.nixvim.keymaps = [
    # ブラックホールレジスタ割り当て(ヤンク汚染防止)
    {
      mode = [
        "n"
        "v"
      ];
      key = "x";
      action = "\"_x";
      options.silent = true;
    }
    {
      mode = "v";
      key = "p";
      action = "\"_dP";
      options.silent = true;
    }
    # accelerated-jkのキーマップ
    (mkDial "n" "J" "<Plug>(accelerated_jk_gj)")
    (mkDial "n" "K" "<Plug>(accelerated_jk_gk)")
    # LSPキーマップ
    (mkLsp "gD" "Go to declaration" (config.lib.nixvim.mkRaw "vim.lsp.buf.declaration"))
    (mkLsp "gd" "Go to definition" (config.lib.nixvim.mkRaw "vim.lsp.buf.definition"))
    (mkLsp "<C-h>" "Hover" (config.lib.nixvim.mkRaw "vim.lsp.buf.hover"))
    (mkLsp "gi" "Go to implementation" (config.lib.nixvim.mkRaw "vim.lsp.buf.implementation"))
    (mkLsp "<C-k>" "Signature help" (config.lib.nixvim.mkRaw "vim.lsp.buf.signature_help"))
    (mkLsp "<space>wa" "Add workspace folder" (
      config.lib.nixvim.mkRaw "vim.lsp.buf.add_workspace_folder"
    ))
    (mkLsp "<space>wr" "Remove workspace folder" (
      config.lib.nixvim.mkRaw "vim.lsp.buf.remove_workspace_folder"
    ))
    (mkLsp "<space>wl" "List workspace folders"
      "<cmd>lua print(vim.inspect(vim.lsp.buf.list_workspace_folders()))<cr>"
    )
    (mkLsp "<space>D" "Type definition" (config.lib.nixvim.mkRaw "vim.lsp.buf.type_definition"))
    (mkLsp "<space>rn" "Rename" (config.lib.nixvim.mkRaw "vim.lsp.buf.rename"))
    (mkLsp "<space>ca" "Code action" (config.lib.nixvim.mkRaw "vim.lsp.buf.code_action"))
    (mkLsp "<space>gr" "References" "<cmd>Telescope lsp_references<cr>")
    (mkLsp "<space>e" "Open diagnostic" (config.lib.nixvim.mkRaw "vim.diagnostic.open_float"))
    (mkLsp "[d" "Previous diagnostic" (config.lib.nixvim.mkRaw "vim.diagnostic.goto_prev"))
    (mkLsp "]d" "Next diagnostic" (config.lib.nixvim.mkRaw "vim.diagnostic.goto_next"))
    (mkLsp "<space>q" "Set loclist" (config.lib.nixvim.mkRaw "vim.diagnostic.setloclist"))
    # dial.nvim キーマップ
    (mkDial "n" "<C-a>" "<Plug>(dial-increment)")
    (mkDial "n" "<C-x>" "<Plug>(dial-decrement)")
    (mkDial "v" "<C-a>" "<Plug>(dial-increment)")
    (mkDial "v" "<C-x>" "<Plug>(dial-decrement)")
    (mkDial "v" "g<C-a>" "<Plug>(dial-increment-additional)")
    (mkDial "v" "g<C-x>" "<Plug>(dial-decrement-additional)")
  ];
}
