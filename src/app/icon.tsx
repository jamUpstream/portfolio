import { ImageResponse } from "next/og";

export const size = { width: 48, height: 48 };
export const contentType = "image/png";

export default function Icon() {
  return new ImageResponse(<div style={{
    display: "flex", alignItems: "center", justifyContent: "center", height: "100%", width: "100%",
    background: "#121211", color: "#F3F0E9", fontSize: 24, fontWeight: 600, letterSpacing: "-2px", paddingRight: 2,
  }}>JT</div>, size);
}
