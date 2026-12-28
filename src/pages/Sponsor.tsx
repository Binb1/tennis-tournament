import { useState } from "react"
import { Copy, Mail } from "lucide-react"

import { AppShell, Box, CHALK_BUTTON, LineButton, PageTitle } from "@/components/court/AppShell"
import { track } from "@/lib/analytics"
import { useAuth } from "@/lib/auth"
import { t } from "@/lib/i18n"
import { cn } from "@/lib/utils"

const EMAIL = "valtiebreak@outlook.com"

/**
 * Sponsorship: the pitch and the contact address. Public: linked from the footer, the landing included.
 * Visits are PostHog pageviews of /sponsoring; opening the mail app or copying the address is `sponsor_contact_clicked`.
 */
export default function Sponsor() {
  const { session } = useAuth()
  const [copied, setCopied] = useState(false)

  async function copy() {
    track("sponsor_contact_clicked", { via: "copy" })
    try {
      await navigator.clipboard.writeText(EMAIL)
      setCopied(true)
      setTimeout(() => setCopied(false), 2000)
    } catch {
      // clipboard blocked: the address is on screen anyway
    }
  }

  return (
    <AppShell bare={!session}>
      <PageTitle eyebrow={t("sponsor.eyebrow")}>{t("sponsor.title")}</PageTitle>
      <p className="mb-8 text-base leading-relaxed text-chalk/90">{t("sponsor.intro")}</p>

      <Box className="px-4 py-4">
        <h2 className="micro-label">{t("sponsor.contactTitle")}</h2>
        <p className="mt-1 text-sm text-chalk/85">{t("sponsor.contactText")}</p>
        {/* onCopy: the address selected and copied by hand counts too. */}
        <p
          onCopy={() => track("sponsor_contact_clicked", { via: "copy" })}
          className="my-5 text-lg font-bold [overflow-wrap:anywhere] select-all min-[400px]:text-xl"
        >
          {EMAIL}
        </p>
        <div className="flex flex-col gap-3 min-[420px]:flex-row">
          <a
            href={`mailto:${EMAIL}?subject=${encodeURIComponent(t("sponsor.subject"))}`}
            onClick={() => track("sponsor_contact_clicked", { via: "email" })}
            className={cn(CHALK_BUTTON, "flex-1")}
          >
            <Mail className="size-4" aria-hidden="true" />
            {t("sponsor.write")}
          </a>
          <LineButton onClick={copy} className="min-h-12 flex-1">
            <Copy className="size-4" aria-hidden="true" />
            {copied ? t("sponsor.copied") : t("sponsor.copy")}
          </LineButton>
        </div>
      </Box>
    </AppShell>
  )
}
