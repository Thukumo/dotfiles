_:

{
  programs.nixvim = {
    plugins = {
      # lsp-format.nvim は offset encoding を utf-16 に固定しており、
      # Neovim 0.12 の utf-8 positionEncoding で非 ASCII を含む行が壊れる
      lsp-signature.enable = true;
    };
    autoCmd = [
      {
        event = [ "BufWritePre" ];
        pattern = [ "*" ];
        callback.__raw = ''
          function(args)
            if #vim.lsp.get_clients({ bufnr = args.buf, method = "textDocument/formatting" }) == 0 then
              return
            end
            vim.lsp.buf.format({ bufnr = args.buf, async = false, timeout_ms = 2000 })
          end
        '';
      }
    ];
  };
}
