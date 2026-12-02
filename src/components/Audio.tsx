import { play, stop, useAudio } from '../lib/audio';
import { Icon } from './Icon';

/** Кнопка воспроизведения. Если арабского голоса нет — кнопка неактивна и честно объясняет почему. */
export function AudioButton({ text, audioKey, size = 'md', label, slow }: { text: string; audioKey?: string; size?: 'sm' | 'md' | 'lg'; label?: string; slow?: boolean }) {
  const a = useAudio();
  const id = audioKey || text;
  const playing = a.current === id && a.status === 'playing';
  const loading = a.current === id && a.status === 'loading';
  const unavailable = a.ready && a.voices.length === 0 && !audioKey;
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
      onClick={(e) => { e.stopPropagation(); if (loading) return; playing ? stop() : play(text, { key: audioKey, slow }); }}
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
    return <p className="small muted">🔇 На этом устройстве нет арабского голоса — озвучка недоступна. На iPhone его можно добавить: Настройки → Универсальный доступ → Устный контент → Голоса → Арабский.</p>;
  return <p className="small muted">Озвучка — синтез речи вашего устройства ({a.voices[0].name}). Это подсказка, а не эталон: эталонных записей носителей пока нет.</p>;
}

export function AudioError() {
  const a = useAudio();
  if (a.status !== 'error' || !a.error) return null;
  return <div className="toast" role="status">{a.error}</div>;
}
