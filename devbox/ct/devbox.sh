#!/usr/bin/env bash

# Export community-scripts repository URL for custom installer resolution
export COMMUNITY_SCRIPTS_URL="${COMMUNITY_SCRIPTS_URL:-https://raw.githubusercontent.com/raddadengineer/Utilities/main/devbox}"

# Fallback interceptor for legacy single-root engines
curl() {
  local args=()
  for arg in "$@"; do
    if [[ "$arg" == *"community-scripts/ProxmoxVE/main/install/"* ]]; then
      arg="${COMMUNITY_SCRIPTS_URL}/install/devbox-install.sh"
    fi
    args+=("$arg")
  done
  command curl "${args[@]}"
}

_cs_boot="${COMMUNITY_SCRIPTS_CORE_DIR:-$(dirname "${BASH_SOURCE[0]}")/../../core}/core/build.func"
source "$_cs_boot" 2>/dev/null || source <(curl -fsSL "${COMMUNITY_SCRIPTS_CORE_URL:-https://raw.githubusercontent.com/community-scripts/core/main}/core/build.func") 2>/dev/null || source <(curl -s https://raw.githubusercontent.com/community-scripts/ProxmoxVE/main/misc/build.func)
# Copyright (c) 2021-2026 tteck
# Author: raddadengineer
# License: MIT

function header_info {
clear
cat <<"EOF"
    ____             __               
   / __ \___ _   __/ /_  ____  _  __
  / / / / _ \ | / / __ \/ __ \| |/_/
 / /_/ /  __/ |/ / /_/ / /_/ />  <  
/_____/\___/|___/_.___/\____/_/|_|  
                                    
EOF
}
header_info
echo -e "Loading..."
APP="Devbox"
var_tags="${var_tags:-dev;docker;ai}"
var_disk="40"
var_cpu="4"
var_ram="4096"
var_os="ubuntu"
var_version="24.04"
var_unprivileged="1"
variables
color
catch_errors

function default_settings() {
  CT_TYPE="1" # 1 = Unprivileged
  PW=""
  CT_ID=$NEXTID
  HN=$APP
  DISK_SIZE="$var_disk"
  CORE_COUNT="$var_cpu"
  RAM_SIZE="$var_ram"
  BRG="vmbr0"
  NET="dhcp"
  GATE=""
  APT_CACHER=""
  APT_CACHER_IP=""
  DISABLEIP6="no"
  MTU=""
  SD=""
  NS=""
  MAC=""
  VLAN=""
  SSH="yes"
  VERB="no"
  TAGS="$var_tags"
  FEATURES="nesting=1,keyctl=1" 
  echo_default
}

function build_ttyd_index() {
  if [[ ! -x /usr/local/bin/ttyd ]]; then
    msg_error "Cannot generate ttyd index.html: /usr/local/bin/ttyd not found"
    return 1
  fi
  if ! command -v python3 &>/dev/null; then
    msg_error "Cannot generate ttyd index.html: python3 not found"
    return 1
  fi
  local err_log="/tmp/ttyd-index.err"
  if ! python3 - <<'PY' 2>"$err_log"
import os
import sys
import zlib
from pathlib import Path

MARKER = "<!-- devbox-osc52-clipboard -->"
OSC52_SNIPPET = """<!-- devbox-osc52-clipboard -->
<script>
(function () {
  if (window.__devboxOsc52Installed) return;
  window.__devboxOsc52Installed = true;

  var currentTerm = null;
  var hookedTerms = typeof WeakSet === 'function' ? new WeakSet() : null;
  var pendingText = null;
  var hideTimer = null;
  var inExecCopy = false;
  var toastBtn = null;

  function decodeBase64Utf8(b64) {
    var clean = b64.replace(/\\s+/g, '');
    if (!clean || clean === '?') return null;
    var bin = atob(clean);
    var bytes = new Uint8Array(bin.length);
    for (var i = 0; i < bin.length; i++) {
      bytes[i] = bin.charCodeAt(i);
    }
    if (typeof TextDecoder === 'function') {
      return new TextDecoder('utf-8').decode(bytes);
    }
    return bin;
  }

  function hasActiveSelection() {
    try {
      if (currentTerm && typeof currentTerm.hasSelection === 'function' && currentTerm.hasSelection()) {
        return true;
      }
      if (typeof window.getSelection === 'function') {
        var sel = window.getSelection();
        if (sel && String(sel.toString()).length > 0) {
          return true;
        }
      }
    } catch (_) {}
    return false;
  }

  function focusTerminal() {
    try {
      if (currentTerm && typeof currentTerm.focus === 'function') {
        currentTerm.focus();
      }
    } catch (_) {}
  }

  function hideToast() {
    if (hideTimer) {
      clearTimeout(hideTimer);
      hideTimer = null;
    }
    if (toastBtn && toastBtn.parentNode) {
      toastBtn.parentNode.removeChild(toastBtn);
    }
    toastBtn = null;
  }

  function copyViaExecCommand(text) {
    var ta = document.createElement('textarea');
    ta.value = text;
    ta.setAttribute('readonly', '');
    ta.style.position = 'fixed';
    ta.style.left = '-9999px';
    ta.style.top = '0';
    ta.style.opacity = '0';
    ta.style.fontSize = '16px';
    inExecCopy = true;
    try {
      document.body.appendChild(ta);
      ta.focus({ preventScroll: true });
      ta.select();
      if (typeof ta.setSelectionRange === 'function') {
        ta.setSelectionRange(0, text.length);
      }
      return Boolean(document.execCommand && document.execCommand('copy'));
    } catch (_) {
      return false;
    } finally {
      inExecCopy = false;
      if (ta.parentNode) {
        ta.parentNode.removeChild(ta);
      }
      focusTerminal();
    }
  }

  function showCopyFallbackButton(text) {
    pendingText = text;
    if (!document.body) return;
    hideToast();

    var btn = document.createElement('button');
    btn.type = 'button';
    btn.id = 'devbox-osc52-copy-btn';
    btn.textContent = 'Copy to clipboard (' + text.length + ' chars)';
    btn.style.position = 'fixed';
    btn.style.right = '16px';
    btn.style.bottom = '16px';
    btn.style.zIndex = '2147483647';
    btn.style.padding = '8px 14px';
    btn.style.borderRadius = '8px';
    btn.style.border = '1px solid #585b70';
    btn.style.background = '#1e1e2e';
    btn.style.color = '#cdd6f4';
    btn.style.fontFamily = 'system-ui, -apple-system, sans-serif';
    btn.style.fontSize = '13px';
    btn.style.fontWeight = '600';
    btn.style.cursor = 'pointer';
    btn.style.boxShadow = '0 4px 16px rgba(0, 0, 0, 0.4)';

    btn.addEventListener('click', function () {
      var val = pendingText;
      if (val === null) {
        hideToast();
        return;
      }
      var copied = false;
      if (navigator.clipboard && typeof navigator.clipboard.writeText === 'function' && window.isSecureContext) {
        navigator.clipboard.writeText(val).then(function () {
          pendingText = null;
          hideToast();
          focusTerminal();
        }, function () {
          if (copyViaExecCommand(val)) {
            pendingText = null;
            hideToast();
          }
        });
        return;
      }
      copied = copyViaExecCommand(val);
      if (copied) {
        pendingText = null;
        hideToast();
      }
    });

    document.body.appendChild(btn);
    toastBtn = btn;
    hideTimer = setTimeout(function () {
      hideToast();
    }, 10000);
  }

  function writeClipboardText(text) {
    if (!text) return;
    if (navigator.clipboard && typeof navigator.clipboard.writeText === 'function' && window.isSecureContext) {
      navigator.clipboard.writeText(text).then(function () {
        pendingText = null;
        hideToast();
      }, function () {
        if (copyViaExecCommand(text)) {
          pendingText = null;
          hideToast();
        } else {
          showCopyFallbackButton(text);
        }
      });
      return;
    }
    if (copyViaExecCommand(text)) {
      pendingText = null;
      hideToast();
    } else {
      showCopyFallbackButton(text);
    }
  }

  function attachOsc52(term) {
    if (!term || !term.parser || typeof term.parser.registerOscHandler !== 'function') {
      return;
    }
    currentTerm = term;
    if (hookedTerms) {
      if (hookedTerms.has(term)) return;
      hookedTerms.add(term);
    } else {
      if (term.__devboxOsc52Hooked) return;
      term.__devboxOsc52Hooked = true;
    }

    term.parser.registerOscHandler(52, function (data) {
      if (typeof data !== 'string') return true;
      var sep = data.indexOf(';');
      if (sep === -1) return true;
      var payload = data.slice(sep + 1);
      if (!payload || payload.trim() === '?') return true;
      try {
        var decoded = decodeBase64Utf8(payload);
        if (decoded) {
          writeClipboardText(decoded);
        }
      } catch (_) {}
      return true;
    });
  }

  if (typeof document !== 'undefined' && typeof document.addEventListener === 'function') {
    document.addEventListener('copy', function (e) {
      if (inExecCopy || pendingText === null || hasActiveSelection()) {
        return;
      }
      if (e && e.clipboardData && typeof e.clipboardData.setData === 'function') {
        e.preventDefault();
        e.clipboardData.setData('text/plain', pendingText);
        pendingText = null;
        hideToast();
      }
    });
  }

  var termVal = window.term;
  if (termVal) {
    attachOsc52(termVal);
  }

  try {
    Object.defineProperty(window, 'term', {
      configurable: true,
      enumerable: true,
      get: function () {
        return termVal;
      },
      set: function (v) {
        termVal = v;
        attachOsc52(v);
      }
    });
  } catch (_) {
    var attempts = 0;
    var poll = setInterval(function () {
      attempts++;
      if (window.term) {
        attachOsc52(window.term);
        clearInterval(poll);
      } else if (attempts > 200) {
        clearInterval(poll);
      }
    }, 50);
  }
})();
</script>"""

ttyd_bin = Path("/usr/local/bin/ttyd")
output_path = Path("/usr/local/share/ttyd/index.html")
tmp_path = output_path.with_name(f"{output_path.name}.new")

data = ttyd_bin.read_bytes()
magic = b"\x1f\x8b\x08"
pos = 0
html = None
while True:
    idx = data.find(magic, pos)
    if idx == -1:
        break
    try:
        decomp = zlib.decompressobj(16 + zlib.MAX_WBITS)
        out = decomp.decompress(data[idx:]) + decomp.flush()
        if (
            decomp.eof
            and out.startswith(b"<!DOCTYPE html>")
            and b"window.term" in out
            and b"</body>" in out
        ):
            html = out.decode("utf-8")
            break
    except (zlib.error, UnicodeDecodeError):
        pass
    pos = idx + 1

if html is None:
    print(f"could not locate embedded index.html in {ttyd_bin}", file=sys.stderr)
    sys.exit(1)

if MARKER not in html:
    head, sep, tail = html.rpartition("</body>")
    if not sep:
        print("embedded index.html does not contain a </body> tag", file=sys.stderr)
        sys.exit(1)
    html = f"{head}{OSC52_SNIPPET}\n{sep}{tail}"

output_path.parent.mkdir(parents=True, exist_ok=True)
os.chmod(output_path.parent, 0o755)
try:
    tmp_path.write_text(html, encoding="utf-8")
    os.chmod(tmp_path, 0o644)
    os.replace(tmp_path, output_path)
except Exception:
    if tmp_path.exists():
        tmp_path.unlink(missing_ok=True)
    raise
PY
  then
    rm -f /usr/local/share/ttyd/index.html.new
    msg_error "Failed to generate custom ttyd index.html: $(cat "$err_log" 2>/dev/null)"
    rm -f "$err_log"
    return 1
  fi
  rm -f "$err_log"
  return 0
}

function ensure_ttyd_index_arg() {
  local service_file="$1"
  [[ -f "$service_file" && -s /usr/local/share/ttyd/index.html ]] || return 0
  if grep -q -- "-I /usr/local/share/ttyd/index.html" "$service_file"; then
    return 0
  fi
  if python3 - "$service_file" <<'PY'
import sys
from pathlib import Path

path = Path(sys.argv[1])
content = path.read_text(encoding="utf-8")
target = "  -W \\\n"
insert = "  -W \\\n  -I /usr/local/share/ttyd/index.html \\\n"
if target in content:
    path.write_text(content.replace(target, insert, 1), encoding="utf-8")
    sys.exit(0)
sys.exit(1)
PY
  then
    systemctl daemon-reload 2>/dev/null || true
  fi
}

function update_script() {
  header_info
  check_container_storage
  check_container_resources
  if ! command -v code-server &>/dev/null && ! command -v ttyd &>/dev/null; then
    msg_error "No ${APP} Installation Found!"
    exit 1
  fi

  NEED_CODE_SERVER_RESTART=0
  NEED_TTYD_RESTART=0
  NEED_HERDR_RESTART=0

  msg_info "Updating Base System & APT Packages"
  apt-get update &>/dev/null
  apt-get -y upgrade &>/dev/null
  msg_ok "Updated Base System & APT Packages"

  if command -v code-server &>/dev/null; then
    msg_info "Updating Browser IDE (code-server)"
    curl -fsSL -o /tmp/code-server-install.sh https://code-server.dev/install.sh &>/dev/null
    sh /tmp/code-server-install.sh &>/dev/null || true
    rm -f /tmp/code-server-install.sh
    NEED_CODE_SERVER_RESTART=1
    msg_ok "Updated Browser IDE (code-server)"
  fi

  if command -v ttyd &>/dev/null; then
    msg_info "Updating Web Terminal (ttyd)"
    TTYD_ARCH="x86_64"
    case "$(uname -m)" in
      x86_64) TTYD_ARCH="x86_64" ;;
      aarch64|arm64) TTYD_ARCH="aarch64" ;;
    esac
    curl -fsSL -o /tmp/ttyd.new "https://github.com/tsl0922/ttyd/releases/download/1.7.7/ttyd.${TTYD_ARCH}" &>/dev/null
    chmod +x /tmp/ttyd.new
    mv -f /tmp/ttyd.new /usr/local/bin/ttyd
    build_ttyd_index || true
    if grep -qE -- "(-c root:|  login$|  bash$)" /etc/systemd/system/ttyd.service 2>/dev/null; then
      sed -i '/-c root:/d' /etc/systemd/system/ttyd.service
      grep -q -- "-P 5" /etc/systemd/system/ttyd.service || sed -i 's/-W \\/-W \\\n  -P 5 \\/' /etc/systemd/system/ttyd.service
      sed -i -E 's/^  (bash|login)$/  \/bin\/bash -l/' /etc/systemd/system/ttyd.service
      systemctl daemon-reload 2>/dev/null || true
    fi
    if [[ -f /etc/systemd/system/ttyd.service ]] && ! grep -q "^KillMode=" /etc/systemd/system/ttyd.service; then
      sed -i '/^RestartSec=/a KillMode=process' /etc/systemd/system/ttyd.service
      systemctl daemon-reload 2>/dev/null || true
    fi
    ensure_ttyd_index_arg /etc/systemd/system/ttyd.service
    NEED_TTYD_RESTART=1
    if [[ -f /etc/systemd/system/ttyd-herdr.service ]]; then
      NEED_HERDR_RESTART=1
    fi
    msg_ok "Updated Web Terminal (ttyd)"
  fi

  msg_info "Updating Agent Multiplexer (herdr)"
  HERDR_LOG="/tmp/herdr-install.log"
  if curl -fsSL -o /tmp/herdr-install.sh https://herdr.dev/install.sh >"$HERDR_LOG" 2>&1 && \
    env HERDR_INSTALL_DIR="/usr/local/bin" sh /tmp/herdr-install.sh >>"$HERDR_LOG" 2>&1; then
    rm -f /tmp/herdr-install.sh "$HERDR_LOG"
  else
    rm -f /tmp/herdr-install.sh
  fi
  if command -v herdr &>/dev/null; then
    if command -v ttyd &>/dev/null && [[ ! -f /etc/systemd/system/ttyd-herdr.service ]]; then
      if [[ ! -s /usr/local/share/ttyd/index.html ]]; then
        build_ttyd_index || true
      fi
      cat <<EOF >/etc/systemd/system/ttyd-herdr.service
[Unit]
Description=ttyd - Herdr Agent Multiplexer
After=network.target

[Service]
Type=simple
ExecStart=/usr/local/bin/ttyd \\
  -p 7682 \\
  -W \\
  -P 5 \\
  -t titleFixed=Herdr \\
  -t fontSize=15 \\
  -t rendererType=canvas \\
  -t disableLeaveAlert=true \\
  -t 'theme={"background": "#181825", "foreground": "#cdd6f4", "cursor": "#f5e0dc", "selectionBackground": "#585b70"}' \\
  /usr/local/bin/herdr
Restart=always
RestartSec=3
KillMode=process
WorkingDirectory=/root
Environment=HOME=/root
Environment=SHELL=/bin/bash
Environment=TERM=xterm-256color
Environment=COLORTERM=truecolor
Environment=PATH=/usr/local/bin:/root/.local/bin:/usr/local/sbin:/usr/sbin:/usr/bin:/sbin:/bin

[Install]
WantedBy=multi-user.target
EOF
      ensure_ttyd_index_arg /etc/systemd/system/ttyd-herdr.service
      systemctl daemon-reload 2>/dev/null || true
      systemctl enable --now ttyd-herdr.service 2>/dev/null || true
    elif [[ -f /etc/systemd/system/ttyd-herdr.service ]]; then
      if [[ ! -s /usr/local/share/ttyd/index.html ]] && command -v ttyd &>/dev/null; then
        build_ttyd_index || true
      fi
      ensure_ttyd_index_arg /etc/systemd/system/ttyd-herdr.service
      NEED_HERDR_RESTART=1
    fi
    msg_ok "Updated Agent Multiplexer (herdr)"
  else
    msg_error "Failed to install Agent Multiplexer (herdr) — see ${HERDR_LOG}"
    tail -n 10 "$HERDR_LOG" 2>/dev/null || true
  fi

  if command -v npm &>/dev/null; then
    msg_info "Updating Global NPM Packages (Claude Code, Gemini CLI, Copilot CLI)"
    npm install -g @anthropic-ai/claude-code @google/gemini-cli @github/copilot &>/dev/null || true
    npm update -g &>/dev/null || true
    msg_ok "Updated Global NPM Packages"
  fi

  if command -v uv &>/dev/null; then
    msg_info "Updating Python Package Manager (uv)"
    uv self update &>/dev/null || true
    msg_ok "Updated uv"
  fi

  if command -v pipx &>/dev/null; then
    msg_info "Updating pipx Packages (Aider)"
    if ! command -v aider &>/dev/null; then
      env PIPX_HOME=/opt/pipx PIPX_BIN_DIR=/usr/local/bin pipx install aider-chat &>/dev/null || true
    fi
    env PIPX_HOME=/opt/pipx PIPX_BIN_DIR=/usr/local/bin pipx upgrade-all &>/dev/null || true
    msg_ok "Updated pipx Packages"
  fi

  msg_info "Updating Antigravity CLI (agy)"
  curl -fsSL -o /tmp/agy-install.sh https://antigravity.google/cli/install.sh &>/dev/null && \
    bash /tmp/agy-install.sh --dir /usr/local/bin &>/dev/null && \
    rm -f /tmp/agy-install.sh || true
  msg_ok "Updated Antigravity CLI"

  msg_info "Updating OpenCode"
  if command -v opencode &>/dev/null; then
    opencode upgrade &>/dev/null || {
      curl -fsSL -o /tmp/opencode-install.sh https://opencode.ai/install &>/dev/null && \
        bash /tmp/opencode-install.sh &>/dev/null && \
        rm -f /tmp/opencode-install.sh && \
        ln -sf /root/.opencode/bin/opencode /usr/local/bin/opencode || true
    }
  else
    curl -fsSL -o /tmp/opencode-install.sh https://opencode.ai/install &>/dev/null && \
      bash /tmp/opencode-install.sh &>/dev/null && \
      rm -f /tmp/opencode-install.sh && \
      ln -sf /root/.opencode/bin/opencode /usr/local/bin/opencode || true
  fi
  msg_ok "Updated OpenCode"

  if command -v lazydocker &>/dev/null; then
    msg_info "Updating lazydocker"
    curl -fsSL -o /tmp/lazydocker-install.sh https://raw.githubusercontent.com/jesseduffield/lazydocker/master/scripts/install_update_linux.sh &>/dev/null && \
      env DIR="/usr/local/bin" bash /tmp/lazydocker-install.sh &>/dev/null && \
      rm -f /tmp/lazydocker-install.sh || true
    msg_ok "Updated lazydocker"
  fi

  if command -v lazygit &>/dev/null; then
    msg_info "Updating lazygit"
    LAZYGIT_VERSION=$(curl -sI https://github.com/jesseduffield/lazygit/releases/latest 2>/dev/null | grep -i "^location:" | sed -E 's/.*tag\/v?//' | tr -d '\r\n')
    if [[ -z "$LAZYGIT_VERSION" ]]; then
      LAZYGIT_VERSION="0.44.1"
    fi
    curl -fsSL -o /tmp/lazygit.tar.gz "https://github.com/jesseduffield/lazygit/releases/download/v${LAZYGIT_VERSION}/lazygit_${LAZYGIT_VERSION}_Linux_x86_64.tar.gz" &>/dev/null && \
      tar -xzf /tmp/lazygit.tar.gz -C /usr/local/bin lazygit &>/dev/null && \
      rm -f /tmp/lazygit.tar.gz || true
    msg_ok "Updated lazygit"
  fi

  if command -v zellij &>/dev/null; then
    msg_info "Updating zellij"
    curl -fsSL -o /tmp/zellij.tar.gz https://github.com/zellij-org/zellij/releases/latest/download/zellij-x86_64-unknown-linux-musl.tar.gz &>/dev/null && \
      tar -xzf /tmp/zellij.tar.gz -C /usr/local/bin zellij &>/dev/null && \
      rm -f /tmp/zellij.tar.gz || true
    msg_ok "Updated zellij"
  fi

  if command -v starship &>/dev/null; then
    msg_info "Updating Starship Prompt"
    curl -fsSL -o /tmp/starship-install.sh https://starship.rs/install.sh &>/dev/null && \
      sh /tmp/starship-install.sh -y &>/dev/null && \
      rm -f /tmp/starship-install.sh || true
    msg_ok "Updated Starship Prompt"
  fi

  msg_info "Cleaning up"
  apt-get -y autoremove &>/dev/null
  apt-get -y autoclean &>/dev/null
  msg_ok "Cleaned up"

  msg_ok "Updated $APP LXC"
  if [[ "$NEED_HERDR_RESTART" -eq 1 ]]; then
    systemctl restart ttyd-herdr 2>/dev/null || true
  fi
  if [[ "$NEED_CODE_SERVER_RESTART" -eq 1 ]]; then
    systemctl restart code-server@root 2>/dev/null || true
  fi
  if [[ "$NEED_TTYD_RESTART" -eq 1 ]]; then
    systemctl restart ttyd 2>/dev/null || true
  fi
  exit
}

function description() {
  IP=$(pct exec "$CTID" ip a s dev eth0 2>/dev/null | awk '/inet / {print $2}' | cut -d/ -f1 || true)
  CODE_PW="${PW:-devbox}"

  DESCRIPTION=$(cat <<EOF
<div align='center'>
  <a href='https://github.com/raddadengineer/Utilities' target='_blank' rel='noopener noreferrer'>
    <img src='https://raw.githubusercontent.com/community-scripts/core/main/images/logo-81x112.png' alt='Devbox' height='38' width='28' style='height:38px; width:auto;'/>
  </a>

  <h2 style='font-size: 20px; margin: 8px 0;'>${APP} LXC</h2>

  <p style='margin: 8px 0;'>
    <a href='http://${IP}:8080' target='_blank' rel='noopener noreferrer'>
      <img src='https://img.shields.io/badge/%F0%9F%9A%80_Web_IDE-Port_8080-00617f?style=for-the-badge' alt='Web IDE' />
    </a>
    <a href='http://${IP}:7681' target='_blank' rel='noopener noreferrer'>
      <img src='https://img.shields.io/badge/%F0%9F%92%BB_Terminal-Port_7681-2ea043?style=for-the-badge' alt='Web Terminal' />
    </a>
    <a href='http://${IP}:7682' target='_blank' rel='noopener noreferrer'>
      <img src='https://img.shields.io/badge/%F0%9F%90%91_Herdr-Port_7682-7c3aed?style=for-the-badge' alt='Herdr' />
    </a>
  </p>

  <p style='margin: 6px 0; font-size: 13px;'>
    <strong>Web IDE:</strong> <a href='http://${IP}:8080' target='_blank'>http://${IP}:8080</a><br/>
    <strong>Web Terminal:</strong> <a href='http://${IP}:7681' target='_blank'>http://${IP}:7681</a><br/>
    <strong>Herdr:</strong> <a href='http://${IP}:7682' target='_blank'>http://${IP}:7682</a><br/>
    <strong>Default Credentials:</strong> User: <code>root</code> &nbsp;|&nbsp; Password: <code>${CODE_PW:-devbox}</code>
  </p>

  <span style='margin: 0 8px;'>
    <a href='https://github.com/raddadengineer/Utilities/tree/main/devbox' target='_blank' rel='noopener noreferrer' style='text-decoration: none; color: #00617f;'>📖 Documentation</a>
  </span>
  <span style='margin: 0 8px;'>
    <a href='https://github.com/raddadengineer/Utilities' target='_blank' rel='noopener noreferrer' style='text-decoration: none; color: #00617f;'>💻 GitHub Repository</a>
  </span>
</div>
EOF
)
  pct set "$CTID" -description "$DESCRIPTION"
}

start
trap '' TSTP TTIN TTOU
build_container
declare -f reclaim_tty &>/dev/null && reclaim_tty
description

declare -f reclaim_tty &>/dev/null && reclaim_tty

msg_ok "Completed Successfully!\n"
echo -e "${APP} Services:
  - Web IDE:      ${BL}http://${IP}:8080${CL} (Password: ${GN}${CODE_PW:-devbox}${CL})
  - Web Terminal: ${BL}http://${IP}:7681${CL}
  - Herdr:        ${BL}http://${IP}:7682${CL}

📱 iPad / Mobile PWA Setup:
   1. Open ${BL}http://${IP}:8080${CL} (IDE), ${BL}http://${IP}:7681${CL} (CLI), or ${BL}http://${IP}:7682${CL} (Herdr) in Safari.
   2. Tap the Share button (square with arrow up).
   3. Select 'Add to Home Screen'.
   4. Devbox launches full-screen as a standalone app!

To change credentials:
  - Web IDE:      ${BL}nano ~/.config/code-server/config.yaml${CL} && ${BL}systemctl restart code-server@root${CL}
  - Root / CLI:   ${BL}passwd root${CL}\n"
