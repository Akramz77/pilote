import { Link } from "react-router-dom";
import { ArrowRight, FileText, LifeBuoy, Lock, ShieldCheck } from "lucide-react";

import { Card, SiteLayout } from "@/components/SiteLayout";
import { SITE, SUPPORT_MAILTO } from "@/lib/site";

const HIGHLIGHTS: { icon: typeof FileText; title: string; body: string }[] = [
  {
    icon: FileText,
    title: "Devis et factures",
    body: "Numérotation séquentielle, TVA et remises calculées, PDF conformes prêts à envoyer.",
  },
  {
    icon: ShieldCheck,
    title: "Paiements et relances",
    body: "Paiements partiels, détection des retards et relances en trois niveaux, toujours validées par vous.",
  },
  {
    icon: Lock,
    title: "Données sur votre iPhone",
    body: "Vos documents sont enregistrés localement. Aucun compte serveur, aucun profilage publicitaire.",
  },
];

const LINKS: { to: string; label: string; description: string }[] = [
  { to: "/support", label: "Assistance", description: "Poser une question, signaler un problème, obtenir de l'aide." },
  { to: "/privacy", label: "Politique de confidentialité", description: "Données collectées, usage, conservation, suppression." },
  { to: "/terms", label: "Conditions d'utilisation", description: "Licence, usage acceptable, responsabilités." },
  { to: "/privacy-choices", label: "Vos données", description: "Accès, export et suppression de vos informations." },
];

export default function Index() {
  return (
    <SiteLayout
      title={`${SITE.appName} — la gestion qui suit votre activité`}
      lead="Pilote réunit devis, factures, paiements et trésorerie dans une seule application iPhone, pensée pour les indépendants et les petites structures en France."
    >
      <div className="grid gap-4 sm:grid-cols-3">
        {HIGHLIGHTS.map(({ icon: Icon, title, body }) => (
          <Card key={title}>
            <Icon className="h-5 w-5 text-primary" aria-hidden="true" />
            <h2 className="mt-4 text-base font-semibold">{title}</h2>
            <p className="mt-2 text-sm leading-relaxed text-muted-foreground">{body}</p>
          </Card>
        ))}
      </div>

      <Card className="mt-6">
        <div className="flex items-start gap-3">
          <LifeBuoy className="mt-0.5 h-5 w-5 shrink-0 text-primary" aria-hidden="true" />
          <div>
            <h2 className="text-base font-semibold">Besoin d'aide ?</h2>
            <p className="mt-2 text-sm leading-relaxed text-muted-foreground">
              Écrivez-nous à{" "}
              <a href={SUPPORT_MAILTO} className="font-medium text-primary underline underline-offset-4">
                {SITE.supportEmail}
              </a>
              . Vous trouverez sur la page assistance les informations à joindre pour un traitement rapide.
            </p>
          </div>
        </div>
      </Card>

      <section className="mt-12">
        <h2 className="text-sm font-semibold uppercase tracking-[0.08em] text-muted-foreground">
          Pages publiques
        </h2>
        <div className="mt-4 divide-y divide-border/70 overflow-hidden rounded-2xl border border-border/70 bg-card">
          {LINKS.map((link) => (
            <Link
              key={link.to}
              to={link.to}
              className="flex items-center justify-between gap-4 px-6 py-5 transition-colors hover:bg-secondary/60"
            >
              <span>
                <span className="block font-medium">{link.label}</span>
                <span className="mt-1 block text-sm text-muted-foreground">{link.description}</span>
              </span>
              <ArrowRight className="h-4 w-4 shrink-0 text-muted-foreground" aria-hidden="true" />
            </Link>
          ))}
        </div>
        <p className="mt-6 text-sm leading-relaxed text-muted-foreground">
          Ces pages accompagnent la publication de {SITE.appName} sur l'App Store : elles couvrent l'assistance
          produit, l'aide au compte, les demandes relatives aux données personnelles et les conditions
          d'utilisation. Application disponible sur {SITE.platform}.
        </p>
      </section>
    </SiteLayout>
  );
}
