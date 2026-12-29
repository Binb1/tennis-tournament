import { ChevronDown } from "lucide-react"

import { LANGS, setLang, t, useLang, type Lang } from "@/lib/i18n"

/** The language: a native select (phone pickers for free), shown as the short code. Saved on this device. */
export function LangSwitch() {
  const lang = useLang()
  return (
    <label className="btn btn-sm relative whitespace-nowrap has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-chalk">
      <span aria-hidden="true">{LANGS.find((l) => l.id === lang)!.label}</span>
      <ChevronDown className="size-4 max-[480px]:hidden" aria-hidden="true" />
      <select
        aria-label={t("lang.label")}
        value={lang}
        onChange={(e) => setLang(e.target.value as Lang)}
        className="absolute inset-0 cursor-pointer opacity-0 [&>option]:text-ink"
      >
        {LANGS.map((l) => (
          <option key={l.id} value={l.id}>
            {l.name}
          </option>
        ))}
      </select>
    </label>
  )
}
