import { useLocation, useNavigate } from "react-router-dom"

import { PageTitle, TextTabs } from "@/components/court/AppShell"
import { t } from "@/lib/i18n"

/** The title of the two pages of the season, mine and everyone's, and the way from one to the other. */
export function SeasonTitle({ year, eyebrow }: { year: number; eyebrow?: string }) {
  const { pathname } = useLocation()
  const go = useNavigate()
  return (
    <>
      <PageTitle eyebrow={eyebrow}>{t("season.title", { year })}</PageTitle>
      <TextTabs
        label={t("tournaments.season")}
        value={pathname}
        onChange={(to) => go(to)}
        options={[["/saison", t("tour.mySeason")], ["/saison/classement", t("profile.ranking")]]}
        className="-mt-3"
      />
    </>
  )
}
