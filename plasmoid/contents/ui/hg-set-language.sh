#!/bin/sh
# hermes-gaming-tray — QML helper: set the UI language (persistent default).
# Used by the settings tab "Language" combo; the tab shows the result inline,
# so no desktop notification here (unlike hg-set-autooff.sh without --silent).
#
# Usage: hg-set-language.sh <code>   (e.g. "it" or "en" — a code must exist
#   as translations/<code>.json inside the applet package)
# Output markers:
#   {SetLangStart}OK message{SetLangEnd}   (success)
#   {ErrStart}error message{ErrEnd}        (failure)
set -u
BASE="$(cd "$(dirname "$0")" && pwd)"
. "$BASE/hg-i18n.sh"
CODE="${1:-}"
[ -n "$CODE" ] || { echo "{ErrStart}$(i18n_tr err_lang_missing){ErrEnd}"; exit 1; }
HG="${HOME}/.local/bin/hermes-gaming"
OUT="$( "$HG" set-language "$CODE" 2>&1 )"
RC=$?
if [ "$RC" -eq 0 ]; then
    echo "{SetLangStart}$(printf '%s\n' "$OUT" | tail -n 1){SetLangEnd}"
else
    echo "{ErrStart}$(printf '%s\n' "$OUT" | tail -n 1){ErrEnd}"
fi
exit "$RC"
