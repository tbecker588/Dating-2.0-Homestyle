import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "Dating 2.0 Web | tobede.com",
  description: "Web-App für Dating 2.0 auf Basis von PocketBase.",
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="de">
      <body>{children}</body>
    </html>
  );
}