import { Fragment } from 'react';

// Находит арабские фрагменты внутри русского текста и показывает их арабским шрифтом
// нормального размера, изолируя направление письма (RTL внутри LTR).
const AR_RUN = /([؀-ۿݐ-ݿﭐ-﷿ﹰ-﻿](?:[؀-ۿݐ-ݿﭐ-﷿ﹰ-﻿‍ ]*[؀-ۿݐ-ݿﭐ-﷿ﹰ-﻿])?)/g;

export function Rich({ children }: { children: string }) {
  const parts = children.split(AR_RUN);
  return (
    <>
      {parts.map((p, i) => (i % 2 ? <bdi key={i} className="ar-inline" lang="ar" dir="rtl">{p}</bdi> : <Fragment key={i}>{p}</Fragment>))}
    </>
  );
}
