import type { Metadata } from 'next';
import Header from '@/components/Header';
import './globals.css';

export const metadata: Metadata = {
  title: 'Castiron — Family Recipe Box',
  description: 'Offline-first family recipe box & smart meal planner',
};

export default function RootLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  return (
    <html lang="en">
      <body className="bg-[#FAF7F2] text-[#1E1B18] antialiased min-h-screen flex flex-col">
        <Header />

        <main className="flex-1 max-w-6xl w-full mx-auto p-4 md:p-6">
          {children}
        </main>

        <footer className="border-t border-[#E8E2D9] py-8 text-center text-xs text-[#78716C]">
          Castiron Recipe Box &bull; Offline-First Family Sync
        </footer>
      </body>
    </html>
  );
}
