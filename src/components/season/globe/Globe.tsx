import { Minus, Plus } from "lucide-react"
import type { GeoJSONSource, Map as Atlas, Marker } from "maplibre-gl"
import { useEffect, useLayoutEffect, useMemo, useRef, useState, type CSSProperties, type ReactNode } from "react"
import { createPortal } from "react-dom"

import { Arena } from "@/components/season/Parts"
import type { Point } from "@/components/season/places"
import type { SeasonTournament } from "@/components/season/season"
import { getLang, t as text } from "@/lib/i18n"
import { THEMES, type ThemeId } from "@/lib/theme"
import { cn, lessMotion } from "@/lib/utils"

import { buildStyle, loadVectorSource } from "./style"

export type Pin = {
  id: string
  at: Point
  t: SeasonTournament
  /** `done`: played. `now`: what there is to do or what is on. `mine`: I play it later. `other`: not mine. */
  kind: "done" | "won" | "now" | "mine" | "other"
}
type Engine = typeof import("maplibre-gl")
type Camera = { center: Point; zoom: number }

const RAD = Math.PI / 180
const ease = (x: number) => (x < 0.5 ? 4 * x ** 3 : 1 - (-2 * x + 2) ** 3 / 2)
/** Where it looks with no stop at all: Europe. */
const START: Point = [8, 36]
const FLAT = { bearing: 0, pitch: 0, easing: ease, essential: true }

/** Pixels from the middle of the earth to its ground, and from the camera to the ground, as MapLibre has them. */
function sizes(map: Atlas, zoom = map.getZoom(), lat = map.getCenter().lat) {
  const far = (map.transform as unknown as { cameraToCenterDistance: number }).cameraToCenterDistance
  return { earth: (512 * 2 ** zoom) / (2 * Math.PI) / Math.cos(lat * RAD), far }
}
/** The zoom at which the ball has this radius on the screen. */
function zoomFor(map: Atlas, r: number, lat: number) {
  const { far } = sizes(map)
  const k = (r * r + r * Math.sqrt(r * r + far * far)) / (far * far)
  return Math.log2((k * far * 2 * Math.PI * Math.cos(lat * RAD)) / 512)
}

/* ---------- what stands on the ground ---------- */

/** A marker of the map with React inside. */
function At({ map, engine, at, above, children }: { map: Atlas; engine: Engine; at: Point; above: number; children: ReactNode }) {
  const [el] = useState(() => document.createElement("div"))
  const marker = useRef<Marker | null>(null)
  const [lon, lat] = at
  useEffect(() => {
    marker.current = new engine.Marker({ element: el, anchor: "center", opacityWhenCovered: "0", subpixelPositioning: true }).setLngLat([lon, lat]).addTo(map)
    return () => void marker.current!.remove()
  }, [map, engine, el, lon, lat])
  useEffect(() => void (el.style.zIndex = `${above}`), [el, above])
  return createPortal(children, el)
}

/** What they play on, in the colours of our courts (lib/theme): Roland-Garros, Wimbledon and, for every hard court, the US Open. */
const courtColor = (id: ThemeId) => THEMES.find((theme) => theme.id === id)!.court
const SURFACES = { clay: courtColor("clay"), grass: courtColor("wimbledon"), hard: courtColor("usopen") }
type Surface = keyof typeof SURFACES
const surfaceOf = ({ ground }: SeasonTournament): Surface => (ground === "clay" || ground === "grass" ? ground : "hard")

const FIRST = { now: 0, won: 1, done: 2, mine: 3, other: 4 }
/** The pins with room for their stadium: the chosen one first, then what is on. The others stay dots until the camera is closer. */
function withStadium(pins: Pin[], chosen: string, scale: number) {
  // From far, a stadium is as large as a country: only the chosen one.
  if (scale < 700) return new Set([chosen])
  const list: Pin[] = []
  for (const pin of [...pins].sort((a, b) => +(b.id === chosen) - +(a.id === chosen) || FIRST[a.kind] - FIRST[b.kind])) {
    const near = list.some(({ at }) => Math.abs(((pin.at[0] - at[0] + 540) % 360) - 180) * RAD * Math.cos(at[1] * RAD) * scale < 48 && Math.abs(pin.at[1] - at[1]) * RAD * scale < 36)
    if (!near) list.push(pin)
  }
  return new Set(list.map((p) => p.id))
}

/**
 * A stop: a dot in the colour of its surface. Full: played. White inside: to come. Yellow round it: on now. Its stadium stands on it
 * when there is room, and its name shows when it is the chosen one, or under the mouse.
 */
function Spot({ pin, on, stadium, onClick }: { pin: Pin; on: boolean; stadium: boolean; onClick: () => void }) {
  const [now, next] = [pin.kind === "now", pin.kind === "mine"]
  return (
    <button tabIndex={-1} onClick={onClick} style={{ "--dot": SURFACES[surfaceOf(pin.t)] } as CSSProperties} className="group relative grid size-7 place-items-center">
      {on && now && <span className="animate-breathe absolute size-9 rounded-full bg-ball/45" />}
      <span
        className={cn(
          "relative rounded-full border-2 shadow-[0_1px_5px_rgb(0_0_0/0.45)] transition-transform group-hover:scale-110",
          on ? "size-4.5 border-3" : "size-3.5",
          now ? "border-ball" : next ? "border-(--dot)" : "border-white",
          next ? "bg-white" : "bg-(--dot)",
        )}
      />
      {stadium && (
        <span className={cn("absolute bottom-[calc(50%+1px)] left-1/2 origin-bottom -translate-x-1/2 drop-shadow-[0_3px_3px_rgb(0_0_0/0.4)] transition-transform group-hover:scale-115", on ? "w-19" : "w-12")}>
          <Arena t={pin.t} px={[72, 72]} leans className="w-full" />
        </span>
      )}
      <span
        className={cn(
          "type-label pointer-events-none absolute left-1/2 -translate-x-1/2 rounded-[9px] bg-white px-2.5 py-1 whitespace-nowrap text-ink shadow-[0_2px_10px_rgb(0_0_0/0.3)]",
          !stadium ? "bottom-full mb-1" : on ? "bottom-[calc(50%+62px)]" : "bottom-[calc(50%+44px)]",
          !on && "opacity-0 group-hover:opacity-100",
        )}
      >
        {pin.t.place}
      </span>
    </button>
  )
}

/* ---------- the globe ---------- */

/** One leg on the ground, along the great circle. Past the date line it goes on over 180. */
function lineOf(a: Point, b: Point) {
  const onBall = ([lon, lat]: Point) => [Math.cos(lat * RAD) * Math.cos(lon * RAD), Math.cos(lat * RAD) * Math.sin(lon * RAD), Math.sin(lat * RAD)]
  const [p, q] = [onBall(a), onBall(b)]
  const angle = Math.acos(Math.min(1, p[0] * q[0] + p[1] * q[1] + p[2] * q[2]))
  // Twice the same place, or nearly: no way to go.
  if (angle < 1e-6) return [a, b]
  const steps = Math.max(4, Math.ceil(angle * 40))
  const line: Point[] = []
  for (let k = 0; k <= steps; k++) {
    const [from, to] = [Math.sin((1 - k / steps) * angle), Math.sin((k / steps) * angle)]
    const [x, y, z] = p.map((v, i) => (from * v + to * q[i]) / Math.sin(angle))
    const lon = Math.atan2(y, x) / RAD
    const last = line.at(-1)?.[0] ?? lon
    line.push([lon + Math.round((last - lon) / 360) * 360, Math.atan2(z, Math.hypot(x, y)) / RAD])
  }
  return line
}

/**
 * The tour on a globe. `legs`: the stops of my season in order, as a route: played up to `done`, then dots.
 * `close`: how near the camera comes to the chosen stop; nothing for the whole globe. `middle` and `radius`: where the whole globe is in
 * the box. All that it says is also in the lists of the page, so it is hidden from screen readers.
 */
export function Globe({ pins, legs, done, chosen, onChoose, close, middle, radius, className }: {
  pins: Pin[]; legs: string[]; done: number; chosen?: string; onChoose: (id: string) => void; close?: number
  middle: (w: number, h: number) => Point; radius: (w: number, h: number) => number; className: string
}) {
  const box = useRef<HTMLDivElement>(null)
  const shade = useRef<HTMLDivElement>(null)
  const [ready, setReady] = useState<{ map: Atlas; engine: Engine } | null>(null)
  const [failed, setFailed] = useState(false)
  // None: it is not on the globe. The camera stays where it is.
  const pin = pins.find((p) => p.id === chosen)
  const [scale, setScale] = useState(8)
  const standing = useMemo(() => withStadium(pins.filter((p) => p.kind !== "other" || p.id === chosen), chosen ?? "", 2 ** scale), [pins, chosen, scale])
  const latest = useRef({ pin, middle, radius, close, onChoose })
  useLayoutEffect(() => void (latest.current = { pin, middle, radius, close, onChoose }))

  const camera = (map: Atlas): Camera => {
    const { pin, radius, close } = latest.current
    const { clientWidth: w, clientHeight: h } = box.current!
    const at = pin?.at ?? START
    // The whole globe is seen a little from above the middle latitudes, so that it does not show a pole.
    const lat = close ? at[1] : Math.max(-28, Math.min(36, at[1]))
    return { center: [at[0], lat], zoom: close ?? zoomFor(map, radius(w, h), lat) }
  }

  useEffect(() => {
    let gone = false
    let map: Atlas | undefined
    void Promise.all([import("maplibre-gl"), loadVectorSource(), import("maplibre-gl/dist/maplibre-gl.css")]).then(([module, omt]) => {
      if (gone) return
      const engine = ((module as { default?: Engine }).default ?? module) as Engine
      const wrap = box.current!
      map = new engine.Map({
        container: wrap.querySelector<HTMLElement>("[data-map]")!, style: buildStyle(omt, getLang()), center: [(pin?.at ?? START)[0] - 50, 20], zoom: 1, minZoom: 0.3, maxZoom: 7,
        attributionControl: false, renderWorldCopies: false, dragRotate: false, pitchWithRotate: false, touchPitch: false, scrollZoom: false, keyboard: false, canvasContextAttributes: { antialias: true },
      })
      const it = map
      it.touchZoomRotate.disableRotation()
      // A finger that goes up or down scrolls the page.
      it.getCanvasContainer().style.touchAction = it.getCanvas().style.touchAction = "pan-y"
      const pad = () => {
        const { clientWidth: w, clientHeight: h } = wrap
        const [x, y] = latest.current.middle(w, h)
        it.setPadding({ left: Math.max(0, 2 * x - w), right: Math.max(0, w - 2 * x), top: Math.max(0, 2 * y - h), bottom: Math.max(0, h - 2 * y) })
      }
      // The light round the ball and on it, as large as the ball is.
      const light = () => {
        const { earth, far } = sizes(it)
        const r = (far * earth) / Math.sqrt((far + earth) ** 2 - earth ** 2)
        const { x, y } = it.project(it.getCenter())
        const style = shade.current!.style
        style.opacity = `${Math.max(0, Math.min(1, (5 - it.getZoom()) / 1.5))}`
        setScale(Math.round(Math.log2(earth) * 4) / 4)
        style.setProperty("--r", `${r}px`)
        style.width = style.height = `${2 * r}px`
        style.transform = `translate(${x - r}px, ${y - r}px)`
      }
      it.on("move", light)
      it.on("resize", () => (pad(), it.jumpTo(camera(it))))
      it.on("load", () => {
        if (gone) return
        pad()
        light()
        setReady({ map: it, engine })
      })
      // A tile that failed is not the end of the map.
      it.on("error", (e) => console.warn(e.error?.message))
    }).catch(() => gone || setFailed(true)) // no 3D on this device, or no network: the page does without
    return () => {
      gone = true
      map?.remove()
    }
  }, []) // eslint-disable-line react-hooks/exhaustive-deps -- one map for the life of the page

  // To the chosen stop.
  const first = useRef(true)
  useEffect(() => {
    if (!ready || (!pin && !first.current)) return
    const { map } = ready
    const to = { ...FLAT, ...camera(map) }
    if (lessMotion()) return void map.jumpTo(to)
    if (first.current) map.jumpTo({ center: [to.center[0] - 50, to.center[1]], zoom: to.zoom - 0.25 })
    map.flyTo({ ...to, duration: first.current ? 2200 : 1500, curve: 1.3 })
    first.current = false
  }, [ready, chosen, close]) // eslint-disable-line react-hooks/exhaustive-deps -- it moves when I choose, not when the season is refreshed

  // The route, and the tournaments that are not mine.
  const ground = useMemo(() => {
    const byId = new Map(pins.map((p) => [p.id, p]))
    const route = legs.slice(1).map((id, i) => {
      const [a, b] = [byId.get(legs[i])!, byId.get(id)!]
      return { type: "Feature" as const, properties: { court: surfaceOf(b.t), age: done - i - 1 }, geometry: { type: "LineString" as const, coordinates: lineOf(a.at, b.at) } }
    })
    const others = pins.filter((p) => p.kind === "other").map((p) => ({ type: "Feature" as const, properties: { id: p.id, court: surfaceOf(p.t) }, geometry: { type: "Point" as const, coordinates: p.at } }))
    return { route: { type: "FeatureCollection" as const, features: route }, others: { type: "FeatureCollection" as const, features: others } }
  }, [pins, legs, done])
  useEffect(() => {
    if (!ready) return
    const { map } = ready
    for (const name of ["route", "others"] as const) {
      const source = map.getSource<GeoJSONSource>(name)
      if (source) source.setData(ground[name])
      else map.addSource(name, { type: "geojson", data: ground[name] })
    }
    if (map.getLayer("route")) return
    const courts = Object.entries(SURFACES).flat()
    const round = { "line-cap": "round", "line-join": "round" } as const
    const below = "label-sea"
    map.addLayer({ id: "route-next", type: "line", source: "route", filter: ["==", ["get", "age"], -1], layout: round, paint: { "line-color": "#fff", "line-width": 2.5, "line-opacity": 0.85, "line-dasharray": [0.1, 2.6] } }, below)
    map.addLayer({ id: "route-old", type: "line", source: "route", filter: [">", ["get", "age"], 4], layout: round, paint: { "line-color": "#fff", "line-width": 1, "line-opacity": 0.35 } }, below)
    map.addLayer({ id: "route-edge", type: "line", source: "route", filter: ["all", [">=", ["get", "age"], 0], ["<=", ["get", "age"], 4]], layout: round, paint: { "line-color": "#fff", "line-width": 5 } }, below)
    map.addLayer({ id: "route", type: "line", source: "route", filter: ["all", [">=", ["get", "age"], 0], ["<=", ["get", "age"], 4]], layout: round, paint: { "line-color": ["match", ["get", "court"], ...courts, "#1c2530"] as never, "line-width": 3 } }, below)
    map.addLayer({ id: "others", type: "circle", source: "others", minzoom: 2.6, paint: { "circle-radius": 3.5, "circle-color": ["match", ["get", "court"], ...courts, "#1c2530"] as never, "circle-stroke-color": "#fff", "circle-stroke-width": 1.25, "circle-opacity": 0.75, "circle-stroke-opacity": 0.75 } })
    map.on("click", "others", (e) => latest.current.onChoose(e.features![0].properties.id as string))
    map.on("mouseenter", "others", () => void (map.getCanvas().style.cursor = "pointer"))
    map.on("mouseleave", "others", () => void (map.getCanvas().style.cursor = ""))
  }, [ready, ground])

  const closer = (by: number) => ready?.map.easeTo({ zoom: ready.map.getZoom() + by, duration: lessMotion() ? 0 : 380 })
  return (
    <div ref={box} className={cn("isolate", className, failed && "hidden")}>
      <div aria-hidden="true" className="absolute inset-0 lg:[mask-image:linear-gradient(#000_90%,transparent)]">
        <div data-map className={cn("size-full! transition-opacity duration-700", !ready && "opacity-0")} />
        {/* Under the pins, which MapLibre puts in the same box. */}
        <div ref={shade} className="globe-shade" />
        {ready && pins.filter((p) => p.kind !== "other" || p.id === chosen).map((p) => (
          <At key={p.id} {...ready} at={p.at} above={p.id === chosen ? 3 : p.kind === "now" ? 2 : 1}>
            <Spot pin={p} on={p.id === chosen} stadium={standing.has(p.id)} onClick={() => onChoose(p.id)} />
          </At>
        ))}
      </div>
      <div className="absolute right-4 bottom-4 z-10 flex gap-2 lg:right-auto lg:bottom-6 lg:left-[max(20rem,calc(50%-380px))]">
        {([["tour.closer", Plus, 1], ["tour.further", Minus, -1]] as const).map(([name, Icon, by]) => (
          <button key={name} aria-label={text(name)} onClick={() => closer(by)} className="btn size-11 min-h-11 bg-(--tone)! p-0!">
            <Icon className="size-5" aria-hidden="true" />
          </button>
        ))}
      </div>
      <ul className="type-text absolute top-2 left-4 z-10 flex gap-x-4 text-[0.8125rem]! max-lg:flex-col lg:top-auto lg:bottom-9 lg:left-[max(28rem,calc(50%-250px))]">
        {(["clay", "grass", "hard"] as const).map((name) => (
          <li key={name} className="flex items-center gap-1.5">
            <span className="size-3 rounded-full border-2 border-white" style={{ background: SURFACES[name] }} />
            {text(`tour.${name}`)}
          </li>
        ))}
      </ul>
      <p className="absolute top-1 right-4 z-10 text-[0.6875rem] text-white/75 *:underline lg:top-auto lg:bottom-1">
        © <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>, <a href="https://openmaptiles.org">OpenMapTiles</a>, <a href="https://openfreemap.org">OpenFreeMap</a>
      </p>
    </div>
  )
}
