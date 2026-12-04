import type { NextConfig } from "next";

const supabaseUrl = process.env.NEXT_PUBLIC_SUPABASE_URL;
const config: NextConfig = {
  devIndicators: false,
  experimental: { serverActions: { bodySizeLimit: "5mb" } },
  images: {
    remotePatterns: supabaseUrl ? [new URL("/storage/v1/object/public/project-media/**", supabaseUrl)] : [],
    unoptimized: process.env.NODE_ENV === "development" && !!supabaseUrl && ["localhost", "127.0.0.1"].includes(new URL(supabaseUrl).hostname),
  },
};

export default config;
