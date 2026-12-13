#!/usr/bin/env python3
"""Extract ttyd's embedded index.html and inject an OSC 52 clipboard bridge."""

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


def extract_ttyd_html(ttyd_bin: Path) -> str:
    """Locate and decompress ttyd's embedded index.html from a ttyd binary."""
    try:
        data = ttyd_bin.read_bytes()
    except OSError as exc:
        raise RuntimeError(f"failed to read ttyd binary {ttyd_bin}: {exc}") from exc

    magic = b"\x1f\x8b\x08"
    pos = 0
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
                return out.decode("utf-8")
        except (zlib.error, UnicodeDecodeError):
            pass
        pos = idx + 1

    raise RuntimeError(f"could not locate embedded index.html in {ttyd_bin}")


def inject_osc52(html: str) -> str:
    """Inject the OSC 52 clipboard bridge script before the closing body tag."""
    if MARKER in html:
        return html
    head, sep, tail = html.rpartition("</body>")
    if not sep:
        raise RuntimeError("embedded index.html does not contain a </body> tag")
    return f"{head}{OSC52_SNIPPET}\n{sep}{tail}"


def build_index(ttyd_bin: Path, output_path: Path) -> None:
    """Extract embedded HTML from ttyd_bin and atomically write patched index.html."""
    html = extract_ttyd_html(ttyd_bin)
    patched = inject_osc52(html)

    output_path.parent.mkdir(parents=True, exist_ok=True)
    os.chmod(output_path.parent, 0o755)
    tmp_path = output_path.with_name(f"{output_path.name}.new")
    try:
        tmp_path.write_text(patched, encoding="utf-8")
        os.chmod(tmp_path, 0o644)
        os.replace(tmp_path, output_path)
    except Exception:
        if tmp_path.exists():
            tmp_path.unlink(missing_ok=True)
        raise


def main(argv: list[str]) -> int:
    ttyd_bin = Path(argv[1]) if len(argv) > 1 else Path("/usr/local/bin/ttyd")
    output_path = Path(argv[2]) if len(argv) > 2 else Path("/usr/local/share/ttyd/index.html")
    try:
        build_index(ttyd_bin, output_path)
    except Exception as exc:
        print(f"build-ttyd-index error: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
