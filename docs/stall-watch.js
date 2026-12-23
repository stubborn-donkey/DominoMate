// The last visible game tick survives a reload in this tab only. Never store error text.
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
            if (last || pending) sessionStorage.setItem(key, JSON.stringify({last, pending}));
            else sessionStorage.removeItem(key);
        } catch (_) { /* Storage may be disabled. Keep live diagnostics in memory. */ }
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
            if (old.pending) pending = old.pending;
            else if (old.last && performance.getEntriesByType('navigation')[0]?.type === 'reload') {
                // Use navigation start, not engine startup, to exclude download time.
                const gap = performance.timeOrigin - old.last.at;
                if (gap >= threshold && gap < 300000)
                    pending = {...old.last, reason:'reload_gap', gap_ms:Math.round(gap)};
            }
        } catch (_) {}
        save();
    }

    window.dominoWatch = {
        start,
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
                save();
            }
        },
        error(message, stack) {
            if (/out of memory|cannot enlarge memory|allocation failed/i.test(message)) note('memory_error', 0, trace(message, stack));
            else if (/RuntimeError|unreachable|memory access out of bounds|Aborted\(/i.test(message)) note('runtime_error', 0, trace(message, stack));
        }
    };
    setInterval(() => { if (enabled && !document.hidden) check(); }, 1000);
    document.addEventListener('visibilitychange', () => { if (document.hidden) suspend(); });
    window.addEventListener('pagehide', suspend);
    document.getElementById('canvas').addEventListener('webglcontextlost', () => note('webgl_lost'), true);
    window.addEventListener('error', e => window.dominoWatch.error(e.message, e.error?.stack));
    window.addEventListener('unhandledrejection', e => window.dominoWatch.error(String(e.reason), e.reason?.stack));
})();
