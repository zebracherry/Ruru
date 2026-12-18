import { t } from "@/i18n";

import packageJson from "../../package.json";

const currentYear = new Date().getFullYear();

export const APP_CONFIG = {
  name: "RURU",
  version: packageJson.version,
  copyright: `© ${currentYear}, RURU.`,
  meta: {
    title: t("RURU — Autonomous Penetration Testing Console"),
    description: t("Console for the LLM-driven autonomous penetration testing system"),
  },
};
