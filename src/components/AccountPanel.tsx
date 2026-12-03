import { useEffect, useRef, useState } from 'react';
import { useCloud, connectClaude, loginTelegram, loginGoogle, signOut, deleteRemote, resolveConflict } from '../lib/cloud';
import { Icon } from './Icon';

const fmt = (t: number) => (t ? new Date(t).toLocaleString('ru-RU', { day: 'numeric', month: 'long', hour: '2-digit', minute: '2-digit' }) : '');

/** Встроенный браузер приложения (Telegram, Instagram…): Google там вход запрещает. */
const inAppBrowser = () => /Telegram|Instagram|FBAN|FBAV|Line\/|TikTok|; wv\)|VKClient/i.test(navigator.userAgent);

function loadScript(src: string, attrs: Record<string, string> = {}, parent?: HTMLElement) {
  return new Promise<void>((resolve, reject) => {
    const s = document.createElement('script');
    s.src = src; s.async = true;
    Object.entries(attrs).forEach(([k, v]) => s.setAttribute(k, v));
    s.onload = () => resolve(); s.onerror = () => reject(new Error('script'));
    (parent || document.head).appendChild(s);
  });
}

function TelegramButton({ bot, onError }: { bot: string; onError: (m: string) => void }) {
  const box = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const el = box.current;
    if (!el) return;
    (window as any).__daliaTelegramAuth = async (user: Record<string, unknown>) => {
      try { await loginTelegram(user); } catch (e: any) { onError(e?.message || 'Не удалось войти через Telegram.'); }
    };
    el.innerHTML = '';
    loadScript('https://telegram.org/js/telegram-widget.js?22', {
      'data-telegram-login': bot, 'data-size': 'large', 'data-radius': '12', 'data-userpic': 'false', 'data-onauth': '__daliaTelegramAuth(user)',
    }, el).catch(() => onError('Кнопка Telegram не загрузилась. Проверьте интернет.'));
    return () => { el.innerHTML = ''; };
  }, [bot]); // eslint-disable-line react-hooks/exhaustive-deps
  return <div ref={box} className="tg-login" aria-label="Войти через Telegram" />;
}

function GoogleButton({ clientId, onError }: { clientId: string; onError: (m: string) => void }) {
  const box = useRef<HTMLDivElement>(null);
  useEffect(() => {
    let alive = true;
    loadScript('https://accounts.google.com/gsi/client').then(() => {
      const g = (window as any).google?.accounts?.id;
      if (!alive || !g || !box.current) return;
      g.initialize({
        client_id: clientId,
        callback: async (r: { credential: string }) => {
          try { await loginGoogle(r.credential); } catch (e: any) { onError(e?.message || 'Не удалось войти через Google.'); }
        },
        ux_mode: 'popup', use_fedcm_for_prompt: true,
      });
      g.renderButton(box.current, { theme: 'outline', size: 'large', shape: 'pill', text: 'signin_with', locale: 'ru', width: 260 });
    }).catch(() => onError('Кнопка Google не загрузилась. Проверьте интернет.'));
    return () => { alive = false; };
  }, [clientId]); // eslint-disable-line react-hooks/exhaustive-deps
  return <div ref={box} className="google-login" />;
}

export function AccountPanel() {
  const c = useCloud();
  const [err, setErr] = useState('');
  const [confirmDel, setConfirmDel] = useState(false);

  if (!c.ready) return <div className="card"><h3>Аккаунт</h3><p className="small muted">Проверяем способы входа…</p></div>;

  // ---------- Вход выполнен ----------
  if (c.provider) {
    const phaseText = { off: '', syncing: 'Сохраняем…', synced: `Сохранено${c.lastSync ? ' · ' + fmt(c.lastSync) : ''}`, error: 'Ошибка синхронизации', conflict: 'Нужно выбрать версию прогресса' }[c.phase];
    const via = { claude: 'Claude', telegram: 'Telegram', google: 'Google' }[c.provider];
    return (
      <div className="card">
        <div className="row"><Icon name="user" /><h3 style={{ margin: 0 }}>Аккаунт</h3><span className="spacer" />
          {phaseText && <span className={'chip ' + (c.phase === 'synced' ? 'chip-ok' : c.phase === 'error' || c.phase === 'conflict' ? 'chip-warn' : '')}>{phaseText}</span>}</div>
        <p style={{ margin: '10px 0 4px' }}>Вход через <b>{via}</b>{c.account ? <> — <b>{c.account}</b></> : null}</p>
        <p className="small muted">Прогресс, настройки, закладки и повторение сохраняются автоматически и открываются на любом устройстве после такого же входа.</p>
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
          {!confirmDel ? <button className="btn btn-danger" onClick={() => setConfirmDel(true)}>{c.provider === 'claude' ? 'Удалить данные из аккаунта' : 'Удалить аккаунт'}</button> : (
            <>
              <span className="small">Удалить сохранённый прогресс{c.provider !== 'claude' ? ' и сам аккаунт' : ''}? На этом устройстве он останется.</span>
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
  const webview = inAppBrowser();
  return (
    <div className="card">
      <div className="row"><Icon name="user" /><h3 style={{ margin: 0 }}>Аккаунт</h3></div>
      <p className="small muted" style={{ marginTop: 8 }}>Без аккаунта прогресс хранится только в этом браузере. Войдите — и он не потеряется и откроется на телефоне и компьютере. Пароль не нужен.</p>
      {c.message && <p className="notice">{c.message}</p>}

      {c.server.available && (
        <div className="login-buttons">
          {c.server.telegramBot && <TelegramButton bot={c.server.telegramBot} onError={setErr} />}
          {c.server.googleClientId && !webview && <GoogleButton clientId={c.server.googleClientId} onError={setErr} />}
          {c.server.googleClientId && webview && <p className="small muted" style={{ margin: 0 }}>Вход через Google не работает во встроенном браузере приложения. Откройте Dália в Safari или Chrome — или войдите через Telegram.</p>}
        </div>
      )}

      {c.claude.available && (
        <div className="explain" style={{ marginTop: 12 }}>
          <b>Через аккаунт Claude</b>
          <p className="small" style={{ margin: '4px 0 10px' }}>Вы уже вошли в Claude{c.claude.name ? ` как ${c.claude.name}` : ''}. Прогресс сохранится в личном разделе, который не видит никто.</p>
          <button className="btn btn-primary" onClick={() => connectClaude()}>Сохранять прогресс в аккаунте Claude</button>
        </div>
      )}

      {!c.server.available && !c.claude.available && (
        <p className="small">Сервер аккаунтов сейчас недоступен. Прогресс сохраняется на этом устройстве; перенести его можно через «Экспорт прогресса» ниже.</p>
      )}
      {err && <p className="notice" style={{ marginTop: 10 }}>{err}</p>}
      {c.server.available && <p className="small muted" style={{ margin: '12px 0 0' }}>Мы храним только имя и номер аккаунта Telegram/Google и ваш прогресс. Удалить всё можно здесь же, одной кнопкой.</p>}
    </div>
  );
}
