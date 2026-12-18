/// Self-contained, zero-CDN dark-luminous web remote control UI served by
/// [WebRemoteServer] over LAN so any PC (macOS / Windows / Linux) can control
/// MuseCue directly with its keyboard or push scripts from a browser.
const String kMuseCueWebRemoteHtml = r'''<!DOCTYPE html>
<html lang="zh-CN">
<head>
<meta charset="UTF-8" />
<meta name="viewport" content="width=device-width, initial-scale=1.0" />
<title>MuseCue · 局域网电脑遥控器</title>
<style>
  :root {
    --bg: #090b10;
    --card: #121622;
    --card-2: #171c2c;
    --border: rgba(255, 255, 255, 0.09);
    --text: #f3f4f6;
    --muted: rgba(255, 255, 255, 0.56);
    --indigo: #6366f1;
    --sky: #0ea5e9;
    --green: #10b981;
    --amber: #f59e0b;
    --red: #ef4444;
  }
  * { box-sizing: border-box; margin: 0; padding: 0; }
  body {
    font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", "PingFang SC", "Microsoft YaHei", sans-serif;
    background: radial-gradient(circle at 85% 0%, rgba(99,102,241,0.18), transparent 45%),
                radial-gradient(circle at 10% 100%, rgba(14,165,233,0.13), transparent 45%),
                var(--bg);
    color: var(--text);
    min-height: 100vh;
    padding: 24px 18px 40px;
  }
  .wrap { max-width: 960px; margin: 0 auto; display: flex; flex-direction: column; gap: 18px; }
  .topbar {
    display: flex; align-items: center; justify-content: space-between; gap: 12px; flex-wrap: wrap;
  }
  .brand { display: flex; align-items: center; gap: 12px; }
  .logo-dot {
    width: 38px; height: 38px; border-radius: 12px;
    background: linear-gradient(135deg, var(--indigo), var(--sky));
    display: grid; place-items: center; font-weight: 800; font-size: 16px; color: #fff;
    box-shadow: 0 6px 20px rgba(99,102,241,0.35);
  }
  .brand h1 { font-size: 19px; font-weight: 700; letter-spacing: 0.2px; }
  .brand p { font-size: 12.5px; color: var(--muted); margin-top: 2px; }
  .pill {
    display: inline-flex; align-items: center; gap: 8px;
    padding: 7px 14px; border-radius: 999px; font-size: 13px; font-weight: 600;
    background: var(--card); border: 1px solid var(--border);
  }
  .dot { width: 8px; height: 8px; border-radius: 50%; background: var(--amber); }
  .pill.ok .dot { background: var(--green); box-shadow: 0 0 10px var(--green); }
  .pill.err .dot { background: var(--red); }

  .grid { display: grid; grid-template-columns: 1.05fr 1fr; gap: 18px; }
  @media (max-width: 780px) { .grid { grid-template-columns: 1fr; } }

  .card {
    background: var(--card);
    border: 1px solid var(--border);
    border-radius: 20px;
    padding: 18px;
    display: flex; flex-direction: column; gap: 14px;
  }
  .card-title {
    display: flex; align-items: center; justify-content: space-between; gap: 8px;
    font-size: 14.5px; font-weight: 700; color: rgba(255,255,255,0.92);
  }
  .kbd-hint {
    font-size: 12px; color: var(--sky); background: rgba(14,165,233,0.14);
    border: 1px solid rgba(14,165,233,0.3); padding: 3px 9px; border-radius: 8px;
  }
  .kbd-hint.paused {
    color: var(--amber); background: rgba(245,158,11,0.14); border-color: rgba(245,158,11,0.3);
  }

  .btn {
    appearance: none; border: 1px solid var(--border); background: var(--card-2);
    color: var(--text); border-radius: 14px; padding: 13px 14px;
    font-size: 14px; font-weight: 600; cursor: pointer;
    display: inline-flex; align-items: center; justify-content: center; gap: 8px;
    transition: transform 0.08s ease, background 0.15s ease, border-color 0.15s ease;
    user-select: none; white-space: nowrap;
  }
  .btn:hover { background: #1e253b; border-color: rgba(255,255,255,0.18); }
  .btn:active, .btn.flash { transform: scale(0.97); border-color: var(--indigo); background: rgba(99,102,241,0.28); }
  .btn-primary {
    background: linear-gradient(135deg, var(--indigo), #4f46e5);
    border-color: rgba(129,140,248,0.5); color: #fff;
    box-shadow: 0 8px 24px rgba(99,102,241,0.32);
  }
  .btn-primary.playing {
    background: linear-gradient(135deg, var(--green), #059669);
    border-color: rgba(52,211,153,0.5);
    box-shadow: 0 8px 24px rgba(16,185,129,0.28);
  }
  .btn-play { padding: 17px 18px; font-size: 16px; width: 100%; }
  .row-2 { display: grid; grid-template-columns: 1fr 1fr; gap: 10px; }
  .row-3 { display: grid; grid-template-columns: 1fr 1fr 1fr; gap: 10px; }

  .stat-bar {
    display: flex; gap: 10px; flex-wrap: wrap;
  }
  .stat {
    flex: 1; min-width: 105px; background: var(--card-2);
    border: 1px solid var(--border); border-radius: 12px; padding: 10px 12px;
  }
  .stat .k { font-size: 11.5px; color: var(--muted); }
  .stat .v { font-size: 16px; font-weight: 700; margin-top: 3px; }

  .keys-table {
    display: grid; grid-template-columns: 1fr 1fr; gap: 8px 14px;
    background: rgba(255,255,255,0.025); border-radius: 12px; padding: 12px;
    border: 1px solid var(--border); font-size: 12.5px; color: var(--muted);
  }
  .keys-item { display: flex; align-items: center; justify-content: space-between; gap: 8px; }
  kbd {
    font-family: ui-monospace, SFMono-Regular, Menlo, monospace;
    background: #1c2235; border: 1px solid rgba(255,255,255,0.16);
    border-radius: 6px; padding: 2px 7px; font-size: 11.5px; color: #fff;
  }

  .field-label { font-size: 12px; color: var(--muted); margin-bottom: 6px; display: block; }
  input[type="text"], textarea {
    width: 100%; background: var(--card-2); color: var(--text);
    border: 1px solid var(--border); border-radius: 12px; padding: 10px 12px;
    font-size: 14px; font-family: inherit; outline: none;
    transition: border-color 0.15s ease;
  }
  input[type="text"]:focus, textarea:focus { border-color: var(--indigo); }
  textarea { min-height: 220px; resize: vertical; line-height: 1.6; }

  .toast {
    position: fixed; bottom: 22px; left: 50%; transform: translateX(-50%) translateY(20px);
    background: rgba(18,22,34,0.95); border: 1px solid rgba(99,102,241,0.55);
    color: #fff; padding: 9px 18px; border-radius: 999px; font-size: 13px; font-weight: 600;
    opacity: 0; pointer-events: none; transition: all 0.2s ease;
    box-shadow: 0 8px 28px rgba(0,0,0,0.5);
  }
  .toast.show { opacity: 1; transform: translateX(-50%) translateY(0); }
</style>
</head>
<body>
<div class="wrap">
  <div class="topbar">
    <div class="brand">
      <div class="logo-dot">M</div>
      <div>
        <h1>MuseCue 电脑遥控器</h1>
        <p>局域网免安装直连 · 任意电脑键盘实时控制手机提词器</p>
      </div>
    </div>
    <div id="statusPill" class="pill"><span class="dot"></span><span id="statusText">正在连接...</span></div>
  </div>

  <div class="grid">
    <!-- Left: Remote Control -->
    <div class="card">
      <div class="card-title">
        <span>键盘 & 快捷遥控</span>
        <span id="kbdMode" class="kbd-hint">⌨ 键盘监听中</span>
      </div>

      <div class="stat-bar">
        <div class="stat"><div class="k">当前状态</div><div id="playStat" class="v">已暂停</div></div>
        <div class="stat"><div class="k">滚动速度</div><div id="speedStat" class="v">--</div></div>
        <div class="stat"><div class="k">字号大小</div><div id="fontStat" class="v">--</div></div>
      </div>

      <button id="btnPlay" class="btn btn-primary btn-play" data-act="playPause">▶ 播放 / 暂停（空格）</button>

      <div class="row-2">
        <button class="btn" data-act="scrollUp">⬆ 上滚一段（↑）</button>
        <button class="btn" data-act="scrollDown">⬇ 下滚一段（↓）</button>
      </div>

      <div class="row-2">
        <button class="btn" data-act="scrollUpSmall">↑ 微调上滚（W）</button>
        <button class="btn" data-act="scrollDownSmall">↓ 微调下滚（S）</button>
      </div>

      <div class="row-2">
        <button class="btn" data-act="pageUp">⇞ 上翻半屏（PgUp）</button>
        <button class="btn" data-act="pageDown">⇟ 下翻半屏（PgDn）</button>
      </div>

      <div class="row-3">
        <button class="btn" data-act="speedDown">速度 −（-）</button>
        <button class="btn" data-act="speedUp">速度 +（+）</button>
        <button class="btn" data-act="jumpStart">⏮ 回顶（R）</button>
      </div>

      <div class="row-3">
        <button class="btn" data-act="fontSizeDown">字号 −（[）</button>
        <button class="btn" data-act="fontSizeUp">字号 +（]）</button>
        <button class="btn" data-act="toggleControls">显隐菜单（H）</button>
      </div>

      <div class="keys-table">
        <div class="keys-item"><span>播放 / 暂停</span><kbd>Space</kbd></div>
        <div class="keys-item"><span>上 / 下滚动</span><kbd>↑</kbd> <kbd>↓</kbd></div>
        <div class="keys-item"><span>微调上 / 下</span><kbd>W</kbd> <kbd>S</kbd></div>
        <div class="keys-item"><span>大步翻页</span><kbd>PgUp</kbd> <kbd>PgDn</kbd></div>
        <div class="keys-item"><span>调速减 / 加</span><kbd>-</kbd> <kbd>+</kbd></div>
        <div class="keys-item"><span>回到顶部</span><kbd>R</kbd> / <kbd>Home</kbd></div>
      </div>
    </div>

    <!-- Right: PC Script Sync -->
    <div class="card">
      <div class="card-title">
        <span>电脑写稿 · 一键同步到手机</span>
        <span style="font-size:12px;color:var(--muted)">编辑时自动暂停键盘快捷键</span>
      </div>

      <div>
        <label class="field-label" for="scriptTitle">稿件标题</label>
        <input id="scriptTitle" type="text" placeholder="输入或修改稿件标题..." />
      </div>

      <div style="flex:1;display:flex;flex-direction:column;">
        <label class="field-label" for="scriptText">稿件正文（支持 # 标题、**粗体**、*斜体*、__下划线__）</label>
        <textarea id="scriptText" placeholder="在这里粘贴或编写口播稿件，点击下方按钮立刻同步到手机提词器..."></textarea>
      </div>

      <div class="row-2">
        <button id="btnSyncCurrent" class="btn btn-primary">⚡ 更新当前稿件</button>
        <button id="btnSyncNew" class="btn">＋ 新建并同步到手机</button>
      </div>
    </div>
  </div>
</div>

<div id="toast" class="toast"></div>

<script>
(() => {
  let ws = null;
  let reconnectTimer = null;
  let toastTimer = null;
  let userEditing = false;
  let initializedScript = false;

  const statusPill = document.getElementById('statusPill');
  const statusText = document.getElementById('statusText');
  const playStat = document.getElementById('playStat');
  const speedStat = document.getElementById('speedStat');
  const fontStat = document.getElementById('fontStat');
  const btnPlay = document.getElementById('btnPlay');
  const kbdMode = document.getElementById('kbdMode');
  const titleInput = document.getElementById('scriptTitle');
  const textInput = document.getElementById('scriptText');
  const toastEl = document.getElementById('toast');

  function showToast(msg) {
    toastEl.textContent = msg;
    toastEl.classList.add('show');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(() => toastEl.classList.remove('show'), 1400);
  }

  function setEditing(editing) {
    userEditing = editing;
    kbdMode.textContent = editing ? '✎ 输入模式（按 Esc 恢复遥控）' : '⌨ 键盘监听中';
    kbdMode.classList.toggle('paused', editing);
  }

  [titleInput, textInput].forEach(el => {
    el.addEventListener('focus', () => setEditing(true));
    el.addEventListener('blur', () => setEditing(false));
  });

  function setStatus(state, text) {
    statusPill.className = 'pill ' + state;
    statusText.textContent = text;
  }

  function connect() {
    clearTimeout(reconnectTimer);
    const proto = location.protocol === 'https:' ? 'wss' : 'ws';
    ws = new WebSocket(`${proto}://${location.host}/ws`);
    setStatus('', '正在连接...');

    ws.onopen = () => {
      setStatus('ok', '已连接手机');
    };

    ws.onclose = () => {
      setStatus('err', '连接断开，正在重连...');
      reconnectTimer = setTimeout(connect, 1800);
    };

    ws.onerror = () => {
      try { ws.close(); } catch (_) {}
    };

    ws.onmessage = (ev) => {
      try {
        const msg = JSON.parse(ev.data);
        if (msg.type === 'state') {
          const playing = !!msg.isPlaying;
          playStat.textContent = playing ? '提词中' : '已暂停';
          btnPlay.textContent = playing ? '⏸ 暂停提词（空格）' : '▶ 开始提词（空格）';
          btnPlay.classList.toggle('playing', playing);
          if (typeof msg.scrollSpeed === 'number') {
            speedStat.textContent = msg.scrollSpeed.toFixed(1) + 'x';
          }
          if (typeof msg.fontSize === 'number') {
            fontStat.textContent = Math.round(msg.fontSize) + ' px';
          }
          if (!userEditing && (!initializedScript || msg.forceScriptSync)) {
            if (typeof msg.scriptTitle === 'string') titleInput.value = msg.scriptTitle;
            if (typeof msg.scriptText === 'string') textInput.value = msg.scriptText;
            initializedScript = true;
          }
        } else if (msg.type === 'ack') {
          showToast(msg.message || '已同步');
        }
      } catch (_) {}
    };
  }

  function sendCommand(action, label) {
    if (!ws || ws.readyState !== WebSocket.OPEN) {
      showToast('尚未连接手机');
      return;
    }
    ws.send(JSON.stringify({ type: 'cmd', action }));
    const btn = document.querySelector(`[data-act="${action}"]`);
    if (btn) {
      btn.classList.add('flash');
      setTimeout(() => btn.classList.remove('flash'), 140);
    }
    if (label) showToast(label);
  }

  document.querySelectorAll('[data-act]').forEach(btn => {
    btn.addEventListener('click', () => {
      sendCommand(btn.getAttribute('data-act'));
    });
  });

  document.getElementById('btnSyncCurrent').addEventListener('click', () => {
    if (!ws || ws.readyState !== WebSocket.OPEN) { showToast('尚未连接手机'); return; }
    ws.send(JSON.stringify({
      type: 'syncScript',
      title: titleInput.value,
      text: textInput.value,
      createNew: false,
    }));
  });

  document.getElementById('btnSyncNew').addEventListener('click', () => {
    if (!ws || ws.readyState !== WebSocket.OPEN) { showToast('尚未连接手机'); return; }
    ws.send(JSON.stringify({
      type: 'syncScript',
      title: titleInput.value,
      text: textInput.value,
      createNew: true,
    }));
  });

  window.addEventListener('keydown', (e) => {
    if (e.key === 'Escape' && userEditing) {
      document.activeElement?.blur();
      return;
    }
    if (userEditing || e.metaKey || e.ctrlKey || e.altKey) return;

    const map = {
      ' ': ['playPause', '播放 / 暂停'],
      'ArrowUp': [e.shiftKey ? 'pageUp' : 'scrollUp', e.shiftKey ? '上翻半屏' : '上滚'],
      'ArrowDown': [e.shiftKey ? 'pageDown' : 'scrollDown', e.shiftKey ? '下翻半屏' : '下滚'],
      'w': ['scrollUpSmall', '微调上滚'],
      'W': ['scrollUpSmall', '微调上滚'],
      's': ['scrollDownSmall', '微调下滚'],
      'S': ['scrollDownSmall', '微调下滚'],
      'PageUp': ['pageUp', '上翻半屏'],
      'PageDown': ['pageDown', '下翻半屏'],
      '+': ['speedUp', '速度 +'],
      '=': ['speedUp', '速度 +'],
      'ArrowRight': ['speedUp', '速度 +'],
      '-': ['speedDown', '速度 -'],
      '_': ['speedDown', '速度 -'],
      'ArrowLeft': ['speedDown', '速度 -'],
      '[': ['fontSizeDown', '字号 -'],
      ']': ['fontSizeUp', '字号 +'],
      'r': ['jumpStart', '回到顶部'],
      'R': ['jumpStart', '回到顶部'],
      'Home': ['jumpStart', '回到顶部'],
      'End': ['jumpEnd', '跳到底部'],
      'h': ['toggleControls', '切换菜单显隐'],
      'H': ['toggleControls', '切换菜单显隐'],
    };

    const hit = map[e.key];
    if (hit) {
      e.preventDefault();
      sendCommand(hit[0], hit[1]);
    }
  });

  connect();
})();
</script>
</body>
</html>
''';
