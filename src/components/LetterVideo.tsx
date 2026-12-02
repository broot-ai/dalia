// Видео правильного произношения буквы. Пока видео нет — честное место-заглушка.
import videos from '../data/pronunciation-videos.json';
import { Icon } from './Icon';

export interface LetterVideoItem { src: string; poster?: string; author: string; reviewer: string; license: string; addedAt: string }
export const letterVideos = (videos as { items: Record<string, LetterVideoItem> }).items;
export const videoCount = () => Object.keys(letterVideos).length;

export function LetterVideo({ id, name }: { id: string; name: string }) {
  const v = letterVideos[id];
  if (!v) {
    return (
      <div className="card video-slot empty-slot">
        <div className="video-ph" aria-hidden="true"><Icon name="video" size={34} /></div>
        <div>
          <b>Видео произношения — скоро</b>
          <p className="small muted" style={{ margin: '4px 0 0' }}>
            Здесь будет короткое видео, как правильно произносить букву «{name}»: положение губ и языка. Добавим только запись, проверенную преподавателем с иджазой.
          </p>
        </div>
      </div>
    );
  }
  return (
    <div className="card video-slot">
      <video className="letter-video" controls playsInline preload="metadata" src={v.src} poster={v.poster} aria-label={'Произношение буквы ' + name} />
      <p className="small muted" style={{ margin: '8px 0 0' }}>Произносит: {v.author} · проверил: {v.reviewer} · {v.license}</p>
    </div>
  );
}
