// The last visible game tick survives a reload in this tab only. A detected failure waits in
// localStorage, so it is still sent when the player closes the tab and comes back later. Never store error text.
(() => {
    const key = 'domino-mate.stall.v1';
    const threshold = 6000;
    let last, pending, offered = false, enabled = false, lastReport = -Infinity;
    let mono = performance.now();
    const family = /Edg/.test(navigator.userAgent) ? 'edge' :
        /SamsungBrowser/.test(navigator.userAgent) ? 'samsung' :
        /Firefox|FxiOS/.test(navigator.userAgent) ? 'firefox' :
        /Chrome|CriOS/.test(navigator.userAgent) ? 'chrome' :
        /Safari/.test(navigator.userAgent) ? 'safari' : 'other';

    function save() {
        try {
            if (last) sessionStorage.setItem(key, JSON.stringify({last}));
            else sessionStorage.removeItem(key);
        } catch (_) { /* Storage may be disabled. Keep live diagnostics in memory. */ }
    }

    // Kept apart from save(): another open tab must not wipe a report it never saw.
    function keep() {
        try {
            if (pending) localStorage.setItem(key, JSON.stringify(pending));
            else localStorage.removeItem(key);
        } catch (_) {}
    }

    // Only the crash kind, elapsed time and wasm function numbers. The original text is dropped.
    function trace(message, stack) {
        const kind = [['null_function', /null function|signature mismatch/i], ['out_of_bounds', /out of bounds/i],
            ['unreachable', /unreachable/i], ['aborted', /Aborted\(/i], ['stack', /call stack/i]].find(([, r]) => r.test(message))?.[0] || 'other';
        const calls = [...String(stack || '').matchAll(/wasm-function\[(\d+)\]/g)].slice(0, 8).map(m => m[1]);
        return [kind, Math.min(99999, Math.round(performance.now() - mono)) + 'ms', ...calls].join('.');
    }

    function note(reason, gap = 0, where = '') {
        if (!last || !enabled || pending || performance.now() - lastReport < 60000) return;
        pending = {...last, reason, gap_ms: Math.round(gap), trace: where};
        lastReport = performance.now();
        keep();
        save();
    }

    function check() {
        const gap = performance.now() - mono;
        if (last && gap >= threshold) note('frame_gap', gap);
    }

    function suspend() {
        if (!enabled || !last) return;
        check();
        last = null;
        save();
    }

    function start() {
        if (enabled) return;
        enabled = true;
        try {
            const old = JSON.parse(sessionStorage.getItem(key) || '{}');
            pending = old.pending || JSON.parse(localStorage.getItem(key) || 'null') || undefined;
            if (!pending && old.last && performance.getEntriesByType('navigation')[0]?.type === 'reload') {
                // Use navigation start, not engine startup, to exclude download time.
                const gap = performance.timeOrigin - old.last.at;
                if (gap >= threshold && gap < 300000)
                    pending = {...old.last, reason:'reload_gap', gap_ms:Math.round(gap)};
            }
        } catch (_) {}
        keep();
        save();
    }

    // The engine never recovers from these errors, so offer a restart instead of a dead picture.
    function offerRestart() {
        if (document.getElementById('dead')) return;
        const ko = /^ko/.test(navigator.language || '');
        const box = document.createElement('div'), text = document.createElement('p'), button = document.createElement('button');
        box.id = 'dead';
        box.setAttribute('role', 'alertdialog');
        box.style.cssText = 'position:fixed;inset:0;z-index:99;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:16px;background:#140f1cdd;color:#ffedcb;font:bold 18px sans-serif;text-align:center';
        text.textContent = ko ? '게임 오류로 멈춤' : 'The game stopped because of an error';
        text.style.margin = '0';
        button.textContent = ko ? '다시 시작' : 'Restart';
        button.style.cssText = 'font:bold 18px sans-serif;padding:12px 28px;color:#2a1804;background:#f0b32c;border:0;border-bottom:4px solid #7a4a0c;border-radius:4px';
        button.onclick = () => location.reload();
        box.append(text, button);
        document.body.append(box);
    }

    window.dominoWatch = {
        start,
        stop() {
            enabled = false;
            last = null;
            save();
        },
        tick(version, mode, level, phase, board, action, destination) {
            if (!enabled || document.hidden) return;
            check();
            mono = performance.now();
            last = {version, mode, level, phase, board, action, destination, family, at:Date.now()};
            save();
        },
        take() {
            if (!pending || offered) return '';
            offered = true;
            return JSON.stringify(pending);
        },
        ack(stamp) {
            if (pending && (!stamp || pending.at === stamp)) {
                pending = null;
                offered = false;
                keep();
            }
        },
        error(message, stack) {
            const memory = /out of memory|cannot enlarge memory|allocation failed/i.test(message);
            if (!memory && !/RuntimeError|unreachable|memory access out of bounds|Aborted\(/i.test(message)) return;
            note(memory ? 'memory_error' : 'runtime_error', 0, trace(message, stack));
            offerRestart();
        }
    };
    setInterval(() => { if (enabled && !document.hidden) check(); }, 1000);
    document.addEventListener('visibilitychange', () => { if (document.hidden) suspend(); });
    window.addEventListener('pagehide', suspend);
    document.getElementById('canvas').addEventListener('webglcontextlost', () => note('webgl_lost'), true);
    window.addEventListener('error', e => window.dominoWatch.error(e.message, e.error?.stack));
    window.addEventListener('unhandledrejection', e => window.dominoWatch.error(String(e.reason), e.reason?.stack));
})();
