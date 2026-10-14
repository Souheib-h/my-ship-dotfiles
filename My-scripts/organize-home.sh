#!/usr/bin/env bash
# organize-home.sh : sort ~/Downloads and loose files of ~/Documents
#   bash organize-home.sh            -> DRY RUN, moves nothing, prints the plan
#   bash organize-home.sh --apply    -> does it (mv -n: never overwrites)
# Nothing is deleted: duplicates and files already in the dotfiles repo go to ~/Alea/_a-supprimer
set -u
APPLY=0; [ "${1:-}" = "--apply" ] && APPLY=1
shopt -s nocasematch extglob nullglob

D="$HOME/Documents"; H="$D/Hedal"; P="$D/Personnel"; L="$HOME/Lab"; A="$HOME/Alea"
TRASH="$A/_a-supprimer"

# directories left exactly where they are
KEEP_DIRS=( "Parabolic" "Persepolis" "VideoDownloader" "qbitorrrent"
            "Mes-Docs" "Mes codes" "Obsidian Vault" "Page-garde" "Taf" "Vm-dotfiles" "Hedal" "Personnel" )
# files left where they are
KEEP_FILES=( "WinPE11_10_*.rar" )
# sensitive: never moved automatically, only reported
SENSITIVE=( "rescue_codes*" "*Passwords*.csv" )

# first matching rule wins: "destination|glob|glob|..."
RULES=(
"$TRASH|arch-hyde-setup-guide*.md|hyde-audit.sh|install.sh|system-audit.sh"
"$H/CMR-Audit|*CMR*|Audit_*|*Audit*|*PreAudit*|Questionnaire_*|Planning*|Plan_suivi_*|Exemplaire-de-model-Plan_suivi*|PV_*|Checklist_*|Inventaires_*|Modele_Inventaire*|Taches_ClickUp*|ClickUp_*|clickup_project.py|Repartition_Taches*|Chronologie_*|Incoherences_*|Verification_Nouvelle*|Structure_Rapport*|Page_Garde*|Page_garde*|page_garde*|re-audit-ssi-*|Methodologie_*|Benchmarking*|Proposition d'Accompagnement*|Perimetre.png|planning_3_semaines*"
"$H/Mobile-ID|*MobileID*|*Mobile-ID*|*mobile-id*|*Mobile ID*|*TECH5*|*TECH -5*|*oppan*|comparatif_mobile_id*|parties prenantes*"
"$H/MOSIP|*MOSIP*"
"$H/Hedal-Cloud|hedal-cloud*|hedal_cloud*|Hedal_Diagnostic_Cloud*|*Nextcloud*|Suite_Numerique*|comparatif_kSuite*|Infomaniak*|stalwart*|starlwart*|*ulwar*|midpoint-keycloak*|Rapport-Keyloack*|rapport-IAM*|section_5_5_IAM*|Authentication workflow*|Email entrant*|mail sortant*|Hedal-Stacks-MSP*|Hedal-BusinessPlan-MSP*|portainer-backup*"
"$H/Digitalisation|Priorisation*|services_*|Resume_Strategie_SI*|Synthese_Rapport_SI*|Rapport Final - Catalogue*|diagnostic_recettes*|*Diagnostic_SI*|cartographie_ecosysteme*|analyse_document_djibouti*|Rapport strat*|Profil_Numerique*|questions_reunion_CEIN*"
"$H/IA-Urbanisme|*IA_urbanisme*|*Access AI*|AccessAI*|AI_Video*|Guide_Veo*"
"$H/REATIC-CERT|REATIC*|Fiche_T[0-9]*|Fiche_Th*|TDR_*|Sh*ma_Strat*|NOTE RELATIVE*|note_annexes*|note_strategique*|SYNTH*|FutureSkillsAcademy*|forum_organisation*"
"$H/Proxmox|*Proxmox*"
"$H/Admin|template_lettre_hedal*|signature_hedal*|Logo hedal*|logo.png|Comparatif_*Outils_PM*|OpenProject*|Plan_de_projet*|rapport_llm_hedal*|Strategie Hedal*|Compte-Rendu*|hedal-consulting-*|LETTRE.docx|Invitation*|1. Manuel Hackathon*"
"$P/CV|CV_*|cv.pdf|*resume*|Lettre_motivation*|Licence-Diploma*|teste _2*|V2_BleuMarine*"
"$L/notes|01-network.md|06-noc-config*|adr-*|monitoring.md|phase-*|provisioning.md|ssh-setup*|zabbix-*|DECISIONS*|README*|deadbeef-setup-guide.md|Network_Lab_Learning_Plan*|K3s-lab-monitoring*"
"$L/configs|alloy.*|config.alloy.j2|install-alloy.yml|prometheus-*|dashboard-*|25537_rev2.json|post-install-virt-setup.sh|My-win11-optimized.xml|*.rdp|Debian-zshrc|10.xml|replace.sh"
"$L/diagrams|final_[0-9]_*|lab_*|cluster-install*|k8s-reconciliation*|network-skeleton*|wazuh_pipeline*|monitoring_features_comparison*|Project1_Topology*|Untitled Diagram*|*.drawio"
"$L/images-vm|FGT_*|fortinet-*|Projetc-Pnetlab*|phase3_arp.pcapng"
"$A/Torrents|*.torrent"
"$A/Installers|*.exe|*.AppImage"
"$A/Themes|*.tar.xz|*.klpw"
"$A/Images|*.png|*.jpg|*.jpeg|*.svg|*.webp"
)
FALLBACK="$A/Misc"     # any other file

moved=0; skipped=0; declare -A DONE
act() {  # act <src> <destdir> <label>
    local src=$1 dest=$2 name=${1##*/}
    if [ -e "$dest/$name" ]; then echo "  [exists] $name -> ${dest/#$HOME/~}  (left in place)"; skipped=$((skipped+1)); return; fi
    printf '  %-14s %s  ->  %s\n' "$3" "$name" "${dest/#$HOME/~}"
    if [ $APPLY -eq 1 ]; then mkdir -p "$dest" && mv -n -- "$src" "$dest/"; fi
    DONE["$src"]=1; moved=$((moved+1))
}
in_list() { local n=$1; shift; for p in "$@"; do [[ $n == $p ]] && return 0; done; return 1; }
match_rule() {
    local n=$1 r pat; local -a parts
    for r in "${RULES[@]}"; do
        IFS='|' read -ra parts <<< "$r"
        for pat in "${parts[@]:1}"; do [[ $n == $pat ]] && { echo "${parts[0]}"; return 0; }; done
    done
    return 1
}

echo "=== $([ $APPLY -eq 1 ] && echo APPLY || echo 'DRY RUN (nothing is moved)') ==="

# 1. identical "name (N).ext" copies -> _a-supprimer
DUPRE='^(.*[^ ]) ?\(([0-9]+)\)(\.[^.]+)?$'
echo; echo "--- 1. identical duplicates"
for dir in "$HOME/Downloads" "$D"; do
    for f in "$dir"/*; do
        [ -f "$f" ] || continue
        n=${f##*/}
        if [[ $n =~ $DUPRE ]]; then
            orig="$dir/${BASH_REMATCH[1]}${BASH_REMATCH[3]}"
            [ -f "$orig" ] && cmp -s "$f" "$orig" && act "$f" "$TRASH" "[duplicate]"
        fi
    done
done

# 2. sensitive files: report only
echo; echo "--- 2. sensitive files (NOT moved, handle by hand)"
for dir in "$HOME/Downloads" "$D"; do
    for f in "$dir"/*; do n=${f##*/}; in_list "$n" "${SENSITIVE[@]}" && echo "  [!!] ${f/#$HOME/~}"; done
done

# 3. sorting
echo; echo "--- 3. sorting"
for dir in "$HOME/Downloads" "$D"; do
    for f in "$dir"/*; do
        n=${f##*/}
        [ -n "${DONE[$f]:-}" ] && continue
        in_list "$n" "${SENSITIVE[@]}" && continue
        if [ -d "$f" ]; then
            in_list "$n" "${KEEP_DIRS[@]}" && continue
            [ "$dir" = "$D" ] && { echo "  [dir kept]   ${f/#$HOME/~}"; continue; }
            if dest=$(match_rule "$n"); then act "$f" "$dest" "[dir]"; else echo "  [dir ??]     ${f/#$HOME/~}  (not moved, tell me where)"; fi
            continue
        fi
        in_list "$n" "${KEEP_FILES[@]}" && continue
        if dest=$(match_rule "$n"); then act "$f" "$dest" "[file]"
        else act "$f" "$FALLBACK" "[misc]"; fi
    done
done

echo; echo "=== $moved to move, $skipped already present at destination ==="
[ $APPLY -eq 0 ] && echo "Dry run only. Review, then: bash $0 --apply"
