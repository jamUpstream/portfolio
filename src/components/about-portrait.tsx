"use client";

import Image from "next/image";
import { useState } from "react";

export function AboutPortrait({ src, alt }: { src: string; alt: string }) {
  const [color, setColor] = useState(false);
  return <button type="button" className="about-portrait rv" aria-label={`${alt}. Show in color`} aria-pressed={color}
    onClick={() => setColor(value => !value)}>
    <Image src={src} alt={alt} width={640} height={800} unoptimized referrerPolicy="no-referrer" />
    <Image src={src} alt="" aria-hidden="true" className="about-portrait-mono"
      width={640} height={800} unoptimized referrerPolicy="no-referrer" />
  </button>;
}
