/**
 * Single source of truth for the public Pilote site.
 * Update SUPPORT_EMAIL here and every page follows.
 */
export const SITE = {
  appName: "Pilote",
  tagline: "Devis, factures et trésorerie pour les indépendants",
  platform: "iPhone — iOS 18 ou version ultérieure",
  supportEmail: "support@pilote.app",
  publisher: "Pilote",
  effectiveDate: "30 août 2026",
} as const;

export const SUPPORT_MAILTO = `mailto:${SITE.supportEmail}`;
