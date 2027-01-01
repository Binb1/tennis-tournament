import { useState, type CSSProperties, type ReactNode } from "react"
import { Link } from "react-router-dom"

import { AppShell, Box, PageTitle, TextTabs } from "@/components/court/AppShell"
import { PixelSvg, Sprite } from "@/components/pixel/Sprite"
import { BALL, PLAYER_CHEER, QUESTION_BALL, TROPHY } from "@/components/pixel/sprites"
import { useAuth } from "@/lib/auth"
import { t, type MsgKey } from "@/lib/i18n"
import { CATEGORIES, bonusPoints, roundWeight, type Category } from "@/lib/scoring"
import { cn } from "@/lib/utils"

/** Round names counted back from the final (index = rounds left after it). Keys only: t() runs at render. */
const FROM_END: MsgKey[] = ["points.end0", "points.end1", "points.end2", "points.end3", "points.end4", "points.end5", "points.end6"]
/** Typical draw per category: 28/32 for 250 and 500, 96/128 for Masters and Slams. */
const ROUNDS: Record<Category, number> = { atp250: 5, atp500: 5, masters1000: 7, grand_slam: 7 }
const TOP = roundWeight(0) * CATEGORIES[CATEGORIES.length - 1].mult
/** Cup metal by category: bronze, silver, gold, ball. */
const METAL: Record<Category, string> = { atp250: "#c0763b", atp500: "#c9ccd1", masters1000: "#e9b949", grand_slam: "var(--color-ball)" }

/** Scoring in pictures: few words, the numbers from lib/scoring.ts. Public like the rules. */
export default function Points() {
  const { session } = useAuth()
  const [cat, setCat] = useState<Category>("grand_slam")
  const c = CATEGORIES.find((x) => x.id === cat)!
  const rounds = Array.from({ length: ROUNDS[cat] }, (_, i) => ROUNDS[cat] - 1 - i)

  const r1of250 = roundWeight(ROUNDS.atp250 - 1) * CATEGORIES[0].mult
  const slamSemi = roundWeight(1) * CATEGORIES[3].mult

  return (
    <AppShell bare={!session} wide="page">
      <PageTitle eyebrow={t("points.eyebrow")}>{t("points.title")}</PageTitle>

      <div className="mb-10">
        <p className="type-head">{t("points.lead")}</p>
        <p className="mt-1 text-chalk/90">{t("points.leadSub")}</p>
      </div>

      <div className="grid gap-x-8 gap-y-12 lg:grid-cols-2">
        <Step n={1} title={t("points.step1")}>
          <TextTabs
            label={t("points.categoryLabel")}
            value={cat}
            onChange={setCat}
            options={CATEGORIES.map((x) => [x.id, x.label])}
            className="-mt-2 mb-2"
          />
          <Box className="flex-1 px-2 pt-6 pb-4 lg:px-6">
            <div className="flex h-44 items-end gap-1 lg:gap-1.5" aria-label={t("points.chartLabel", { category: c.label })}>
              {rounds.map((left) => {
                const pts = roundWeight(left) * c.mult
                return (
                  <div key={left} className="flex min-w-0 flex-1 flex-col items-center justify-end self-stretch">
                    {left === 0 && (
                      <PixelSvg w={4} h={4} className="mb-1 w-3">
                        <Sprite rows={BALL} className="px-hop" />
                      </PixelSvg>
                    )}
                    <span className="mb-1 font-num text-base leading-none tabular-nums">{pts}</span>
                    <span
                      className="block w-full rounded-[5px] bg-white/85 transition-[height] duration-500 motion-reduce:transition-none"
                      style={{ height: `${(pts / TOP) * 100}%`, minHeight: 6 }}
                    />
                  </div>
                )
              })}
            </div>
            <div className="mt-2 flex gap-1 lg:gap-1.5">
              {rounds.map((left) => (
                <span key={left} className="min-w-0 flex-1 truncate text-center text-[12px] font-medium [font-stretch:75%] lg:text-[14px] lg:[font-stretch:100%]">
                  {t(FROM_END[left])}
                </span>
              ))}
            </div>
          </Box>
          <p className="type-text mt-3 text-chalk/90">{t("points.step1Note")}</p>
        </Step>

        <Step n={2} title={t("points.step2")}>
          <Box className="grid flex-1 grid-cols-4 content-center gap-2 px-3 py-6">
            {CATEGORIES.map((x, i) => (
              <div key={x.id} className="flex flex-col items-center text-center">
                <div className="flex h-14 items-end">
                  <PixelSvg w={9} h={10} style={{ width: 20 + i * 10 } as CSSProperties}>
                    <Sprite rows={TROPHY} style={{ "--px-metal": METAL[x.id] } as CSSProperties} />
                  </PixelSvg>
                </div>
                <span className="type-title mt-3 tabular-nums">×{x.mult}</span>
                <span className="mt-1 text-[14px] leading-tight font-medium text-chalk/85">{x.label}</span>
              </div>
            ))}
          </Box>
          <p className="type-text mt-3 text-chalk/90">{t("points.step2Note")}</p>
        </Step>

        <Step n={3} title={t("points.step3")}>
          <div className="grid flex-1 grid-cols-2 gap-3 lg:gap-4">
            <Bonus
              art={
                <PixelSvg w={15} h={14} className="w-12">
                  <Sprite rows={PLAYER_CHEER} className="px-hop" />
                </PixelSvg>
              }
              title={t("points.lastStandingTitle")}
              text={t("points.lastStandingText")}
            />
            <Bonus
              art={
                <PixelSvg w={9} h={9} className="w-10">
                  <Sprite rows={QUESTION_BALL} className="px-hop" style={{ "--delay": "0.4s" } as CSSProperties} />
                </PixelSvg>
              }
              title={t("points.championTitle")}
              text={t("points.championText")}
            />
          </div>
          <p className="type-text mt-3 text-chalk/90">
            {t("points.bonusNote", { small: bonusPoints("atp250"), big: bonusPoints("grand_slam") })}
          </p>
        </Step>

        <Step n={4} title={t("points.step4")}>
          <Box className="hairlines flex flex-1 flex-col justify-center px-4 *:py-5 lg:px-6">
            <Compare label={t("points.compareMany", { count: 10 })} pts={10 * r1of250} balls={10} />
            <Compare label={t("points.compareOne")} pts={slamSemi} balls={1} big />
          </Box>
          <p className="type-text mt-3 text-chalk/90">
            {t("points.step4Note")}
          </p>
        </Step>
      </div>

      <p className="mt-10 flex flex-wrap gap-x-6">
        <Link to="/regles" className="text-action">
          {t("points.rules")}
        </Link>
        <Link to={session ? "/saison" : "/connexion"} className="text-action">
          {session ? t("points.seasonRanking") : t("points.loginToPlay")}
        </Link>
      </p>
    </AppShell>
  )
}

function Step({ n, title, children }: { n: number; title: string; children: ReactNode }) {
  return (
    <section className="flex min-w-0 flex-col">
      <h2 className="type-head mb-3 flex items-baseline gap-2">
        <span className="tabular-nums">{n}.</span>
        {title}
      </h2>
      {children}
    </section>
  )
}

function Bonus({ art, title, text }: { art: ReactNode; title: string; text: string }) {
  return (
    <Box className="flex flex-col items-center px-3 py-5 text-center lg:px-5">
      <div className="flex h-14 items-end">{art}</div>
      <p className="type-head mt-4 text-[1.0625rem]/tight!">{title}</p>
      <p className="type-text mt-1.5 text-chalk/85">{text}</p>
    </Box>
  )
}

/** One side of "volume vs accuracy": a row of balls and the points. */
function Compare({ label, pts, balls, big = false }: { label: string; pts: number; balls: number; big?: boolean }) {
  return (
    <div className="flex items-center gap-3">
      <div className="flex min-w-0 flex-1 flex-col gap-1.5">
        <div className="flex flex-wrap gap-1">
          {Array.from({ length: balls }, (_, i) => (
            <PixelSvg key={i} w={4} h={4} className={big ? "w-6" : "w-3"}>
              <Sprite rows={BALL} />
            </PixelSvg>
          ))}
        </div>
        <span className="type-text">{label}</span>
      </div>
      <span className={cn("shrink-0 font-num tabular-nums", big ? "text-4xl" : "text-2xl")}>
        {pts}
        <span className="ml-1 font-sans text-[0.875rem]">{t("points.pts")}</span>
      </span>
    </div>
  )
}
