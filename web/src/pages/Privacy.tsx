import { SiteLayout } from "@/components/SiteLayout";
import { SITE, SUPPORT_MAILTO } from "@/lib/site";

export default function Privacy() {
  return (
    <SiteLayout
      title="Politique de confidentialité"
      lead={`Comment ${SITE.appName} traite vos informations.`}
      updatedAt={SITE.effectiveDate}
    >
      <div className="prose-legal">
        <h2>Qui édite l'application</h2>
        <p>
          {SITE.appName} est édité par {SITE.publisher}. Pour toute question relative à cette politique
          ou à vos données, écrivez à{" "}
          <a href={SUPPORT_MAILTO}>{SITE.supportEmail}</a>.
        </p>

        <h2>Principe général</h2>
        <p>
          {SITE.appName} est une application de facturation qui fonctionne sur votre appareil. Vos
          clients, devis, factures, paiements et paramètres d'entreprise sont enregistrés dans une base
          de données locale sur votre iPhone. Nous n'hébergeons pas de copie de vos documents et nous ne
          vendons aucune donnée.
        </p>

        <h2>Données traitées</h2>

        <h3>Compte</h3>
        <ul>
          <li>Nom, prénom et adresse e-mail que vous saisissez à la création du compte.</li>
          <li>
            Un condensé cryptographique de votre mot de passe (haché et salé). Le mot de passe en clair
            n'est jamais enregistré. Les éléments d'authentification sont conservés dans le trousseau
            (Keychain) iOS.
          </li>
        </ul>
        <p>Ces informations restent sur votre appareil et servent uniquement à ouvrir votre session.</p>

        <h3>Données professionnelles que vous saisissez</h3>
        <ul>
          <li>Informations de votre entreprise : dénomination, forme juridique, adresse, SIRET, TVA, logo, coordonnées bancaires.</li>
          <li>Fiches clients : raison sociale, contact, adresse, e-mail, téléphone, conditions de paiement.</li>
          <li>Catalogue de produits et services, devis, factures, lignes, taux de TVA et remises.</li>
          <li>Paiements enregistrés, relances préparées et journal d'activité horodaté.</li>
        </ul>
        <p>
          Ces données servent exclusivement à produire vos documents, calculer vos indicateurs et
          afficher votre trésorerie. Elles ne sont pas transmises à un tiers par l'application.
        </p>

        <h3>Mesure d'usage interne</h3>
        <p>
          L'application enregistre localement des évènements techniques (par exemple « facture créée »
          ou « paiement enregistré »), volontairement dépourvus de montants, de noms de clients et de
          toute donnée identifiante. Ce journal reste en mémoire sur l'appareil et n'est pas transmis.
        </p>

        <h3>Notifications</h3>
        <p>
          Si vous les autorisez, {SITE.appName} programme des notifications locales pour les échéances et
          les factures en retard. Elles sont générées par votre iPhone : aucun jeton de notification
          distante n'est créé ni envoyé.
        </p>

        <h2>Fonctionnalités faisant appel à des tiers</h2>
        <ul>
          <li>
            <strong>Envoi de documents et de relances</strong> : le PDF et le message sont préparés dans
            l'application puis remis à l'application Mail ou à la feuille de partage d'iOS. C'est votre
            propre messagerie qui procède à l'envoi, selon les conditions de votre fournisseur.
          </li>
          <li>
            <strong>Synchronisation bancaire</strong> : une intégration avec un agrégateur agréé (DSP2)
            est prévue. Elle est inactive tant qu'elle n'est pas configurée et ne peut être déclenchée
            que par vous. Aucun identifiant bancaire n'est demandé ni stocké par l'application ;
            l'authentification se ferait toujours chez votre banque ou l'agrégateur.
          </li>
        </ul>
        <p>
          En dehors de ces cas, l'application ne contient ni régie publicitaire, ni outil de suivi
          publicitaire, ni mesure d'audience tierce.
        </p>

        <h2>Autorisations demandées</h2>
        <ul>
          <li><strong>Notifications</strong> : rappels d'échéances et alertes de retard. Facultatif.</li>
          <li><strong>Photos</strong> : uniquement si vous choisissez un logo d'entreprise depuis votre photothèque. L'image est enregistrée avec votre fiche entreprise sur l'appareil.</li>
        </ul>
        <p>
          Chaque autorisation est demandée au moment où vous utilisez la fonction concernée et peut être
          révoquée à tout moment dans Réglages iOS &rsaquo; {SITE.appName}.
        </p>

        <h2>Suivi publicitaire</h2>
        <p>
          {SITE.appName} n'effectue aucun suivi au sens de l'App Tracking Transparency d'Apple. Vos
          données ne sont ni vendues, ni partagées à des fins publicitaires, ni associées à des données
          provenant d'autres sociétés.
        </p>

        <h2>Conservation et suppression</h2>
        <p>
          Vos données sont conservées sur votre appareil tant que vous utilisez l'application. Vous
          pouvez supprimer un document, un client ou l'intégralité de votre compte depuis Plus &rsaquo;
          Sécurité &rsaquo; Supprimer mon compte. La désinstallation de l'application efface également la
          base locale. Ces suppressions sont définitives et irréversibles : pensez à exporter vos
          documents au préalable si vous devez les conserver pour vos obligations comptables.
        </p>

        <h2>Vos droits</h2>
        <p>
          Conformément au RGPD, vous disposez d'un droit d'accès, de rectification, d'effacement, de
          limitation, d'opposition et de portabilité. Ces droits s'exercent directement dans
          l'application : vos données y sont consultables, modifiables, exportables au format CSV et PDF
          (Plus &rsaquo; Exports) et supprimables. Vous pouvez aussi nous écrire à{" "}
          <a href={SUPPORT_MAILTO}>{SITE.supportEmail}</a>, ou introduire une réclamation auprès de la
          CNIL.
        </p>

        <h2>Enfants</h2>
        <p>
          {SITE.appName} est un outil professionnel destiné à des personnes majeures exerçant une
          activité économique. L'application n'est pas conçue pour les enfants et ne collecte pas
          sciemment leurs données.
        </p>

        <h2>Transferts internationaux</h2>
        <p>
          L'application ne transfère pas vos données vers un serveur. Si vous activez une future
          synchronisation ou une connexion bancaire, les traitements et transferts éventuels seront
          décrits ici avant activation, et votre consentement explicite sera recueilli.
        </p>

        <h2>Modifications</h2>
        <p>
          Cette politique peut évoluer avec l'application. La date d'effet indiquée en haut de page est
          mise à jour à chaque modification, et les changements substantiels vous seront signalés dans
          l'application.
        </p>

        <h2>Contact</h2>
        <p>
          <a href={SUPPORT_MAILTO}>{SITE.supportEmail}</a>
        </p>
      </div>
    </SiteLayout>
  );
}
