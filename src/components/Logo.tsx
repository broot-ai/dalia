// Векторная адаптация знака DALIA (восьмиконечная розетта).
// Оригинальный растровый логотип хранится в public/brand/logo-original.jpg как референс.
// Акварельное пятно оригинала заменено плоскими шалфейными лепестками:
// так знак остаётся чистым в любом размере и на тёмной теме.

const R8 = [0, 45, 90, 135, 180, 225, 270, 315];

export function LogoMark({ size = 40, withHalo = true, title = 'DALIA' }: { size?: number; withHalo?: boolean; title?: string }) {
  return (
    <svg width={size} height={size} viewBox="0 0 200 200" role="img" aria-label={title}>
      {withHalo && (
        <g fill="var(--logo-halo, #DCE7DF)">
          {R8.map((a) => (
            <ellipse key={a} cx="100" cy="52" rx="24" ry="44" transform={`rotate(${a + 22.5} 100 100)`} />
          ))}
        </g>
      )}
      <g fill="var(--logo-green, #1E5B47)">
        {R8.map((a) => (
          <path key={a} d="M100 100 L76 62 L100 12 L124 62 Z" transform={`rotate(${a} 100 100)`} />
        ))}
        {R8.map((a) => (
          <path key={'s' + a} d="M100 100 L84 76 L100 44 L116 76 Z" transform={`rotate(${a + 22.5} 100 100)`} />
        ))}
      </g>
      <g fill="var(--logo-ivory, #F7F4EC)">
        {R8.map((a) => (
          <path key={a} d="M100 86 L86 62 L100 30 L114 62 Z" transform={`rotate(${a} 100 100)`} />
        ))}
      </g>
      <g fill="var(--logo-green, #1E5B47)">
        {R8.map((a) => (
          <path key={a} d="M100 78 L93 62 L100 44 L107 62 Z" transform={`rotate(${a} 100 100)`} />
        ))}
      </g>
      <circle cx="100" cy="100" r="22" fill="var(--logo-ivory, #F7F4EC)" />
      <g fill="var(--logo-gold, #C8A35A)">
        <rect x="88" y="88" width="24" height="24" />
        <rect x="88" y="88" width="24" height="24" transform="rotate(45 100 100)" />
      </g>
    </svg>
  );
}

export function Logo({ compact = false }: { compact?: boolean }) {
  return (
    <div className="logo">
      <LogoMark size={compact ? 32 : 40} />
      <div className="logo-text">
        <span className="logo-word">DALIA</span>
        {!compact && <span className="logo-ar" lang="ar" dir="rtl">داليا</span>}
      </div>
    </div>
  );
}
