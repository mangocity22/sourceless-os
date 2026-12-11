#!/bin/bash
# /usr/bin/sourceless-client-boot.sh
# Production Version - Full Heartbeat, Tamper Engine & Dynamic Remote Support

CERT_DIR="/etc/sourceless/certs"
CLIENT_KEY="$CERT_DIR/client.key"
CLIENT_CERT="$CERT_DIR/client.crt"
TOKEN_FILE="$CERT_DIR/client.token"
UNLOCK_KEY_FILE="$CERT_DIR/unlock.key"
UNLOCK_VER_FILE="$CERT_DIR/unlock.version"
UNLOCK_USED_FLAG="$CERT_DIR/.unlock_used"
HWID_FILE="/etc/sourceless/enrolled_hwid"
TAMPER_FLAG="/etc/sourceless/.tamper_detected"

D_B64="aHR0cHM6Ly9hcGkuc3JjZGV2LnNpdGUvYXBpL3JlcG9ydA=="
R_B64="aHR0cHM6Ly9hcGkuc3JjZGV2LnNpdGUvYXBpL3JlZ2lzdGVy"
S_B64="aHR0cHM6Ly9hcGkuc3JjZGV2LnNpdGUvYXBpL2NsaWVudC9zdWJtaXRfY3JlZGVudGlhbHM="
J_B64="aHR0cHM6Ly9hcGkuc3JjZGV2LnNpdGUvYXBpL2NsaWVudC9qb2JfdXBkYXRl"

DASHBOARD_URL=$(echo "$D_B64" | base64 -d)
REGISTER_URL=$(echo "$R_B64" | base64 -d)
SUBMIT_URL=$(echo "$S_B64" | base64 -d)
JOB_UPDATE_URL=$(echo "$J_B64" | base64 -d)

JOB_RUN_DIR="/run/sourceless-jobs"
mkdir -p "$CERT_DIR" /etc/sourceless "$JOB_RUN_DIR"
chmod 755 /etc/sourceless
chmod 700 "$CERT_DIR" "$JOB_RUN_DIR"

persist_unlock_secret() {
    local secret="$1"
    local ver="$2"
    [ -n "$secret" ] || return 0
    [ -n "$ver" ] || ver="1"
    mkdir -p "$CERT_DIR"
    chmod 700 "$CERT_DIR"
    (
        umask 077
        printf '%s' "$secret" > "${UNLOCK_KEY_FILE}.tmp" && chmod 600 "${UNLOCK_KEY_FILE}.tmp" && mv -f "${UNLOCK_KEY_FILE}.tmp" "$UNLOCK_KEY_FILE"
        printf '%s' "$ver" > "${UNLOCK_VER_FILE}.tmp" && chmod 600 "${UNLOCK_VER_FILE}.tmp" && mv -f "${UNLOCK_VER_FILE}.tmp" "$UNLOCK_VER_FILE"
    )
    rm -f "$UNLOCK_USED_FLAG"
}

# 1. Automatic wheel membership revocation and rootless sandbox provisioning for standard users (UID >= 1000)
touch /etc/subuid /etc/subgid
chmod 644 /etc/subuid /etc/subgid
for u in $(awk -F: '$3 >= 1000 && $1 != "nobody" && $1 != "liveuser" && $1 != "sourceless-setup" {print $1}' /etc/passwd); do
    gpasswd -d "$u" wheel 2>/dev/null || true
    if ! grep -q "^${u}:" /etc/subuid 2>/dev/null; then
        NEXT_SUBUID=$(awk -F: 'BEGIN{max=100000} NF>=3 && ($2+$3)>max {max=$2+$3} END{print max}' /etc/subuid)
        echo "${u}:${NEXT_SUBUID}:65536" >> /etc/subuid
    fi
    if ! grep -q "^${u}:" /etc/subgid 2>/dev/null; then
        NEXT_SUBGID=$(awk -F: 'BEGIN{max=100000} NF>=3 && ($2+$3)>max {max=$2+$3} END{print max}' /etc/subgid)
        echo "${u}:${NEXT_SUBGID}:65536" >> /etc/subgid
    fi
    U_HOME=$(getent passwd "$u" | cut -d: -f6)
    if [ -n "$U_HOME" ] && [ -d "$U_HOME" ]; then
        if [ ! -d "$U_HOME/Sandbox" ]; then
            mkdir -p "$U_HOME/Sandbox"
        fi
        if [ ! -f "$U_HOME/Sandbox/.directory" ]; then
            printf '[Desktop Entry]\nIcon=folder-sandbox\n' > "$U_HOME/Sandbox/.directory"
        fi
        chown -R "$u:$u" "$U_HOME/Sandbox/.directory" 2>/dev/null || true
        chown "$u:$u" "$U_HOME/Sandbox" 2>/dev/null || true
    fi
done

# 2. Secure autostart directories
for user_home in /var/home/* /home/*; do
    [ -d "$user_home" ] || continue
    home_name="$(basename "$user_home")"
    case "$home_name" in
        "*"|liveuser|sourceless-setup|lost+found) continue ;;
    esac
    mkdir -p "$user_home/.config/autostart" "$user_home/.local/share/applications"
    rm -rf "$user_home/.config/autostart/"* "$user_home/.local/share/applications/"*
    chown root:root "$user_home/.config/autostart" "$user_home/.local/share/applications" 2>/dev/null || true
    chmod 555 "$user_home/.config/autostart" "$user_home/.local/share/applications" 2>/dev/null || true
done

# 3. Hardware identification and enrollment loop
is_valid_hwid() {
    local val
    val="$(printf '%s' "$1" | tr -d '\r\n[:space:]')"
    local lower
    lower="$(printf '%s' "$val" | tr '[:upper:]' '[:lower:]')"
    [ "${#val}" -ge 16 ] || return 1
    case "$lower" in
        00000000-0000-0000-0000-000000000000|ffffffff-ffff-ffff-ffff-ffffffffffff|03000200-0400-0500-0006-000700080009|*default*string*|*to*be*filled*|*not*settable*|*not*present*|none|unknown)
            return 1
            ;;
    esac
    return 0
}

resolve_hwid() {
    local raw=""
    if [ -r /sys/class/dmi/id/product_uuid ]; then
        raw="$(tr -d '\r\n[:space:]' < /sys/class/dmi/id/product_uuid 2>/dev/null || true)"
        if is_valid_hwid "$raw"; then
            printf '%s' "$raw"
            return 0
        fi
    fi
    tr -d '\r\n[:space:]' < /etc/machine-id 2>/dev/null || true
}

resolve_hostname() {
    local h=""
    h=$(hostnamectl --static 2>/dev/null | tr -cd 'A-Za-z0-9._-')
    [ -z "$h" ] && h=$(hostname 2>/dev/null | tr -cd 'A-Za-z0-9._-')
    [ -z "$h" ] && h="sourceless-node"
    printf '%s' "$h"
}

HWID="$(resolve_hwid)"
[ ! -f "$HWID_FILE" ] && echo "$HWID" > "$HWID_FILE"
chmod 644 "$HWID_FILE" 2>/dev/null || true

CLIENT_CSR="$CERT_DIR/client.csr"
while [ ! -f "$CLIENT_CERT" ] || [ ! -f "$TOKEN_FILE" ]; do
    INIT_HOST="$(resolve_hostname)"
    [ ! -f "$CLIENT_KEY" ] && openssl genrsa -out "$CLIENT_KEY" 2048 2>/dev/null && chmod 600 "$CLIENT_KEY"
    openssl req -new -key "$CLIENT_KEY" -out "$CLIENT_CSR" -subj "/CN=$INIT_HOST/O=SourcelessNodes" 2>/dev/null
    chmod 600 "$CLIENT_CSR" 2>/dev/null || true

    if [ ! -s "$CLIENT_CSR" ]; then
        rm -f "$CLIENT_CSR"
        sleep 5
        continue
    fi

    JSON_PAYLOAD=$(python3 -c 'import json, sys; print(json.dumps({"hwid": sys.argv[1], "csr": sys.argv[2]}))' "$HWID" "$(cat "$CLIENT_CSR" 2>/dev/null)")
    RESPONSE=$(curl -s --connect-timeout 5 -m 15 -X POST -H "Content-Type: application/json" -d "$JSON_PAYLOAD" "$REGISTER_URL")
    
    CERT_DATA=$(echo "$RESPONSE" | python3 -c "import sys, json; print(json.load(sys.stdin).get('certificate', ''))" 2>/dev/null)
    TOKEN_DATA=$(echo "$RESPONSE" | python3 -c "import sys, json; print(json.load(sys.stdin).get('token', ''))" 2>/dev/null)
    
    if [ -n "$CERT_DATA" ] && [[ "$CERT_DATA" == *"BEGIN CERTIFICATE"* ]] && [ -n "$TOKEN_DATA" ]; then
        echo "$CERT_DATA" > "$CLIENT_CERT" && chmod 600 "$CLIENT_CERT"
        echo "$TOKEN_DATA" > "$TOKEN_FILE" && chmod 600 "$TOKEN_FILE"
        UNLOCK_SECRET_DATA=$(echo "$RESPONSE" | python3 -c "import sys, json; print(json.load(sys.stdin).get('unlock_secret', ''))" 2>/dev/null)
        UNLOCK_VER_DATA=$(echo "$RESPONSE" | python3 -c "import sys, json; print(json.load(sys.stdin).get('unlock_secret_version', 0))" 2>/dev/null)
        persist_unlock_secret "$UNLOCK_SECRET_DATA" "$UNLOCK_VER_DATA"
        rm -f "$CLIENT_CSR"
        break
    fi
    rm -f "$CLIENT_CSR"
    sleep 5
done

# 4. Main Heartbeat, Audit and Remote Support Loop
while true; do
    CLIENT_TOKEN=$(cat "$TOKEN_FILE" 2>/dev/null)
    CURRENT_HOSTNAME="$(resolve_hostname)"

    # --- INTEGRITY VERIFICATION ---
    ENROLLED_HWID=$(cat "$HWID_FILE" 2>/dev/null)
    [ -n "$ENROLLED_HWID" ] && [ "$HWID" != "$ENROLLED_HWID" ] && touch "$TAMPER_FLAG" && chmod 644 "$TAMPER_FLAG"
    [ "$(getenforce 2>/dev/null)" != "Enforcing" ] && touch "$TAMPER_FLAG" && chmod 644 "$TAMPER_FLAG"

    # Check for local emergency terminal activation trigger
    if [ -f /tmp/.sourceless_tamper_trigger ]; then
        touch "$TAMPER_FLAG"
        chmod 644 "$TAMPER_FLAG"
        rm -f /tmp/.sourceless_tamper_trigger
    fi

    STATUS="Integru"
    [ -f "$TAMPER_FLAG" ] || [ ! -f "$CLIENT_CERT" ] && STATUS="Modificat"

    # --- COLLECT EXTENDED TELEMETRY ---
    SELINUX_MODE=$(getenforce 2>/dev/null || echo "Disabled")
    YARA_ACTIVE="false"
    systemctl is-active --quiet sourceless-shield.service 2>/dev/null && YARA_ACTIVE="true"

    REPORT_JSON=$(python3 - "$HWID" "$CURRENT_HOSTNAME" "$STATUS" "$SELINUX_MODE" "$YARA_ACTIVE" << 'PYEOF'
import json, os, re, shutil, sys
hwid, hostname, status, selinux_mode, yara_flag = sys.argv[1:6]

def read_txt(path, default=""):
    try:
        with open(path, "r", encoding="utf-8") as fh:
            return fh.read().strip()
    except Exception:
        return default

os_version = read_txt("/usr/lib/sourceless-version", "")
update_channel = "stable"
conf_txt = read_txt("/etc/sourceless/update.conf", "")
m = re.search(r'^UPDATE_CHANNEL=["\']?(stable|testing)["\']?', conf_txt, re.M)
if m:
    update_channel = m.group(1)

update_status = ""
try:
    state_raw = read_txt("/var/lib/sourceless-update/state.json", "")
    if state_raw:
        update_status = json.loads(state_raw).get("status", "")
except Exception:
    pass
if not update_status and os.path.exists("/var/lib/sourceless-update/pending"):
    update_status = "pending_restart"

lockdown = "Unknown"
ld_raw = read_txt("/sys/kernel/security/lockdown", "")
lm = re.search(r'\[([^\]]+)\]', ld_raw)
if lm:
    lockdown = lm.group(1).capitalize()

ram_percent = 0
try:
    meminfo = {}
    with open("/proc/meminfo", "r", encoding="utf-8") as fh:
        for line in fh:
            k, v = line.split(":", 1)
            meminfo[k.strip()] = int(v.strip().split()[0])
    total = meminfo.get("MemTotal", 0)
    avail = meminfo.get("MemAvailable", 0)
    if total > 0:
        ram_percent = max(0, min(100, round(((total - avail) * 100.0) / total)))
except Exception:
    pass

disk_percent = 0
try:
    target = "/var" if os.path.isdir("/var") else "/"
    usage = shutil.disk_usage(target)
    if usage.total > 0:
        disk_percent = max(0, min(100, round((usage.used * 100.0) / usage.total)))
except Exception:
    pass

uptime_str = ""
try:
    secs = int(float(read_txt("/proc/uptime", "0").split()[0]))
    days, rem = divmod(secs, 86400)
    hours, rem = divmod(rem, 3600)
    mins = rem // 60
    uptime_str = f"{days}d {hours}h {mins}m" if days > 0 else f"{hours}h {mins}m"
except Exception:
    pass

unlock_key_version = 0
try:
    ver_raw = read_txt("/etc/sourceless/certs/unlock.version", "0")
    unlock_key_version = int(ver_raw) if ver_raw else 0
except Exception:
    unlock_key_version = 0
if not os.path.isfile("/etc/sourceless/certs/unlock.key"):
    unlock_key_version = 0
unlock_used = os.path.exists("/etc/sourceless/certs/.unlock_used")

print(json.dumps({
    "hwid": hwid,
    "hostname": hostname,
    "status": status,
    "os_version": os_version,
    "update_channel": update_channel,
    "update_status": update_status,
    "selinux": selinux_mode,
    "lockdown": lockdown,
    "yara_active": (yara_flag == "true"),
    "ram_percent": ram_percent,
    "disk_percent": disk_percent,
    "uptime": uptime_str,
    "unlock_key_version": unlock_key_version,
    "unlock_used": unlock_used,
}))
PYEOF
)

    # --- TRANSMIT HEARTBEAT & FETCH COMMAND ---
    RESPONSE=$(curl -s --connect-timeout 4 -m 10 -X POST "$DASHBOARD_URL" \
        -H "Content-Type: application/json" \
        -H "X-Sourceless-Token: $CLIENT_TOKEN" \
        -d "$REPORT_JSON")

    # --- SINGLE-PASS REPORT PARSE, UNLOCK SECRET ROTATION & REMOTE JOB DISPATCH ---
    mapfile -t PARSED_RESP < <(RESP_JSON="$RESPONSE" python3 - "$JOB_RUN_DIR" "$HWID" "$CLIENT_TOKEN" "$JOB_UPDATE_URL" << 'PYEOF'
import glob, json, os, pwd, re, subprocess, sys
run_dir, hwid, token, update_url = sys.argv[1:5]
try:
    data = json.loads(os.environ.get("RESP_JSON") or "{}")
    if not isinstance(data, dict):
        data = {}
except Exception:
    print("none\n\n0\nfalse")
    sys.exit(0)

cmd = str(data.get("command") or "none").replace("\n", " ").strip() or "none"
unlock_secret = str(data.get("unlock_secret") or "").replace("\n", "").strip()
try:
    unlock_ver = str(int(data.get("unlock_secret_version") or 0))
except Exception:
    unlock_ver = "0"

notice = data.get("remote_notice")
if isinstance(notice, dict) and notice.get("body"):
    ntitle = str(notice.get("title") or "SourceLess Remote Maintenance")[:120]
    nbody = str(notice.get("body") or "")[:240]
    for uid_dir in sorted(glob.glob("/run/user/*")):
        base = os.path.basename(uid_dir)
        if not base.isdigit() or int(base) < 1000:
            continue
        bus = os.path.join(uid_dir, "bus")
        if not os.path.exists(bus):
            continue
        try:
            uname = pwd.getpwuid(int(base)).pw_name
        except Exception:
            continue
        if uname in ("liveuser", "sourceless-setup", "nobody"):
            continue
        try:
            subprocess.run(
                [
                    "runuser", "-u", uname, "--", "env",
                    f"XDG_RUNTIME_DIR={uid_dir}",
                    f"DBUS_SESSION_BUS_ADDRESS=unix:path={bus}",
                    "/usr/bin/notify-send", "-u", "normal",
                    "-a", "SourceLess Support", "-i", "sourceless-logo",
                    ntitle, nbody,
                ],
                capture_output=True, timeout=4, check=False,
            )
        except Exception:
            pass

cid = str(data.get("cancel_job_id") or "").strip()
if re.match(r"^[a-fA-F0-9_-]{6,64}$", cid):
    with open(os.path.join(run_dir, f"{cid}.cancel"), "a", encoding="utf-8"):
        pass

fast_state = "true" if data.get("fast_poll") else "false"
job = data.get("remote_job")
if isinstance(job, dict):
    jid = str(job.get("id") or "").strip()
    if re.match(r"^[a-fA-F0-9_-]{6,64}$", jid):
        payload = dict(job)
        payload["hwid"] = hwid
        payload["token"] = token
        payload["job_update_url"] = update_url
        jpath = os.path.join(run_dir, f"{jid}.json")
        fd = os.open(jpath, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            json.dump(payload, fh)
        fast_state = f"job:{jid}"

print(cmd)
print(unlock_secret)
print(unlock_ver)
print(fast_state)
PYEOF
)
    CMD="${PARSED_RESP[0]:-none}"
    NEW_UNLOCK_SECRET="${PARSED_RESP[1]:-}"
    NEW_UNLOCK_VER="${PARSED_RESP[2]:-0}"
    FAST_POLL="${PARSED_RESP[3]:-false}"
    if [ -n "$NEW_UNLOCK_SECRET" ]; then
        persist_unlock_secret "$NEW_UNLOCK_SECRET" "$NEW_UNLOCK_VER"
    fi
    if [[ "$FAST_POLL" == job:* ]]; then
        JOB_ID_LAUNCH="${FAST_POLL#job:}"
        FAST_POLL="true"
        if [ -x /usr/bin/sourceless-job-runner ] && [ -f "${JOB_RUN_DIR}/${JOB_ID_LAUNCH}.json" ]; then
            /usr/bin/sourceless-job-runner --job-file "${JOB_RUN_DIR}/${JOB_ID_LAUNCH}.json" >/dev/null &
        fi
    fi

    # --- PROCESS COMMANDS ---
    if [ "$CMD" = "clear_tamper" ]; then
        rm -f "$TAMPER_FLAG"
        echo "$HWID" > "$HWID_FILE"

    elif [ "$CMD" = "check_update" ]; then
        if [ -x /usr/bin/sourceless-os-updater ]; then
            systemd-run --no-block --unit=sourceless-remote-update /usr/bin/sourceless-os-updater check-and-stage >/dev/null 2>&1 || \
                nohup /usr/bin/sourceless-os-updater check-and-stage >/dev/null 2>&1 &
        fi

    elif [ "$CMD" = "set_channel_stable" ]; then
        if [ -x /usr/bin/sourceless-os-updater ]; then
            /usr/bin/sourceless-os-updater set-channel stable >/dev/null 2>&1 || true
            systemd-run --no-block --unit=sourceless-remote-update /usr/bin/sourceless-os-updater check-and-stage >/dev/null 2>&1 || \
                nohup /usr/bin/sourceless-os-updater check-and-stage >/dev/null 2>&1 &
        fi

    elif [ "$CMD" = "set_channel_testing" ]; then
        if [ -x /usr/bin/sourceless-os-updater ]; then
            /usr/bin/sourceless-os-updater set-channel testing >/dev/null 2>&1 || true
            systemd-run --no-block --unit=sourceless-remote-update /usr/bin/sourceless-os-updater check-and-stage >/dev/null 2>&1 || \
                nohup /usr/bin/sourceless-os-updater check-and-stage >/dev/null 2>&1 &
        fi

    elif [ "$CMD" = "reboot_device" ]; then
        systemctl reboot || true

    elif [ "$CMD" = "start_support" ]; then
        rm -f /tmp/sourceless_support_active
        pkill -f zenity 2>/dev/null || true

        # Resolve active graphical Wayland session (UID >= 1000, skipping setup/system accounts)
        ACTIVE_USER=""
        ACTIVE_UID=""
        WAYLAND_NAME=""
        for sock in /run/user/*/wayland-[0-9]*; do
            [ -S "$sock" ] || continue
            [[ "$sock" == *.lock ]] && continue
            cand_uid="$(basename "$(dirname "$sock")")"
            case "$cand_uid" in
                ''|*[!0-9]*) continue ;;
            esac
            [ "$cand_uid" -ge 1000 ] || continue
            cand_user="$(id -nu "$cand_uid" 2>/dev/null || true)"
            case "$cand_user" in
                ""|liveuser|sourceless-setup|nobody|sddm) continue ;;
            esac
            ACTIVE_USER="$cand_user"
            ACTIVE_UID="$cand_uid"
            WAYLAND_NAME="$(basename "$sock")"
            break
        done

        if [ -z "$ACTIVE_USER" ]; then
            ACTIVE_USER=$(loginctl list-sessions --no-legend 2>/dev/null | awk '$2 >= 1000 && $3 != "sourceless-setup" && $3 != "liveuser" && $3 != "nobody" {print $3; exit}')
            [ -z "$ACTIVE_USER" ] && ACTIVE_USER=$(awk -F: '$3 >= 1000 && $1 != "nobody" && $1 != "sourceless-setup" && $1 != "liveuser" {print $1; exit}' /etc/passwd)
            [ -z "$ACTIVE_USER" ] && ACTIVE_USER="sourceless"
            ACTIVE_UID=$(id -u "$ACTIVE_USER" 2>/dev/null || echo "1000")
            WAYLAND_NAME="wayland-0"
        fi

        ACTIVE_HOME=$(getent passwd "$ACTIVE_USER" 2>/dev/null | cut -d: -f6)
        [ -z "$ACTIVE_HOME" ] && ACTIVE_HOME="/var/home/${ACTIVE_USER}"
        X11_DISP=":0"
        if [ -S /tmp/.X11-unix/X1 ]; then
            X11_DISP=":1"
        fi
        USER_BUS="unix:path=/run/user/${ACTIVE_UID}/bus"

        echo "[SourceLess Support] Prompting user=${ACTIVE_USER} uid=${ACTIVE_UID} wayland=${WAYLAND_NAME}" >&2

        DIALOG_RC=1
        timeout 105 runuser -u "$ACTIVE_USER" -- env \
            HOME="$ACTIVE_HOME" \
            USER="$ACTIVE_USER" \
            LOGNAME="$ACTIVE_USER" \
            XDG_RUNTIME_DIR="/run/user/${ACTIVE_UID}" \
            DBUS_SESSION_BUS_ADDRESS="$USER_BUS" \
            WAYLAND_DISPLAY="$WAYLAND_NAME" \
            DISPLAY="$X11_DISP" \
            QT_QPA_PLATFORM="wayland;xcb" \
            /usr/bin/sourceless-support-dialog.py
        DIALOG_RC=$?

        # Fallback to kdialog if PyQt6 dialog crashed (any non-zero exit other than explicit decline=10 or timeout=124)
        if [ "$DIALOG_RC" -ne 0 ] && [ "$DIALOG_RC" -ne 10 ] && [ "$DIALOG_RC" -ne 124 ] && command -v kdialog >/dev/null 2>&1; then
            echo "[SourceLess Support] PyQt6 dialog failed (rc=${DIALOG_RC}), falling back to kdialog" >&2
            timeout 95 runuser -u "$ACTIVE_USER" -- env \
                HOME="$ACTIVE_HOME" \
                XDG_RUNTIME_DIR="/run/user/${ACTIVE_UID}" \
                DBUS_SESSION_BUS_ADDRESS="$USER_BUS" \
                WAYLAND_DISPLAY="$WAYLAND_NAME" \
                DISPLAY="$X11_DISP" \
                QT_QPA_PLATFORM="wayland;xcb" \
                kdialog --title "SourceLess Remote Support Request" \
                --yesno "An authorized SourceLess administrator wants to view and control your desktop via RustDesk.\n\nDo you approve starting this remote support session?"
            DIALOG_RC=$?
        fi

        if [ "$DIALOG_RC" -eq 0 ]; then

            touch /tmp/sourceless_support_active
            systemctl start rustdesk.service
            sleep 2

            RUSTDESK_PW=$(openssl rand -hex 4)
            rustdesk --password "$RUSTDESK_PW" 2>/dev/null || true
            sleep 1

            RUSTDESK_ID=""
            for i in {1..10}; do
                RUSTDESK_ID=$(rustdesk --get-id 2>/dev/null | tr -d '\r\n')
                [ -n "$RUSTDESK_ID" ] && [ "$RUSTDESK_ID" != "N/A" ] && break
                sleep 1
            done
            [ -z "$RUSTDESK_ID" ] && RUSTDESK_ID="N/A"

            curl -s -X POST "$SUBMIT_URL" \
                -H "Content-Type: application/json" \
                -H "X-Sourceless-Token: $CLIENT_TOKEN" \
                -d "{\"hwid\":\"${HWID}\", \"rustdesk_id\":\"${RUSTDESK_ID}\", \"rustdesk_pw\":\"${RUSTDESK_PW}\", \"status\":\"approved\"}"
        else
            curl -s -X POST "$SUBMIT_URL" \
                -H "Content-Type: application/json" \
                -H "X-Sourceless-Token: $CLIENT_TOKEN" \
                -d "{\"hwid\":\"${HWID}\", \"rustdesk_id\":\"N/A\", \"rustdesk_pw\":\"N/A\", \"status\":\"rejected\"}"
        fi

    elif [ "$CMD" = "stop_support" ]; then
        rm -f /tmp/sourceless_support_active /tmp/.sourceless_support_active
        killall -9 konsole 2>/dev/null || true
        if [ -n "${ACTIVE_USER:-}" ]; then
            pkill -u "$ACTIVE_USER" -f "/usr/bin/konsole" 2>/dev/null || true
        fi
        systemctl stop rustdesk.service || true
        pkill -f zenity 2>/dev/null || true
    fi

    if [ "$FAST_POLL" = "true" ] || ls "${JOB_RUN_DIR}"/*.pid >/dev/null 2>&1; then
        sleep 2
    elif [ -f /tmp/sourceless_support_active ] || [ "$CMD" = "start_support" ]; then
        sleep 5
    else
        sleep $((30 + RANDOM % 5))
    fi
done
