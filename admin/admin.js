import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
import { SUPABASE_URL, SUPABASE_ANON_KEY } from '../supabase/config.js';

const configured = !SUPABASE_URL.includes('YOUR_PROJECT') && !SUPABASE_ANON_KEY.includes('YOUR_SUPABASE');
const el = (id) => document.getElementById(id);
const client = configured ? createClient(SUPABASE_URL, SUPABASE_ANON_KEY) : null;
if (!configured) el('login-form').querySelector('button').disabled = true;
else el('setup-warning').classList.add('hidden');

function showError(message) {
  el('error').textContent = message;
  el('error').classList.remove('hidden');
}
function clearError() { el('error').classList.add('hidden'); }
async function refreshPending() {
  clearError();
  const { data, error } = await client.from('news_items').select('*').eq('status', 'pending').order('created_at', { ascending: false });
  if (error) return showError(error.message);
  el('pending-count').textContent = `（${data.length}）`;
  el('pending-list').innerHTML = data.length ? data.map((item) => `
    <article class="p-4" data-id="${item.id}"><div class="flex flex-wrap items-start justify-between gap-3"><div class="min-w-0 flex-1"><p class="font-semibold">${escapeHtml(item.title_zh)}</p><p class="mt-1 text-sm text-slate-600">${escapeHtml(item.summary_zh || '')}</p><p class="mt-2 text-xs text-slate-400">${escapeHtml(item.source_name || '来源未填')} · ${escapeHtml(item.published_date)} ${item.source_url ? `· <a class="text-emerald-700 underline" href="${escapeAttr(item.source_url)}" target="_blank" rel="noreferrer">查看原文</a>` : ''}</p></div><div class="flex gap-2"><button data-action="publish" class="rounded-lg bg-emerald-700 px-3 py-2 text-sm font-medium text-white">通过</button><button data-action="reject" class="rounded-lg border px-3 py-2 text-sm">退回</button></div></div></article>`).join('') : '<p class="p-8 text-center text-sm text-slate-500">暂无待审核新闻</p>';
}
function escapeHtml(value) { return String(value).replace(/[&<>"']/g, (c) => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c])); }
function escapeAttr(value) { return escapeHtml(value); }
async function updateStatus(id, status) {
  clearError();
  const { data: { user } } = await client.auth.getUser();
  const { error } = await client.from('news_items').update({ status, reviewed_by: user.id, reviewed_at: new Date().toISOString() }).eq('id', id);
  if (error) return showError(error.message);
  await refreshPending();
}
el('pending-list').addEventListener('click', async (event) => {
  const button = event.target.closest('[data-action]');
  if (!button) return;
  const article = button.closest('[data-id]');
  button.disabled = true;
  await updateStatus(article.dataset.id, button.dataset.action === 'publish' ? 'published' : 'rejected');
});
el('refresh').addEventListener('click', refreshPending);
el('login-form').addEventListener('submit', async (event) => {
  event.preventDefault();
  if (!client) return;
  el('login-message').textContent = '正在发送…';
  const { error } = await client.auth.signInWithOtp({ email: el('email').value.trim(), options: { emailRedirectTo: location.origin + '/admin/' } });
  el('login-message').textContent = error ? error.message : '登录链接已发送，请检查邮箱。';
});
el('news-form').addEventListener('submit', async (event) => {
  event.preventDefault();
  clearError();
  const form = new FormData(event.currentTarget);
  const { data: { user } } = await client.auth.getUser();
  const payload = Object.fromEntries(form.entries());
  payload.submitted_by = user.id;
  const { error } = await client.from('news_items').insert(payload);
  if (error) return showError(error.message);
  event.currentTarget.reset();
  await refreshPending();
});
el('sign-out').addEventListener('click', async () => client.auth.signOut());
async function syncSession(session) {
  const loggedIn = Boolean(session?.user);
  el('login-panel').classList.toggle('hidden', loggedIn);
  el('dashboard').classList.toggle('hidden', !loggedIn);
  el('sign-out').classList.toggle('hidden', !loggedIn);
  el('user-email').textContent = session?.user?.email || '';
  if (loggedIn) await refreshPending();
}
if (client) {
  const { data: { session } } = await client.auth.getSession();
  await syncSession(session);
  client.auth.onAuthStateChange((_event, nextSession) => { void syncSession(nextSession); });
}
