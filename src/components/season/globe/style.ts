// A simple map of the world: Natural Earth relief under
// OpenFreeMap's vector tiles. No key and no cost; the credit on the map is required.
import type { ExpressionSpecification, StyleSpecification, VectorSourceSpecification } from "maplibre-gl"

const OFM = "https://tiles.openfreemap.org"
const PLANET = `${OFM}/planet`

/** The vector tiles, with retries: MapLibre itself asks only once, and then has no sea for the whole visit. */
export async function loadVectorSource(tries = 3): Promise<VectorSourceSpecification> {
  for (let i = 0; i < tries; i++) {
    if (i) await new Promise((done) => setTimeout(done, 500 * 2 ** (i - 1)))
    try {
      const answer = await fetch(PLANET, { signal: AbortSignal.timeout(5000) })
      if (!answer.ok) continue
      const { tiles, minzoom = 0, maxzoom = 14 } = await answer.json()
      if (Array.isArray(tiles) && tiles.length) return { type: "vector", tiles, minzoom, maxzoom }
    } catch {
      // No network or too slow: once more.
    }
  }
  return { type: "vector", url: PLANET }
}

const z = (stops: [number, number][], base = 1.3) => ["interpolate", ["exponential", base], ["zoom"], ...stops.flat()] as unknown as ExpressionSpecification
const cls = (...names: string[]): ExpressionSpecification => ["match", ["get", "class"], names, true, false]
const LABEL = { "text-color": "#1f2420", "text-halo-color": "rgba(255,255,255,0.85)", "text-halo-width": 1.1 }

export function buildStyle(omt: VectorSourceSpecification, lang: string): StyleSpecification {
  const local: ExpressionSpecification = ["coalesce", ["get", `name:${lang}`], ["get", "name:en"], ["get", "name:latin"], ["get", "name"], ""]
  // In Chinese a name often comes in both scripts, "法国/法國": the first one, simplified.
  const name: ExpressionSpecification = lang === "zh" ? ["let", "name", local, ["case", ["in", "/", ["var", "name"]], ["slice", ["var", "name"], 0, ["index-of", "/", ["var", "name"]]], ["var", "name"]]] : local
  return {
    version: 8,
    glyphs: `${OFM}/fonts/{fontstack}/{range}.pbf`,
    projection: { type: "globe" },
    sky: { "atmosphere-blend": z([[0, 0.35], [4, 0.25], [7, 0]], 1) },
    sources: { omt, relief: { type: "raster", tiles: [`${OFM}/natural_earth/ne2sr/{z}/{x}/{y}.png`], tileSize: 256, maxzoom: 6 } },
    layers: [
      { id: "land", type: "background", paint: { "background-color": "#b9d59c" } },
      { id: "relief", type: "raster", source: "relief", paint: { "raster-saturation": 0.18, "raster-contrast": 0.08, "raster-brightness-min": 0.04, "raster-fade-duration": 250 } },
      { id: "water", type: "fill", source: "omt", "source-layer": "water", paint: { "fill-color": "#4a91e0" } },
      {
        id: "border", type: "line", source: "omt", "source-layer": "boundary",
        filter: ["all", ["==", ["get", "admin_level"], 2], ["!=", ["get", "maritime"], 1], ["!=", ["get", "disputed"], 1]],
        paint: { "line-color": "#5e5a4c", "line-width": z([[1, 0.45], [5, 0.9]]), "line-opacity": 0.45 },
      },
      {
        id: "label-sea", type: "symbol", source: "omt", "source-layer": "water_name",
        filter: ["all", cls("ocean", "sea"), ["match", ["geometry-type"], ["Point", "MultiPoint"], true, false]],
        layout: { "text-field": name, "text-font": ["Noto Sans Italic"], "text-size": z([[1, 9.5], [5, 13]]), "text-letter-spacing": 0.16, "text-max-width": 6 },
        paint: { "text-color": "#e4f0ff", "text-opacity": 0.85 },
      },
      {
        id: "label-city", type: "symbol", source: "omt", "source-layer": "place", minzoom: 3.5,
        filter: ["all", cls("city"), ["<=", ["coalesce", ["get", "rank"], 99], ["step", ["zoom"], 3, 5, 5, 6, 7]]] as unknown as ExpressionSpecification,
        layout: { "text-field": name, "text-font": ["Noto Sans Regular"], "text-size": z([[3, 10], [7, 13]]), "text-max-width": 7, "text-padding": 4 },
        paint: LABEL,
      },
      {
        id: "label-country", type: "symbol", source: "omt", "source-layer": "place", minzoom: 1,
        filter: ["all", cls("country"), ["<=", ["coalesce", ["get", "rank"], 9], ["step", ["zoom"], 2, 2.5, 3, 3.5, 5, 5, 7]]] as unknown as ExpressionSpecification,
        layout: { "text-field": name, "text-font": ["Noto Sans Regular"], "text-size": z([[1, 9.5], [3, 10.5], [6, 14]]), "text-max-width": 7, "text-padding": 6 },
        paint: LABEL,
      },
    ],
  }
}
