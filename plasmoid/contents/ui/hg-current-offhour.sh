#!/bin/sh
# hermes-gaming-tray — QML helper: reads the effective auto-off hour and flag
# (active session if any, else the persistent defaults, else 5/1), plus the
# active language and the translation catalog (for the settings tab).
#
# Usage: hg-current-offhour.sh
# Output markers: {CurHourStart}N{CurHourEnd}  {CurAutoOffStart}N{CurAutoOffEnd}
#                 {CurLangStart}code{CurLangEnd}
#                 {LangsStart}[{...},...]{LangsEnd}  {I18nStart}{json}{I18nEnd}
BASE="$(cd "$(dirname "$0")" && pwd)"
. "$BASE/hg-i18n.sh"
HG="${HOME}/.local/bin/hermes-gaming"
OUT="$( "$HG" offhour 2>&1 )"
RC=$?
[ "$RC" -eq 0 ] || OUT=5
AO="$( "$HG" autooff 2>&1 )"
RC2=$?
[ "$RC2" -eq 0 ] || AO=1
echo "{CurHourStart}$OUT{CurHourEnd}"
echo "{CurAutoOffStart}$AO{CurAutoOffEnd}"
echo "{CurLangStart}$(i18n_lang){CurLangEnd}"
echo "{LangsStart}$(i18n_langs_json){LangsEnd}"
echo "{I18nStart}$(i18n_catalog_json){I18nEnd}"
exit "$RC"
