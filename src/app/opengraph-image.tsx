import { ImageResponse } from "next/og";

export const alt = "James Tercenio, product builder";
export const size = { width: 1200, height: 630 };
export const contentType = "image/png";

export default function OpenGraphImage() {
  return new ImageResponse(<div style={{
    display: "flex", flexDirection: "column", justifyContent: "space-between",
    width: "100%", height: "100%", padding: "72px", background: "#F3F0E9", color: "#121211",
  }}>
    <div style={{ display: "flex", justifyContent: "space-between", fontSize: 24, color: "#6F6C64" }}>
      <span>PORTFOLIO</span><span>PHILIPPINES · UTC+8</span>
    </div>
    <div style={{ display: "flex", flexDirection: "column", borderBottom: "1px solid #D9D5CA", paddingBottom: 48 }}>
      <span style={{ fontSize: 105, fontWeight: 600, letterSpacing: "-6px" }}>James Tercenio</span>
      <span style={{ fontSize: 55, color: "#6F6C64", letterSpacing: "-2px" }}>Product builder.</span>
    </div>
  </div>, size);
}
