# shellcheck shell=bash
# Shared keys.nix update helpers for installer.sh and rotate-age-keys.sh.

sort_keys_nix() { # $1=file: systemKeys / 各ユーザーブロック内のエントリ行をソート (先頭挿入の順序崩れ防止)
  local file="$1"
  local tmp
  tmp="$(mktemp)"
  local -a buf=()
  local inblock=0
  flush() {
    [[ ${#buf[@]} -gt 0 ]] && printf '%s\n' "${buf[@]}" | LC_ALL=C sort
    buf=()
  }
  {
    while IFS= read -r line || [[ -n "$line" ]]; do
      case "$line" in
        '  systemKeys = {' | '    "'*'" = {')
          inblock=1
          printf '%s\n' "$line"
          ;;
        '  };' | '    };')
          flush
          inblock=0
          printf '%s\n' "$line"
          ;;
        *)
          if ((inblock)) && [[ "$line" == *'"'* ]]; then
            buf+=("$line")
          else
            printf '%s\n' "$line"
          fi
          ;;
      esac
    done <"$file"
    flush
  } >"$tmp"
  cat "$tmp" >"$file"
  rm -f "$tmp"
}

update_keys_nix() { # $1=host $2=user $3=system-pub $4=home-pub
  local host="$1" user="$2" system_pub="$3" home_pub="$4"
  local user_header start end

  if grep -qxF "    \"$user\" = {" keys.nix; then
    user_header="    \"$user\" = {"
  elif grep -qxF '    "${user.name}" = {' keys.nix; then
    user_header='    "${user.name}" = {'
  else
    echo "error: keys.nix の homeKeys に user ブロック '$user' が見つかりません" >&2
    return 1
  fi
  start="$(grep -nxF "$user_header" keys.nix | head -n 1 | cut -d: -f1)"
  end="$(awk -v s="$start" 'NR > s && /^    };$/ { print NR; exit }' keys.nix)"
  if [[ -z "$start" || -z "$end" ]]; then
    echo "error: keys.nix の user ブロック '$user' の範囲を特定できませんでした" >&2
    return 1
  fi

  sed -i "/^    \"$host\" = /d" keys.nix
  # shellcheck disable=SC2016
  sed -i '/^  systemKeys = {$/a\    "'"$host"'" = "'"$system_pub"'";' keys.nix
  # Recompute the block start after the systemKeys edit.
  start="$(grep -nxF "$user_header" keys.nix | head -n 1 | cut -d: -f1)"
  end="$(awk -v s="$start" 'NR > s && /^    };$/ { print NR; exit }' keys.nix)"
  sed -i "${start},${end}{/^      \"$host\" = /d}" keys.nix
  # shellcheck disable=SC2016
  sed -i "${start}a\\      \"$host\" = \"$home_pub\";" keys.nix
  sort_keys_nix keys.nix
  grep -q "^    \"$host\" = \"$system_pub\";$" keys.nix || {
    echo "error: keys.nix の systemKeys 更新に失敗しました" >&2
    return 1
  }
  grep -q "^      \"$host\" = \"$home_pub\";$" keys.nix || {
    echo "error: keys.nix の homeKeys 更新に失敗しました (user ブロック '$user' がない可能性)" >&2
    return 1
  }
}
