// vanta-radio page: the handheld radio. It only asks; the client asks the server, which decides the channel.
(() => {
    const IN_GAME = typeof GetParentResourceName === 'function';
    const $ = (id) => document.getElementById(id);
    let preview = { channel: 0, volume: 50, max: 500 };
    const post = (name, data) => IN_GAME
        ? fetch(`https://${GetParentResourceName()}/${name}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data || {}) }).then((r) => r.json()).catch(() => null)
        : Promise.resolve(previewAnswer(name, data || {}));

    let max = 500;

    function show(s) {
        if (!s || typeof s !== 'object') return;
        max = Number(s.max) || max;
        const ch = Number(s.channel) || 0;
        $('vol').textContent = Number(s.volume) || 0;
        $('status').textContent = ch ? 'CONNECTED' : 'NO SIGNAL';
        $('status').classList.toggle('is-on', ch > 0);
        if (ch && document.activeElement !== $('freq')) $('freq').value = ch.toFixed(2);
    }

    // Keypad
    ['1', '2', '3', '4', '5', '6', '7', '8', '9', '.', '0', '⌫'].forEach((k) => {
        const b = document.createElement('button');
        b.type = 'button';
        b.textContent = k;
        b.addEventListener('click', () => {
            const f = $('freq');
            if (k === '⌫') f.value = f.value.slice(0, -1);
            else f.value = clean(f.value + k);
        });
        $('keys').appendChild(b);
    });

    // Digits and one dot, at most two decimals
    function clean(v) {
        v = String(v).replace(/[^0-9.]/g, '');
        const i = v.indexOf('.');
        if (i >= 0) v = v.slice(0, i + 1) + v.slice(i + 1).replace(/\./g, '').slice(0, 2);
        return v.slice(0, 6);
    }
    $('freq').addEventListener('input', () => { $('freq').value = clean($('freq').value); });
    $('freq').addEventListener('keydown', (e) => { if (e.key === 'Enter') joinTyped(); });

    function joinTyped() {
        const n = Number($('freq').value);
        if (!Number.isFinite(n) || n <= 0 || n > max) return;
        post('join', { channel: Math.round(n * 100) / 100 }).then(show);
    }

    document.addEventListener('click', (e) => {
        const b = e.target.closest('[data-act]');
        if (!b) return;
        const act = b.dataset.act;
        if (act === 'join') joinTyped();
        if (act === 'ch+' || act === 'ch-') post('step', { dir: act === 'ch+' ? 1 : -1 }).then(show);
        if (act === 'vol+' || act === 'vol-') post('volume', { dir: act === 'vol+' ? 1 : -1 }).then(show);
        if (act === 'leave') post('leave').then((s) => { show(s); $('freq').value = ''; });
        if (act === 'close') close();
    });

    function close() {
        $('radio').classList.add('is-hidden');
        post('close');
    }
    window.addEventListener('keydown', (e) => { if (e.key === 'Escape' && !$('radio').classList.contains('is-hidden')) close(); });

    window.addEventListener('message', (e) => {
        const d = e.data || {};
        if (d.action === 'open') { show(d.state); $('radio').classList.remove('is-hidden'); }
        if (d.action === 'close') $('radio').classList.add('is-hidden');
        if (d.action === 'state') show(d.state);
    });

    function previewAnswer(name, data) {
        if (name === 'join') preview.channel = data.channel;
        if (name === 'step' && preview.channel) preview.channel = Math.floor(preview.channel) + data.dir;
        if (name === 'leave') preview.channel = 0;
        if (name === 'volume') preview.volume = Math.max(5, Math.min(100, preview.volume + (data.dir > 0 ? 5 : -5)));
        return { ...preview };
    }

    if (IN_GAME) {
        post('vantaAccent').then((d) => { if (d && /^#[0-9a-f]{3,8}$/i.test(d.accent || '')) document.documentElement.style.setProperty('--v-accent', d.accent); });
    } else {
        document.body.style.background = 'radial-gradient(ellipse at 60% 40%, #64748b, #1e293b 60%, #0f172a)';
        preview.channel = 21.5;
        show(preview);
        $('radio').classList.remove('is-hidden');
    }
})();
