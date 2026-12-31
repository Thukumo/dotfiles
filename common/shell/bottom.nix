_:

{
  programs.bottom = {
    enable = true;
    settings = {
      row = [
        {
          ratio = 20;
          child = [ { type = "cpu"; } ];
        }
        {
          ratio = 20;
          child = [ { type = "mem"; } ];
        }
        {
          ratio = 20;
          child = [ { type = "net"; } ];
        }
        {
          ratio = 40;
          child = [
            {
              type = "proc";
              default = true;
            }
          ];
        }
      ];
    };
  };
}
