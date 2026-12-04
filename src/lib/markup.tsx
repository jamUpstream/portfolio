import { Fragment, type CSSProperties } from "react";

export function delay(seconds: number) {
  return { "--d": `${seconds}s` } as CSSProperties;
}

export function renderMarkup(text: string, stagger = false, underline = false) {
  let word = 0;
  return text.split(/(\*[^*\n]+\*)/g).map((part, index) => {
    const muted = index % 2 === 1;
    const value = muted ? part.slice(1, -1) : part;
    if (!stagger) {
      return muted ? <span key={index} className="muted">{underline ? <span className="u">{value}</span> : value}</span> : <Fragment key={index}>{value}</Fragment>;
    }
    return <Fragment key={index}>{value.split(/(\s+)/).map((token, position) => (
      token.trim()
        ? <span key={position} className="line-mask" style={delay(0.15 + word++ * 0.085)}><span className={muted ? "muted" : undefined}>{token}</span></span>
        : token
    ))}</Fragment>;
  });
}
