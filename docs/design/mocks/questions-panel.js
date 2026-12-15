// A floating questions panel for design mocks: the round's numbered questions, fixed to the right edge while the
// page scrolls, so they can be answered during review. Shared by the mocks; it brings its own styles and uses the
// sketch's page palette (sketch.css) in light and dark.
//
//   <script src="questions-panel.js"></script>
//   QuestionsPanel.mount({
//     key: 'project-plan-r2',                 // localStorage key: answers and the folded state survive a reload
//     title: 'Questions, round 2',
//     note: 'Optional line under the title (HTML).',
//     questions: [
//       { q: 'Question text (HTML)', options: ['Yes', 'No'], rec: 0, target: '#forms' },
//     ],
//   });
//
// rec is the recommended option's index, outlined in Sage and never preselected. target is a selector for the part
// of the page the question is about: the number links there, and the panel marks the questions whose part is in view.
// Copy Answers puts "1. Yes" lines on the clipboard. Wide windows make room for the panel; below 1100 px it
// overlays and starts folded to a slim tab.
(() => {
  const CSS = `
:root { --qp-sage:#0d7895; --qp-w:330px; }
:root[data-theme="dark"] { --qp-sage:#1398b9; }
@media (prefers-color-scheme: dark) { :root:not([data-theme="light"]) { --qp-sage:#1398b9; } }
@media (min-width:1100px) { body.qp-room { padding-right:calc(var(--qp-w) + 16px); } }
.qp { position:fixed; z-index:50; top:12px; right:12px; bottom:12px; width:var(--qp-w); max-width:calc(100vw - 24px); box-sizing:border-box;
  display:flex; flex-direction:column; background:var(--card); color:var(--ink); border:1px solid var(--rule); border-radius:12px;
  box-shadow:0 10px 30px rgba(0,0,0,.14); font:13px/1.45 var(--ui); }
.qp[hidden], .qp-tab[hidden] { display:none !important; }
.qp header { display:flex; align-items:baseline; gap:8px; padding:12px 14px 8px; border-bottom:1px solid var(--rule); }
.qp header b { font-size:13px; font-weight:650; }
.qp header .qp-n { font-size:11.5px; color:var(--ink-dim); font-variant-numeric:tabular-nums; }
.qp header button { margin-left:auto; font:inherit; font-size:16px; line-height:1; color:var(--ink-dim); background:none; border:0; cursor:pointer; width:26px; height:26px; border-radius:6px; }
.qp header button:hover { color:var(--ink); background:color-mix(in srgb, var(--ink) 7%, transparent); }
.qp .qp-note { padding:8px 14px 0; font-size:11.5px; color:var(--ink-dim); }
.qp ol { list-style:none; margin:0; padding:6px 8px 10px; overflow:auto; flex:1; display:grid; gap:2px; align-content:start; }
.qp li { padding:8px 8px 9px; border-radius:8px; border-left:3px solid transparent; }
.qp li.on { background:color-mix(in srgb, var(--qp-sage) 8%, transparent); border-left-color:var(--qp-sage); }
.qp li .qp-q { font-size:12.5px; }
.qp li .qp-q code { font-family:var(--mono); font-size:.92em; }
.qp li a.qp-go { font-weight:700; color:var(--qp-sage); text-decoration:none; margin-right:4px; font-variant-numeric:tabular-nums; }
.qp li a.qp-go:hover { text-decoration:underline; }
.qp li .qp-rec { color:var(--ink-dim); font-size:11.5px; }
.qp li .qp-ch { display:flex; flex-wrap:wrap; gap:4px; margin-top:6px; }
.qp li .qp-ch button { font:inherit; font-size:11.5px; color:var(--ink-dim); background:none; border:1px solid var(--rule); border-radius:7px; padding:3px 9px; cursor:pointer; }
.qp li .qp-ch button:hover { color:var(--ink); }
.qp li .qp-ch button.qp-recb { border-color:var(--qp-sage); }
.qp li .qp-ch button[aria-pressed="true"] { background:var(--qp-sage); border-color:var(--qp-sage); color:#fff; font-weight:600; }
.qp footer { display:flex; align-items:center; gap:10px; padding:10px 14px 12px; border-top:1px solid var(--rule); }
.qp footer span { margin-right:auto; font-size:11.5px; color:var(--ink-dim); min-width:0; overflow:hidden; text-overflow:ellipsis; white-space:nowrap; }
.qp footer button { font:inherit; font-size:12.5px; border-radius:8px; padding:5px 12px; border:0; cursor:pointer; }
.qp footer .qp-clear { background:none; color:var(--ink-dim); padding:5px 4px; }
.qp footer .qp-clear:hover { color:var(--ink); }
.qp footer .qp-copy { background:var(--qp-sage); color:#fff; font-weight:600; }
.qp footer button[disabled] { opacity:.45; cursor:default; }
.qp-tab { position:fixed; z-index:50; right:0; top:50%; transform:translateY(-50%); writing-mode:vertical-rl; font:600 12px var(--ui);
  color:var(--ink); background:var(--card); border:1px solid var(--rule); border-right:0; border-radius:10px 0 0 10px; padding:14px 7px; cursor:pointer;
  box-shadow:0 6px 18px rgba(0,0,0,.12); font-variant-numeric:tabular-nums; }
.qp-tab:hover { color:var(--qp-sage); }
@keyframes qp-flash { from { box-shadow:0 0 0 3px color-mix(in srgb, var(--qp-sage) 45%, transparent); } to { box-shadow:0 0 0 3px transparent; } }
.qp-flash { animation:qp-flash 1.4s ease-out; border-radius:10px; }
@media (prefers-reduced-motion: reduce) { .qp-flash { animation:none; } }
@media print { .qp, .qp-tab { display:none !important; } body.qp-room { padding-right:0; } }`;

  function mount({ key, title = 'Questions', note = '', questions }) {
    const store = 'qp:' + key;
    let saved = {};
    try { saved = JSON.parse(localStorage.getItem(store)) || {}; } catch {}
    const ans = saved.answers || {};
    let folded = saved.folded ?? (innerWidth < 1100);
    const save = () => { try { localStorage.setItem(store, JSON.stringify({ answers: ans, folded })); } catch {} };

    const style = document.createElement('style'); style.textContent = CSS; document.head.append(style);
    const esc = s => String(s).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/"/g, '&quot;');
    const panel = document.createElement('aside');
    panel.className = 'qp'; panel.setAttribute('aria-label', title);
    panel.innerHTML = `<header><b>${title}</b><span class="qp-n"></span><button class="qp-fold" title="Fold the questions" aria-label="Fold the questions">›</button></header>
      ${note ? `<div class="qp-note">${note}</div>` : ''}
      <ol>${questions.map((x, i) => `<li data-i="${i}"><div class="qp-q"><a class="qp-go" href="${x.target ? esc(x.target) : '#'}" title="Show the part of the page this is about">${i + 1}.</a>${x.q} <span class="qp-rec">(recommended: ${esc(x.options[x.rec])})</span></div>
        <div class="qp-ch">${x.options.map((o, j) => `<button data-j="${j}" class="${j === x.rec ? 'qp-recb' : ''}" aria-pressed="${ans[i + 1] === o}">${esc(o)}</button>`).join('')}</div></li>`).join('')}</ol>
      <footer><span class="qp-status"></span><button class="qp-clear" title="Clear every answer">Clear</button><button class="qp-copy">Copy Answers</button></footer>`;
    const tab = document.createElement('button');
    tab.className = 'qp-tab'; tab.title = 'Show the questions';
    document.body.append(panel, tab);

    const status = panel.querySelector('.qp-status'), copy = panel.querySelector('.qp-copy');
    function count() {
      const n = Object.keys(ans).length;
      panel.querySelector('.qp-n').textContent = `${n} of ${questions.length} answered`;
      tab.textContent = `Questions ${n}/${questions.length}`;
      copy.disabled = !n;
      status.textContent = n ? '' : 'Pick an answer on each';
    }
    function layout() {
      panel.hidden = folded; tab.hidden = !folded;
      document.body.classList.toggle('qp-room', !folded);
      save();
    }
    panel.querySelector('.qp-fold').addEventListener('click', () => { folded = true; layout(); });
    tab.addEventListener('click', () => { folded = false; layout(); });
    panel.querySelector('ol').addEventListener('click', e => {
      const go = e.target.closest('.qp-go');
      if (go) {
        e.preventDefault();
        const t = document.querySelector(go.getAttribute('href'));
        if (t) { t.scrollIntoView({ behavior: 'smooth', block: 'start' }); t.classList.remove('qp-flash'); void t.offsetWidth; t.classList.add('qp-flash'); }
        if (innerWidth < 1100) { folded = true; layout(); }
        return;
      }
      const b = e.target.closest('.qp-ch button'); if (!b) return;
      const i = +b.closest('li').dataset.i, o = questions[i].options[+b.dataset.j];
      if (ans[i + 1] === o) delete ans[i + 1]; else ans[i + 1] = o;
      b.parentElement.querySelectorAll('button').forEach(x => x.setAttribute('aria-pressed', ans[i + 1] === questions[i].options[+x.dataset.j]));
      count(); save();
    });
    panel.querySelector('.qp-clear').addEventListener('click', () => {
      Object.keys(ans).forEach(k => delete ans[k]);
      panel.querySelectorAll('.qp-ch button').forEach(x => x.setAttribute('aria-pressed', 'false'));
      count(); save();
    });
    copy.addEventListener('click', async () => {
      const lines = Object.keys(ans).sort((a, b) => a - b).map(q => `${q}. ${ans[q]}`);
      try { await navigator.clipboard.writeText(lines.join('\n')); status.textContent = `Copied ${lines.length}`; }
      catch { status.textContent = lines.join(' · '); }
    });

    // Mark the questions whose part of the page is most in view.
    const targets = [...new Set(questions.map(x => x.target).filter(Boolean))];
    const seen = new Map();
    if ('IntersectionObserver' in window && targets.length) {
      const io = new IntersectionObserver(entries => {
        entries.forEach(en => seen.set(en.target, en.isIntersecting ? en.intersectionRect.height : 0));
        let best = null, h = 0;
        seen.forEach((v, el) => { if (v > h) { h = v; best = el; } });
        panel.querySelectorAll('li').forEach(li => {
          const t = questions[+li.dataset.i].target;
          li.classList.toggle('on', !!best && !!t && document.querySelector(t) === best);
        });
      }, { threshold: [0, .1, .25, .5, .75, 1] });
      targets.forEach(s => { const el = document.querySelector(s); if (el) io.observe(el); });
    }
    count(); layout();
    return { answers: ans };
  }
  window.QuestionsPanel = { mount };
})();
