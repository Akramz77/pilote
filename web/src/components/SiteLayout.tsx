import { ReactNode } from "react";
import { Link, useLocation } from "react-router-dom";

import { SITE } from "@/lib/site";
import { cn } from "@/lib/utils";

const NAV: { to: string; label: string }[] = [
  { to: "/", label: "Accueil" },
  { to: "/support", label: "Assistance" },
  { to: "/privacy", label: "Confidentialité" },
  { to: "/terms", label: "Conditions" },
  { to: "/privacy-choices", label: "Vos données" },
];

function Wordmark() {
  return (
    <Link to="/" className="flex items-center gap-2.5">
      <span className="flex h-9 w-9 items-center justify-center rounded-[0.7rem] bg-primary">
        <svg viewBox="0 0 24 24" className="h-5 w-5" aria-hidden="true">
          <path
            d="M3 17.5 8.2 12l3.4 3.2L20.5 6"
            fill="none"
            stroke="hsl(var(--primary-foreground))"
            strokeWidth="2.2"
            strokeLinecap="round"
            strokeLinejoin="round"
          />
          <circle cx="20.5" cy="6" r="2" fill="hsl(var(--accent))" />
        </svg>
      </span>
      <span className="text-lg font-semibold tracking-tight">{SITE.appName}</span>
    </Link>
  );
}

export interface SiteLayoutProps {
  title: string;
  lead?: string;
  updatedAt?: string;
  children: ReactNode;
}

export function SiteLayout({ title, lead, updatedAt, children }: SiteLayoutProps) {
  const { pathname } = useLocation();

  return (
    <div className="min-h-screen bg-background">
      <div
        aria-hidden="true"
        className="pointer-events-none absolute inset-x-0 top-0 h-[420px] bg-[radial-gradient(70%_100%_at_50%_0%,hsl(var(--primary)/0.10),transparent_70%)]"
      />

      <header className="relative border-b border-border/70">
        <div className="mx-auto flex max-w-4xl flex-wrap items-center justify-between gap-4 px-5 py-5">
          <Wordmark />
          <nav className="flex flex-wrap items-center gap-x-5 gap-y-2 text-sm">
            {NAV.map((item) => (
              <Link
                key={item.to}
                to={item.to}
                className={cn(
                  "transition-colors hover:text-foreground",
                  pathname === item.to ? "font-medium text-foreground" : "text-muted-foreground",
                )}
              >
                {item.label}
              </Link>
            ))}
          </nav>
        </div>
      </header>

      <main className="relative mx-auto max-w-3xl px-5 pb-24 pt-12 sm:pt-16">
        <h1 className="text-3xl font-semibold tracking-tight sm:text-4xl">{title}</h1>
        {lead ? <p className="mt-4 text-lg leading-relaxed text-muted-foreground">{lead}</p> : null}
        {updatedAt ? (
          <p className="mt-3 text-sm text-muted-foreground/80">Date d'effet : {updatedAt}</p>
        ) : null}
        <div className="mt-10">{children}</div>
      </main>

      <footer className="relative border-t border-border/70">
        <div className="mx-auto flex max-w-4xl flex-col gap-4 px-5 py-8 text-sm text-muted-foreground sm:flex-row sm:items-center sm:justify-between">
          <p>
            {SITE.appName} — {SITE.tagline}
          </p>
          <div className="flex flex-wrap gap-x-5 gap-y-2">
            <Link to="/support" className="hover:text-foreground">
              Assistance
            </Link>
            <Link to="/privacy" className="hover:text-foreground">
              Confidentialité
            </Link>
            <Link to="/terms" className="hover:text-foreground">
              Conditions
            </Link>
            <Link to="/privacy-choices" className="hover:text-foreground">
              Vos données
            </Link>
          </div>
        </div>
      </footer>
    </div>
  );
}

export function Card({ children, className }: { children: ReactNode; className?: string }) {
  return (
    <div className={cn("rounded-2xl border border-border/70 bg-card p-6 shadow-[0_1px_2px_hsl(160_23%_10%/0.04)]", className)}>
      {children}
    </div>
  );
}
