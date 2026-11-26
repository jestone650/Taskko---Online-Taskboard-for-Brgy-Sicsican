/* TaskKo front-end. All data comes from api.php (MySQL / SQLite). */
'use strict';

// ── helpers ───────────────────────────────────────────────────────────
const $ = s => document.querySelector(s);
const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const peso = n => '₱' + Number(n || 0).toLocaleString('en-PH', { maximumFractionDigits: 0 });
const PAY = { cash: 'Cash', gcash: 'GCash', maya: 'Maya' };
const AV = [['#E1F5EE', '#085041'], ['#EEEDFE', '#3C3489'], ['#EAF3DE', '#27500A'], ['#FAE5DE', '#712B13'], ['#FAEEDA', '#633806']];

function toDate(s) { return new Date(String(s).replace(' ', 'T')); }
function ago(s) {
  if (!s) return '';
  const d = toDate(s), m = (Date.now() - d) / 60000;
  if (m < 1) return 'just now';
  if (m < 60) return Math.floor(m) + 'm ago';
  if (m < 1440) return Math.floor(m / 60) + 'h ago';
  if (m < 10080) return Math.floor(m / 1440) + 'd ago';
  return fmtDate(s);
}
const fmtDate = s => toDate(s).toLocaleDateString('en-PH', { month: 'short', day: 'numeric', year: 'numeric' });
const fmtTime = s => toDate(s).toLocaleTimeString('en-PH', { hour: 'numeric', minute: '2-digit' });

function avatar(u, size = 34) {
  const [bg, fg] = AV[(u?.id || 0) % AV.length];
  return `<div class="w-av" style="width:${size}px;height:${size}px;font-size:${Math.round(size / 3)}px;background:${bg};color:${fg}">${esc(u?.initials || '?')}</div>`;
}
const stars = r => r == null ? '<span class="muted" style="font-size:11.5px">No ratings yet</span>' : `<span class="stars">★</span> <b>${Number(r).toFixed(1)}</b>`;
const starRow = n => `<span class="stars">${'★'.repeat(n)}${'☆'.repeat(5 - n)}</span>`;
const verifiedTag = u => u?.verified ? '<span class="verified-badge">✓ Barangay Verified</span>' : (u?.role === 'worker' ? '<span class="unverified-badge">Not yet verified</span>' : '');

function statusBadge(s) {
  const m = { open: ['badge-open', 'Open'], bidding: ['badge-bidding', 'Bidding'], in_progress: ['badge-progress', 'In Progress'], completed: ['badge-done', 'Done'], cancelled: ['badge-cancel', 'Cancelled'],
    pending: ['badge-progress', 'Pending'], approved: ['badge-done', 'Approved'], rejected: ['badge-red', 'Rejected'], accepted: ['badge-done', 'Accepted'], withdrawn: ['badge-cancel', 'Withdrawn'] };
  const [cls, label] = m[s] || ['badge-open', s];
  return `<span class="badge ${cls}">${label}</span>`;
}
const empty = (msg, icon = '<circle cx="12" cy="12" r="10"/><line x1="12" y1="8" x2="12" y2="12"/><line x1="12" y1="16" x2="12.01" y2="16"/>') =>
  `<div class="empty"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5">${icon}</svg>${msg}</div>`;
const loading = () => '<div class="loading">Loading…</div>';

function showToast(msg, type = '') {
  const t = $('#toast');
  t.className = 'toast show ' + type;
  $('#toast-msg').textContent = msg;
  clearTimeout(t._timer);
  t._timer = setTimeout(() => t.classList.remove('show'), 3500);
}

// ── API ───────────────────────────────────────────────────────────────
async function api(action, body, params = {}) {
  const qs = new URLSearchParams({ action, ...params });
  const opt = body === undefined ? {} : { method: 'POST', headers: { 'Content-Type': 'application/json', 'X-TaskKo': '1' }, body: JSON.stringify(body) };
  let res, data;
  try { res = await fetch('api.php?' + qs, opt); }
  catch { throw new Error('Cannot reach the server. Is Apache / PHP running?'); }
  try { data = await res.json(); }
  catch { throw new Error('The server did not return data. Open TaskKo through http://localhost (PHP), not as a file.'); }
  if (res.status === 401 && me && action !== 'login') { me = null; showAuth(); }
  if (!res.ok || data.error) throw new Error(data.error || 'Request failed.');
  return data;
}
const get = (a, p) => api(a, undefined, p);
const post = (a, b = {}) => api(a, b);

/** Run an async action with button-disable + toast on error. */
async function act(fn, btn) {
  if (btn) btn.disabled = true;
  try { return await fn(); }
  catch (e) { showToast(e.message, 'error'); }
  finally { if (btn) btn.disabled = false; }
}

// ── state ─────────────────────────────────────────────────────────────
let me = null, meta = null, currentPage = 'dashboard', summaryTimer = null;
const board = { cat: 0, status: 'active', q: '', mine: false };
const chat = { list: [], active: null, lastId: 0, timer: null };
let openTaskId = null;

const NAV = {
  client: ['dashboard', 'tasks', 'post', 'workers', 'messages', 'profile'],
  worker: ['dashboard', 'tasks', 'messages', 'profile'],
  admin: ['dashboard', 'tasks', 'workers', 'admin', 'profile'],
};

// ── auth ──────────────────────────────────────────────────────────────
let selectedRole = 'client';
function switchAuthTab(tab) {
  $('#atab-login').classList.toggle('active', tab === 'login');
  $('#atab-register').classList.toggle('active', tab === 'register');
  $('#auth-login').style.display = tab === 'login' ? 'block' : 'none';
  $('#auth-register').style.display = tab === 'register' ? 'block' : 'none';
}
function selectRole(role, el) {
  selectedRole = role;
  document.querySelectorAll('.role-card').forEach(c => c.classList.remove('selected'));
  el.classList.add('selected');
}
function fillLogin(email, pass) { $('#login-email').value = email; $('#login-pass').value = pass; }

async function doLogin(e) {
  e.preventDefault();
  await act(async () => {
    const { user } = await post('login', { email: $('#login-email').value.trim(), password: $('#login-pass').value });
    enterApp(user);
    showToast('Welcome back, ' + user.first_name + '!', 'success');
  }, e.submitter);
}
async function doRegister(e) {
  e.preventDefault();
  await act(async () => {
    const { user } = await post('register', {
      first_name: $('#reg-fname').value, last_name: $('#reg-lname').value, email: $('#reg-email').value,
      password: $('#reg-pass').value, phone: $('#reg-phone').value, purok: $('#reg-loc').value, role: selectedRole,
    });
    e.target.reset();
    enterApp(user);
    showToast('Account created! Welcome, ' + user.first_name + '!', 'success');
    if (user.role === 'worker') setTimeout(() => nav('profile', 'verify'), 300);
  }, e.submitter);
}
async function doLogout() {
  try { await post('logout'); } catch { /* ignore */ }
  me = null;
  showAuth();
  showToast('Signed out successfully.');
}
function showAuth() {
  clearInterval(summaryTimer); clearInterval(chat.timer);
  document.querySelectorAll('.overlay.open').forEach(o => o.classList.remove('open'));
  $('#main-app').style.display = 'none';
  $('#auth-screen').style.display = 'flex';
  $('#login-pass').value = '';
  switchAuthTab('login');
}

async function enterApp(user) {
  me = user;
  $('#auth-screen').style.display = 'none';
  $('#main-app').style.display = 'flex';
  if (!meta) meta = await get('meta');
  $('#db-note').textContent = 'Database: ' + (meta.driver === 'mysql' ? 'MySQL' : 'SQLite (local file)');
  renderIdentity();
  const allowed = NAV[me.role];
  ['dashboard', 'tasks', 'post', 'workers', 'messages', 'profile', 'admin'].forEach(p => {
    $('#nav-' + p).style.display = allowed.includes(p) ? '' : 'none';
  });
  $('#top-post').style.display = me.role === 'client' ? '' : 'none';
  $('#nav-tasks-label').textContent = me.role === 'worker' ? 'Find Work' : 'Task Board';
  $('#f-mine-wrap').style.display = me.role === 'admin' ? 'none' : '';
  $('#f-mine-label').textContent = me.role === 'worker' ? 'My jobs only' : 'My tasks only';
  buildForms();
  nav('dashboard');
  refreshSummary();
  clearInterval(summaryTimer);
  summaryTimer = setInterval(refreshSummary, 15000);
}
function renderIdentity() {
  $('#side-av').innerHTML = avatar(me, 36);
  $('#top-av').innerHTML = avatar(me, 34);
  $('#side-name').textContent = me.name;
  const role = { client: 'Resident', worker: 'Tasker', admin: 'Barangay Admin' }[me.role];
  $('#side-role').textContent = role + (me.role === 'worker' ? (me.verified ? ' · Verified ✓' : ' · Unverified') : '') + ' · ' + (me.purok || 'Sicsican');
}
function buildForms() {
  $('#new-cat').innerHTML = meta.categories.map(c => `<option value="${c.id}">${esc(c.name)}</option>`).join('');
  $('#new-urgency').innerHTML = meta.urgency.map(u => `<option>${esc(u)}</option>`).join('');
  $('#new-loc').value = me.purok || '';
  $('#cat-chips').innerHTML = `<div class="chip active" data-cat="0" onclick="setCat(0)">All</div>` +
    meta.categories.map(c => `<div class="chip" data-cat="${c.id}" onclick="setCat(${c.id})">${esc(c.name)}</div>`).join('');
}

async function refreshSummary() {
  if (!me) return;
  try {
    const s = await get('summary');
    $('#open-count').textContent = s.open_tasks || '';
    $('#msg-count').textContent = s.unread_messages || '';
    $('#notif-count').textContent = s.unread_notifications || '';
  } catch { /* offline: keep old numbers */ }
}

// ── navigation ────────────────────────────────────────────────────────
const TITLES = { dashboard: 'Dashboard', tasks: 'Task Board', post: 'Post a Task', workers: 'Workers in Sicsican', messages: 'Messages', profile: 'My Profile', admin: 'Admin Panel' };
function nav(page, arg) {
  if (!NAV[me.role].includes(page)) page = 'dashboard';
  currentPage = page;
  document.querySelectorAll('.page').forEach(p => p.classList.remove('active'));
  document.querySelectorAll('.nav-item').forEach(b => b.classList.remove('active'));
  $('#page-' + page).classList.add('active');
  $('#nav-' + page).classList.add('active');
  $('#topbar-title').textContent = page === 'tasks' && me.role === 'worker' ? 'Find Work' : TITLES[page];
  toggleSidebar(false);
  clearInterval(chat.timer);
  $('.main').scrollTop = 0;
  ({ dashboard: renderDashboard, tasks: renderTasks, workers: renderWorkers, messages: () => renderMessages(arg),
     profile: () => renderProfile(arg), admin: () => renderAdmin(arg), post: () => {} })[page]();
}
function toggleSidebar(open) { $('#main-app').classList.toggle('nav-open', open); }

// ── dashboard ─────────────────────────────────────────────────────────
const ICONS = {
  task: '<path d="M9 11l3 3L22 4"/><path d="M21 12v7a2 2 0 01-2 2H5a2 2 0 01-2-2V5a2 2 0 012-2h11"/>',
  users: '<path d="M17 21v-2a4 4 0 00-4-4H5a4 4 0 00-4 4v2"/><circle cx="9" cy="7" r="4"/><path d="M23 21v-2a4 4 0 00-3-3.87"/><path d="M16 3.13a4 4 0 010 7.75"/>',
  pulse: '<polyline points="22 12 18 12 15 21 9 3 6 12 2 12"/>',
  peso: '<line x1="12" y1="1" x2="12" y2="23"/><path d="M17 5H9.5a3.5 3.5 0 000 7h5a3.5 3.5 0 010 7H6"/>',
  shield: '<path d="M12 22s8-4 8-10V5l-8-3-8 3v7c0 6 8 10 8 10z"/>',
  bid: '<path d="M14.7 6.3a1 1 0 000 1.4l1.6 1.6a1 1 0 001.4 0l3.77-3.77a6 6 0 01-7.94 7.94l-6.91 6.91a2.12 2.12 0 01-3-3l6.91-6.91a6 6 0 017.94-7.94l-3.76 3.76z"/>',
};
const statCard = (icon, color, val, label) => `<div class="stat-card">
  <div class="stat-icon" style="background:var(--${color}-light)"><svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="var(--${color === 'primary' ? 'primary' : color})" stroke-width="2">${ICONS[icon]}</svg></div>
  <div class="stat-val">${val}</div><div class="stat-label">${label}</div></div>`;

async function renderDashboard() {
  const el = $('#page-dashboard');
  el.innerHTML = loading();
  try {
    const [s, recent, mine] = await Promise.all([
      get('stats'),
      get('tasks', { status: 'active', limit: 6 }),
      me.role === 'admin' ? Promise.resolve({ tasks: [] }) : get('tasks', { status: 'all', scope: me.role === 'worker' ? 'assigned' : 'posted', limit: 5 }),
    ]);
    let cards;
    if (me.role === 'client') cards = [statCard('task', 'primary', s.open_tasks, 'Open tasks in Sicsican'), statCard('users', 'teal', s.workers, 'Verified workers'), statCard('pulse', 'amber', s.my_active, 'My active tasks'), statCard('peso', 'green', peso(s.my_spent), 'Total paid')];
    else if (me.role === 'worker') cards = [statCard('task', 'primary', s.open_tasks, 'Tasks open for bids'), statCard('bid', 'teal', s.my_bids, 'My pending bids'), statCard('pulse', 'amber', s.my_jobs, 'Jobs in progress'), statCard('peso', 'green', peso(s.my_earned), 'Total earned')];
    else cards = [statCard('task', 'primary', s.open_tasks, 'Open tasks'), statCard('users', 'teal', s.workers, 'Verified workers'), statCard('shield', 'amber', s.pending_verifications, 'Pending verifications'), statCard('pulse', 'green', s.completed, 'Tasks completed')];

    let banner = '';
    if (me.role === 'worker' && !me.verified) {
      banner = me.verification === 'pending'
        ? `<div class="banner teal"><span><b>Verification under review.</b> The barangay admin is checking your clearance. You can bid once approved.</span></div>`
        : `<div class="banner amber"><span><b>Get Barangay Verified to start bidding.</b> Submit your valid ID and Barangay Clearance number.</span><button class="btn btn-primary btn-sm" onclick="nav('profile','verify')">Submit now</button></div>`;
    }
    if (me.role === 'admin' && s.pending_verifications) {
      banner = `<div class="banner amber"><span><b>${s.pending_verifications} verification request${s.pending_verifications > 1 ? 's' : ''}</b> waiting for review.</span><button class="btn btn-primary btn-sm" onclick="nav('admin','verifications')">Review</button></div>`;
    }

    const row = t => `<div class="list-row" onclick="openTask(${t.id})">
        <div style="min-width:0"><div class="lr-title">${esc(t.title)}</div><div class="lr-sub">${esc(t.category)} · ${esc(t.location)} · ${ago(t.created_at)}</div></div>
        <div class="row" style="flex-shrink:0">${statusBadge(t.status)}<span style="font-size:13px;font-weight:700;color:var(--primary)">${peso(t.agreed_price ?? t.budget)}</span></div></div>`;
    const mineTitle = me.role === 'worker' ? 'My jobs' : 'My posted tasks';
    const quick = me.role === 'client'
      ? `<button class="btn btn-primary" onclick="nav('post')">Post a new task</button><button class="btn btn-ghost" onclick="nav('workers')">Browse verified workers</button><button class="btn btn-ghost" onclick="nav('messages')">Open messages</button>`
      : me.role === 'worker'
        ? `<button class="btn btn-primary" onclick="nav('tasks')">Find work near you</button><button class="btn btn-ghost" onclick="nav('profile','bids')">View my bids</button><button class="btn btn-ghost" onclick="nav('messages')">Open messages</button>`
        : `<button class="btn btn-primary" onclick="nav('admin','verifications')">Review verifications</button><button class="btn btn-ghost" onclick="nav('admin','users')">Manage users</button><button class="btn btn-ghost" onclick="nav('admin','tasks')">Moderate tasks</button>`;

    el.innerHTML = `${banner}<div class="stats-grid">${cards.join('')}</div>
      <div class="dash-grid">
        <div class="stack" style="gap:16px">
          <div class="card"><div class="section-head" style="margin-bottom:6px">Latest open tasks</div>
            ${recent.tasks.length ? recent.tasks.map(row).join('') : empty('No open tasks right now.')}
            <button class="btn btn-ghost btn-sm" style="margin-top:12px;width:100%" onclick="nav('tasks')">View all tasks →</button></div>
          ${me.role !== 'admin' ? `<div class="card"><div class="section-head" style="margin-bottom:6px">${mineTitle}</div>
            ${mine.tasks.length ? mine.tasks.map(row).join('') : empty(me.role === 'worker' ? 'No jobs yet — place a bid to get hired.' : 'You have not posted a task yet.')}</div>` : ''}
        </div>
        <div class="card" style="align-self:start">
          <div class="section-head" style="margin-bottom:12px">Quick actions</div>
          <div class="stack">${quick}</div>
          <div class="divider"></div>
          <div class="section-head" style="font-size:13px;margin-bottom:8px">Categories</div>
          <div class="filter-row">${s.categories.map(c => `<div class="chip" onclick="board.cat=${c.id};nav('tasks')">${esc(c.name)}<small>${c.open_count}</small></div>`).join('')}</div>
          <div class="divider"></div>
          <div class="muted">Average task rate: <b style="color:var(--text)">${peso(s.avg_rate)}</b> · ${s.completed} tasks completed in Sicsican</div>
        </div>
      </div>`;
  } catch (e) { el.innerHTML = empty(esc(e.message)); }
}

// ── task board ────────────────────────────────────────────────────────
function setCat(id) { board.cat = id; renderTasks(); }
let boardTimer;
function debounceBoard() { clearTimeout(boardTimer); boardTimer = setTimeout(() => { board.q = $('#f-q').value.trim(); renderTasks(); }, 250); }

async function renderTasks() {
  document.querySelectorAll('#cat-chips .chip').forEach(c => c.classList.toggle('active', +c.dataset.cat === board.cat));
  $('#f-status').value = board.status;
  $('#f-mine').checked = board.mine;
  const grid = $('#tasks-grid');
  grid.innerHTML = loading();
  const p = { status: board.status };
  if (board.cat) p.category_id = board.cat;
  if (board.q) p.q = board.q;
  if (board.mine) p.scope = me.role === 'worker' ? 'assigned' : 'posted';
  try {
    const { tasks } = await get('tasks', p);
    grid.innerHTML = tasks.length ? tasks.map(taskCard).join('') : `<div style="grid-column:1/-1">${empty('No tasks match these filters.')}</div>`;
  } catch (e) { grid.innerHTML = empty(esc(e.message)); }
}
function taskCard(t) {
  const hot = ['ASAP', 'Today'].includes(t.urgency);
  return `<div class="task-card" onclick="openTask(${t.id})">
    <div class="task-card-top">${statusBadge(t.status)}<span class="urg ${hot ? 'hot' : ''}">${hot ? '⚡ ' : ''}${esc(t.urgency)}</span></div>
    <div class="task-cat">${esc(t.category)}</div>
    <div class="task-title">${esc(t.title)}</div>
    <div class="task-desc">${esc(t.description || 'No description.')}</div>
    <div class="task-footer">
      <div class="task-budget">${peso(t.agreed_price ?? t.budget)}</div>
      <div class="row" style="gap:10px">
        <div class="task-meta"><svg width="11" height="11" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M21 10c0 7-9 13-9 13s-9-6-9-13a9 9 0 0118 0z"/><circle cx="12" cy="10" r="3"/></svg>${esc(t.location)}</div>
        <div class="task-meta"><svg width="11" height="11" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M17 21v-2a4 4 0 00-4-4H5a4 4 0 00-4 4v2"/><circle cx="9" cy="7" r="4"/></svg>${t.bid_count} bid${t.bid_count !== 1 ? 's' : ''}</div>
      </div>
    </div>
    <div class="lr-sub" style="margin-top:8px">${esc(t.client)} · ${ago(t.created_at)}</div>
    ${t.my_bid != null && me.role === 'worker' ? `<div class="mybid">Your bid: ${peso(t.my_bid)}</div>` : ''}
  </div>`;
}

// ── task detail modal ─────────────────────────────────────────────────
async function openTask(id) {
  openTaskId = id;
  $('#notif-panel').classList.remove('open');
  $('#modal-title').textContent = 'Task';
  $('#modal-body').innerHTML = loading();
  $('#task-overlay').classList.add('open');
  try {
    const d = await get('task', { id });
    renderTaskModal(d);
  } catch (e) { $('#modal-body').innerHTML = empty(esc(e.message)); }
}
function renderTaskModal(d) {
  const { task: t, client, worker, bids, reviews, payment } = d;
  const isOwner = me.id === client.id;
  const isHired = worker && me.id === worker.id;
  const accepting = ['open', 'bidding'].includes(t.status);
  const myBid = bids.find(b => b.worker.id === me.id && b.status === 'pending');
  $('#modal-title').textContent = t.title;

  let html = `<div class="row" style="flex-wrap:wrap;gap:8px">${statusBadge(t.status)}<span class="muted">${esc(t.category)}</span><span class="muted">· posted ${ago(t.created_at)}</span></div>
    <div class="meta-grid">
      <div class="meta-cell"><div class="k">${t.agreed_price != null ? 'Agreed price 🔒' : 'Budget'}</div><div class="v" style="color:var(--primary)">${peso(t.agreed_price ?? t.budget)}</div></div>
      <div class="meta-cell"><div class="k">When</div><div class="v">${esc(t.urgency)}</div></div>
      <div class="meta-cell"><div class="k">Location</div><div class="v">📍 ${esc(t.location)}</div></div>
      <div class="meta-cell"><div class="k">Payment</div><div class="v">${PAY[t.payment_method]}</div></div>
    </div>
    <p style="font-size:13.5px;color:var(--text-2);line-height:1.65;margin-bottom:12px;white-space:pre-wrap">${esc(t.description || 'No description.')}</p>
    <div class="row" style="font-size:12.5px">${avatar(client, 28)}<div>Posted by <span class="link" onclick="openUser(${client.id})">${esc(client.name)}</span> ${client.rating != null ? '· ' + stars(client.rating) : ''}</div></div>`;

  if (worker) {
    html += `<div class="divider"></div><div class="hired"><div class="row">${avatar(worker)}<div>
        <div style="font-size:11px;font-weight:600;text-transform:uppercase;color:var(--teal-dark)">Hired worker</div>
        <div style="font-weight:600"><span class="link" style="color:inherit" onclick="openUser(${worker.id})">${esc(worker.name)}</span></div>
        <div style="font-size:11.5px">${stars(worker.rating)} · ${worker.jobs_done} jobs</div></div></div>
      ${(isOwner || isHired) ? `<button class="btn btn-ghost btn-sm" onclick="startChat(${isOwner ? worker.id : client.id}, ${t.id})">💬 Message</button>` : ''}</div>`;
  }

  if (t.status === 'in_progress' && isOwner) {
    html += `<div style="margin-top:12px" class="row"><button class="btn btn-teal" style="flex:1" onclick="openPay(${t.id}, ${t.agreed_price ?? t.budget}, '${t.payment_method}')">✓ Mark complete &amp; pay ${peso(t.agreed_price ?? t.budget)}</button></div>`;
  }
  if (t.status === 'in_progress' && isHired) {
    html += `<div class="banner teal" style="margin:12px 0 0"><span>You're hired at a locked price of <b>${peso(t.agreed_price)}</b>. The client marks the task complete after paying.</span></div>`;
  }

  if (payment) {
    html += `<div class="divider"></div><div class="section-head" style="font-size:13px;margin-bottom:6px">Payment</div>
      <div class="muted">${peso(payment.amount)} via <b style="color:var(--text)">${PAY[payment.method]}</b>${payment.reference_no ? ' · Ref. ' + esc(payment.reference_no) : ''} · ${fmtDate(payment.paid_at)} ${statusBadge(payment.status === 'paid' ? 'completed' : 'pending')}</div>`;
  }

  // Bids
  const showBids = accepting || me.role === 'admin' || isOwner;
  if (showBids && bids.length || accepting) {
    html += `<div class="divider"></div><div class="section-head" style="font-size:13px;margin-bottom:10px">Bids (${bids.filter(b => b.status !== 'rejected').length})</div>`;
    html += bids.length ? bids.map(b => `
      <div class="bid-card ${b.status === 'rejected' ? 'dim' : ''}">
        <div class="row" style="min-width:0">${avatar(b.worker)}<div style="min-width:0">
          <div style="font-size:13px;font-weight:600"><span class="link" style="color:inherit" onclick="openUser(${b.worker.id})">${esc(b.worker.name)}</span> ${b.worker.verified ? '<span class="verified-badge">✓</span>' : ''}</div>
          <div style="font-size:11.5px;color:var(--text-3)">${stars(b.worker.rating)} · ${b.worker.jobs_done} jobs · ${ago(b.created_at)}</div>
          <div style="font-size:12px;color:var(--text-2);margin-top:2px">"${esc(b.message)}"</div></div></div>
        <div class="row" style="flex-shrink:0;justify-content:flex-end">
          <div style="font-family:'Sora',sans-serif;font-size:16px;font-weight:700;color:var(--primary)">${peso(b.amount)}</div>
          ${isOwner && accepting && b.status === 'pending' ? `<button class="btn btn-teal btn-sm" onclick="acceptBid(${b.id}, this)">Accept</button>` : (b.status !== 'pending' ? statusBadge(b.status) : '')}
        </div>
      </div>`).join('') : `<div class="muted" style="padding:6px 0">No bids yet.</div>`;
  }

  // Worker bidding box
  if (accepting && me.role === 'worker') {
    html += `<div class="divider"></div>`;
    if (!me.verified) {
      html += `<div class="banner amber" style="margin:0"><span>Only <b>Barangay-verified</b> workers can bid.</span><button class="btn btn-primary btn-sm" onclick="closeOverlay('task-overlay');nav('profile','verify')">Get verified</button></div>`;
    } else {
      html += `<div class="bid-box">
        ${myBid ? `<div class="between" style="margin-bottom:10px"><span style="font-size:13px">Your current bid: <b style="color:var(--primary)">${peso(myBid.amount)}</b></span><button class="btn btn-danger btn-sm" onclick="withdrawBid(${t.id}, this)">Withdraw</button></div>` : ''}
        <button class="btn btn-teal" style="width:100%" onclick="placeBid(${t.id}, ${t.budget}, this)">Accept client's price — ${peso(t.budget)}</button>
        <div class="muted" style="text-align:center;margin:10px 0">or send a counter-offer</div>
        <div class="row" style="flex-wrap:wrap">
          <input class="form-input" id="bid-amt" type="number" min="20" step="10" placeholder="Your price (₱)" style="flex:1;min-width:110px"/>
          <input class="form-input" id="bid-msg" maxlength="255" placeholder="Short message to the client…" style="flex:2;min-width:160px"/>
          <button class="btn btn-primary" onclick="placeBid(${t.id}, null, this)">${myBid ? 'Update bid' : 'Send offer'}</button>
        </div></div>`;
    }
  }

  // Owner / admin controls
  const controls = [];
  if (isOwner && accepting) controls.push(`<button class="btn btn-danger btn-sm" onclick="cancelTask(${t.id}, this)">Cancel task</button>`);
  if (me.role === 'admin') controls.push(`<button class="btn btn-danger btn-sm" onclick="deleteTask(${t.id}, this)">Remove task (admin)</button>`);
  if (me.role === 'worker' && !isHired && client) controls.push(`<button class="btn btn-ghost btn-sm" onclick="startChat(${client.id}, ${t.id})">💬 Ask the client</button>`);

  // Reviews
  if (t.status === 'completed') {
    html += `<div class="divider"></div><div class="section-head" style="font-size:13px;margin-bottom:8px">Reviews</div>`;
    html += reviews.length ? `<div class="stack">${reviews.map(r => `<div class="card-sm"><div class="between"><b style="font-size:13px">${esc(r.reviewer)}</b>${starRow(r.rating)}</div>
      <div style="font-size:13px;color:var(--text-2);margin-top:4px">${r.comment ? '"' + esc(r.comment) + '"' : '<i>No comment</i>'}</div></div>`).join('')}</div>` : `<div class="muted">No reviews yet.</div>`;
    if ((isOwner || isHired) && !reviews.some(r => r.reviewer_id === me.id)) {
      const target = isOwner ? worker : client;
      controls.unshift(`<button class="btn btn-primary btn-sm" onclick="openReview(${t.id}, '${esc(target.name).replace(/'/g, '&#39;')}')">⭐ Review ${esc(target.first_name)}</button>`);
    }
  }
  if (controls.length) html += `<div class="divider"></div><div class="row" style="flex-wrap:wrap">${controls.join('')}</div>`;
  $('#modal-body').innerHTML = html;
}

async function afterTaskChange(msg) {
  showToast(msg, 'success');
  if (openTaskId && $('#task-overlay').classList.contains('open')) await openTask(openTaskId);
  refreshSummary();
  if (['tasks', 'dashboard', 'profile', 'admin'].includes(currentPage)) nav(currentPage, currentPage === 'profile' ? profileTab : (currentPage === 'admin' ? adminTab : undefined));
}
const placeBid = (taskId, fixed, btn) => act(async () => {
  const amount = fixed ?? Number($('#bid-amt').value);
  if (!amount) throw new Error('Enter your price.');
  await post('bid_place', { task_id: taskId, amount, message: fixed ? 'I accept your price. Ready to work!' : $('#bid-msg').value });
  await afterTaskChange(`Bid of ${peso(amount)} sent!`);
}, btn);
const withdrawBid = (taskId, btn) => act(async () => { await post('bid_withdraw', { task_id: taskId }); await afterTaskChange('Bid withdrawn.'); }, btn);
const acceptBid = (bidId, btn) => act(async () => {
  if (!confirm('Accept this bid? The price will be locked and other bids declined.')) return;
  await post('bid_accept', { bid_id: bidId });
  await afterTaskChange('Bid accepted! A chat with your worker was opened.');
}, btn);
const cancelTask = (id, btn) => act(async () => {
  if (!confirm('Cancel this task? Bidders will be notified.')) return;
  await post('task_cancel', { id });
  await afterTaskChange('Task cancelled.');
}, btn);
const deleteTask = (id, btn) => act(async () => {
  if (!confirm('Permanently remove this task and its bids, reviews and payment record?')) return;
  await post('task_delete', { id });
  closeOverlay('task-overlay');
  openTaskId = null;
  await afterTaskChange('Task removed.');
}, btn);

// Payment
function openPay(taskId, amount, method) {
  $('#pay-body').innerHTML = `
    <div class="meta-cell" style="margin-bottom:14px"><div class="k">Amount (locked)</div><div class="v" style="font-size:20px;color:var(--primary)">${peso(amount)}</div></div>
    <div class="form-group"><label class="form-label">Paid via</label>
      <div class="seg">${Object.entries(PAY).map(([k, v]) => `<label><input type="radio" name="paym" value="${k}" ${k === method ? 'checked' : ''} onchange="$('#ref-wrap').style.display=this.value==='cash'?'none':''"/><span>${v}</span></label>`).join('')}</div></div>
    <div class="form-group" id="ref-wrap" style="${method === 'cash' ? 'display:none' : ''}"><label class="form-label" for="pay-ref">Reference no.</label><input class="form-input" id="pay-ref" maxlength="60" placeholder="e.g. 1009 482 771"/></div>
    <p class="muted" style="margin-bottom:14px">Confirm only after the work is done and you have paid the worker.</p>
    <button class="btn btn-teal btn-block" onclick="completeTask(${taskId}, this)">Confirm completion</button>`;
  $('#pay-overlay').classList.add('open');
}
const completeTask = (id, btn) => act(async () => {
  const method = document.querySelector('input[name=paym]:checked').value;
  await post('task_complete', { id, method, reference_no: $('#pay-ref').value });
  closeOverlay('pay-overlay');
  await afterTaskChange('Task completed! Don\'t forget to leave a review.');
}, btn);

// Reviews
let rateTaskId = null, currentStars = 0;
function openReview(taskId, name) {
  rateTaskId = taskId; currentStars = 0;
  $('#rate-target').textContent = 'How was your experience with ' + name + '?';
  $('#rate-comment').value = '';
  $('#star-input').innerHTML = [1, 2, 3, 4, 5].map(n => `<button class="star-btn" onclick="setStar(${n})" aria-label="${n} star">★</button>`).join('');
  $('#rate-overlay').classList.add('open');
}
function setStar(n) { currentStars = n; document.querySelectorAll('.star-btn').forEach((b, i) => b.classList.toggle('lit', i < n)); }
const submitReview = () => act(async () => {
  if (!currentStars) throw new Error('Please select a star rating.');
  await post('review_create', { task_id: rateTaskId, rating: currentStars, comment: $('#rate-comment').value });
  closeOverlay('rate-overlay');
  await afterTaskChange('Review submitted! Salamat.');
});

// ── post task ─────────────────────────────────────────────────────────
const submitTask = e => { e.preventDefault(); return act(async () => {
  const { id } = await post('task_create', {
    title: $('#new-title').value, description: $('#new-desc').value, category_id: +$('#new-cat').value,
    budget: +$('#new-budget').value, urgency: $('#new-urgency').value, location: $('#new-loc').value,
    payment_method: document.querySelector('input[name=pay]:checked').value,
  });
  e.target.reset();
  $('#new-loc').value = me.purok || '';
  showToast('Task posted to the Sicsican board!', 'success');
  board.status = 'active'; board.cat = 0; board.mine = true;
  nav('tasks');
  openTask(id);
}, e.submitter); };

// ── workers ───────────────────────────────────────────────────────────
let workersCache = [];
async function renderWorkers() {
  $('#workers-grid').innerHTML = loading();
  try { workersCache = (await get('workers')).workers; renderWorkerGrid(); }
  catch (e) { $('#workers-grid').innerHTML = empty(esc(e.message)); }
}
function renderWorkerGrid() {
  const q = $('#w-q').value.trim().toLowerCase(), vOnly = $('#w-verified').checked;
  const list = workersCache.filter(w => (!vOnly || w.verified) &&
    (!q || [w.name, w.purok, ...w.skills].join(' ').toLowerCase().includes(q)));
  $('#workers-grid').innerHTML = list.length ? list.map(w => `
    <div class="worker-card" onclick="openUser(${w.id})">
      ${avatar(w, 54)}
      <div style="font-size:14px;font-weight:600;margin-bottom:2px">${esc(w.name)}</div>
      <div style="font-size:11.5px;color:var(--text-3);margin-bottom:6px">📍 ${esc(w.purok)} · ${w.jobs_done} jobs done</div>
      <div style="font-size:13px;margin-bottom:6px">${stars(w.rating)} ${w.review_count ? `<span class="muted" style="font-size:11px">(${w.review_count})</span>` : ''}</div>
      <div>${w.skills.map(s => `<span class="skill-pill">${esc(s)}</span>`).join('')}</div>
      <div style="margin-top:8px">${verifiedTag(w)}</div>
    </div>`).join('') : `<div style="grid-column:1/-1">${empty('No workers found.')}</div>`;
}

async function openUser(id) {
  $('#um-title').textContent = 'Profile';
  $('#um-body').innerHTML = loading();
  $('#user-overlay').classList.add('open');
  try {
    const d = await get('user', { id });
    const u = d.user;
    $('#um-title').textContent = u.name;
    const canChat = (me.role === 'client' && u.role === 'worker') || (me.role === 'worker' && u.role === 'client');
    $('#um-body').innerHTML = `
      <div class="row" style="gap:14px;margin-bottom:14px">${avatar(u, 56)}<div>
        <div style="font-size:15px;font-weight:600">${esc(u.name)}</div>
        <div class="muted">${u.role === 'worker' ? 'Tasker' : u.role === 'client' ? 'Resident' : 'Admin'} · 📍 ${esc(u.purok)} · joined ${fmtDate(u.joined)}</div>
        <div style="margin-top:4px">${stars(u.rating)} <span class="muted">(${u.review_count} reviews)${u.role === 'worker' ? ' · ' + u.jobs_done + ' jobs done' : ' · ' + d.tasks_posted + ' tasks posted'}</span></div>
        <div style="margin-top:6px">${verifiedTag(u)}</div></div></div>
      ${u.about ? `<p style="font-size:13px;color:var(--text-2);line-height:1.65;margin-bottom:12px">${esc(u.about)}</p>` : ''}
      ${d.skills.length ? `<div style="margin-bottom:12px"><div class="form-label">Skills</div>${d.skills.map(s => `<span class="skill-pill">${esc(s.name)}</span>`).join('')}</div>` : ''}
      <div class="form-label" style="margin-top:6px">Reviews</div>
      ${d.reviews.length ? `<div class="stack">${d.reviews.slice(0, 6).map(r => `<div class="card-sm"><div class="between"><b style="font-size:12.5px">${esc(r.rf + ' ' + r.rl)}</b>${starRow(+r.rating)}</div>
        <div style="font-size:12.5px;color:var(--text-2);margin-top:3px">${r.comment ? '"' + esc(r.comment) + '"' : ''}</div><div class="lr-sub">${esc(r.task)} · ${fmtDate(r.created_at)}</div></div>`).join('')}</div>` : '<div class="muted">No reviews yet.</div>'}
      ${canChat ? `<div class="divider"></div><button class="btn btn-primary btn-block" onclick="startChat(${u.id})">💬 Message ${esc(u.first_name)}</button>` : ''}`;
  } catch (e) { $('#um-body').innerHTML = empty(esc(e.message)); }
}

// ── messages ──────────────────────────────────────────────────────────
const startChat = (userId, taskId) => act(async () => {
  const { id } = await post('conversation_start', { user_id: userId, task_id: taskId || 0 });
  document.querySelectorAll('.overlay.open').forEach(o => o.classList.remove('open'));
  nav('messages', id);
});
async function renderMessages(openId) {
  if (openId) chat.active = openId;
  try {
    chat.list = (await get('conversations')).conversations;
    if (!chat.active && chat.list.length && window.innerWidth > 860) chat.active = chat.list[0].id;
    if (chat.active && !chat.list.some(c => c.id === chat.active)) chat.active = null;
    renderChatList();
    if (chat.active) await loadChat(true); else renderChatEmpty();
  } catch (e) { $('#chat-list-sidebar').innerHTML = empty(esc(e.message)); }
  clearInterval(chat.timer);
  chat.timer = setInterval(async () => {
    if (currentPage !== 'messages' || !me) return;
    if (chat.active) await loadChat(false);
    try { chat.list = (await get('conversations')).conversations; renderChatList(); } catch { /* ignore */ }
  }, 5000);
}
function renderChatList() {
  $('#chat-layout').classList.toggle('has-active', !!chat.active);
  $('#chat-list-sidebar').innerHTML = chat.list.length ? chat.list.map(c => `
    <div class="chat-list-item ${c.id === chat.active ? 'active' : ''}" onclick="selectChat(${c.id})">
      ${avatar(c.other)}
      <div style="min-width:0;flex:1">
        <div class="between"><div style="font-size:13px;font-weight:600;white-space:nowrap;overflow:hidden;text-overflow:ellipsis">${esc(c.other.name)}</div>${c.unread && c.id !== chat.active ? `<span class="unread-dot">${c.unread}</span>` : ''}</div>
        <div style="font-size:11px;color:var(--text-3);white-space:nowrap;overflow:hidden;text-overflow:ellipsis">${esc(c.last_body || (c.task_title ? 're: ' + c.task_title : 'No messages yet'))}</div>
      </div>
    </div>`).join('') : empty(me.role === 'client' ? 'No chats yet. Message a worker from their profile.' : 'No chats yet.');
}
function renderChatEmpty() {
  $('#chat-main-panel').innerHTML = `<div class="chat-panel">${empty('Select a conversation', '<path d="M21 15a2 2 0 01-2 2H7l-4 4V5a2 2 0 012-2h14a2 2 0 012 2z"/>')}</div>`;
}
function selectChat(id) { chat.active = id; renderChatList(); loadChat(true); }
function chatBack() { chat.active = null; renderChatList(); renderChatEmpty(); }

async function loadChat(reset) {
  const c = chat.list.find(x => x.id === chat.active);
  if (!c) return;
  if (reset) {
    chat.lastId = 0;
    $('#chat-main-panel').innerHTML = `<div class="chat-panel">
      <div class="chat-head">
        <button class="btn-icon back-btn" onclick="chatBack()" aria-label="Back">←</button>
        ${avatar(c.other)}
        <div style="min-width:0"><div style="font-size:14px;font-weight:600"><span class="link" style="color:inherit" onclick="openUser(${c.other.id})">${esc(c.other.name)}</span> ${c.other.verified ? '<span class="verified-badge">✓</span>' : ''}</div>
          <div style="font-size:11px;color:var(--text-3)">${c.task_title ? `re: <span class="link" onclick="openTask(${c.task_id})">${esc(c.task_title)}</span>` : esc(c.other.purok)}</div></div>
      </div>
      <div class="chat-msgs" id="chat-msgs"></div>
      <form class="chat-input-row" onsubmit="sendMsg(event)">
        <input class="chat-input" id="chat-inp" placeholder="Type a message..." maxlength="1000" autocomplete="off"/>
        <button class="send-btn" type="submit" aria-label="Send"><svg width="14" height="14" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5"><line x1="22" y1="2" x2="11" y2="13"/><polygon points="22 2 15 22 11 13 2 9 22 2"/></svg></button>
      </form></div>`;
  }
  const convId = chat.active;
  try {
    const { messages } = await get('messages', { conversation_id: convId, after: chat.lastId });
    if (convId !== chat.active) return;
    const box = $('#chat-msgs');
    if (!box) return;
    if (reset && !messages.length) box.innerHTML = '<div class="muted" style="text-align:center;margin:auto">Say hello 👋</div>';
    if (messages.length) {
      if (chat.lastId === 0) box.innerHTML = '';
      box.insertAdjacentHTML('beforeend', messages.map(m => `<div style="display:flex;flex-direction:column"><div class="msg ${m.mine ? 'msg-me' : 'msg-other'}">${esc(m.body)}</div><div class="msg-time" style="text-align:${m.mine ? 'right' : 'left'}">${fmtTime(m.sent_at)} · ${ago(m.sent_at)}</div></div>`).join(''));
      chat.lastId = messages[messages.length - 1].id;
      box.scrollTop = box.scrollHeight;
      refreshSummary();
    }
  } catch (e) { showToast(e.message, 'error'); }
}
async function sendMsg(e) {
  e.preventDefault();
  const inp = $('#chat-inp'), body = inp.value.trim();
  if (!body) return;
  inp.value = '';
  try {
    await post('message_send', { conversation_id: chat.active, body });
    if (chat.lastId === 0) $('#chat-msgs').innerHTML = '';
    await loadChat(false);
  } catch (err) { inp.value = body; showToast(err.message, 'error'); }
}

// ── profile ───────────────────────────────────────────────────────────
let profileTab = null, profileData = null;
const PROFILE_TABS = {
  client: [['tasks', 'My Posted Tasks'], ['reviews', 'Reviews'], ['edit', 'Edit Profile']],
  worker: [['jobs', 'My Jobs'], ['bids', 'My Bids'], ['verify', 'Verification'], ['reviews', 'Reviews'], ['edit', 'Edit Profile']],
  admin: [['edit', 'Edit Profile']],
};
async function renderProfile(tab) {
  const tabs = PROFILE_TABS[me.role];
  profileTab = tabs.some(t => t[0] === tab) ? tab : tabs[0][0];
  const el = $('#page-profile');
  el.innerHTML = loading();
  try {
    profileData = await get('user', { id: me.id });
    me = profileData.user;
    renderIdentity();
    const u = me;
    el.innerHTML = `<div class="profile-wrap">
      <div class="profile-hero">
        <div class="big-av">${esc(u.initials)}</div>
        <div style="font-family:'Sora',sans-serif;font-size:22px;font-weight:700">${esc(u.name)}</div>
        <div style="font-size:13px;opacity:.85;margin-top:2px">${{ client: 'Resident', worker: 'Tasker', admin: 'Barangay Admin' }[u.role]} · ${esc(u.purok || 'Barangay Sicsican')}${u.verified ? ' · Barangay Verified ✓' : ''}</div>
        <div class="hero-stats">
          ${u.role === 'client' ? `<div><b>${profileData.tasks_posted}</b><span>Tasks posted</span></div>` : ''}
          ${u.role === 'worker' ? `<div><b>${u.jobs_done}</b><span>Jobs done</span></div>` : ''}
          <div><b>${u.rating ?? '—'}</b><span>Rating</span></div>
          <div><b>${u.review_count}</b><span>Reviews</span></div>
        </div>
      </div>
      <div class="tabs">${tabs.map(([k, l]) => `<button class="chip ${k === profileTab ? 'active' : ''}" onclick="renderProfile('${k}')">${l}</button>`).join('')}</div>
      <div id="profile-tab-content">${loading()}</div></div>`;
    await ({ tasks: tabMyTasks, jobs: tabMyJobs, bids: tabMyBids, verify: tabVerify, reviews: tabReviews, edit: tabEdit })[profileTab]();
  } catch (e) { el.innerHTML = empty(esc(e.message)); }
}
const taskRow = t => `<div class="card-sm clickable between" onclick="openTask(${t.id})">
  <div style="min-width:0"><div style="font-size:13.5px;font-weight:600">${esc(t.title)}</div>
  <div class="lr-sub">${esc(t.category)} · ${peso(t.agreed_price ?? t.budget)} · ${t.worker ? 'Worker: ' + esc(t.worker) : t.bid_count + ' bid' + (t.bid_count !== 1 ? 's' : '')} · ${ago(t.created_at)}</div></div>${statusBadge(t.status)}</div>`;
async function tabMyTasks() {
  const { tasks } = await get('tasks', { status: 'all', scope: 'posted' });
  $('#profile-tab-content').innerHTML = tasks.length ? `<div class="stack">${tasks.map(taskRow).join('')}</div>` : empty('No posted tasks yet.') + `<div style="text-align:center"><button class="btn btn-primary" onclick="nav('post')">Post your first task</button></div>`;
}
async function tabMyJobs() {
  const { tasks } = await get('tasks', { status: 'all', scope: 'assigned' });
  $('#profile-tab-content').innerHTML = tasks.length ? `<div class="stack">${tasks.map(taskRow).join('')}</div>` : empty('No jobs yet. Bid on tasks to get hired.');
}
async function tabMyBids() {
  const { bids } = await get('my_bids');
  $('#profile-tab-content').innerHTML = bids.length ? `<div class="stack">${bids.map(b => `
    <div class="card-sm clickable between" onclick="openTask(${b.task_id})">
      <div><div style="font-size:13.5px;font-weight:600">${esc(b.title)}</div><div class="lr-sub">Your bid ${peso(b.amount)} · budget ${peso(b.budget)} · ${ago(b.created_at)}</div></div>
      ${statusBadge(b.status)}</div>`).join('')}</div>` : empty('No bids placed yet.');
}
async function tabReviews() {
  const r = profileData.reviews;
  $('#profile-tab-content').innerHTML = r.length ? `<div class="stack">${r.map(x => `<div class="card-sm">
    <div class="between"><b style="font-size:13px">${esc(x.rf + ' ' + x.rl)}</b>${starRow(+x.rating)}</div>
    <div style="font-size:13px;color:var(--text-2);margin-top:4px">${x.comment ? '"' + esc(x.comment) + '"' : ''}</div>
    <div class="lr-sub">${esc(x.task)} · ${fmtDate(x.created_at)}</div></div>`).join('')}</div>` : empty('No reviews yet.');
}
async function tabVerify() {
  const v = profileData.verification;
  const el = $('#profile-tab-content');
  let html = '';
  if (v) {
    html += `<div class="card" style="margin-bottom:14px"><div class="between"><div class="section-head" style="margin:0">Barangay Verification</div>${statusBadge(v.status)}</div>
      <div class="meta-grid">
        <div class="meta-cell"><div class="k">Valid ID</div><div class="v">${esc(v.id_type)}</div></div>
        <div class="meta-cell"><div class="k">ID number</div><div class="v">${esc(v.id_number)}</div></div>
        <div class="meta-cell"><div class="k">Barangay Clearance no.</div><div class="v">${esc(v.clearance_no)}</div></div>
        <div class="meta-cell"><div class="k">Submitted</div><div class="v">${fmtDate(v.submitted_at)}</div></div>
      </div>${v.remarks ? `<div class="muted">Admin remarks: ${esc(v.remarks)}</div>` : ''}</div>`;
  }
  if (!v || v.status === 'rejected') {
    html += `<form class="card" onsubmit="submitVerification(event)">
      <div class="section-head">${v ? 'Submit again' : 'Get Barangay Verified'}</div>
      <p class="muted" style="margin:-6px 0 14px">Bring your valid ID and Barangay Clearance to the Sicsican Barangay Hall. The admin will match them with the numbers below.</p>
      <div class="form-grid">
        <div class="form-group"><label class="form-label" for="v-type">Valid ID type</label><select class="form-input" id="v-type">
          ${['PhilSys National ID', "Driver's License", "Voter's ID", 'Postal ID', 'UMID', 'Passport'].map(x => `<option>${x}</option>`).join('')}</select></div>
        <div class="form-group"><label class="form-label" for="v-num">ID number</label><input class="form-input" id="v-num" maxlength="60" required/></div>
      </div>
      <div class="form-group"><label class="form-label" for="v-clr">Barangay Clearance no.</label><input class="form-input" id="v-clr" maxlength="60" placeholder="e.g. BC-SIC-2026-021" required/></div>
      <button class="btn btn-primary" type="submit">Submit for verification</button></form>`;
  }
  el.innerHTML = html;
}
const submitVerification = e => { e.preventDefault(); return act(async () => {
  await post('verification_submit', { id_type: $('#v-type').value, id_number: $('#v-num').value, clearance_no: $('#v-clr').value });
  showToast('Submitted! The barangay admin will review it.', 'success');
  renderProfile('verify');
}, e.submitter); };

async function tabEdit() {
  const u = me;
  const mySkills = new Set(profileData.skills.map(s => s.id));
  $('#profile-tab-content').innerHTML = `<form class="card" onsubmit="saveProfile(event)">
    <div class="form-grid">
      <div class="form-group"><label class="form-label" for="p-first">First name</label><input class="form-input" id="p-first" value="${esc(u.first_name)}" maxlength="50" required/></div>
      <div class="form-group"><label class="form-label" for="p-last">Last name</label><input class="form-input" id="p-last" value="${esc(u.last_name)}" maxlength="50" required/></div>
    </div>
    <div class="form-grid">
      <div class="form-group"><label class="form-label" for="p-phone">Mobile no.</label><input class="form-input" id="p-phone" value="${esc(u.phone)}" maxlength="20"/></div>
      <div class="form-group"><label class="form-label" for="p-purok">Purok / Street</label><input class="form-input" id="p-purok" value="${esc(u.purok)}" maxlength="60"/></div>
    </div>
    <div class="form-group"><label class="form-label" for="p-about">About</label><textarea class="form-input" id="p-about" maxlength="1000">${esc(u.about)}</textarea></div>
    ${u.role === 'worker' ? `<div class="form-group"><label class="form-label">Skills</label><div class="skill-checks">
      ${meta.skills.map(s => `<label class="skill-pill"><input type="checkbox" value="${s.id}" ${mySkills.has(s.id) ? 'checked' : ''}/>${esc(s.name)}</label>`).join('')}</div></div>` : ''}
    <div class="divider"></div>
    <div class="form-label" style="margin-bottom:8px">Change password (optional)</div>
    <div class="form-grid">
      <div class="form-group"><input class="form-input" id="p-cur" type="password" placeholder="Current password" autocomplete="current-password"/></div>
      <div class="form-group"><input class="form-input" id="p-new" type="password" placeholder="New password (min. 6)" autocomplete="new-password"/></div>
    </div>
    <div class="muted" style="margin-bottom:14px">Email: ${esc(u.email)}</div>
    <button class="btn btn-primary" type="submit">Save changes</button></form>`;
}
const saveProfile = e => { e.preventDefault(); return act(async () => {
  const body = { first_name: $('#p-first').value, last_name: $('#p-last').value, phone: $('#p-phone').value, purok: $('#p-purok').value, about: $('#p-about').value,
    current_password: $('#p-cur').value, new_password: $('#p-new').value };
  if (me.role === 'worker') body.skills = [...document.querySelectorAll('.skill-checks input:checked')].map(i => +i.value);
  const { user } = await post('profile_update', body);
  me = user;
  renderIdentity();
  showToast('Profile saved.', 'success');
  renderProfile('edit');
}, e.submitter); };

// ── admin ─────────────────────────────────────────────────────────────
let adminTab = 'verifications', adminTasks = [];
async function renderAdmin(tab) {
  if (tab) adminTab = tab;
  const el = $('#page-admin');
  el.innerHTML = loading();
  try {
    const s = await get('stats');
    $('#verif-count').textContent = s.pending_verifications || '';
    el.innerHTML = `<div class="stats-grid">
        ${statCard('shield', 'amber', s.pending_verifications, 'Pending verifications')}
        ${statCard('users', 'primary', s.users, 'Registered users')}
        ${statCard('task', 'teal', s.open_tasks, 'Open tasks')}
        ${statCard('pulse', 'green', s.completed, 'Completed tasks')}</div>
      <div class="tabs">${[['verifications', 'Verifications'], ['users', 'Users'], ['tasks', 'All Tasks']].map(([k, l]) =>
        `<button class="chip ${k === adminTab ? 'active' : ''}" onclick="renderAdmin('${k}')">${l}</button>`).join('')}</div>
      <div class="card" style="padding:0;overflow:hidden" id="admin-content">${loading()}</div>
      <p class="muted" style="margin-top:12px">Connected database: <b>${meta.driver === 'mysql' ? 'MySQL (taskko_db)' : 'SQLite — data/taskko.sqlite'}</b></p>`;
    await ({ verifications: adminVerifications, users: adminUsers, tasks: adminTasksTab })[adminTab]();
  } catch (e) { el.innerHTML = empty(esc(e.message)); }
}
async function adminVerifications() {
  const { verifications: v } = await get('admin_verifications');
  $('#admin-content').innerHTML = v.length ? `<div class="table-wrap"><table class="admin-table"><thead><tr>
    <th>Worker</th><th>Purok</th><th>Valid ID</th><th>Clearance no.</th><th>Submitted</th><th>Status</th><th>Action</th></tr></thead><tbody>
    ${v.map(x => `<tr><td><span class="link" onclick="openUser(${x.user_id})">${esc(x.name)}</span></td><td>${esc(x.purok)}</td>
      <td>${esc(x.id_type)}<div class="lr-sub">${esc(x.id_number)}</div></td><td><code>${esc(x.clearance_no)}</code></td>
      <td>${fmtDate(x.submitted_at)}</td><td>${statusBadge(x.status)}${x.remarks ? `<div class="lr-sub">${esc(x.remarks)}</div>` : ''}</td>
      <td style="white-space:nowrap">${x.status === 'pending' ? `<button class="btn btn-teal btn-sm" onclick="reviewVerification(${x.id},'approved',this)">Approve</button>
        <button class="btn btn-danger btn-sm" onclick="reviewVerification(${x.id},'rejected',this)">Reject</button>` : '—'}</td></tr>`).join('')}
    </tbody></table></div>` : empty('No verification requests.');
}
const reviewVerification = (id, decision, btn) => act(async () => {
  let remarks = '';
  if (decision === 'rejected') {
    remarks = prompt('Reason for rejection (shown to the worker):', 'Clearance number does not match barangay records');
    if (remarks === null) return;
  } else remarks = 'Clearance verified at Barangay Hall';
  await post('admin_verify', { id, decision, remarks });
  showToast(decision === 'approved' ? 'Worker verified ✓' : 'Request rejected.', 'success');
  renderAdmin('verifications');
}, btn);
async function adminUsers() {
  const { users } = await get('admin_users');
  $('#admin-content').innerHTML = `<div class="table-wrap"><table class="admin-table"><thead><tr>
    <th>Name</th><th>Email</th><th>Role</th><th>Purok</th><th>Rating</th><th>Verified</th><th>Status</th><th></th></tr></thead><tbody>
    ${users.map(u => `<tr><td><div class="row">${avatar(u, 28)}<span class="link" onclick="openUser(${u.id})">${esc(u.name)}</span></div></td>
      <td>${esc(u.email)}</td><td style="text-transform:capitalize">${u.role}</td><td>${esc(u.purok)}</td><td>${u.rating ?? '—'}</td>
      <td>${u.role === 'worker' ? (u.verification ? statusBadge(u.verification) : '<span class="muted">none</span>') : '—'}</td>
      <td>${u.is_active ? '<span class="badge badge-open">Active</span>' : '<span class="badge badge-red">Deactivated</span>'}</td>
      <td>${u.id !== me.id ? `<button class="btn btn-ghost btn-sm" onclick="toggleUser(${u.id},this)">${u.is_active ? 'Deactivate' : 'Activate'}</button>` : ''}</td></tr>`).join('')}
    </tbody></table></div>`;
}
const toggleUser = (id, btn) => act(async () => { await post('admin_user_toggle', { id }); showToast('User updated.', 'success'); renderAdmin('users'); }, btn);
async function adminTasksTab() {
  adminTasks = (await get('tasks', { status: 'all', limit: 200 })).tasks;
  $('#admin-content').innerHTML = `<div class="between" style="padding:14px 18px;border-bottom:1px solid var(--border)"><div class="section-head" style="margin:0">All Tasks (${adminTasks.length})</div>
    <input class="form-input" id="admin-search" placeholder="Search tasks..." style="max-width:220px;padding:7px 10px" oninput="renderAdminTable()"/></div>
    <div class="table-wrap"><table class="admin-table"><thead><tr><th>Title</th><th>Category</th><th>Status</th><th>Price</th><th>Client</th><th>Worker</th><th>Bids</th><th>Action</th></tr></thead><tbody id="admin-tbody"></tbody></table></div>`;
  renderAdminTable();
}
function renderAdminTable() {
  const q = ($('#admin-search')?.value || '').toLowerCase();
  const rows = adminTasks.filter(t => [t.title, t.category, t.client, t.worker, t.status].join(' ').toLowerCase().includes(q));
  $('#admin-tbody').innerHTML = rows.map(t => `<tr>
    <td style="font-weight:500;max-width:200px">${esc(t.title)}<div class="lr-sub">${ago(t.created_at)}</div></td><td>${esc(t.category)}</td><td>${statusBadge(t.status)}</td>
    <td style="font-weight:600;color:var(--primary)">${peso(t.agreed_price ?? t.budget)}</td><td>${esc(t.client)}</td><td>${esc(t.worker || '—')}</td><td>${t.bid_count}</td>
    <td style="white-space:nowrap"><button class="btn btn-ghost btn-sm" onclick="openTask(${t.id})">View</button> <button class="btn btn-danger btn-sm" onclick="deleteTask(${t.id},this)">Remove</button></td></tr>`).join('')
    || `<tr><td colspan="8">${empty('No tasks found.')}</td></tr>`;
}

// ── notifications ─────────────────────────────────────────────────────
async function toggleNotifs() {
  const p = $('#notif-panel');
  if (p.classList.toggle('open')) {
    p.innerHTML = loading();
    try {
      const { notifications: n } = await get('notifications');
      p.innerHTML = `<div class="between" style="padding:12px 14px;border-bottom:1px solid var(--border)"><b>Notifications</b><span class="muted">${n.filter(x => !x.is_read).length} new</span></div>` +
        (n.length ? n.map(x => `<div class="notif-item ${x.is_read ? '' : 'unread'}" onclick="notifClick(${x.task_id ?? 'null'}, '${x.type}')">${esc(x.message)}<small>${ago(x.created_at)}</small></div>`).join('') : empty('No notifications yet.'));
      if (n.some(x => !x.is_read)) { await post('notifications_read'); refreshSummary(); }
    } catch (e) { p.innerHTML = empty(esc(e.message)); }
  }
}
function notifClick(taskId, type) {
  $('#notif-panel').classList.remove('open');
  if (taskId) openTask(taskId);
  else if (type === 'verification') nav(me.role === 'admin' ? 'admin' : 'profile', me.role === 'admin' ? 'verifications' : 'verify');
}
document.addEventListener('click', e => {
  if (!e.target.closest('.notif-wrap')) $('#notif-panel').classList.remove('open');
});

// ── overlays ──────────────────────────────────────────────────────────
function closeOverlay(id) { $('#' + id).classList.remove('open'); if (id === 'task-overlay') openTaskId = null; }
document.querySelectorAll('.overlay').forEach(o => o.addEventListener('click', e => { if (e.target === o) closeOverlay(o.id); }));
document.addEventListener('keydown', e => {
  if (e.key === 'Escape') {
    const open = [...document.querySelectorAll('.overlay.open')].pop();
    if (open) closeOverlay(open.id);
  }
});

// ── boot ──────────────────────────────────────────────────────────────
(async function init() {
  if (location.protocol === 'file:') {
    $('#file-warning').style.display = 'block';
    $('#auth-screen').style.display = 'flex';
    return;
  }
  try {
    const { user } = await get('me');
    if (user) enterApp(user); else showAuth();
  } catch (e) {
    showAuth();
    showToast(e.message, 'error');
  }
})();
