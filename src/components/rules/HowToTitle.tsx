import { useLocation, useNavigate } from "react-router-dom"

import { PageTitle, TextTabs } from "@/components/court/AppShell"
import { t } from "@/lib/i18n"

/** The title of the two pages that explain the game, and the way from one to the other. */
export function HowToTitle() {
  const { pathname } = useLocation()
  const go = useNavigate()
  return (
    <>
      <PageTitle>{t("game.title")}</PageTitle>
      <TextTabs label={t("game.title")} value={pathname} onChange={(to) => go(to)} options={[["/regles", t("game.tabGame")], ["/points", t("game.tabPoints")]]} className="-mt-3 mb-6" />
    </>
  )
}
