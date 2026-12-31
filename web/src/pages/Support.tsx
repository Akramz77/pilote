import { Card, SiteLayout } from "@/components/SiteLayout";
import { SITE, SUPPORT_MAILTO } from "@/lib/site";

export default function Support() {
  return (
    <SiteLayout
      title="Assistance"
      lead={`Aide pour ${SITE.appName} sur ${SITE.platform}.`}
    >
      <Card>
        <h2 className="text-base font-semibold">Nous contacter</h2>
        <p className="mt-2 text-sm leading-relaxed text-muted-foreground">
          Une seule adresse, pour toutes les demandes :{" "}
          <a href={SUPPORT_MAILTO} className="font-medium text-primary underline underline-offset-4">
            {SITE.supportEmail}
          </a>
        </p>
      </Card>

      <div className="prose-legal">
        <h2>À joindre à votre message</h2>
        <p>
          Ces éléments nous permettent de reproduire le problème sans échanges inutiles :
        </p>
        <ul>
          <li>la version de l'application (Plus &rsaquo; À propos de {SITE.appName}) ;</li>
          <li>le modèle d'iPhone et la version d'iOS ;</li>
          <li>l'adresse e-mail utilisée pour votre compte, si la demande concerne le compte ;</li>
          <li>une description de ce que vous faisiez et de ce qui s'est produit ;</li>
          <li>une capture d'écran ou le message d'erreur exact, lorsque c'est possible.</li>
        </ul>

        <h2>Questions fréquentes</h2>

        <h3>Je ne retrouve pas mes documents</h3>
        <p>
          Les données de {SITE.appName} sont enregistrées sur votre iPhone. Vérifiez que le mode
          démonstration n'est pas actif : une bannière « Mode démonstration » s'affiche en haut de
          l'écran, et les données fictives sont stockées dans une entreprise séparée. Vous pouvez le
          quitter depuis Plus &rsaquo; Quitter le mode démonstration.
        </p>

        <h3>La numérotation de mes factures</h3>
        <p>
          Les numéros sont attribués de façon séquentielle et sans trou. Le numéro d'une facture
          finalisée n'est jamais modifié ni réutilisé, conformément aux exigences françaises de
          facturation. Le préfixe et le format se règlent dans Plus &rsaquo; Numérotation.
        </p>

        <h3>Une relance n'est pas partie</h3>
        <p>
          {SITE.appName} prépare le message et joint le PDF, mais l'envoi se fait depuis l'application
          Mail de votre iPhone : aucun e-mail n'est envoyé sans votre action. Vérifiez qu'un compte
          e-mail est configuré dans Réglages iOS &rsaquo; Mail.
        </p>

        <h3>Connexion bancaire indisponible</h3>
        <p>
          La synchronisation bancaire et le rapprochement automatique sont préparés dans l'application
          mais restent désactivés tant que l'agrégateur bancaire n'est pas configuré. L'écran affiche
          alors « à configurer » plutôt que de simuler une connexion.
        </p>

        <h2>Compte et données</h2>
        <p>
          La suppression du compte est disponible directement dans l'application : Plus &rsaquo; Sécurité
          &rsaquo; Supprimer mon compte. Elle efface le compte et les identifiants stockés dans le
          trousseau iOS. Pour toute autre demande relative à vos données, consultez la page{" "}
          <a href="/privacy-choices">Vos données</a>.
        </p>

        <h2>Achats</h2>
        <p>
          {SITE.appName} ne propose actuellement ni abonnement ni achat intégré. Si cela change, les
          conditions correspondantes seront publiées sur la page <a href="/terms">Conditions
          d'utilisation</a> avant toute mise en vente.
        </p>

        <h2>Délai de réponse</h2>
        <p>
          Les demandes sont traitées par l'éditeur de {SITE.appName} dans l'ordre d'arrivée, du lundi au
          vendredi. Nous répondons à l'adresse depuis laquelle vous écrivez.
        </p>
      </div>
    </SiteLayout>
  );
}
