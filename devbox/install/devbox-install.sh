#!/usr/bin/env bash
# Copyright (c) 2021-2026 tteck
# Author: raddadengineer
# License: MIT

source /dev/stdin <<<"$FUNCTIONS_FILE_PATH"
color
verb_ip6
catch_errors
setting_up_container
network_check
update_os

msg_info "Installing Core Dependencies"
$STD apt-get install -y \
  curl \
  wget \
  git \
  sudo \
  build-essential \
  python3 \
  python3-pip \
  python3-venv \
  pipx \
  openssh-server \
  ca-certificates \
  gnupg \
  lsb-release \
  fzf \
  ripgrep \
  fd-find \
  zoxide \
  bat \
  jq \
  micro

if ! command -v micro &>/dev/null; then
  $STD curl -fsSL -o /tmp/getmic.sh https://getmic.ro
  $STD env BINDIR="/usr/local/bin" sh /tmp/getmic.sh
  rm -f /tmp/getmic.sh
fi
msg_ok "Installed Core Dependencies"

msg_info "Configuring Auto-Login"
# 1. Override for standard LXC TTY
$STD mkdir -p /etc/systemd/system/container-getty@1.service.d
cat <<EOF >/etc/systemd/system/container-getty@1.service.d/override.conf
[Service]
ExecStart=
ExecStart=-/sbin/agetty --autologin root --noclear --keep-baud tty%I 115200,38400,9600 \$TERM
EOF

# 2. Override for Proxmox Web GUI Console (xterm.js)
$STD mkdir -p /etc/systemd/system/console-getty.service.d
cat <<EOF >/etc/systemd/system/console-getty.service.d/override.conf
[Service]
ExecStart=
ExecStart=-/sbin/agetty --autologin root --noclear --keep-baud console 115200,38400,9600 \$TERM
EOF

$STD systemctl daemon-reload
$STD systemctl restart container-getty@1.service console-getty.service || true
msg_ok "Configured Auto-Login"

msg_info "Configuring Modern CLI Stack"
$STD mkdir -p /usr/local/bin /etc/apt/keyrings
$STD chmod 755 /etc/apt/keyrings

# Symlink bat and fd system-wide
$STD ln -sf /usr/bin/batcat /usr/local/bin/bat
$STD ln -sf /usr/bin/fdfind /usr/local/bin/fd

# eza modern ls replacement
wget -qO /tmp/eza.asc https://raw.githubusercontent.com/eza-community/eza/main/deb.asc
$STD gpg --dearmor --yes -o /etc/apt/keyrings/gierens.gpg /tmp/eza.asc
rm -f /tmp/eza.asc
$STD chmod 644 /etc/apt/keyrings/gierens.gpg
echo "deb [signed-by=/etc/apt/keyrings/gierens.gpg] http://deb.gierens.de stable main" | tee /etc/apt/sources.list.d/gierens.list >/dev/null
$STD apt-get update
$STD apt-get install -y eza

# zellij terminal multiplexer
$STD curl -fsSL -o /tmp/zellij.tar.gz https://github.com/zellij-org/zellij/releases/latest/download/zellij-x86_64-unknown-linux-musl.tar.gz
$STD tar -xzf /tmp/zellij.tar.gz -C /usr/local/bin zellij
rm -f /tmp/zellij.tar.gz

# uv fast Python package manager (system-wide)
$STD curl -fsSL -o /tmp/uv-install.sh https://astral.sh/uv/install.sh
$STD env UV_INSTALL_DIR="/usr/local/bin" sh /tmp/uv-install.sh
rm -f /tmp/uv-install.sh
msg_ok "Configured Modern CLI Stack"

msg_info "Installing GitHub CLI (gh)"
$STD curl -fsSL -o /etc/apt/keyrings/githubcli-archive-keyring.gpg https://cli.github.com/packages/githubcli-archive-keyring.gpg
$STD chmod 644 /etc/apt/keyrings/githubcli-archive-keyring.gpg
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/githubcli-archive-keyring.gpg] https://cli.github.com/packages stable main" | tee /etc/apt/sources.list.d/github-cli.list >/dev/null
$STD apt-get update
$STD apt-get install -y gh
msg_ok "Installed GitHub CLI (gh)"

msg_info "Installing Docker & Container Tools"
$STD curl -fsSL -o /tmp/docker-install.sh https://get.docker.com
$STD sh /tmp/docker-install.sh
rm -f /tmp/docker-install.sh

# lazydocker (system-wide)
$STD curl -fsSL -o /tmp/lazydocker-install.sh https://raw.githubusercontent.com/jesseduffield/lazydocker/master/scripts/install_update_linux.sh
$STD env DIR="/usr/local/bin" bash /tmp/lazydocker-install.sh
rm -f /tmp/lazydocker-install.sh

# lazygit (avoiding GitHub API rate limits via HTTP redirect location header)
LAZYGIT_VERSION=$(curl -sI https://github.com/jesseduffield/lazygit/releases/latest | grep -i "^location:" | sed -E 's/.*tag\/v?//' | tr -d '\r\n')
if [[ -z "$LAZYGIT_VERSION" ]]; then
  LAZYGIT_VERSION="0.44.1"
fi
$STD curl -Lo /tmp/lazygit.tar.gz "https://github.com/jesseduffield/lazygit/releases/download/v${LAZYGIT_VERSION}/lazygit_${LAZYGIT_VERSION}_Linux_x86_64.tar.gz"
$STD tar -xzf /tmp/lazygit.tar.gz -C /usr/local/bin lazygit
rm -f /tmp/lazygit.tar.gz
msg_ok "Installed Docker & Container Tools"

msg_info "Installing Node.js"
$STD curl -fsSL -o /tmp/nodesource.sh https://deb.nodesource.com/setup_20.x
$STD bash /tmp/nodesource.sh
rm -f /tmp/nodesource.sh
$STD apt-get install -y nodejs
msg_ok "Installed Node.js"

msg_info "Installing AI Agents"
$STD npm install -g @anthropic-ai/claude-code
$STD npm install -g @google/gemini-cli
$STD npm install -g @github/copilot
$STD pipx ensurepath
$STD env PIPX_HOME=/opt/pipx PIPX_BIN_DIR=/usr/local/bin pipx install aider-chat
$STD curl -fsSL -o /tmp/agy-install.sh https://antigravity.google/cli/install.sh
$STD bash /tmp/agy-install.sh --dir /usr/local/bin
rm -f /tmp/agy-install.sh
$STD curl -fsSL -o /tmp/opencode-install.sh https://opencode.ai/install
$STD bash /tmp/opencode-install.sh
rm -f /tmp/opencode-install.sh
$STD ln -sf /root/.opencode/bin/opencode /usr/local/bin/opencode
msg_ok "Installed AI Agents"

msg_info "Installing Browser IDE (code-server)"
CODE_SERVER_PW="${PASSWORD:-devbox}"
mkdir -p /root/.config/code-server
cat <<EOF >/root/.config/code-server/config.yaml
bind-addr: 0.0.0.0:8080
auth: password
password: ${CODE_SERVER_PW}
cert: false
EOF
$STD curl -fsSL -o /tmp/code-server-install.sh https://code-server.dev/install.sh
$STD sh /tmp/code-server-install.sh
rm -f /tmp/code-server-install.sh

# iPad / Tablet & PWA Optimized Settings
mkdir -p /root/.local/share/code-server/User
cat << 'EOF' > /root/.local/share/code-server/User/settings.json
{
  "editor.minimap.enabled": false,
  "editor.wordWrap": "on",
  "editor.fontSize": 14,
  "editor.lineHeight": 22,
  "editor.smoothScrolling": true,
  "editor.mouseWheelZoom": true,
  "terminal.integrated.fontSize": 13,
  "terminal.integrated.lineHeight": 1.2,
  "terminal.integrated.scrollback": 5000,
  "workbench.startupEditor": "none",
  "workbench.tips.enabled": false,
  "workbench.editor.showTabs": "multiple",
  "workbench.editor.tabSizing": "shrink",
  "window.titleBarStyle": "custom",
  "window.autoDetectColorScheme": true,
  "files.autoSave": "afterDelay",
  "files.autoSaveDelay": 1000
}
EOF
msg_ok "Installed Browser IDE"

msg_info "Pre-installing Recommended Extensions"
for ext in \
  ms-python.python \
  esbenp.prettier-vscode \
  eamodio.gitlens \
  usernamehw.errorlens \
  redhat.vscode-yaml; do
  $STD code-server --install-extension "$ext" || true
done
msg_ok "Pre-installed Recommended Extensions"

$STD systemctl enable --now code-server@root

msg_info "Installing Web Terminal (ttyd)"
TTYD_ARCH="x86_64"
case "$(uname -m)" in
  x86_64) TTYD_ARCH="x86_64" ;;
  aarch64|arm64) TTYD_ARCH="aarch64" ;;
esac
$STD curl -fsSL -o /usr/local/bin/ttyd "https://github.com/tsl0922/ttyd/releases/download/1.7.7/ttyd.${TTYD_ARCH}"
$STD chmod +x /usr/local/bin/ttyd

python3 - <<'PY'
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

cat <<EOF >/etc/systemd/system/ttyd.service
[Unit]
Description=ttyd - Web Terminal
After=network.target

[Service]
Type=simple
ExecStart=/usr/local/bin/ttyd \\
  -p 7681 \\
  -W \\
  -I /usr/local/share/ttyd/index.html \\
  -P 5 \\
  -t fontSize=15 \\
  -t rendererType=canvas \\
  -t disableLeaveAlert=true \\
  -t 'theme={"background": "#181825", "foreground": "#cdd6f4", "cursor": "#f5e0dc", "selectionBackground": "#585b70"}' \\
  /bin/bash -l
Restart=always
RestartSec=3
KillMode=process
WorkingDirectory=/root
Environment=HOME=/root
Environment=TERM=xterm-256color

[Install]
WantedBy=multi-user.target
EOF

$STD systemctl daemon-reload
$STD systemctl enable --now ttyd.service
msg_ok "Installed Web Terminal (ttyd)"

msg_info "Installing Agent Multiplexer (herdr)"
$STD curl -fsSL -o /tmp/herdr-install.sh https://herdr.dev/install.sh
$STD env HERDR_INSTALL_DIR="/usr/local/bin" sh /tmp/herdr-install.sh
rm -f /tmp/herdr-install.sh

cat <<EOF >/etc/systemd/system/ttyd-herdr.service
[Unit]
Description=ttyd - Herdr Agent Multiplexer
After=network.target

[Service]
Type=simple
ExecStart=/usr/local/bin/ttyd \\
  -p 7682 \\
  -W \\
  -I /usr/local/share/ttyd/index.html \\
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

$STD systemctl daemon-reload
$STD systemctl enable --now ttyd-herdr.service
msg_ok "Installed Agent Multiplexer (herdr)"

msg_info "Installing Resource Monitor (btop) & Prompt (Starship)"
$STD apt-get install -y btop
$STD curl -fsSL -o /tmp/starship-install.sh https://starship.rs/install.sh
$STD sh /tmp/starship-install.sh -y
rm -f /tmp/starship-install.sh
msg_ok "Installed btop and Starship"

msg_info "Configuring Shell Profile & Aliases"
cat << 'EOF' >> /root/.bashrc

# Ensure system-wide and user local binaries are in PATH
export PATH="/usr/local/bin:~/.local/bin:$PATH"

# Default editor for Git and terminal (touch-friendly on iPad)
export EDITOR="micro"
export VISUAL="micro"

# Modern CLI Aliases
alias ls='eza --icons --group-directories-first'
alias ll='eza -alF --icons --group-directories-first'
alias cat='bat -pp'
alias grep='rg'
alias find='fd'

# Initialize Zoxide (Smart cd)
eval "$(zoxide init bash)"
alias cd='z'

# Initialize Starship Prompt
eval "$(starship init bash)"
EOF
msg_ok "Configured Shell Profile"

motd_ssh
customize
sed -i 's|https://raw.githubusercontent.com/community-scripts/ProxmoxVE/main/ct/devbox.sh|https://raw.githubusercontent.com/raddadengineer/Utilities/main/devbox/ct/devbox.sh|g' /usr/bin/update 2>/dev/null || true

msg_info "Cleaning up"
$STD apt-get -y autoremove
$STD apt-get -y autoclean
msg_ok "Cleaned"
