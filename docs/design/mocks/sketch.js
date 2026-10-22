// The UX sketch's behaviour, shared by every ux-*.html page: it fills each mock from sketch-templates.js
// and wires the menus, search, dates and demos. Load sketch-templates.js first.
{
  // Ideas, Projects and the welcome window. Runs before the shared scripts so search, open demos and dates apply to them.
  const top0 = document.getElementById('panel').content.querySelector('.top');
  const focus0 = document.getElementById('act').content.querySelector('.focus');
  const NOW = new Date(2026, 9, 15);
  const M = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
  const nth = d => d + (d % 10 === 1 && d !== 11 ? 'st' : d % 10 === 2 && d !== 12 ? 'nd' : d % 10 === 3 && d !== 13 ? 'rd' : 'th');
  const relOf = d => {
    const n = Math.round((NOW - d) / 864e5), w = Math.round(n / 7), m = Math.round(n / 30);
    return n === 0 ? 'today' : n === 1 ? 'yesterday' : n < 7 ? `${n} days ago` : n < 30 ? `${w} week${w > 1 ? 's' : ''} ago` : `${m} month${m > 1 ? 's' : ''} ago`;
  };
  // A date is shown one way: relative within 30 days, absolute outside. Click toggles.
  const when = iso => {
    const d = new Date(iso + 'T12:00'), abs = `${M[d.getMonth()]} ${nth(d.getDate())}, ${d.getFullYear()}`, rel = relOf(d);
    return (NOW - d) / 864e5 < 30 ? `<span class="date" data-alt="${abs}">${rel}</span>` : `<span class="date" data-alt="${rel}">${abs}</span>`;
  };
  const headFor = (tab, scope) => {
    const t = top0.cloneNode(true);
    t.querySelector('.scope').firstChild.textContent = scope + ' ';
    t.querySelectorAll('.tabs button').forEach(b => b.setAttribute('aria-pressed', b.title === tab));
    return t;
  };

  // ----- Ideas: by project, then priority, section and date -----
  const P = ['p0','p1','p2','p3','p4'];
  const ideas = [
    { group:'warped-space-command', health:'moss', secs:[
      { h:'Clipboard', src:'notes/2026-October.md', items:[
        ['Ligature formatter as a Services menu item', 'p1', '2026-10-13'],
        ['Paste a numbered list as checkboxes', '', '2026-10-14'] ] },
      { h:'Ideas', src:'IDEAS.md', items:[
        ['Weekly review as a ritual, not a mode', '', '2026-10-15'],
        ['A quiet ripple on the menu bar icon while scanning', '', '2026-10-09'],
        ['Show how long the focus item has been focus', '', '2026-09-30', 'snooze'] ] } ] },
    { group:'recipes', health:'moss', secs:[
      { h:'Recipe hunt', src:'2026-September.md', items:[
        ['Smoked paprika in the chickpea brine', 'p2', '2026-10-02'],
        ['A toasting chart, by bread type', '', '2026-09-20'] ] } ] },
    { group:'#writing', tag:true, secs:[
      { items:[
        ['Why plain text outlives apps', '', '2026-10-09', '', 'notes/2026-October.md'],
        ['Kitchen tools that earn their drawer', '', '2026-09-14', '', 'notes/inbox.md'] ] } ] },
    { group:'notes', secs:[
      { items:[
        ['Bike to the Saturday market', '', '2026-10-12', '', 'daily/2026-10-12.md'],
        ['Learn Hugo render hooks for images', '', '2026-09-02', '', 'inbox.md'] ] } ] },
  ];
  const ideaRow = ([text, pri, iso, state, file]) => `<div class="item idea-row x${state === 'snooze' ? ' snoozed' : ''}"><span class="ring"></span><span class="txt"><span class="it">${text}</span>`
    + (pri ? ` <span class="tag ${pri}">#${pri}</span>` : '') + (state === 'snooze' ? ' <span class="tag snooze">#snooze</span>' : '')
    + `<span class="meta">${file ? `${file} · ` : ''}${when(iso)}</span>`
    + `<span class="more"><span class="acts"><span class="tiers">${P.map(p => `<button class="${p}${p === pri ? ' on' : ''}" title="Set #${p}">${p}</button>`).join('')}</span>`
    + `<span class="do"><button data-snooze>${state === 'snooze' ? 'Unsnooze' : 'Snooze'}</button><button data-letgo>Let Go</button><button data-task>Make a Task</button></span></span></span></span></div>`;
  const ideaGroup = g => `<div class="proj" data-group="${g.group}"><header>`
    + (g.tag ? `<span class="tag cat">${g.group}</span>` : `${g.health ? `<span class="health" style="background:var(--${g.health})"></span>` : ''}<span class="name${g.health ? '' : ' vault'}">${g.group}</span>`)
    + `</header>${g.secs.map(s => `<div class="sec">${s.h ? `<h4 data-src="${s.src}">${s.h} <button class="go" title="Open ${s.src}" aria-label="Open ${s.src}">→</button></h4>` : ''}${s.items.map(ideaRow).join('')}</div>`).join('')}</div>`;
  for (const el of document.querySelectorAll('[data-ideas]')) {
    el.append(headFor('Ideas', 'All ideas'), focus0.cloneNode(true));
    el.insertAdjacentHTML('beforeend', ideas.map(ideaGroup).join(''));
    const rows = el.querySelectorAll('.idea-row');
    if (el.dataset.ideas === 'open') rows[0].classList.add('open-demo');
    if (el.dataset.ideas === 'after') { rows[1].classList.add('tasked'); rows[2].classList.add('gone'); }
  }
  document.addEventListener('click', e => {
    const it = e.target.closest('.idea-row'); if (!it) return;
    const b = e.target.closest('.ring, .tiers button, .acts .do button'); if (!b) return;
    e.stopImmediatePropagation();
    const txt = it.querySelector('.txt');
    if (b.matches('.ring')) { if (it.classList.contains('tasked')) it.classList.toggle('done'); return; }
    if (b.closest('.tiers')) {
      const p = P.find(t => b.classList.contains(t));
      let tag = txt.querySelector(':scope > .tag:not(.snooze)');
      if (tag && tag.classList.contains(p)) tag.remove();
      else {
        if (!tag) { tag = document.createElement('span'); txt.querySelector('.it').after(' ', tag); }
        tag.className = `tag ${p}`; tag.textContent = `#${p}`;
      }
      it.querySelectorAll('.tiers button').forEach(o => o.classList.toggle('on', !!txt.querySelector(`:scope > .tag.${P.find(t => o.classList.contains(t))}`)));
      return;
    }
    if (b.hasAttribute('data-snooze')) {
      const on = it.classList.toggle('snoozed');
      const chip = txt.querySelector(':scope > .tag.snooze');
      if (on && !chip) txt.querySelector('.meta').insertAdjacentHTML('beforebegin', ' <span class="tag snooze">#snooze</span>');
      if (!on && chip) chip.remove();
      b.textContent = on ? 'Unsnooze' : 'Snooze';
    }
    else if (b.hasAttribute('data-letgo')) it.classList.add('gone');
    else if (b.hasAttribute('data-task')) it.classList.add('tasked');
    it.classList.remove('open');
  }, true);

  // ----- Projects: busiest first; a row opens to what changed since you last looked -----
  const projects = [
    { name:'warped-space-command', root:'~/projects', health:'moss', trail:[1,2,4,3,6,9,12,14], phase:['Phase 3 · Core', 4, 8], news:true, since:'2026-10-08',
      done:['Fixture corpus from warped-command tests', 'Tag extraction skips code blocks', 'Anchor cascade for moved lines'], doneMore:3,
      fresh:['Persist FSEvents IDs per root', 'Skip evicted iCloud placeholders'], freshMore:1, flag:['amber', 'README.md may be out of date'] },
    { name:'recipes', root:'~/notes', health:'moss', trail:[3,5,2,6,4,5,7,6], last:'2026-10-15', news:true, since:'2026-10-01',
      done:['Weeknight dal, tested twice', 'Brown butter, three ways'], fresh:['Cornmeal-breaded chicken patty'] },
    { name:'warpedvisions.org', root:'~/projects', health:'amber', trail:[2,1,3,2,4,3,2,5], last:'2026-10-12', news:false, since:'2026-10-14', flag:['amber', 'README.md may be out of date'] },
    { name:'eat.warpedvisions.org', root:'~/projects', health:'moss', trail:[1,0,2,3,1,2,4,3], last:'2026-10-10', news:true, since:'2026-09-28',
      fresh:[['One-pan cheesy pasta', 'draft'], ['Smoked paprika chickpeas', 'draft']] },
    { name:'warped-command', root:'~/projects', health:'amber', trail:[12,9,7,4,2,1,0,0], phase:['Phase 6 · Release', 9, 9], news:false, since:'2026-09-30', flag:['amber', 'Quiet for 3 weeks'] },
    { name:'dotfiles', root:'~/projects', health:'moss', trail:[0,0,1,0,0,0,0,1], last:'2026-10-13', news:false, since:'2026-10-13' },
  ];
  const short = iso => { const d = new Date(iso + 'T12:00'); return `<span class="date" data-alt="${relOf(d)}">${M[d.getMonth()]} ${nth(d.getDate())}</span>`; };
  const ri = x => { const [t, k] = Array.isArray(x) ? x : [x]; return `<span class="ri">${k === 'draft' ? '<span class="mark draft"></span>' : '<span class="box"></span>'}${t}</span>`; };
  const prowMore = p => {
    if (!p.news) return `<span class="since">Nothing new since ${short(p.since)}</span>`
      + (p.flag ? `<span class="rh"><span class="health" style="background:var(--${p.flag[0]})"></span>${p.flag[1]}</span>` : '')
      + `<span class="do"><button>Open Project</button></span>`;
    return `<span class="since">Since ${short(p.since)}</span>`
      + (p.done ? `<span class="rv"><span class="lbl">Done</span>${p.done.map(t => `<span class="ri done"><span class="box"></span>${t}</span>`).join('')}${p.doneMore ? `<button class="more-n">${p.doneMore} more</button>` : ''}</span>` : '')
      + (p.fresh ? `<span class="rv"><span class="lbl">New</span>${p.fresh.map(ri).join('')}${p.freshMore ? `<button class="more-n">${p.freshMore} more</button>` : ''}</span>` : '')
      + (p.flag ? `<span class="rh"><span class="health" style="background:var(--${p.flag[0]})"></span>${p.flag[1]}</span>` : '')
      + `<span class="do"><button>Open Project</button><button data-read>Review Complete</button></span>`;
  };
  const tmax = Math.max(...projects.flatMap(p => p.trail));
  const trail = t => `<span class="trail" title="Activity, last 8 weeks">${t.map(v => `<i${v ? '' : ' class="z"'} style="height:${v ? 3 + Math.round(v / tmax * 11) : 2}px"></i>`).join('')}</span>`;
  const prow = p => `<div class="prow x${p.news ? ' news' : ''}" data-root="${p.root}"><span class="health" style="background:var(--${p.health})"></span>`
    + `<span class="pmain"><span class="pname" title="Open project">${p.name}</span><span class="pmeta">`
    + (p.phase ? `${p.phase[0]}<span class="bar"><i style="--w:${p.phase[1] / p.phase[2] * 100}%"></i></span>${p.phase[1]} / ${p.phase[2]}` : `<span>Active ${when(p.last)}</span>`)
    + `</span></span>${trail(p.trail)}<span class="more">${prowMore(p)}</span></div>`;
  for (const el of document.querySelectorAll('[data-projects]')) {
    el.append(headFor('Projects', 'All projects'), focus0.cloneNode(true));
    el.insertAdjacentHTML('beforeend', `<div class="card plist">${projects.map(prow).join('')}</div>`
      + `<div class="suggest x"><p><b>essays/winter-book</b> looks like a project<span class="more">Found PLAN.md and 12 chapter-numbered files<span class="do"><button>Not Now</button><button>Treat as Project</button></span></span></p></div>`);
    if (el.dataset.projects === 'open') el.querySelector('.prow').classList.add('open-demo');
  }
  document.addEventListener('click', e => {
    const r = e.target.closest('.prow'); if (!r) return;
    const b = e.target.closest('[data-read], .pname, .more-n'); if (!b) return;
    e.stopImmediatePropagation();
    if (b.hasAttribute('data-read')) {
      r.classList.remove('news', 'open');
      r.querySelector('.more').innerHTML = `<span class="since">Nothing new since <span class="date" data-alt="Oct 15th">today</span></span><span class="do"><button>Open Project</button></span>`;
    } else document.getElementById('project-detail')?.scrollIntoView();
  }, true);

  // ----- Welcome window: folders, what was found, a key away -----
  // A long first scan has three variants to compare (data-variant): A, one step per folder; B, a summary that
  // leaves the choices to the panel; C, one folder open at a time.
  const ALL = ['~/projects', '~/notes', '~/iCloud Drive/Writing'];
  const LONG = [...ALL, '~/work', '~/Documents/Books'];
  const found = { '~/projects':'36 projects, 2 Hugo sites', '~/notes':'Obsidian vault, 84 tagged lines', '~/iCloud Drive/Writing':'12 files, 3 not downloaded', '~/work':'58 projects, 7 Hugo sites', '~/Documents/Books':'4 projects' };
  const SITES = { '~/projects':['warpedvisions.org', 'eat.warpedvisions.org'], '~/work':['space-command.ca', 'docs.not-a-chef.ca', 'brucealderson.ca', 'notes.warped.ca', 'talks.warped.ca', 'kitchen-log', 'old-blog-2014'] };
  const SUGGEST = { '~/projects':[['essays/winter-book', 'PLAN.md and 12 chapter-numbered files']], '~/work':[['clients/acme-site', 'a PLAN.md'], ['talks/2025', '9 chapter-numbered files']], '~/Documents/Books':[['cookbook', 'a PLAN.md'], ['novel-draft', '31 chapter-numbered files']] };
  const VAULT = '~/notes';
  const dots = (n, of) => `<div class="steps" role="img" aria-label="Step ${n + 1} of ${of}">${Array.from({ length: of }, (_, i) => `<i${i === n ? ' class="on"' : ''}></i>`).join('')}</div>`;
  const tg = (on, k) => `<button class="tg" role="switch" aria-checked="${!!on}" data-k="${k}"></button>`;
  const pages = s => s.variant === 'E' ? ['folders', 'defaults', 'count', 'key']
    : ['folders', ...(s.long && s.variant === 'A' ? [...s.folders.map(f => 'in:' + f), 'try'] : ['found']), 'key'];
  const PROJECTS = { '~/projects':36, '~/notes':1, '~/iCloud Drive/Writing':1, '~/work':58, '~/Documents/Books':4 };
  const total = s => s.folders.reduce((n, f) => n + (PROJECTS[f] || 0), 0);
  const settingsNote = s => s.settings ? `<p class="tour-done">Settings › Folders opened beside this window.</p>` : '';
  const siteRows = (s, list) => list.map(h => `<div class="wrow"><span class="lab"><span class="wmono">${h}</span>${s.sites[h] ? '<span class="ctx">Preview asks for a small helper the first time.</span>' : ''}</span>${tg(s.sites[h], h)}</div>`).join('');
  const sgRows = (s, f) => (SUGGEST[f] || []).filter(([p]) => !s.done[p]).map(([p, why]) => `<div class="wrow"><span class="lab"><span class="wmono">${p}</span><span class="meta">Looks like a project: ${why}</span></span><span class="do sm"><button data-sg="${p}">Not Now</button><button data-sg="${p}">Treat as Project</button></span></div>`).join('');
  const vaultRow = f => f === VAULT ? `<span class="ctx">Open notes at their line with Space Command for Obsidian. <button class="lnk">Get Plugin…</button></span>` : '';
  const folderRow = f => `<div class="wrow"><span class="lab"><span class="wmono">${f}</span><span class="meta">${found[f]}</span>${vaultRow(f)}</span></div>`;
  const clip = `<p class="wnote"><b>Clipboard</b> The Clipboard tab reads what you copy only while the panel is open. Settings can keep copies while it's closed.</p>`;
  const tour = s => s.tour === 'ask' ? `<div class="suggest tour"><p><b>Add a tour?</b> A small project with a few tasks to try things on${s.folders.some(f => SITES[f]) ? ', and your Hugo site' : ''}. Once they're done, it offers to remove itself.</p><button class="to" title="Choose a folder">${s.tourDir}/Space Command Tour/</button><span class="do"><button data-tour-no>Not Now</button><button data-tour>Add Tour</button></span></div>`
    : s.tour === 'added' ? `<p class="tour-done">Added <span class="wmono">${s.tourDir}/Space Command Tour/</span></p>` : '';
  const found2 = s => {
    if (!s.long) return `<div class="card wl">${s.folders.map(folderRow).join('')}</div>`
      + (s.folders.includes('~/projects') ? `<span class="lbl">Show posts for</span><div class="card wl">${siteRows(s, SITES['~/projects'])}</div>` : '')
      + (s.folders.includes('~/projects') && !s.done['essays/winter-book'] ? `<div class="suggest x"><p><b>essays/winter-book</b> looks like a project<span class="more">Found PLAN.md and 12 chapter-numbered files<span class="do"><button data-sg="essays/winter-book">Not Now</button><button data-sg="essays/winter-book">Treat as Project</button></span></span></p></div>` : '');
    const sites = s.folders.reduce((n, f) => n + (SITES[f] || []).length, 0), sg = s.folders.reduce((n, f) => n + (SUGGEST[f] || []).length, 0);
    if (s.variant === 'D') return `<div class="card wl">${s.folders.map(folderRow).join('')}</div>`
      + `<div class="card wl"><div class="wrow"><span class="lab">Show posts for Hugo sites (${sites})<span class="meta">Each site can be turned off on the Posts tab.</span></span>${tg(s.allSites, 'allSites')}</div>`
      + `<div class="wrow"><span class="lab">Suggest projects (${sg})<span class="meta">Folders that look like projects, on the All projects board.</span></span>${tg(s.allSuggest, 'allSuggest')}</div>`
      + `<div class="wrow"><span class="lab">All ${total(s)} projects included</span><button class="lnk" data-open-settings>Choose…</button></div></div>` + settingsNote(s);
    if (s.variant === 'B') return `<div class="card wl">${s.folders.map(folderRow).join('')}</div>`
      + `<div class="card wl"><div class="wrow"><span class="lab">${sites} Hugo sites<span class="meta">Turn on the ones you post to from the Posts tab.</span></span></div><div class="wrow"><span class="lab">${sg} folders look like projects<span class="meta">They wait on the All projects board, for when you like.</span></span></div></div>`;
    // C: one folder open at a time.
    return `<div class="card wl acc">${s.folders.map(f => { const open = s.open === f, extra = (SITES[f] || []).length + (SUGGEST[f] || []).length;
      return `<div class="wrow${extra ? ' tap' : ''}" ${extra ? `data-open="${f}"` : ''}><span class="lab"><span class="wmono">${f}</span><span class="meta">${found[f]}${extra && !open ? ` · ${extra} to look at` : ''}</span>${vaultRow(f)}</span>${extra ? `<span class="chev">${open ? '▾' : '▸'}</span>` : ''}</div>`
        + (open ? `<div class="sub-rows">${siteRows(s, SITES[f] || [])}${sgRows(s, f)}</div>` : ''); }).join('')}</div>`;
  };
  const welcome = (el, n) => {
    const s = el._s, list = pages(s), page = list[n]; el._n = n;
    const back = '<button data-back>Back</button>', next = '<button data-next>Continue</button>';
    if (page === 'folders') el.innerHTML = dots(n, list.length)
      + `<img class="badge big" src="favicon.svg" alt="␣⌘">`
      + `<h3>Choose the folders you work in</h3><p class="sub">Code, notes, and blogs. Space Command finds the projects, tasks, and ideas already in them.</p>`
      + `<p class="nest">Pick a parent like <span class="wmono">~/projects</span>: each repo, vault, and site in it becomes its own project, at any depth, so a repo inside another shows under it. Folders that only look like projects are suggested, never added.</p>`
      + `<div class="drop">${s.folders.map(f => `<span class="f">${f}<button data-rm="${f}" title="Remove">−</button></span>`).join('')}<span>${s.folders.length ? 'Drop more here' : 'Drop folders here'}</span></div>`
      + `<p class="privacy">Read on this Mac. Nothing is written until you ask.</p>`
      + `<span class="do">${s.folders.length ? '<button data-choose>Add Folder…</button>' + next : '<button data-choose>Choose Folders…</button>'}</span>`;
    if (page === 'found') el.innerHTML = dots(n, list.length) + `<h3>Here's what we found</h3>` + found2(s) + clip + tour(s) + `<span class="do">${back}${next}</span>`;
    if (page.startsWith('in:')) { const f = page.slice(3), i = s.folders.indexOf(f);
      el.innerHTML = dots(n, list.length) + `<h3>Here's what we found</h3><p class="sub"><span class="wmono">${f}</span> · folder ${i + 1} of ${s.folders.length}</p>`
        + `<div class="card wl">${folderRow(f)}</div>`
        + ((SITES[f] || []).length ? `<span class="lbl">Show posts for</span><div class="card wl${SITES[f].length > 4 ? ' cap' : ''}">${siteRows(s, SITES[f])}</div>` : '')
        + (sgRows(s, f) ? `<span class="lbl">Suggestions</span><div class="card wl">${sgRows(s, f)}</div>` : '')
        + (!(SITES[f] || []).length && !(SUGGEST[f] || []).length ? '<p class="nest">Nothing to decide here.</p>' : '')
        + `<span class="do">${back}<button data-next>${i + 1 < s.folders.length ? 'Next Folder' : 'Continue'}</button></span>`; }
    if (page === 'defaults') el.innerHTML = dots(n, list.length) + `<h3>How should it read them?</h3><p class="sub">Defaults for everything it finds. Each one can be changed later, per project, in Settings.</p>`
      + `<div class="card wl"><div class="wrow"><span class="lab">Show posts for Hugo sites<span class="meta">Drafts and posts on the Posts tab.</span></span>${tg(s.allSites, 'allSites')}</div>`
      + `<div class="wrow"><span class="lab">Suggest folders that look like projects<span class="meta">A PLAN.md or numbered chapters; you say yes to each.</span></span>${tg(s.allSuggest, 'allSuggest')}</div>`
      + `<div class="wrow"><span class="lab">Treat Hugo sites inside a project as projects<span class="meta">A repo's docs/ site, say.</span></span>${tg(s.microsites, 'microsites')}</div></div>`
      + clip + `<span class="do">${back}<button data-next>Scan Folders</button></span>`;
    if (page === 'count') { const t = total(s), lot = t > 40;
      el.innerHTML = dots(n, list.length) + `<h3>${lot ? "That's a lot of projects" : `Found ${t} projects`}</h3>`
        + `<p class="sub">${lot ? `${t} projects across ${s.folders.length} folders, with ${s.folders.reduce((k, f) => k + (SITES[f] || []).length, 0)} Hugo sites. Space Command handles that fine, but the lists will be long.` : 'Ready when you are.'}</p>`
        + `<div class="card wl">${s.folders.map(f => `<div class="wrow"><span class="lab"><span class="wmono">${f}</span></span><span class="meta">${PROJECTS[f]} ${PROJECTS[f] === 1 ? 'project' : 'projects'}</span></div>`).join('')}</div>`
        + (lot ? `<p class="nest">To leave some out, review them in Settings › Folders, where each folder lists what it ignores. Quiet Mode also folds away projects with no recent activity.</p>` : '')
        + tour(s) + settingsNote(s)
        + `<span class="do">${lot ? '<button data-open-settings>Review in Settings…</button>' : ''}${back}<button data-next>${lot ? 'Proceed' : 'Continue'}</button></span>`; }
    if (page === 'try') el.innerHTML = dots(n, list.length) + `<h3>Try it out</h3>` + clip + tour(s) + `<span class="do">${back}${next}</span>`;
    if (page === 'key') el.innerHTML = dots(n, list.length) + `<h3>Keep it a key away</h3><p class="sub">A shortcut opens the panel from anywhere. ␣⌘ in the menu bar always works too.</p>`
      + `<div class="card wl"><div class="wrow"><span class="lab">Show the panel</span><span class="recw">${s.key ? '' : '<button class="sug">Use ⌃⌥Space</button>'}<button class="rec${s.key ? ' set' : ''}">${s.key ? '⌃⌥Space' : 'Record Shortcut'}</button></span></div>`
      + `<div class="wrow"><span class="lab">Menu bar icon</span><span class="seg">${['Monochrome', 'Colour', 'Hidden'].map(m => `<button data-icon="${m}" aria-pressed="${s.icon === m}"${m === 'Hidden' && !s.key && !s.dock ? ' disabled title="Needs a shortcut or the Dock"' : ''}>${m}</button>`).join('')}</span></div>`
      + `<div class="wrow"><span class="lab">Show in Dock and app switcher</span>${tg(s.dock, 'dock')}</div>`
      + `<div class="wrow"><span class="lab">Open at login</span>${tg(s.login, 'login')}</div></div>`
      + `<span class="do">${back}<button data-done>Open Space Command</button></span>`;
  };
  for (const el of document.querySelectorAll('[data-welcome]')) {
    const n = +el.dataset.welcome, long = el.hasAttribute('data-long'), variant = el.dataset.variant || '';
    el._s = { folders: long ? [...LONG] : n > 1 ? ALL.slice(0, 2) : [], sites: {}, done: {}, tour: 'ask', tourDir: '~/notes', key: false, login: false, dock: false, icon: 'Monochrome', long, variant, open: '~/work', allSites: true, allSuggest: true, microsites: false, settings: false };
    welcome(el, variant === 'A' ? pages(el._s).indexOf('in:~/work') : variant === 'E' ? +(el.dataset.page || 1) : n === 3 ? pages(el._s).length - 1 : n - 1);
  }
  document.addEventListener('click', e => {
    const el = e.target.closest('.welcome'); if (!el) return;
    const b = e.target.closest('button, [data-open]'); if (!b) return;
    e.stopImmediatePropagation();
    const s = el._s, last = pages(s).length - 1;
    if (b.hasAttribute('data-choose')) { const f = ALL.find(x => !s.folders.includes(x)); if (f) s.folders.push(f); }
    else if (b.dataset.rm) s.folders = s.folders.filter(x => x !== b.dataset.rm);
    else if (b.hasAttribute('data-next')) return welcome(el, Math.min(el._n + 1, last));
    else if (b.hasAttribute('data-back')) return welcome(el, el._n - 1);
    else if (b.matches('.tg')) { const k = b.dataset.k; if (['login', 'dock', 'allSites', 'allSuggest', 'microsites'].includes(k)) s[k] = !s[k]; else s.sites[k] = !s.sites[k]; }
    else if (b.hasAttribute('data-open-settings')) s.settings = true;
    else if (b.dataset.sg) s.done[b.dataset.sg] = true;
    else if (b.dataset.open) s.open = s.open === b.dataset.open ? '' : b.dataset.open;
    else if (b.dataset.icon) s.icon = b.dataset.icon;
    else if (b.hasAttribute('data-tour')) s.tour = 'added';
    else if (b.hasAttribute('data-tour-no')) s.tour = 'no';
    else if (b.matches('.to')) s.tourDir = s.folders[(s.folders.indexOf(s.tourDir) + 1) % s.folders.length];
    else if (b.matches('.sug')) s.key = true;
    else if (b.hasAttribute('data-done')) { b.textContent = 'Opening…'; setTimeout(() => b.textContent = 'Open Space Command', 1200); return; }
    welcome(el, el._n);
  }, true);
}
  const pt = document.getElementById('posts-top'), ps = document.getElementById('posts'), pc = document.getElementById('compose');
  for (const el of document.querySelectorAll('[data-posts]')) { el.append(pt.content.cloneNode(true)); el.append(ps.content.cloneNode(true)); }
  for (const el of document.querySelectorAll('[data-compose]')) { el.append(pt.content.cloneNode(true)); el.append(pc.content.cloneNode(true)); }
  const pdt = document.getElementById('post-detail');
  for (const el of document.querySelectorAll('[data-post-detail]')) el.append(pdt.content.cloneNode(true));
  const si = document.getElementById('site-info');
  for (const el of document.querySelectorAll('[data-site-info]')) el.append(si.content.cloneNode(true));
  // Composer: each section has its own habit; clicking the path flips it for this post only.
  const habit = { posts: true, notes: false };
  for (const c of document.querySelectorAll('[data-compose]')) {
    let section = 'posts', bundle = habit.posts;
    const path = c.querySelector('.path');
    const render = () => path.textContent = `content/${section}/sidebars-revisited${bundle ? '/index.md' : '.md'}`;
    const form = [...c.querySelectorAll('.form-seg button')];
    const sync = () => { form.forEach(o => o.setAttribute('aria-pressed', (o.textContent === 'Folder') === bundle)); render(); };
    form.forEach(b => b.addEventListener('click', () => { bundle = b.textContent === 'Folder'; sync(); }));
    c.querySelectorAll('.sec-seg button').forEach(b => b.addEventListener('click', () => {
      c.querySelectorAll('.sec-seg button').forEach(o => o.setAttribute('aria-pressed', o === b));
      section = b.textContent; bundle = habit[section]; sync();
    }));
  }
  // Item actions: box completes, tier strip sets priority, Snooze/Focus act on the row.
  const tiers = ['p0','p1','p2','p3','p4'];
  const panelTop = document.getElementById('panel').content.querySelector('.top');
  const actFocus = 'Scaffold the Xcode project and FSEvents watcher';
  for (const el of document.querySelectorAll('[data-act]')) el.append(panelTop.cloneNode(true), document.getElementById('act').content.cloneNode(true));
  for (const el of document.querySelectorAll('[data-refused]')) el.append(panelTop.cloneNode(true), document.getElementById('refused').content.cloneNode(true));
  for (const el of document.querySelectorAll('[data-recover]')) el.append(panelTop.cloneNode(true), document.getElementById('recover').content.cloneNode(true));
  const tagOf = it => it.querySelector(':scope > .txt > .tag');
  const tierOf = it => { const t = tagOf(it); return t && tiers.find(p => t.classList.contains(p)); };
  const syncTiers = it => it.querySelectorAll('.tiers button').forEach(b => b.classList.toggle('on', b.classList.contains(tierOf(it))));
  const progress = sc => {
    const n = 3 + sc.querySelectorAll('.item.act.done').length;
    sc.querySelector('.pn').textContent = `${n} / 9`;
    sc.querySelector('.progress .bar i').style.width = `${n / 9 * 100}%`;
  };
  for (const it of document.querySelectorAll('.item.act')) {
    const more = document.createElement('span');
    more.className = 'more';
    more.innerHTML = `<span class="acts"><span class="tiers">${tiers.map(p => `<button class="${p}" title="Set #${p}">${p}</button>`).join('')}</span><span class="do"><button data-snooze>Snooze</button><button data-focus>Focus</button></span></span>`
      + `<span class="confirm"><span class="ctx">Replaces “${actFocus}”</span><span class="do"><button data-cancel>Cancel</button><button data-move>Move Focus</button></span></span>`;
    it.querySelector('.txt').append(more);
    syncTiers(it);
  }
  document.querySelectorAll('[data-act]').forEach(progress);
  const confirmDemo = document.querySelector('[data-act="confirm"] .item.act.x');
  confirmDemo?.classList.add('open', 'confirming');
  const setTier = (it, p) => {
    let tag = tagOf(it);
    if (tierOf(it) === p) tag.remove();
    else {
      if (!tag) { tag = document.createElement('span'); it.querySelector('.txt').insertBefore(tag, it.querySelector('.txt > .more')); }
      tag.className = `tag ${p}`; tag.textContent = `#${p}`;
    }
    syncTiers(it);
  };
  const leave = it => { it.classList.add('leaving'); setTimeout(() => it.remove(), 250); };
  document.addEventListener('click', e => {
    const it = e.target.closest('.item.act');
    const b = it && e.target.closest('.box, .tiers button, .acts button, .confirm button');
    if (!b) return;
    e.stopImmediatePropagation();
    if (b.matches('.box')) { it.classList.toggle('done'); progress(it.closest('.sc')); }
    else if (b.closest('.tiers')) setTier(it, tiers.find(p => b.classList.contains(p)));
    else if (b.hasAttribute('data-snooze')) leave(it);
    else if (b.hasAttribute('data-focus')) it.classList.add('confirming');
    else if (b.hasAttribute('data-cancel')) it.classList.remove('confirming');
    else if (b.hasAttribute('data-move')) { it.closest('.sc').querySelector('.focus .t').textContent = it.querySelector('.txt').firstChild.textContent.trim(); leave(it); }
  }, true);

  // Focus prompt: Later puts the card away; Select a #todo picks the next task clicked; Esc cancels.
  const askCard = () => {
    const c = document.createElement('div');
    c.className = 'focus ask';
    c.innerHTML = '<span class="k">Focus</span><span class="t">What is your focus today?</span><span class="do"><button data-later>Later</button><button data-select>Select a #todo</button></span>';
    return c;
  };
  const startPick = sc => {
    sc.classList.add('picking');
    const c = sc.querySelector('.focus.ask');
    c.querySelector('.t').textContent = 'Click a task to make it the focus';
    c.querySelector('.do').innerHTML = '<button data-unpick>Cancel</button>';
  };
  const stopPick = sc => { sc.classList.remove('picking'); sc.querySelector('.focus.ask').replaceWith(askCard()); };
  for (const el of document.querySelectorAll('[data-prompt]')) {
    el.append(panelTop.cloneNode(true), document.getElementById('act').content.cloneNode(true));
    el.querySelector('.focus').replaceWith(askCard());
    el.querySelectorAll('.item.act').forEach(it => it.classList.remove('x', 'open-demo'));
    el.querySelectorAll('.item.act .more').forEach(m => m.remove());
    progress(el);
    if (el.dataset.prompt === 'picking') startPick(el);
  }
  window.addEventListener('click', e => {
    const sc = e.target.closest('[data-prompt]');
    if (!sc) return;
    const b = e.target.closest('.focus.ask button');
    const it = e.target.closest('.item');
    if (b) {
      e.stopImmediatePropagation();
      if (b.hasAttribute('data-later')) { const c = sc.querySelector('.focus'); c.classList.add('leaving'); setTimeout(() => c.remove(), 250); }
      else if (b.hasAttribute('data-select')) startPick(sc);
      else if (b.hasAttribute('data-unpick')) stopPick(sc);
    } else if (it && sc.classList.contains('picking') && !e.target.closest('.box')) {
      e.stopImmediatePropagation();
      sc.classList.remove('picking');
      const c = document.createElement('div');
      c.className = 'focus x';
      c.innerHTML = '<span class="k">Focus</span><span class="t"></span>';
      c.querySelector('.t').textContent = it.querySelector('.txt').firstChild.textContent.trim();
      sc.querySelector('.focus.ask').replaceWith(c);
      leave(it);
    }
  }, true);
  document.addEventListener('keydown', e => {
    if (e.key === 'Escape') document.querySelectorAll('[data-prompt].picking').forEach(stopPick);
  });

  // Settings: native tabs, each a few grouped rows.
  const chev = '<svg viewBox="0 0 8 12"><path d="M1.5 4.5L4 2l2.5 2.5M1.5 7.5L4 10l2.5-2.5"/></svg>';
  const pu = v => `<span class="pu">${v}${chev}</span>`;
  const tg = on => `<button class="tg" role="switch" aria-checked="${on}"></button>`;
  const btn = v => `<button class="btn">${v}</button>`;
  const mono = v => `<span class="wmono">${v}</span>`;
  const row = (lab, ctl = '', sub = '', cls = '') => `<div class="row ${cls}"><span class="lab">${lab}${sub ? `<span class="sub${sub.startsWith('!') ? ' warn' : ''}">${sub.replace(/^!/, '')}</span>` : ''}</span>${ctl}</div>`;
  const grp = (title, rows, note = '') => `<div class="grp">${title ? `<h6>${title}</h6>` : ''}<div class="rows">${rows.join('')}</div>${note ? `<p class="note">${note}</p>` : ''}</div>`;
  const pm = '<div class="pm"><button title="Add">+</button><button title="Remove">−</button></div>';
  const rec = sug => `<span class="recw">${sug ? `<button class="sug">Use ${sug}</button>` : ''}<button class="rec">Record Shortcut</button></span>`;
  const tabs = {
    general: ['General', '<circle cx="8" cy="8" r="2.3"/><path d="M8 1.8v2M8 12.2v2M1.8 8h2M12.2 8h2M3.6 3.6L5 5M11 11l1.4 1.4M3.6 12.4L5 11M11 5l1.4-1.4"/>',
      grp('', [row('Launch at login', tg(true)), row('Menu bar dot for #p0', tg(true)), row('Appearance', pu('System'))])
      + grp('Dates', [row('Format', pu('Sep 4th, 2026')), row('Relative dates', pu('Within 30 days'))])
      + grp('Health', [row('Stale after', pu('30 days without activity')), row('Docs may be out of date', pu('After 30 days of activity'))])
      + grp('Notifications', [row('New #p0 items', tg(false)), row('Docs that may be out of date', tg(false)), row('Project suggestions', tg(false))])
      + grp('Updates', [row('Check for updates automatically', tg(true)), row('Version 0.1.0 (1)', btn('Check Now'))], 'Signed updates from space-command.ca.')],
    folders: ['Folders', '<path d="M1.8 4.2h4.4l1.4 1.6h6.6v7.6H1.8z"/>',
      grp('Watched folders', [row(mono('~/projects'), '<button class="cfg">.spacecommand.toml</button>', '38 projects · 3 symlinked folders not followed', 'fold sel'),
        row(mono('~/notes'), '', 'Obsidian vault', 'fold'),
        row(mono('~/iCloud Drive/Writing'), '', '!12 files not downloaded', 'fold'), pm])
      + '<div data-ignores></div>'],
    openin: ['Open In', '<path d="M9 2.5h4.5V7M13.5 2.5L7.5 8.5M11.5 9.5v4h-9v-9h4"/>',
      grp('', [row('Code editor', `<span class="inf">Detected</span>${pu('Zed')}`), row('Markdown editor', pu('iA Writer')), row('Vault Markdown opens in Obsidian', tg(true))])
      + grp('Project overrides', [row(mono('warped-space-command'), '<span class="dimv">Xcode</span>'), row(mono('recipes'), '<span class="dimv">Obsidian</span>'), pm], 'Set from a project’s ⓘ.')],
    tasks: ['Tasks', '<rect x="2" y="2" width="12" height="12" rx="3"/><path d="M5 8.2l2 2 4-4.4"/>',
      grp('Task files', [row(mono('PLAN.md'), pu('plan') + tg(true)), row(mono('TODO.md'), pu('checkbox-list') + tg(true)), row(mono('BUGS.md'), pu('header-report') + tg(true)), row(mono('IDEAS.md'), pu('tagged-lines') + tg(false)), pm])
      + grp('From .spacecommand.toml', [row(mono('notes/*.txt'), '<span class="dimv">pattern</span>', '~/notes')])
      + grp('Tray', [row('Next shows', pu('4 items'))])],
    posts: ['Posts', '<path d="M4 1.8h5.5L12.5 5v9.2H4z"/><path d="M6 8h4.5M6 10.5h4.5"/>',
      grp('Hugo sites', [row(mono('warpedvisions.org'), tg(true)), row(mono('eat.warpedvisions.org'), tg(true)), row(mono('hugo-theme-paper'), tg(false), 'Theme repo')])
      + grp('Defaults', [row('Recent posts', pu('3')), row('New posts', pu('Match each section')), row('Preview', mono('hugo server -D'), 'Runs hugo from your shell’s PATH and opens the post at localhost:1313')], 'A site’s ⓘ can override these.')],
    shortcuts: ['Shortcuts', '<rect x="1.8" y="4" width="12.4" height="8" rx="1.5"/><path d="M4.5 6.8h.5M7.5 6.8h1M10.5 6.8h1M5 9.4h6"/>',
      grp('', [row('Show panel', rec('⌃⌥Space')), row('Show tray popover', rec())])
      + grp('Clipboard', [row('Unwrap', rec()), row('Markdown', rec()), row('Plain', rec()), row('Verbatim', rec()), row('Typography', rec())], 'Each changes the clipboard in place, and is also in the Services menu.')],
    advanced: ['Advanced', '<path d="M2.5 4.5h5M10.5 4.5h3M2.5 11.5h2M7.5 11.5h6"/><circle cx="9" cy="4.5" r="1.5"/><circle cx="6" cy="11.5" r="1.5"/>',
      grp('Ignored in every folder', [row(mono('.*'), '', 'Dot folders'), row(mono('node_modules')), row(mono('.build')), row(mono('DerivedData')), pm])
      + grp('', [row('Honour .gitignore', tg(true))])
      + grp('Hidden', [row('Suggestions', `<span class="dimv">3</span>${btn('Show Again')}`), row('Health checks', `<span class="dimv">2</span>${btn('Show Again')}`), row('Unlinked tags', `<span class="dimv">1</span>${btn('Review')}`)])
      + grp('', [row('Rebuild index', btn('Rebuild'), 'Rescans every folder. Settings and history are kept.')])],
  };
  const ignores = {
    '~/projects': grp('Ignored in ~/projects', [row(mono('vendor')), row(mono('archive')), row('3 submodules', '<button class="sug">Ignore</button>', 'Found in .gitmodules'), pm], 'Saved in ~/projects/.spacecommand.toml.'),
    '~/notes': grp('Ignored in ~/notes', [row(mono('templates')), pm], 'Adding one creates ~/notes/.spacecommand.toml.'),
    '~/iCloud Drive/Writing': grp('Ignored in ~/iCloud Drive/Writing', [pm], 'Adding one creates a .spacecommand.toml there.'),
  };
  const showIgnores = win => {
    const slot = win.querySelector('[data-ignores]'), sel = win.querySelector('.row.fold.sel .wmono');
    if (slot && sel) slot.innerHTML = ignores[sel.textContent];
  };
  // Preview deck: ▶ starts (a quick pulse while hugo comes up), ■ stops.
  const deckIcons = { play: '<svg viewBox="0 0 10 10"><path d="M2 1l7 4-7 4z"/></svg>', stop: '<svg viewBox="0 0 10 10"><rect x="1.5" y="1.5" width="7" height="7" rx="1"/></svg>' };
  const setDeck = (d, on) => {
    if (on) d.dataset.on = on; else delete d.dataset.on;
    d.innerHTML = (on ? `<span class="port"><i></i>${on === 'true' ? '<button title="Open the preview">:1313</button>' : 'starting'}</span>` : '')
      + `<button class="pp" title="${on ? 'Stop' : 'Start'} preview">${on ? deckIcons.stop : deckIcons.play}</button>`;
  };
  document.addEventListener('click', e => {
    const b = e.target.closest('.deck .pp'); if (!b) return;
    e.stopPropagation();
    const d = b.closest('.deck');
    if (d.dataset.on) return setDeck(d, null);
    setDeck(d, 'starting');
    setTimeout(() => d.dataset.on === 'starting' && setDeck(d, 'true'), 1200);
  }, true);
  for (const win of document.querySelectorAll('[data-settings]')) {
    win.innerHTML = `<div class="win-chrome"><div class="win-bar"><span class="lights"><i></i><i></i><i></i></span><span class="win-title"></span><span></span></div>`
      + `<div class="wtabs" role="tablist">${Object.entries(tabs).map(([k, [name, svg]]) => `<button role="tab" data-tab="${k}"><svg viewBox="0 0 16 16">${svg}</svg>${name}</button>`).join('')}</div></div><div class="form"></div>`;
    const show = k => {
      win.querySelectorAll('.wtabs button').forEach(b => b.setAttribute('aria-selected', b.dataset.tab === k));
      win.querySelector('.win-title').textContent = tabs[k][0];
      win.querySelector('.form').innerHTML = tabs[k][2];
      showIgnores(win);
    };
    show(win.dataset.settings);
    win.addEventListener('click', e => {
      const t = e.target.closest('[data-tab]'); if (t) return show(t.dataset.tab);
      const s = e.target.closest('.tg'); if (s) return s.setAttribute('aria-checked', s.getAttribute('aria-checked') !== 'true');
      const f = e.target.closest('.row.fold'); if (f) { win.querySelectorAll('.row.fold').forEach(r => r.classList.toggle('sel', r === f)); return showIgnores(win); }
      const g = e.target.closest('.sug');
      if (g && !g.nextElementSibling) { g.closest('.row').outerHTML = row(mono('submodules (3)'), '', '.gitmodules'); return; }
      if (g) { const r = g.nextElementSibling; r.textContent = g.textContent.replace('Use ', ''); r.classList.add('set'); g.remove(); }
    });
  }

  // About: the app's own window.
  for (const el of document.querySelectorAll('[data-about]')) {
    el.innerHTML = `<img class="badge big" src="favicon.svg" alt="␣⌘"><span class="name">Space Command</span>`
      + `<button class="ver" title="Copy version">Version 0.1.0 (1)</button>`
      + `<p class="tagline"><b>Your projects already live in plain text.</b> Space Command reads your notes, plans, and TODO lists, then shows you the one thing to do next. Nothing leaves your Mac. No account, no server, no tracking.</p>`
      + `<div class="card"><h4>What’s new in 0.1.0</h4><ul><li>Today panel and tray glance</li><li>Projects with health and plans</li><li>Hugo posts: drafts, recent, new posts</li></ul></div>`
      + `<div class="ab-links"><button>Website</button><button>Changelog</button><button>Privacy</button></div>`
      + `<div class="ack x${el.dataset.look === 'light' ? ' open' : ''}">Acknowledgements<span class="more"><span><b>GRDB.swift</b> MIT</span></span></div>`
      + `<span class="copy">© 2026 Bruce Alderson · Built in Canada <span class="flag">🇨🇦</span></span>`;
    const v = el.querySelector('.ver');
    v.addEventListener('click', () => { const t = v.textContent; v.textContent = 'Copied'; setTimeout(() => v.textContent = t, 1200); });
  }

  // Clipboard: recent copies, a suggested transform, before/after, then copy or capture.
  const esc = v => v.replace(/[&<>"]/g, c => ({ '&':'&amp;', '<':'&lt;', '>':'&gt;', '"':'&quot;' })[c]);
  const unwrap = v => {
    const ls = v.split('\n'), ind = Math.min(...ls.filter(l => l.trim()).map(l => l.match(/^ */)[0].length)), out = [];
    for (const l of ls.map(l => l.slice(ind))) {
      if (!l.trim()) out.push('');
      else if (!out.length || out.at(-1) === '' || /^([-*+] |\d+\. |#|```)/.test(l)) out.push(l);
      else out[out.length - 1] += ' ' + l.trim();
    }
    return out.join('\n');
  };
  const fx = {
    'Strip prompts': v => v.replace(/^\$ /gm, ''),
    Unwrap: unwrap,
    Markdown: v => v,
    Plain: v => v.replace(/\*\*(.+?)\*\*/g, '$1').replace(/\[(.+?)\]\(.+?\)/g, '$1').replace(/^#+ /gm, ''),
    Verbatim: v => '```\n' + v.replace(/\s+$/, '') + '\n```',
    Typography: v => v.replace(/--/g, '—').replace(/->/g, '→').replace(/\.\.\./g, '…').replace(/(\w)'(\w)/g, '$1’$2').replace(/"([^"]*)"/g, '“$1”'),
  };
  const clips = [
    { id:'wrap', code:true, ago:['just now','11:24'], hint:'Hard-wrapped Markdown', tf:['Unwrap','Plain','Typography'], on:['Unwrap'],
      text:'  The scanner keeps the **last FSEvents ID** per root, so a\n  restart replays only what changed. A full walk runs on\n  first grant -- or when FSEvents reports lost history.' },
    { id:'art', code:true, ago:['2 min ago','11:22'], hint:'Line art', tf:['Verbatim','Unwrap','Typography'], on:['Verbatim'],
      text:'scan --> cache --> render\n  ^                   |\n  +---- rescan <------+' },
    { id:'shell', code:true, ago:['4 min ago','11:20'], hint:'Shell prompts', tf:['Strip prompts','Verbatim'], on:['Strip prompts'], text:'$ swift build\n$ swift test --filter ParserTests' },
    { id:'rich', rich:true, ago:['12 min ago','11:12'], hint:'Rich text with a link', tf:['Markdown','Plain','Typography'], on:['Markdown'],
      html:'<a>Security-scoped bookmarks</a> let a sandboxed app keep access to the files you chose, across launches.',
      text:'[Security-scoped bookmarks](https://developer.apple.com/documentation/foundation/nsurl) let a sandboxed app keep access to the files you chose, across launches.' },
    { id:'prose', ago:['20 min ago','11:04'], hint:'Straight quotes and dashes', tf:['Typography'], on:['Typography'], text:"Ship 0.2 first -- it's close... then the clipboard tab -> 0.3" },
    { id:'task', ago:['31 min ago','10:53'], tf:[], on:[], text:'Check the clipboard privacy prompt on macOS 26' },
  ];
  const order = ['Strip prompts', 'Unwrap', 'Markdown', 'Plain', 'Typography', 'Verbatim'];
  // Verbatim keeps every space and character, so it can't combine with transforms that change them.
  const clash = { Verbatim: ['Unwrap', 'Plain', 'Typography'], Unwrap: ['Verbatim'], Plain: ['Verbatim'], Typography: ['Verbatim'] };
  const orig = c => c.rich ? c.html : esc(c.text);
  const result = c => {
    if (c.rich && !c.state.has('Markdown') && !c.state.has('Plain')) return null;
    let v = c.text;
    for (const k of order) if (c.state.has(k)) v = fx[k](v);
    return v;
  };
  const detect = t => /^\$ /m.test(t) ? ['Shell prompts', ['Strip prompts', 'Verbatim'], ['Strip prompts']]
    : /-{2,}[>+|]|[<+|]-{2,}|^\s*[|+^]\s|\S {3,}\S/m.test(t) && t.includes('\n') ? ['Line art or aligned text', ['Verbatim', 'Unwrap', 'Typography'], ['Verbatim']]
    : /\n[ \t]*\S/.test(t.trim()) ? ['Looks hard-wrapped', ['Unwrap', 'Plain', 'Typography'], ['Unwrap']]
    : /--|->|\.\.\.|"|'/.test(t) ? ['Straight quotes and dashes', ['Typography'], ['Typography']] : [null, [], []];
  const files = ['notes/inbox.md', 'notes/2026-October.md', 'warped-space-command/TODO.md'];
  let capN = 0;
  const meta = c => `<span class="date" data-alt="${c.ago[1]}">${c.ago[0]}</span>${c.done ? ` · <span class="ok">${c.done}</span>` : c.hint ? ` · <span class="hint">${c.hint}</span>` : ''}`;
  const fillMore = (row, c) => {
    const more = row.querySelector('.more');
    more.innerHTML = (c.tf.length ? `<span class="tf">${c.tf.map(k => `<button aria-pressed="${c.state.has(k)}">${k}</button>`).join('')}</span><span class="pv${c.code ? ' code' : ''}"></span>` : '')
      + `<span class="do"><button data-cap>Add as Item</button><button data-copy>Copy</button></span>`;
    showPv(row, c);
  };
  const showPv = (row, c) => {
    const pv = row.querySelector('.pv'); if (!pv) return;
    const r = result(c), o = c.showOrig || r === null;
    pv.classList.toggle('orig', !!c.showOrig);
    pv.classList.toggle('code', !!c.code || (r !== null && !c.showOrig && (c.state.has('Markdown') || c.state.has('Verbatim'))));
    pv.innerHTML = o ? orig(c) : esc(r);
  };
  const fillCap = (row, c) => {
    const r = result(c) ?? c.text, line = fx.Plain(r).replace(/\s+/g, ' ').trim();
    row.querySelector('.more').innerHTML = `<span class="cap"><input class="ttl-in" id="cap-${capN++}" value="${esc(line)}" aria-label="Item text">`
      + `<span class="cap-row"><span class="seg tag-seg" role="group" aria-label="Kind"><button aria-pressed="true">#todo</button><button aria-pressed="false">#idea</button></span><button class="to" title="Choose a file">${c.file || files[0]}</button></span>`
      + `<span class="pick" hidden>${files.map(f => `<button data-file="${f}"><span class="ln">↳</span>${f}</button>`).join('')}</span>`
      + `<span class="do"><button data-cancel-cap>Cancel</button><button data-add>Add Task</button></span></span>`;
  };
  const clipRow = c => {
    const row = document.createElement('div');
    row.className = 'clip x'; row.dataset.id = c.id;
    row.innerHTML = `<span class="cp${c.code ? ' code' : ''}">${orig(c)}</span><span class="meta">${meta(c)}</span><span class="more"></span>`;
    row._c = c; fillMore(row, c);
    return row;
  };
  const focusCard = document.getElementById('act').content.querySelector('.focus');
  for (const el of document.querySelectorAll('[data-clip]')) {
    const top = panelTop.cloneNode(true);
    top.querySelector('.scope').textContent = 'Clipboard';
    top.querySelectorAll('.tabs button').forEach(b => b.setAttribute('aria-pressed', b.title === 'Clipboard'));
    const list = document.createElement('div'); list.className = 'card clips';
    const mode = el.dataset.clip;
    const data = mode === 'ask' ? clips.slice(1) : clips;
    if (mode === 'ask') {
      const w = document.createElement('div');
      w.className = 'clip x waiting'; w._c = { ...clips[0], state: new Set(clips[0].on) };
      w.innerHTML = '<span class="cp">New copy, text</span><span class="meta">Click to read it. macOS asks first.</span>';
      list.append(w);
    }
    for (const c0 of data) {
      const c = { ...c0, state: new Set(c0.on) };
      const row = clipRow(c);
      if (mode === c.id) row.classList.add('open');
      if (mode === 'capture' && c.id === 'task') { row.classList.add('open'); fillCap(row, c); }
      list.append(row);
    }
    el.append(top, focusCard.cloneNode(true));
    if (mode === 'ask') {
      const w = document.createElement('div');
      w.className = 'suggest wait';
      w.innerHTML = '<p><b>macOS asks every time an app reads what you copy.</b> Always Allow stops that for Space Command.</p>'
        + '<span class="do"><button data-notnow>Not Now</button><button data-allow>Open System Settings</button></span>';
      el.append(w);
    }
    el.append(list);
  }
  // The access card: shown once. Either choice puts it away; the app would open the Paste pane.
  document.addEventListener('click', e => {
    const b = e.target.closest('.wait [data-notnow], .wait [data-allow]'); if (!b) return;
    e.stopImmediatePropagation();
    const card = b.closest('.wait');
    if (b.hasAttribute('data-allow')) { b.textContent = 'Opening…'; setTimeout(() => card.remove(), 900); } else card.remove();
  }, true);
  // Clicking a waiting copy reads it (macOS asks first, in the app) and opens it.
  document.addEventListener('click', e => {
    const w = e.target.closest('.clip.waiting'); if (!w) return;
    e.stopImmediatePropagation();
    const row = clipRow(w._c); row.classList.add('open');
    w.closest('.clips').querySelectorAll('.clip.open').forEach(r => r.classList.remove('open'));
    w.replaceWith(row);
  }, true);
  // ⌘V on the page brings real text into the "ask" figure too: a paste reads, so macOS asks there as well.
  document.addEventListener('paste', e => {
    if (e.target.closest && e.target.closest('input, textarea')) return;
    const t = (e.clipboardData && e.clipboardData.getData('text/plain') || '').replace(/\r\n?/g, '\n');
    const fig = document.querySelector('[data-clip="ask"]'); if (!t.trim() || !fig) return;
    e.preventDefault();
    const [hint, tf, on] = detect(t);
    const c = { id: 'pasted', code: /^( {2,}|\t)|[{};]\s*$|^\$ /m.test(t), ago: ['just now', 'now'], hint, tf, on, text: t, state: new Set(on) };
    fig.querySelector('.wait')?.remove();
    fig.querySelector('.clip.waiting')?.remove();
    const row = clipRow(c); row.classList.add('open');
    fig.querySelectorAll('.clip.open').forEach(r => r.classList.remove('open'));
    fig.querySelector('.clips').prepend(row);
  });
  document.addEventListener('click', e => {
    const row = e.target.closest('.clip'); if (!row) return;
    const c = row._c, t = e.target;
    const hit = t.closest('.tf button, .pv, .cap, [data-copy], [data-cap]');
    if (!hit) return;
    e.stopImmediatePropagation();
    if (hit.matches('.tf button')) {
      const k = hit.textContent, on = !c.state.has(k);
      on ? c.state.add(k) : c.state.delete(k);
      if (on) (clash[k] || []).forEach(o => c.state.delete(o));
      if (on && k === 'Markdown') c.state.delete('Plain');
      if (on && k === 'Plain' && c.rich) c.state.delete('Markdown');
      c.showOrig = false;
      row.querySelectorAll('.tf button').forEach(b => b.setAttribute('aria-pressed', c.state.has(b.textContent)));
      showPv(row, c);
    } else if (hit.matches('.pv')) { c.showOrig = !c.showOrig; showPv(row, c); }
    else if (hit.matches('[data-copy]')) {
      const r = result(c) ?? c.text;
      try { navigator.clipboard?.writeText(r).catch(() => {}); } catch {}
      hit.textContent = 'Copied'; setTimeout(() => hit.textContent = 'Copy', 1200);
    }
    else if (hit.matches('[data-cap]')) fillCap(row, c);
    else {
      const b = t.closest('button'); if (!b) return;
      if (b.closest('.tag-seg')) {
        b.parentElement.querySelectorAll('button').forEach(o => o.setAttribute('aria-pressed', o === b));
        row.querySelector('[data-add]').textContent = b.textContent === '#idea' ? 'Add Idea' : 'Add Task';
      } else if (b.matches('.to')) { const p = row.querySelector('.pick'); p.hidden = !p.hidden; }
      else if (b.dataset.file) { c.file = b.dataset.file; row.querySelector('.to').textContent = c.file; row.querySelector('.pick').hidden = true; }
      else if (b.hasAttribute('data-cancel-cap')) fillMore(row, c);
      else if (b.hasAttribute('data-add')) {
        c.done = `Added to ${c.file || files[0]}`;
        row.querySelector('.meta').innerHTML = meta(c);
        row.classList.remove('open'); fillMore(row, c);
      }
    }
  }, true);

  const inf = document.getElementById('info');
  for (const el of document.querySelectorAll('[data-info]')) el.append(inf.content.cloneNode(true));
  const dt = document.getElementById('detail');
  for (const el of document.querySelectorAll('[data-detail]')) el.append(dt.content.cloneNode(true));
  const t = document.getElementById('panel');
  for (const id of ['panel-dark','panel-light']) document.getElementById(id)?.append(t.content.cloneNode(true));
  const tr = document.getElementById('tray');
  for (const el of document.querySelectorAll('[data-tray]')) {
    el.append(tr.content.cloneNode(true));
    el.querySelector('.sc').dataset.look = el.dataset.tray;
    el.dataset.look = el.dataset.tray;
  }
  // Dates: click toggles between relative and full, without expanding the row.
  document.addEventListener('click', e => {
    const dt = e.target.closest('.date'); if (!dt) return;
    e.stopImmediatePropagation();
    const alt = dt.dataset.alt; dt.dataset.alt = dt.textContent; dt.textContent = alt;
  }, true);
  // Light figures show the expanded state; every .x row toggles on click.
  document.querySelectorAll('[data-look="light"] .open-demo').forEach(e => e.classList.add('open'));
  document.addEventListener('click', e => {
    const x = e.target.closest('.x');
    if (x && !e.target.closest('.do, .seg')) x.classList.toggle('open');
  });

  // Search is hidden until ⌘F; it slides in under the header. Light figures show it open.
  const icon = '<svg viewBox="0 0 16 16"><circle cx="7" cy="7" r="4.5"/><path d="M10.5 10.5L14 14"/></svg>';
  const wraps = [];
  document.querySelectorAll('.sc:not(.info):not(.about):not(.welcome):not(.tourfile):not([data-clip])').forEach((root, i) => {
    const label = root.matches('[data-posts],[data-compose]') ? 'Search posts'
      : root.matches('[data-detail]') ? 'Search this project'
      : root.matches('[data-post-detail]') ? 'Find in this post'
      : root.matches('[data-ideas]') ? 'Search ideas'
      : root.matches('[data-projects]') ? 'Search projects'
      : root.classList.contains('pop') ? 'Search everything' : 'Search tasks, tags, files';
    const w = document.createElement('div');
    w.className = 'search-wrap';
    w.innerHTML = `<label class="search">${icon}<input type="search" id="search-${i}" placeholder="${label}" aria-label="${label}"><kbd>esc</kbd></label>`;
    const head = root.querySelector(':scope > .top, :scope > .dt-top');
    head ? head.after(w) : root.prepend(w);
    if (root.closest('[data-look="light"]') && !root.matches('[data-compose],[data-act],[data-refused],[data-recover],[data-ideas],[data-projects]')) w.classList.add('open');
    wraps.push(w);
  });
  // Contents: built from the section headings; highlights the section in view. Only on a page with a .toc.
  const toc = document.querySelector('.toc');
  let setOpen = () => {};
  if (toc) {
    const tocList = toc.querySelector('ol'), tocBtn = toc.querySelector('.toc-btn');
    const slug = v => v.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
    const parts = [['top', 'Space Command', document.querySelector('.hero')],
      ...[...document.querySelectorAll('.wrap > section, .wrap > footer')].map(el => { const t = el.querySelector('h2').textContent; return [slug(t), t, el]; })].filter(p => p[2]);
    for (const [id, label, el] of parts) {
      el.id = id;
      tocList.insertAdjacentHTML('beforeend', `<li><a href="#${id}">${label}</a></li>`);
    }
    setOpen = o => { toc.classList.toggle('open', o); tocBtn.setAttribute('aria-expanded', o); };
    tocBtn.addEventListener('click', () => setOpen(!toc.classList.contains('open')));
    tocList.addEventListener('click', e => { if (e.target.closest('a')) setOpen(false); });
    document.addEventListener('click', e => { if (!toc.contains(e.target)) setOpen(false); });
    const links = new Map(parts.map(([id]) => [id, tocList.querySelector(`a[href="#${id}"]`)]));
    const io = new IntersectionObserver(entries => {
      for (const en of entries) if (en.isIntersecting) links.forEach((a, id) => a.setAttribute('aria-current', id === en.target.id));
    }, { rootMargin: '-25% 0px -70% 0px' });
    parts.forEach(([, , el]) => io.observe(el));
  }

  document.addEventListener('keydown', e => {
    if (e.key === 'Escape') setOpen(false);
    if ((e.metaKey || e.ctrlKey) && e.key === 'f') {
      e.preventDefault();
      wraps.forEach(w => w.classList.add('open'));
      wraps[0]?.querySelector('input').focus();
    } else if (e.key === 'Escape') {
      wraps.forEach(w => w.classList.remove('open'));
    }
  });
  // Scope menu and the one-site Posts view.
  const scopes = {
    Tasks: ['Today', 'All tasks', '-', 'warped-space-command', 'warpedvisions.org', 'recipes'],
    Ideas: ['All ideas', '-', 'warped-space-command', 'recipes', '#writing', 'notes'],
    Posts: ['All sites', '-', 'warpedvisions.org', 'eat.warpedvisions.org'],
    Projects: ['All projects', '-', '~/projects', '~/notes', '~/iCloud Drive/Writing'],
  };
  const now = new Date(2026, 9, 15);
  const ord = d => d + (d % 10 === 1 && d !== 11 ? 'st' : d % 10 === 2 && d !== 12 ? 'nd' : d % 10 === 3 && d !== 13 ? 'rd' : 'th');
  const mon = i => ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'][i];
  const ago = d => {
    const n = Math.round((now - d) / 864e5), u = (v, w) => `${v} ${w}${v === 1 ? '' : 's'} ago`;
    return n < 7 ? u(n, 'day') : n < 30 ? u(Math.round(n / 7), 'week') : n < 365 ? u(Math.round(n / 30), 'month') : u(Math.round(n / 365), 'year');
  };
  const sites = {
    'warpedvisions.org': { on: true,
      drafts: [['Plain text is the database', 'posts', '2026-10-12'], ['Leaving Obsidian, a little', 'posts', '2026-10-03']],
      posts: [['The weeknight cornmeal patty', 'posts', '2026-10-08'], ['Tiny text things: ligatures in plain text', 'notes', '2026-09-28'], ['Sidebars I have loved', 'posts', '2026-09-14'],
        ['Notes on plain-text tasks', 'posts', '2026-08-02'], ['A better Today', 'notes', '2026-06-20'], ['A year in tools', 'posts', '2025-12-09'], ['Writing in public', 'posts', '2025-07-01'],
        ['Static sites, again', 'posts', '2024-03-11']] },
    'eat.warpedvisions.org': { on: false,
      drafts: [['One-pan cheesy pasta', 'recipes', '2026-10-10'], ['Smoked paprika chickpeas', 'recipes', '2026-10-02'], ['Fridge clean-out frittata', 'recipes', '2026-09-22']],
      posts: [['Toasting methods, compared', 'techniques', '2026-09-30'], ['Weeknight dal', 'recipes', '2026-09-12'], ['Grilled peach salad', 'recipes', '2026-08-22'],
        ['Brown butter, three ways', 'techniques', '2026-07-30'], ['Cold soba with sesame', 'recipes', '2026-07-04'], ['Sheet-pan gnocchi', 'recipes', '2026-06-11'],
        ['Rhubarb crumble bars', 'recipes', '2026-05-02'], ['Braised white beans', 'recipes', '2026-03-18'], ['Cornbread, less sweet', 'recipes', '2026-02-06'],
        ['Knife sharpening for cooks', 'techniques', '2026-01-14'], ['Shortbread, by weight', 'recipes', '2025-12-20'], ['French onion soup', 'recipes', '2025-11-08'],
        ['Apple cider doughnuts', 'recipes', '2025-10-03'], ['Tomato confit', 'techniques', '2025-08-15'], ['Charred corn salsa', 'recipes', '2025-06-27'],
        ['Lemon ricotta pancakes', 'recipes', '2025-04-09'], ['Beef and barley stew', 'recipes', '2025-02-21'], ['Roast chicken, dry-brined', 'recipes', '2024-11-30'],
        ['Pickled red onions', 'techniques', '2024-09-05'], ['Summer rolls', 'recipes', '2024-07-19'], ['Miso-glazed salmon', 'recipes', '2024-03-02'],
        ['Gingerbread', 'recipes', '2023-12-01'], ['Pesto without a processor', 'techniques', '2023-08-11'], ['Sourdough discard crackers', 'recipes', '2023-04-22'],
        ['Pumpkin loaf', 'recipes', '2022-10-07'], ['Fish tacos', 'recipes', '2022-05-13'], ['Mushroom risotto', 'recipes', '2021-11-19'], ['Chili for a crowd', 'recipes', '2021-01-08']] },
  };
  const play = '<svg viewBox="0 0 10 10"><path d="M2 1l7 4-7 4z"/></svg>', stopI = '<svg viewBox="0 0 10 10"><rect x="1.5" y="1.5" width="7" height="7" rx="1"/></svg>';
  const deckHTML = on => on
    ? `<span class="deck" data-on="true"><span class="port"><i></i><button title="Open the preview">:1313</button></span><button class="pp" title="Stop preview">${stopI}</button></span>`
    : `<span class="deck"><button class="pp" title="Start preview">${play}</button></span>`;
  const postRow = ([t, sec, iso], draft, inYear) => {
    const d = new Date(iso + 'T12:00'), rel = (now - d) / 864e5 < 30;
    const abs = inYear ? `${mon(d.getMonth())} ${ord(d.getDate())}` : `${mon(d.getMonth())} ${ord(d.getDate())}, ${d.getFullYear()}`;
    const shown = rel ? ago(d) : abs, alt = rel ? abs : ago(d);
    const acts = draft ? '<button>Read</button><button>Preview</button><button>Publish</button>' : '<button>Read</button><button>View on Site ↗</button>';
    return `<div class="post x"><span class="mark ${draft ? 'draft' : 'pub'}"></span><span><span class="ttl">${t}</span><span class="meta">${sec} (<span class="date" data-alt="${alt}">${shown}</span>)</span><span class="more"><span class="do">${acts}</span></span></span></div>`;
  };
  const siteView = name => {
    const s = sites[name], years = [...new Set(s.posts.map(p => p[2].slice(0, 4)))];
    return `<div class="site-bar"><nav class="years" aria-label="Jump to year">${years.map(y => `<button data-year="${y}">${y}</button>`).join('')}</nav>${deckHTML(s.on)}<button class="add" title="New post">+</button></div>`
      + `<div class="proj"><div class="sec"><h4>Drafts</h4>${s.drafts.map(p => postRow(p, true)).join('')}</div></div>`
      + `<div class="proj site-list">${years.map(y => `<div class="sec" data-year="${y}"><h4>${y}</h4>${s.posts.filter(p => p[2].startsWith(y)).map(p => postRow(p, false, true)).join('')}</div>`).join('')}</div>`;
  };
  const summary = document.getElementById('posts');
  const keep = root => [...root.children].filter(c => c.matches('.top, .search-wrap, .scope-menu'));
  const setScope = (root, v) => {
    const sc = root.querySelector(':scope > .top .scope');
    sc.firstChild.textContent = v + ' ';
    const tab = root.querySelector('.tabs [aria-pressed="true"]')?.title;
    if (root.matches('[data-posts]')) {
      [...root.children].forEach(c => keep(root).includes(c) || c.remove());
      const box = document.createElement('div'); box.style.display = 'contents';
      box.innerHTML = sites[v] ? siteView(v) : '';
      if (!sites[v]) box.append(summary.content.cloneNode(true));
      root.append(...box.childNodes);
      const inp = root.querySelector('.search input');
      if (inp) inp.placeholder = sites[v] ? `Search ${v}` : 'Search posts';
    } else if (tab === 'Tasks' || tab === 'Ideas') {
      const all = !scopes[tab].slice(scopes[tab].indexOf('-') + 1).includes(v);
      root.querySelectorAll(':scope > .proj').forEach(p => p.hidden = !all && (p.dataset.group || p.querySelector('.name').textContent) !== v);
      root.querySelectorAll(':scope > .suggest').forEach(p => p.hidden = !all);
    } else if (tab === 'Projects') {
      root.querySelectorAll('.prow').forEach(r => r.hidden = v !== 'All projects' && r.dataset.root !== v);
      root.querySelectorAll(':scope > .suggest').forEach(p => p.hidden = v !== 'All projects' && v !== '~/iCloud Drive/Writing');
    }
  };
  const closeMenus = () => document.querySelectorAll('.scope-menu').forEach(m => m.remove());
  const openMenu = root => {
    const tab = root.querySelector('.tabs [aria-pressed="true"]')?.title, opts = scopes[tab];
    if (!opts) return;
    const cur = root.querySelector(':scope > .top .scope').firstChild.textContent.trim();
    const m = document.createElement('div');
    m.className = 'menu scope-menu'; m.setAttribute('role', 'menu');
    m.innerHTML = opts.map((o, i) => o === '-' ? '<hr>' : `<span role="menuitemradio" aria-checked="${o === cur}" data-v="${o}"><i class="ck">${o === cur ? '✓' : ''}</i>${o}${i < 2 ? `<small class="k">⌘${i + 1}</small>` : ''}</span>`).join('');
    root.append(m);
  };
  document.addEventListener('click', e => {
    const opt = e.target.closest('.scope-menu [data-v]');
    if (opt) { const root = opt.closest('.sc'); closeMenus(); setScope(root, opt.dataset.v); return; }
    const sc = e.target.closest('.sc > .top .scope');
    if (sc && sc.querySelector('small')) { const had = sc.closest('.sc').querySelector('.scope-menu'); closeMenus(); if (!had) openMenu(sc.closest('.sc')); return; }
    if (!e.target.closest('.scope-menu')) closeMenus();
    const root = e.target.closest('[data-posts]');
    if (!root) return;
    const go = e.target.closest('.name.go');
    if (go) return setScope(root, go.textContent);
    const more = e.target.closest('.more-link');
    if (more) return setScope(root, more.closest('.proj').querySelector('.name').textContent);
    const yr = e.target.closest('.years [data-year]');
    if (yr) {
      const list = root.querySelector('.site-list'), sec = list.querySelector(`.sec[data-year="${yr.dataset.year}"]`);
      list.scrollTo({ top: sec.offsetTop - list.offsetTop, behavior: matchMedia('(prefers-reduced-motion: reduce)').matches ? 'auto' : 'smooth' });
      root.querySelectorAll('.years button').forEach(b => b.setAttribute('aria-current', b === yr));
    }
  });
  document.addEventListener('keydown', e => { if (e.key === 'Escape') closeMenus(); });
  // Demos: the Tasks menu open; one site; the Posts menu open on the dark summary.
  for (const el of document.querySelectorAll('[data-scope-demo]')) {
    el.append(document.getElementById('panel').content.cloneNode(true));
    el.querySelectorAll(':scope > .proj ~ .proj, :scope > .suggest').forEach(n => n.remove());
    openMenu(el);
  }
  for (const el of document.querySelectorAll('[data-site]')) setScope(el, el.dataset.site);
  const darkPosts = document.querySelector('[data-look="dark"][data-posts]:not([data-site])');
  if (darkPosts) openMenu(darkPosts);
// Section headings: a click reveals the file's path; → opens it (a no-op here).
document.addEventListener('click', e => { if (e.target.closest('.sec h4 .go')) return; const h = e.target.closest('.sec h4[data-src]'); if (h) h.classList.toggle('open'); });
