import { useEffect } from 'react';
import { play, stop, useAudio, clearAudioError } from '../lib/audio';
import { Icon } from './Icon';

/** Кнопка воспроизведения. Если арабского голоса нет — кнопка неактивна и честно объясняет почему. */
export function AudioButton({ text, audioKey, size = 'md', label, slow }: { text: string; audioKey?: string; size?: 'sm' | 'md' | 'lg'; label?: string; slow?: boolean }) {
  const a = useAudio();
  const id = audioKey || text;
  const playing = a.current === id && a.status === 'playing';
  const loading = a.current === id && a.status === 'loading';
  // Кнопку не блокируем: на iPhone голоса появляются с задержкой. Если голоса нет — сообщение появится после нажатия.
  const unavailable = false;
  const dim = size === 'lg' ? 56 : size === 'sm' ? 36 : 44;
  const title = unavailable ? 'Озвучка недоступна: на устройстве нет арабского голоса' : label || (slow ? 'Медленно' : 'Слушать');
  return (
    <button
      type="button"
      className={'btn btn-icon' + (playing ? ' btn-primary' : '')}
      style={{ width: dim, height: dim, minHeight: dim }}
      title={title}
      aria-label={title}
      disabled={unavailable}
      onClick={(e) => { e.stopPropagation(); playing ? stop() : play(text, { key: audioKey, slow }); /* во время загрузки нажатие перезапускает звук — уже внутри нажатия, это работает везде */ }}
      aria-busy={loading}
    >
      {loading ? <span className="spinner" aria-hidden="true" /> : <Icon name={playing ? 'stop' : slow ? 'slow' : 'volume'} size={size === 'sm' ? 18 : 22} />}
    </button>
  );
}

/** Подпись об источнике озвучки — чтобы пользователь знал, что это синтез, а не эталон. */
export function AudioNote() {
  const a = useAudio();
  if (!a.ready) return null;
  if (a.voices.length === 0)
    return <p className="small muted">На этом устройстве нет арабского голоса — озвучка недоступна. На iPhone его можно добавить: Настройки → Универсальный доступ → Устный контент → Голоса → Арабский.</p>;
  return <p className="small muted">Озвучка — синтез речи вашего устройства ({a.voices[0].name}). Это подсказка, а не эталон: эталонных записей носителей пока нет.</p>;
}

export function AudioError() {
  const a = useAudio();
  useEffect(() => {
    if (a.status !== 'error') return;
    const t = setTimeout(clearAudioError, 6000);
    return () => clearTimeout(t);
  }, [a.status, a.error]);
  if (a.status !== 'error' || !a.error) return null;
  return <div className="toast" role="status" onClick={clearAudioError}>{a.error}</div>;
}
