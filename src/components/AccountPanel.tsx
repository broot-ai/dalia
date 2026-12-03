import { useState, type FormEvent } from 'react';
import { useCloud, connectClaude, registerEmail, signOut, deleteRemote, resolveConflict } from '../lib/cloud';
import { Icon } from './Icon';

const fmt = (t: number) => (t ? new Date(t).toLocaleString('ru-RU', { day: 'numeric', month: 'long', hour: '2-digit', minute: '2-digit' }) : '');

export function AccountPanel() {
  const c = useCloud();
  const [mode, setMode] = useState<'register' | 'login'>('register');
  const [email, setEmail] = useState('');
  const [pass, setPass] = useState('');
  const [pass2, setPass2] = useState('');
  const [busy, setBusy] = useState(false);
  const [err, setErr] = useState('');
  const [confirmDel, setConfirmDel] = useState(false);

  const submit = async (e: FormEvent) => {
    e.preventDefault();
    setErr('');
    if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) return setErr('Проверьте email.');
    if (pass.length < 8) return setErr('Пароль — минимум 8 символов.');
    if (mode === 'register' && pass !== pass2) return setErr('Пароли не совпадают.');
    setBusy(true);
    try { await registerEmail(email.trim().toLowerCase(), pass, mode); setPass(''); setPass2(''); }
    catch (e: any) { setErr(e?.message || 'Не получилось. Попробуйте ещё раз.'); }
    finally { setBusy(false); }
  };

  if (!c.ready) return <div className="card"><h3>Аккаунт</h3><p className="small muted">Проверяем способы входа…</p></div>;

  // ---------- Вход выполнен ----------
  if (c.provider) {
    const phaseText = { off: '', syncing: 'Сохраняем…', synced: `Сохранено в аккаунте${c.lastSync ? ' · ' + fmt(c.lastSync) : ''}`, error: 'Ошибка синхронизации', conflict: 'Нужно выбрать версию прогресса' }[c.phase];
    return (
      <div className="card">
        <div className="row"><Icon name="user" /><h3 style={{ margin: 0 }}>Аккаунт</h3><span className="spacer" />
          <span className={'chip ' + (c.phase === 'synced' ? 'chip-ok' : c.phase === 'error' || c.phase === 'conflict' ? 'chip-warn' : '')}>{phaseText}</span></div>
        <p style={{ margin: '10px 0 4px' }}>
          {c.provider === 'claude' ? <>Вход через <b>Claude</b>{c.account ? <> — <b>{c.account}</b></> : null}</> : <>Вход по email: <b>{c.account}</b></>}
        </p>
        <p className="small muted">Прогресс, настройки, закладки и повторение сохраняются автоматически и открываются на любом устройстве после входа.</p>
        {c.message && <p className="notice">{c.message}</p>}
        {c.phase === 'conflict' && c.conflict && (
          <div className="notice" style={{ marginBottom: 10 }}>
            <p style={{ margin: '0 0 8px' }}>В аккаунте уже есть прогресс (сохранён {fmt(c.conflict.remoteSavedAt)}), и на этом устройстве — другой. Какой оставить?</p>
            <div className="row">
              <button className="btn btn-primary" onClick={() => resolveConflict('remote')}>Загрузить из аккаунта</button>
              <button className="btn" onClick={() => resolveConflict('local')}>Оставить с этого устройства</button>
            </div>
          </div>
        )}
        <div className="row">
          <button className="btn" onClick={() => signOut()}>Выйти</button>
          {!confirmDel ? <button className="btn btn-danger" onClick={() => setConfirmDel(true)}>{c.provider === 'email' ? 'Удалить аккаунт' : 'Удалить данные из аккаунта'}</button> : (
            <>
              <span className="small">Удалить сохранённый прогресс из аккаунта{c.provider === 'email' ? ' и сам аккаунт' : ''}? На устройстве он останется.</span>
              <button className="btn btn-danger" onClick={async () => { setConfirmDel(false); try { await deleteRemote(); } catch (e: any) { setErr(e?.message || 'Не удалось удалить.'); } }}>Да, удалить</button>
              <button className="btn" onClick={() => setConfirmDel(false)}>Отмена</button>
            </>
          )}
        </div>
        {err && <p className="notice" style={{ marginTop: 10 }}>{err}</p>}
      </div>
    );
  }

  // ---------- Вход не выполнен ----------
  return (
    <div className="card">
      <div className="row"><Icon name="user" /><h3 style={{ margin: 0 }}>Аккаунт</h3></div>
      <p className="small muted" style={{ marginTop: 8 }}>Без аккаунта прогресс хранится только в этом браузере. С аккаунтом он не потеряется и откроется на телефоне и компьютере.</p>
      {c.message && <p className="notice">{c.message}</p>}

      {c.claude.available && (
        <div className="explain" style={{ marginBottom: 12 }}>
          <b>Через аккаунт Claude</b>
          <p className="small" style={{ margin: '4px 0 10px' }}>Вы уже вошли в Claude{c.claude.name ? ` как ${c.claude.name}` : ''}. Пароль не нужен: прогресс сохранится в личном разделе, который не видит никто, даже автор Dália.</p>
          <button className="btn btn-primary" onClick={() => connectClaude()}>Сохранять прогресс в аккаунте Claude</button>
        </div>
      )}

      {c.email.available ? (
        <form onSubmit={submit} className="stack" style={{ maxWidth: 380 }}>
          <div className="seg" role="tablist">
            <button type="button" className={mode === 'register' ? 'on' : ''} onClick={() => setMode('register')}>Создать аккаунт</button>
            <button type="button" className={mode === 'login' ? 'on' : ''} onClick={() => setMode('login')}>Войти</button>
          </div>
          <input type="text" inputMode="email" autoComplete="email" placeholder="Email" value={email} onChange={(e) => setEmail(e.target.value)} aria-label="Email" />
          <input type="password" autoComplete={mode === 'register' ? 'new-password' : 'current-password'} placeholder="Пароль (минимум 8 символов)" value={pass} onChange={(e) => setPass(e.target.value)} aria-label="Пароль" />
          {mode === 'register' && <input type="password" autoComplete="new-password" placeholder="Повторите пароль" value={pass2} onChange={(e) => setPass2(e.target.value)} aria-label="Повтор пароля" />}
          {err && <p className="notice" style={{ margin: 0 }}>{err}</p>}
          <button className="btn btn-primary" disabled={busy}>{busy ? 'Подождите…' : mode === 'register' ? 'Создать аккаунт' : 'Войти'}</button>
          <p className="small muted" style={{ margin: 0 }}>Пароль хранится на сервере только в виде стойкого хеша (PBKDF2). Прогресс с этого устройства перенесётся в аккаунт.</p>
        </form>
      ) : !c.claude.available ? (
        <p className="small">Вход по email появится, когда к этой версии Dália будет подключён сервер аккаунтов. Пока используйте «Экспорт прогресса» ниже, чтобы перенести прогресс вручную.</p>
      ) : (
        <p className="small muted" style={{ margin: 0 }}>Вход по email доступен в установленной версии Dália с подключённым сервером аккаунтов.</p>
      )}
    </div>
  );
}
