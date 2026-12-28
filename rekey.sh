#!/usr/bin/env bash
set -euo pipefail

# rekey.sh — secrets.nix の差分で必要な秘密だけを per-file で再暗号化する
#
# 使い方:
#   rekey.sh [--old FILE] [--new FILE] [-i IDENTITY]... [--all]
#   rekey.sh --files <path>... [-i IDENTITY]...
#
# ragenix -r は全秘密を再暗号化し、1 つでも復号できないファイルがあるとそこで
# 中断してしまう。このスクリプトは古い secrets.nix との差分から対象を絞り、
# ファイルごとに独立して `ragenix -r --rules <一時ファイル>` を実行するため、
# 失敗が他のファイルに波及しない。
# 試行前に手元の -i から公開鍵を求めて recipients と照合し、開ける見込みの
# ないファイルは試行せず報告する (存在しない鍵の検出漏れ対策)。

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

OLD=""
OLD_KEYS_ARG=""
NEW="$SCRIPT_DIR/secrets.nix"
IDENTITIES=()
ALL=0
FILES_ARG=()
FAILED_OUT=""
TMP_FILES=()

cleanup() {
  if [[ ${#TMP_FILES[@]} -gt 0 ]]; then
    rm -f "${TMP_FILES[@]}"
  fi
}
trap cleanup EXIT

fail() {
  echo "error: $*" >&2
  exit 1
}

usage() {
  cat >&2 <<EOF
Usage: $0 [--old FILE] [--new FILE] [-i IDENTITY]... [--all]
       $0 --files <path>... [-i IDENTITY]...
  --old FILE      変更前の secrets.nix (デフォルト: git HEAD の secrets.nix)
  --old-keys FILE 変更前の keys.nix (デフォルト: git HEAD の keys.nix)
  --new FILE      変更後の secrets.nix (デフォルト: ./secrets.nix)
  -i IDENTITY     復号用の age 鍵 (繰り返し可。既定: 自ホストの鍵を自動検出)
  --all           差分を無視して全秘密を再暗号化
  --files         差分を無視して指定した秘密だけを再暗号化
  --failed-out    rekey できなかったファイルの相対パスを書き出すファイル
EOF
  exit 1
}

while [[ $# -gt 0 ]]; do
  case $1 in
    --old) OLD="$2"; shift 2 ;;
    --old-keys) OLD_KEYS_ARG="$2"; shift 2 ;;
    --new) NEW="$2"; shift 2 ;;
    -i) IDENTITIES+=("$2"); shift 2 ;;
    --all) ALL=1; shift ;;
    --files)
      shift
      while [[ $# -gt 0 && "$1" != -* ]]; do
        FILES_ARG+=("$1")
        shift
      done
      ;;
    --failed-out) FAILED_OUT="$2"; shift 2 ;;
    -h | --help) usage ;;
    *) echo "Unknown option: $1" >&2; usage ;;
  esac
done

if [[ ! -f "$NEW" ]]; then
  fail "rules file not found: $NEW"
fi

# 差分モードでのみ古い secrets.nix が必要 (sudo 実行時も安全に読めるよう safe.directory を明示)
if [[ ${#FILES_ARG[@]} -eq 0 && -z "$OLD" ]]; then
  if git -C "$SCRIPT_DIR" -c safe.directory="$SCRIPT_DIR" cat-file -e HEAD:secrets.nix >/dev/null 2>&1; then
    OLD="$(mktemp)"
    TMP_FILES+=("$OLD")
    git -C "$SCRIPT_DIR" -c safe.directory="$SCRIPT_DIR" show HEAD:secrets.nix >"$OLD"
  fi
fi

# keys.nix の値だけの変更は secrets.nix の差分に出ない (参照式で書かれるため) ので、
# keys.nix の新旧も比較する。--files モードでも preflight が現行の受取人
# (旧鍵) を照合できるよう旧 keys.nix を読む
KEYS_NEW="$SCRIPT_DIR/keys.nix"
OLD_KEYS_FILE=""
if [[ "$ALL" == 0 ]]; then
  if [[ -n "$OLD_KEYS_ARG" ]]; then
    [[ -f "$OLD_KEYS_ARG" ]] || fail "old keys file not found: $OLD_KEYS_ARG"
    OLD_KEYS_FILE="$OLD_KEYS_ARG"
  elif git -C "$SCRIPT_DIR" -c safe.directory="$SCRIPT_DIR" cat-file -e HEAD:keys.nix >/dev/null 2>&1; then
    OLD_KEYS_FILE="$(mktemp)"
    TMP_FILES+=("$OLD_KEYS_FILE")
    git -C "$SCRIPT_DIR" -c safe.directory="$SCRIPT_DIR" show HEAD:keys.nix >"$OLD_KEYS_FILE"
  fi
fi
# secrets.nix から "path" ごとのキー式を抽出する (複数行/単一行の両形式に対応)
# 出力: path<TAB>key (1 行に 1 キー)
extract_keys() {
  awk '
    /^[[:space:]]*"[^"]+"\.publicKeys = \[.*\];[[:space:]]*$/ {
      p = $0
      sub(/^[[:space:]]*"/, "", p)
      sub(/"\.publicKeys = .*$/, "", p)
      s = $0
      sub(/^[[:space:]]*"[^"]+"\.publicKeys = \[[[:space:]]*/, "", s)
      sub(/[[:space:]]*\];[[:space:]]*$/, "", s)
      n = split(s, arr, /[[:space:]]+/)
      for (i = 1; i <= n; i++) if (arr[i] != "") printf "%s\t%s\n", p, arr[i]
      next
    }
    /^[[:space:]]*"[^"]+"\.publicKeys = \[[[:space:]]*$/ {
      p = $0
      sub(/^[[:space:]]*"/, "", p)
      sub(/"\.publicKeys = \[[[:space:]]*$/, "", p)
      in_block = 1
      next
    }
    in_block {
      if ($0 ~ /^[[:space:]]*\];[[:space:]]*$/) {
        in_block = 0
      } else {
        gsub(/^[[:space:]]+|[[:space:]]+$/, "")
        if ($0 != "") printf "%s\t%s\n", p, $0
      }
    }
  ' "$1"
}

# keys.nix からキー式ごとの値を抽出する (secrets.nix の参照式と表記を合わせる)
# 出力: key-expr<TAB>value (例: keys.homeKeys."tsukumo"."thinkpadx13-nix")
extract_key_values() {
  awk '
    /systemKeys = \{/ { in_sys = 1; next }
    in_sys && /^[[:space:]]*\};/ { in_sys = 0; next }
    in_sys {
      if (match($0, /"[^"]+"[[:space:]]*=[[:space:]]*"[^"]+"/)) {
        kv = substr($0, RSTART, RLENGTH)
        q1 = index(kv, "\"")
        r1 = substr(kv, q1 + 1)
        q2 = index(r1, "\"")
        name = substr(r1, 1, q2 - 1)
        vp = substr(kv, index(kv, "=") + 1)
        wr = substr(vp, index(vp, "\"") + 1)
        val = substr(wr, 1, index(wr, "\"") - 1)
        printf "keys.systemKeys.\"%s\"\t%s\n", name, val
      }
      next
    }
    /homeKeys = \{/ { in_home = 1; next }
    in_home && /^[[:space:]]*\};/ {
      if (in_user) { in_user = 0; cur_user = "" } else { in_home = 0 }
      next
    }
    in_home && !in_user && /=[[:space:]]*\{/ {
      ur = substr($0, index($0, "\"") + 1)
      cur_user = substr(ur, 1, index(ur, "\"") - 1)
      in_user = 1
      next
    }
    in_user {
      if (match($0, /"[^"]+"[[:space:]]*=[[:space:]]*"[^"]+"/)) {
        kv = substr($0, RSTART, RLENGTH)
        q1 = index(kv, "\"")
        r1 = substr(kv, q1 + 1)
        q2 = index(r1, "\"")
        name = substr(r1, 1, q2 - 1)
        vp = substr(kv, index(kv, "=") + 1)
        wr = substr(vp, index(vp, "\"") + 1)
        val = substr(wr, 1, index(wr, "\"") - 1)
        printf "keys.homeKeys.\"%s\".\"%s\"\t%s\n", cur_user, name, val
      }
      next
    }
  ' "$1"
}

declare -A OLD_KEYS NEW_KEYS
if [[ -n "$OLD" ]]; then
  while IFS=$'\t' read -r p k; do
    OLD_KEYS["$p"]+="$k"$'\n'
  done < <(extract_keys "$OLD")
fi
while IFS=$'\t' read -r p k; do
  NEW_KEYS["$p"]+="$k"$'\n'
done < <(extract_keys "$NEW")

# keys.nix のキー式ごとの値を求める (NEW は常に、OLD は preflight 用)。
# CHANGED_SYM (新旧の値差分) は --old-keys 明示時のみ作る。
# 既定モードの検出は各ファイルの最終更新コミット基準で行う (後述)。
declare -A OLD_VAL NEW_VAL CHANGED_SYM
if [[ -f "$KEYS_NEW" ]]; then
  while IFS=$'\t' read -r s v; do
    NEW_VAL["$s"]="$v"
  done < <(extract_key_values "$KEYS_NEW")
fi
if [[ -n "$OLD_KEYS_FILE" ]]; then
  while IFS=$'\t' read -r s v; do
    OLD_VAL["$s"]="$v"
  done < <(extract_key_values "$OLD_KEYS_FILE")
fi
if [[ -n "$OLD_KEYS_ARG" && -f "$KEYS_NEW" && -n "$OLD_KEYS_FILE" ]]; then
  for s in "${!NEW_VAL[@]}"; do
    if [[ ! -v OLD_VAL[$s] ]] || [[ "${OLD_VAL[$s]}" != "${NEW_VAL[$s]}" ]]; then
      CHANGED_SYM["$s"]=1
    fi
  done
  for s in "${!OLD_VAL[@]}"; do
    [[ -v NEW_VAL[$s] ]] || CHANGED_SYM["$s"]=1
  done
fi

# キー式 (レンダラが生成するので表記は安定) をソートして比較する
normalized() { printf '%s' "$1" | sort -u; }

changed_files=()
removed_files=()
if [[ ${#FILES_ARG[@]} -gt 0 ]]; then
  changed_files=("${FILES_ARG[@]}")
  for p in "${changed_files[@]}"; do
    [[ -v NEW_KEYS[$p] ]] || fail "--files に指定されたファイルが secrets.nix にありません: $p"
  done
elif [[ "$ALL" == 1 ]]; then
  changed_files=("${!NEW_KEYS[@]}")
else
  for p in "${!NEW_KEYS[@]}"; do
    if [[ ! -v OLD_KEYS[$p] ]] || [[ "$(normalized "${OLD_KEYS[$p]}")" != "$(normalized "${NEW_KEYS[$p]}")" ]]; then
      changed_files+=("$p")
    fi
  done
  if [[ -n "$OLD_KEYS_ARG" ]]; then
    # 明示ベースライン (--old-keys): 値の変わったキー式を参照する秘密も対象にする
    # (secrets.nix は参照式で書かれるため値だけの変更は差分に出ない)
    if [[ -n "${CHANGED_SYM[*]:-}" ]]; then
      for p in "${!NEW_KEYS[@]}"; do
        while IFS= read -r k; do
          [[ -n "$k" ]] || continue
          if [[ -v CHANGED_SYM[$k] ]]; then
            changed_files+=("$p")
            break
          fi
        done <<<"${NEW_KEYS[$p]}"
      done
    fi
  elif git -C "$SCRIPT_DIR" -c safe.directory="$SCRIPT_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    # 各秘密の最終更新コミット時点の keys.nix を基準に値を比較する。
    # 鍵変更を commit/pull 済みでも検出できる (HEAD 差分では消えてしまうため)。
    # atomic commit (鍵と .age を同時更新) では基準も新鍵になるので誤検出しない。
    declare -A REVSEEN REVCACHE
    for p in "${!NEW_KEYS[@]}"; do
      rev="$(git -C "$SCRIPT_DIR" -c safe.directory="$SCRIPT_DIR" log -1 --format=%H -- "$p" 2>/dev/null || true)"
      [[ -z "$rev" ]] && continue
      if [[ ! -v REVSEEN[$rev] ]]; then
        tmpk="$(mktemp)" || fail "mktemp に失敗しました"
        TMP_FILES+=("$tmpk")
        if git -C "$SCRIPT_DIR" -c safe.directory="$SCRIPT_DIR" show "$rev:keys.nix" >"$tmpk" 2>/dev/null; then
          while IFS=$'\t' read -r s v; do
            REVCACHE["$rev"$'\t'"$s"]="$v"
          done < <(extract_key_values "$tmpk")
        fi
        REVSEEN["$rev"]=1
      fi
      while IFS= read -r k; do
        [[ -n "$k" ]] || continue
        if [[ "${REVCACHE["$rev"$'\t'"$k"]:-}" != "${NEW_VAL[$k]:-}" ]]; then
          changed_files+=("$p")
          break
        fi
      done <<<"${NEW_KEYS[$p]}"
    done
  fi
  for p in "${!OLD_KEYS[@]}"; do
    [[ -v NEW_KEYS[$p] ]] || removed_files+=("$p")
  done
fi

if [[ ${#changed_files[@]} -gt 0 ]]; then
  mapfile -t changed_files < <(printf '%s\n' "${changed_files[@]}" | sort -u)
fi
if [[ ${#removed_files[@]} -gt 0 ]]; then
  mapfile -t removed_files < <(printf '%s\n' "${removed_files[@]}" | sort -u)
fi

if [[ ${#changed_files[@]} -eq 0 ]]; then
  echo "rekey.sh: 変更された秘密はありません"
  if [[ ${#removed_files[@]} -gt 0 ]]; then
    echo "orphan (secrets.nix から削除されたが .age ファイルは残存):"
    printf '  %s\n' "${removed_files[@]}"
  fi
  exit 0
fi

# -i がなければ自ホストの鍵を既定にする (候補は rotate-age-keys.sh と同じ)。
# 読めない鍵は混ぜない (ragenix が -i 全体で失敗するため)
if [[ ${#IDENTITIES[@]} -eq 0 ]]; then
  [[ -r "/etc/age/key.txt" ]] && IDENTITIES+=("/etc/age/key.txt")
  if [[ -n "${HOME:-}" && -r "$HOME/.config/age/home-manager_key" ]]; then
    IDENTITIES+=("$HOME/.config/age/home-manager_key")
  elif [[ -n "${SUDO_USER:-}" && -r "/persist/home/$SUDO_USER/.config/age/home-manager_key" ]]; then
    IDENTITIES+=("/persist/home/$SUDO_USER/.config/age/home-manager_key")
  elif [[ -n "${USER:-}" && -r "/persist/home/$USER/.config/age/home-manager_key" ]]; then
    IDENTITIES+=("/persist/home/$USER/.config/age/home-manager_key")
  fi
fi
if [[ ${#IDENTITIES[@]} -eq 0 ]]; then
  fail "-i で復号用の鍵を指定してください (例: -i /etc/age/key.txt)"
fi
# この ragenix は -i の繰り返しを許さないため、複数の鍵は 1 つの -i に並べる
ID_ARGS=(-i "${IDENTITIES[@]}")

# ファイルごとの一時ルールファイルを書く (キー式は新しい secrets.nix から再利用)
write_rules() {
  local embed_path="$1" rules="$2" keys_import="$3" path="$4"
  {
    echo "let keys = import \"$keys_import\"; in"
    echo "{"
    echo "  \"$embed_path\" = {"
    echo "    publicKeys = ["
    printf '      %s\n' "${NEW_KEYS[$path]%$'\n'}"
    echo "    ];"
    echo "  };"
    echo "}"
  } >"$rules" || fail "一時ルールファイルの書き込みに失敗しました: $rules"
}

rekey_one() {
  local path="$1" rules out embed
  rules="$(mktemp)" || fail "mktemp に失敗しました"
  TMP_FILES+=("$rules")
  # ragenix はルール内のパスをルールファイルの親ディレクトリ基準で解決するため、
  # 絶対パスで埋め込む (相対パスのままでは /tmp 基準に解決され存在しない扱いになる)
  if [[ "$path" == /* ]]; then
    embed="$path"
  else
    embed="$SCRIPT_DIR/$path"
  fi
  write_rules "$embed" "$rules" "$SCRIPT_DIR/keys.nix" "$path"
  out="$("${RAGENIX[@]}" -r --rules "$rules" "${ID_ARGS[@]}" 2>&1)" || {
    echo "FAILED: $path" >&2
    printf '%s\n' "$out" | sed -e 's/\x1b\[[0-9;]*m//g' -e 's/^/    /' >&2
    return 1
  }
  if printf '%s' "$out" | grep -q "Does not exist"; then
    echo "skipped (ファイル未作成。ragenix -e で作成してください): $path"
    return 0
  fi
  echo "rekeyed: $path"
}

refs_for() {
  awk -v f="$1" '
    {
      line = $0
      sub(/^[[:space:]]+/, "", line)
      if (line == "# " f) {
        getline
        sub(/^[[:space:]]*#   referenced by: /, "", $0)
        print
        exit
      }
    }
  ' "$NEW"
}

failed_files=()
RAGENIX=(ragenix)
if ! command -v ragenix >/dev/null 2>&1; then
  RAGENIX=(nix run --inputs-from "$SCRIPT_DIR" nixpkgs#ragenix --)
fi

# preflight: 手元の -i で開けなさそうな秘密を試行前に振り分ける。
# 公開鍵は秘密鍵ファイルの "# public key:" コメントから求める
# (rage-keygen があればそれでも補う)。全 recipient が判明し、いずれも
# 手元にないファイルだけ試行対象から外す (不明な recipient を含む場合は試す)。
declare -A HAVE_PUB
for id in "${IDENTITIES[@]}"; do
  if [[ -r "$id" ]]; then
    while IFS= read -r pub; do
      [[ -n "$pub" ]] && HAVE_PUB["$pub"]=1
    done < <(grep -o 'age1[0-9a-z]*' "$id" 2>/dev/null || true)
  fi
  if command -v rage-keygen >/dev/null 2>&1; then
    pub="$(rage-keygen -y "$id" </dev/null 2>/dev/null | grep -o 'age1[0-9a-z]*' | head -n 1 || true)"
    [[ -n "$pub" ]] && HAVE_PUB["$pub"]=1
  fi
done
ready_files=()
skipped_files=()
if [[ -n "${HAVE_PUB[*]:-}" ]]; then
  for p in "${changed_files[@]}"; do
    ok=0
    unknown=0
    while IFS= read -r k; do
      [[ -n "$k" ]] || continue
      ov="${OLD_VAL[$k]:-}"
      nv="${NEW_VAL[$k]:-}"
      if [[ -z "$ov" && -z "$nv" ]]; then
        unknown=1
        continue
      fi
      if [[ (-n "$ov" && -v HAVE_PUB[$ov]) || (-n "$nv" && -v HAVE_PUB[$nv]) ]]; then
        ok=1
        break
      fi
    done <<<"${NEW_KEYS[$p]}"
    if [[ "$ok" == 1 || "$unknown" == 1 ]]; then
      ready_files+=("$p")
    else
      skipped_files+=("$p")
    fi
  done
else
  ready_files=("${changed_files[@]}")
fi
if [[ ${#skipped_files[@]} -gt 0 ]]; then
  echo "rekey.sh: 手元の鍵では開けないため試行しません:" >&2
  printf '  %s\n' "${skipped_files[@]}" >&2
  failed_files+=("${skipped_files[@]}")
fi
for p in "${ready_files[@]}"; do
  rekey_one "$p" || failed_files+=("$p")
done

if [[ -n "$FAILED_OUT" ]]; then
  if [[ ${#failed_files[@]} -gt 0 ]]; then
    printf '%s\n' "${failed_files[@]}" >"$FAILED_OUT"
  else
    : >"$FAILED_OUT"
  fi
fi

echo ""
echo "rekey.sh: ${#changed_files[@]} file(s) changed, ${#failed_files[@]} failed"
if [[ ${#removed_files[@]} -gt 0 ]]; then
  echo "orphan (secrets.nix から削除されたが .age ファイルは残存):"
  printf '  %s\n' "${removed_files[@]}"
fi
if [[ ${#failed_files[@]} -gt 0 ]]; then
  echo "error: 以下の秘密を rekey できませんでした:" >&2
  for f in "${failed_files[@]}"; do
    refs="$(refs_for "$f")"
    echo "  $f${refs:+ (参照: $refs)}" >&2
  done
  echo "  参照しているホストで rekey してください: git commit → そのホストで" >&2
  echo "  git pull して rekey.sh --files を実行 → push → ここで git pull" >&2
  if [[ -f "/etc/age/key.txt" && ! -r "/etc/age/key.txt" ]]; then
    echo "  このホストの system 秘密を含む場合は sudo での実行が必要です" >&2
  fi
  exit 1
fi
