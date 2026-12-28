// Copies strings from the website (src/locales) into the app's String Catalog, with the same keys.
// Usage: node ios/scripts/strings.mjs login.email login.password ...
import { readFileSync, writeFileSync } from "node:fs"
import { registerHooks } from "node:module"

const root = new URL("../../", import.meta.url)
registerHooks({
  resolve: (spec, ctx, next) => next(spec.startsWith("@/") ? new URL(`src/${spec.slice(2)}.ts`, root).href : spec, ctx),
})

const file = new URL("../TennisDraft/Localizable.xcstrings", import.meta.url)
const catalog = JSON.parse(readFileSync(file, "utf8"))

for (const key of process.argv.slice(2)) {
  const [ns, name] = key.split(".")
  const messages = (await import(new URL(`src/locales/${ns}.ts`, root))).default
  const localizations = {}
  for (const lang of ["fr", "en", "es"]) {
    const text = messages[lang][name]
    // "{email}" becomes "%(email)@": Xcode turns it into a named argument. A plural's {count} is a number.
    const convert = (value) => value.replace(/\{count\}/g, "%(count)lld").replace(/\{(\w+)\}/g, "%($1)@")
    if (typeof text === "string") {
      localizations[lang] = { stringUnit: { state: "translated", value: convert(text) } }
    } else if (text && typeof text.other === "string") {
      const plural = Object.fromEntries(Object.entries(text).map(([form, value]) => [form, { stringUnit: { state: "translated", value: convert(value) } }]))
      localizations[lang] = { variations: { plural } }
    } else throw new Error(`${key} (${lang}): missing`)
  }
  catalog.strings[key] = { extractionState: "manual", localizations }
}

catalog.strings = Object.fromEntries(Object.entries(catalog.strings).sort(([a], [b]) => (a < b ? -1 : 1)))
writeFileSync(file, JSON.stringify(catalog, null, 2) + "\n")
