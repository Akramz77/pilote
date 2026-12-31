import { SiteLayout } from "@/components/SiteLayout";
import { SITE, SUPPORT_MAILTO } from "@/lib/site";

export default function Terms() {
  return (
    <SiteLayout
      title="Conditions d'utilisation"
      lead={`Règles applicables à l'utilisation de l'application ${SITE.appName}.`}
      updatedAt={SITE.effectiveDate}
    >
      <div className="prose-legal">
        <h2>Acceptation</h2>
        <p>
          En téléchargeant ou en utilisant {SITE.appName}, vous acceptez les présentes conditions. Si vous
          ne les acceptez pas, n'utilisez pas l'application.
        </p>

        <h2>Licence d'utilisation</h2>
        <p>
          {SITE.publisher} vous accorde une licence personnelle, non exclusive, non transférable et
          révocable d'utilisation de {SITE.appName} sur les appareils iOS dont vous êtes propriétaire ou
          que vous contrôlez, dans le cadre de votre activité professionnelle. Le code, le design et les
          contenus de l'application restent la propriété de l'éditeur.
        </p>

        <h2>Votre compte</h2>
        <ul>
          <li>Vous êtes responsable de l'exactitude des informations saisies, notamment de votre identité d'entreprise et de vos mentions légales.</li>
          <li>Vous êtes responsable de la confidentialité de votre mot de passe et de l'accès à votre appareil.</li>
          <li>Le compte étant local à l'appareil, l'éditeur ne peut ni récupérer ni réinitialiser un mot de passe perdu.</li>
        </ul>

        <h2>Vos contenus</h2>
        <p>
          Les documents que vous créez — devis, factures, fiches clients, catalogue — vous appartiennent.
          L'éditeur n'en revendique aucun droit et n'y accède pas : ils restent enregistrés sur votre
          appareil. Vous êtes seul responsable de leur conservation et de leur sauvegarde.
        </p>

        <h2>Usage acceptable</h2>
        <ul>
          <li>N'utilisez pas l'application pour émettre des documents frauduleux ou trompeurs.</li>
          <li>Ne l'utilisez pas en violation d'une loi applicable, notamment en matière fiscale, comptable ou de protection des données de vos clients.</li>
          <li>Ne tentez pas de décompiler, contourner ou altérer les mécanismes de l'application.</li>
        </ul>

        <h2>Absence de conseil comptable, fiscal ou juridique</h2>
        <p>
          {SITE.appName} est un outil de gestion. Les calculs, statuts, indicateurs, échéances et
          suggestions produits par l'application, y compris par l'assistant intégré, sont fournis à titre
          informatif et ne constituent ni un conseil comptable, ni un conseil fiscal, ni un conseil
          juridique. Ils ne remplacent pas votre expert-comptable. Vous restez responsable de la
          conformité de vos documents et de vos déclarations.
        </p>

        <h2>Assistant intégré</h2>
        <p>
          L'assistant répond à partir des données présentes sur votre appareil, au moyen de calculs
          déterministes exécutés localement. Aucune donnée n'est envoyée à un service d'intelligence
          artificielle externe. Toute action proposée par l'assistant (création d'un document,
          préparation d'une relance) nécessite votre confirmation explicite.
        </p>

        <h2>Mode démonstration</h2>
        <p>
          L'application propose des données fictives destinées à la découverte. Elles sont isolées dans
          une entreprise distincte, signalées par une bannière permanente, et ne se mélangent jamais à
          vos données réelles.
        </p>

        <h2>Achats</h2>
        <p>
          L'application est actuellement fournie sans abonnement ni achat intégré. Si une offre payante
          est introduite, ses modalités — prix, durée, renouvellement, résiliation et remboursement via
          l'App Store — seront publiées ici et présentées dans l'application avant tout achat.
        </p>

        <h2>Disponibilité et évolutions</h2>
        <p>
          L'éditeur peut faire évoluer, suspendre ou interrompre tout ou partie des fonctionnalités,
          notamment pour des raisons techniques ou de conformité. Les fonctions annoncées comme « à
          venir » dans l'application ne constituent pas un engagement de mise à disposition à une date
          déterminée.
        </p>

        <h2>Résiliation</h2>
        <p>
          Vous pouvez cesser d'utiliser l'application à tout moment en supprimant votre compte ou en
          désinstallant l'application. L'éditeur peut mettre fin à la licence en cas de manquement grave
          aux présentes conditions.
        </p>

        <h2>Garanties et responsabilité</h2>
        <p>
          L'application est fournie « en l'état ». Dans les limites permises par la loi, l'éditeur ne
          saurait être tenu responsable des pertes de données, des pertes d'exploitation ou des
          conséquences d'une erreur de saisie, d'un envoi de document ou d'une déclaration effectuée sur
          la base des informations affichées. Les dispositions impératives du droit de la consommation
          applicables aux utilisateurs consommateurs demeurent réservées.
        </p>

        <h2>Contact</h2>
        <p>
          <a href={SUPPORT_MAILTO}>{SITE.supportEmail}</a>
        </p>
      </div>
    </SiteLayout>
  );
}
