import { Card, SiteLayout } from "@/components/SiteLayout";
import { SITE, SUPPORT_MAILTO } from "@/lib/site";

const STEPS: { title: string; body: string }[] = [
  {
    title: "Consulter vos données",
    body: "Toutes vos données sont visibles dans l'application : clients, documents, paiements, paramètres d'entreprise et journal d'activité (Plus › Journal d'activité).",
  },
  {
    title: "Exporter vos données",
    body: "Plus › Exports permet de générer vos factures, devis, paiements et clients au format CSV, ainsi que vos documents en PDF, puis de les partager ou de les enregistrer dans Fichiers.",
  },
  {
    title: "Corriger vos données",
    body: "Chaque fiche client, document ou paramètre d'entreprise est modifiable directement. Les documents finalisés conservent leur numéro, comme l'exige la réglementation.",
  },
  {
    title: "Supprimer votre compte",
    body: "Plus › Sécurité › Supprimer mon compte efface le compte et les identifiants conservés dans le trousseau iOS. La suppression de l'application depuis l'iPhone efface la base locale.",
  },
];

export default function PrivacyChoices() {
  return (
    <SiteLayout
      title="Vos données"
      lead={`Accéder à vos informations, les exporter, les corriger ou les supprimer dans ${SITE.appName}.`}
      updatedAt={SITE.effectiveDate}
    >
      <div className="space-y-4">
        {STEPS.map((step, index) => (
          <Card key={step.title}>
            <div className="flex items-start gap-4">
              <span className="flex h-7 w-7 shrink-0 items-center justify-center rounded-full bg-primary/10 text-sm font-semibold text-primary">
                {index + 1}
              </span>
              <div>
                <h2 className="text-base font-semibold">{step.title}</h2>
                <p className="mt-2 text-sm leading-relaxed text-muted-foreground">{step.body}</p>
              </div>
            </div>
          </Card>
        ))}
      </div>

      <div className="prose-legal">
        <h2>Autorisations de l'appareil</h2>
        <p>
          Les notifications et l'accès à la photothèque (pour votre logo) se révoquent à tout moment dans
          Réglages iOS &rsaquo; {SITE.appName}. L'application continue de fonctionner sans ces
          autorisations.
        </p>

        <h2>Publicité et suivi</h2>
        <p>
          Il n'y a rien à désactiver : {SITE.appName} ne contient ni publicité, ni traceur, ni mesure
          d'audience tierce, et ne partage pas vos données à des fins commerciales.
        </p>

        <h2>Nous adresser une demande</h2>
        <p>
          Comme vos données sont enregistrées sur votre appareil et non sur nos serveurs, nous ne pouvons
          ni les consulter ni les extraire à votre place. Nous pouvons en revanche vous guider pas à pas.
          Écrivez à <a href={SUPPORT_MAILTO}>{SITE.supportEmail}</a> en précisant l'objet de votre demande
          (accès, export, rectification, suppression), la version de l'application et le modèle
          d'iPhone. Nous ne demandons jamais votre mot de passe ni vos identifiants bancaires.
        </p>
      </div>
    </SiteLayout>
  );
}
