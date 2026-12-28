{ lib, self }:
let
  repoPrefix = toString self + "/";
in
{
  # flake ソースは /nix/store/...-source にコピーされるので、self を基準に相対化する
  rel =
    f:
    let
      s = toString f;
    in
    if lib.hasPrefix repoPrefix s then
      lib.removePrefix repoPrefix s
    else
      throw "secret file outside repo: ${s}";
}
