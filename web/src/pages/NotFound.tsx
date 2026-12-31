import { Link, useLocation } from "react-router-dom";
import { useEffect } from "react";

const NotFound = () => {
  const location = useLocation();

  useEffect(() => {
    console.error("404: route introuvable —", location.pathname);
  }, [location.pathname]);

  return (
    <div className="flex min-h-screen items-center justify-center bg-background px-5">
      <div className="text-center">
        <p className="text-sm font-semibold uppercase tracking-[0.12em] text-primary">Erreur 404</p>
        <h1 className="mt-3 text-3xl font-semibold tracking-tight">Cette page n'existe pas</h1>
        <p className="mt-3 text-muted-foreground">
          Le lien que vous avez suivi ne correspond à aucune page de Pilote.
        </p>
        <div className="mt-8 flex flex-wrap justify-center gap-x-5 gap-y-2 text-sm">
          <Link to="/" className="font-medium text-primary underline underline-offset-4">
            Accueil
          </Link>
          <Link to="/support" className="font-medium text-primary underline underline-offset-4">
            Assistance
          </Link>
          <Link to="/privacy" className="font-medium text-primary underline underline-offset-4">
            Confidentialité
          </Link>
          <Link to="/terms" className="font-medium text-primary underline underline-offset-4">
            Conditions
          </Link>
        </div>
      </div>
    </div>
  );
};

export default NotFound;
